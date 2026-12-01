#!/usr/bin/env python3
"""Stage 1: download the public raw files that can be fetched directly.

Run by the user:  python3 03_stage1/download_public_data.py
Writes to <base>/0_Raw Data (default base: ~/Documents/gg-data/stage1) and keeps
the files exactly as served under <base>/_download_originals. Existing target
files are never overwritten. Every file is recorded in
<base>/_log/download_manifest.tsv (time, source, size, SHA-256).
Standard library only; no login, no licensed source.

Not covered: BLS and FFIEC (both refuse automated requests, see
place_manual_downloads.py), WRDS and S&P Capital IQ Pro (licensed, login needed).

Two things differ from a plain download and are to be logged as interventions:
  TRI: EPA inserted three columns (18-20) after the authors' download. Only the
       header line is changed: numbers >= 21 are reduced by 3, so that the column
       names match 1_Data_Import_Cleaning.R again. No data line is touched.
  SOD: taken from the FDIC API by year, restricted to the 29 columns that
       1_Data_Import_Cleaning.R line 1415 selects, instead of the bulk CSV files.
       The API adds its own key column (ID).
"""
import argparse, csv, datetime, hashlib, io, json, os, re, shutil, subprocess, sys, time
import urllib.parse, urllib.request, zipfile

EPA_TRI = "https://data.epa.gov/efservice/downloads/tri/mv_tri_basic_download/{y}_US/csv"
RSEI = "https://www.epa.gov/system/files/other-files/2024-03/"
NAS = "https://www3.epa.gov/airquality/greenbook/downld/phistory.xls"
BEA = "https://apps.bea.gov/regional/histdata/releases/"
SOD = "https://api.fdic.gov/banks/sod?"
SOD_FIELDS = ("YEAR,CERT,BRNUM,BKMO,HCTMULT,UNIT,UNINUMBR,RSSDID,RSSDHCR,NAMEBR,NAMEFULL,"
              "NAMEHCR,STALPBR,STCNTY,STCNTYBR,ZIPBR,CNTRYNAB,CNTRYNA,USA,CHARTER,SPECDESC,"
              "SPECGRP,CALL,BKCLASS,INSURED,REGAGNT,ASSET,DEPDOM,DEPSUMBR")
# Columns the R script needs, by text, with the number the authors' code expects
TRI_NEEDED = ["1. YEAR", "2. TRIFD", "7. COUNTY", "8. ST", "9. ZIP", "11. TRIBE",
              "18. FEDERAL FACILITY", "34. CHEMICAL", "36. TRI CHEMICAL/COMPOUND ID",
              "39. CLEAN AIR ACT CHEMICAL", "47. UNIT OF MEASURE", "62. ON-SITE RELEASE TOTAL",
              "104. TOTAL RELEASES", "117. 8.8 - ONE-TIME RELEASE", "119. 8.9 - PRODUCTION RATIO"]
failures = []


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def fetch(url, path, valid=None):
    """Download url to path with the system curl; three attempts.

    curl instead of urllib because the TLS library of the macOS system Python
    cannot connect to www3.epa.gov. curl -f fails on HTTP errors and on
    incomplete transfers. A file kept from an earlier run is reused, never
    replaced. valid(path) rejects e.g. an HTML error page served with HTTP 200.
    """
    if os.path.exists(path):
        return
    for attempt in (1, 2, 3):
        r = subprocess.run(["curl", "-fsSL", "--connect-timeout", "30", "--max-time", "1800",
                            "-o", path + ".part", url], capture_output=True, text=True)
        err = r.stderr.strip() or f"curl exit {r.returncode}"
        if r.returncode == 0:
            if valid is None or valid(path + ".part"):
                os.replace(path + ".part", path)
                return
            err = "unexpected file content"
        if attempt == 3:
            raise IOError(err)
        print(f"   retry after error: {err}", flush=True)
        time.sleep(10 * attempt)


def starts_with(magic):
    def check(path):
        with open(path, "rb") as f:
            return f.read(400).startswith(magic)
    return check


def tmp(base, target):
    """Temporary file outside 0_Raw Data (the R code reads whole folders there)."""
    return os.path.join(base, "_download_originals", "_tmp", os.path.basename(target))


def finish(base, part, target, url, original, note):
    record(base, part, target, url, original, note)   # first the log entry, then the file
    os.replace(part, target)


def record(base, part, target, url, original, note):
    path = os.path.join(base, "_log", "download_manifest.tsv")
    new = not os.path.exists(path)
    with open(path, "a") as f:
        if new:
            f.write("time\ttarget\tsource\tbytes\tsha256_target\tsha256_as_served\tnote\n")
        now = datetime.datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %Z")
        f.write("\t".join([now, os.path.relpath(target, base), url, str(os.path.getsize(part)),
                           sha(part), sha(original) if original else "-", note]) + "\n")


def step(label, target, func):
    if os.path.exists(target):
        print(f"SKIP  {label} (already there)", flush=True)
        return
    try:
        info = func()
        print(f"OK    {label}  {info}", flush=True)
    except Exception as e:
        failures.append(label)
        print(f"FAIL  {label}: {e}", flush=True)


def plain(base, url, target, magic):
    original = os.path.join(base, "_download_originals", os.path.basename(target))
    fetch(url, original, starts_with(magic))
    part = tmp(base, target)
    shutil.copyfile(original, part)
    finish(base, part, target, url, original, "as served")
    return f"{os.path.getsize(target):,} bytes"


def bea(base, url, member, target):
    original = os.path.join(base, "_download_originals", url.split("/")[-2] + "_" + url.split("/")[-1])
    fetch(url, original, zipfile.is_zipfile)
    with zipfile.ZipFile(original) as z:
        data = z.read(member)
    part = tmp(base, target)
    with open(part, "wb") as f:
        f.write(data)
    finish(base, part, target, url, original, f"member {member} of the zip; sha256_as_served is the zip")
    return f"{len(data):,} bytes"


def tri_header(line):
    names = next(csv.reader([line]))
    out = []
    if names[17:20] == ["18. FOREIGN PARENT CO NAME", "19. FOREIGN PARENT CO DB NUM",
                        "20. STANDARD FOREIGN PARENT CO NAME"]:
        for n in names:
            m = re.match(r"(\d+)\. (.*)$", n)
            out.append(f"{int(m.group(1)) - 3}. {m.group(2)}" if m and int(m.group(1)) >= 21 else n)
        note = "header renumbered (numbers >= 21 minus 3), data lines unchanged"
    else:
        out, note = names, "header as served"
    lost = [c for c in TRI_NEEDED if out.count(c) != 1]
    if lost:
        raise ValueError(f"columns not found after renumbering: {lost}")
    return out, note


def tri(base, y, target):
    original = os.path.join(base, "_download_originals", "TRI", f"{y}_US_as_served.csv")
    url = EPA_TRI.format(y=y)
    fetch(url, original, starts_with((b"1. YEAR", b"\xef\xbb\xbf1. YEAR", b'"1. YEAR')))
    part = tmp(base, target)
    with open(original, "rb") as f:
        raw = f.readline()
        eol = b"\r\n" if raw.endswith(b"\r\n") else b"\n"
        names, note = tri_header(raw.decode("utf-8-sig").rstrip("\r\n"))
        with open(part, "wb") as g:
            buf = io.StringIO()
            csv.writer(buf, lineterminator="").writerow(names)
            g.write(buf.getvalue().encode("utf-8") + eol)
            for block in iter(lambda: f.read(1 << 20), b""):
                g.write(block)
    rows = bad = tribe = fed = 0
    iy, it, ife = names.index("1. YEAR"), names.index("11. TRIBE"), names.index("18. FEDERAL FACILITY")
    with open(part, newline="", encoding="utf-8", errors="replace") as f:
        r = csv.reader(f)
        next(r)
        for x in r:
            rows += 1
            if len(x) != len(names) or x[iy] != str(y):
                bad += 1
                continue
            tribe += x[it] != ""
            fed += x[ife] == "NO"
    if rows == 0 or bad:
        raise ValueError(f"{bad} of {rows} rows have a wrong column count or year")
    if fed == 0 or tribe == 0:
        # If TRIBE is entirely empty, read.csv() makes it logical NA and the filter TRIBE=="" drops all rows
        raise ValueError(f"check columns: federal==NO {fed}, tribe filled {tribe}")
    finish(base, part, target, url, original, note)
    return f"{rows:,} rows; {note}"


def sod(base, y, target):
    def get(**kw):
        q = dict(filters=f"YEAR:{y}", fields=SOD_FIELDS, sort_by="CERT", sort_order="ASC", **kw)
        for attempt in (1, 2, 3):
            try:
                with urllib.request.urlopen(SOD + urllib.parse.urlencode(q), timeout=180) as r:
                    return r.read().decode("utf-8")
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(10 * attempt)
    total = json.loads(get(limit=1))["meta"]["total"]
    head, rows = None, []
    for off in range(0, total, 10000):
        part = list(csv.reader(io.StringIO(get(limit=10000, offset=off, format="csv"))))
        if head not in (None, part[0]):
            raise ValueError("header differs between pages")
        head = part[0]
        rows += part[1:]
    ids = {r[head.index("ID")] for r in rows}
    missing = set(SOD_FIELDS.split(",")) - set(head)
    if missing or len(rows) != total or len(ids) != total or total == 0:
        raise ValueError(f"rows {len(rows)}, unique {len(ids)}, API total {total}, missing {missing}")
    part = tmp(base, target)
    with open(part, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, quoting=csv.QUOTE_MINIMAL)
        w.writerow(head)
        w.writerows(rows)
    finish(base, part, target, SOD + f"filters=YEAR:{y}", None, "FDIC API, 29 columns plus ID; assembled from pages, no as-served file")
    return f"{total:,} rows (matches the API total, no duplicates)"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--base", default=os.path.expanduser("~/Documents/gg-data/stage1"))
    p.add_argument("--only", default="small,tri,sod", help="comma list of: small, tri, sod")
    p.add_argument("--tri-years", default="1998-2022")
    p.add_argument("--sod-years", default="1994-2022")
    a = p.parse_args()
    raw = os.path.join(a.base, "0_Raw Data")
    if not os.path.isdir(raw):
        sys.exit(f"Folder not found: {raw}  (run make_dirs.sh first)")
    for d in ("_download_originals/TRI", "_download_originals/_tmp", "_log"):
        os.makedirs(os.path.join(a.base, d), exist_ok=True)
    years = lambda s: range(int(s.split("-")[0]), int(s.split("-")[1]) + 1)
    only = set(a.only.split(","))

    if "small" in only:
        for url, sub, magic in [
            (NAS, "EPA NAS/phistory.xls", b"\xd0\xcf\x11\xe0"),
            (RSEI + "chemical_data_rsei_v2312.csv", "Pollutant weights/chemical_data_rsei_v2312.csv", (b"\xef\xbb\xbfCASNumber", b"CASNumber")),
            (RSEI + "toxicity_data_rsei_v2312.xlsx", "Pollutant weights/toxicity_data_rsei_v2312.xlsx", b"PK"),
        ]:
            t = os.path.join(raw, sub)
            step(sub, t, lambda: plain(a.base, url, t, magic))
        # Archived BEA releases whose year ranges match the file names in the authors' code. The two
        # SAGDP2 names are identical; the CAINC30 file is renamed (the authors' name is not a BEA name).
        for url, member, sub in [
            (BEA + "0323gdpstate/SAGDP.zip", "SAGDP2N__ALL_AREAS_1997_2022.csv", "County Controls/GDP/SAGDP2N__ALL_AREAS_1997_2022.csv"),
            (BEA + "0323gdpstate/SAGDP.zip", "SAGDP2S__ALL_AREAS_1963_1997.csv", "County Controls/GDP/SAGDP2S__ALL_AREAS_1963_1997.csv"),
            (BEA + "1122lapi/CAINC30.zip", "CAINC30__ALL_AREAS_1969_2021.csv", "County Controls/Demographics/County_econ_profile_1969_2021.csv"),
        ]:
            t = os.path.join(raw, sub)
            step(sub, t, lambda: bea(a.base, url, member, t))
    if "tri" in only:
        for y in years(a.tri_years):
            t = os.path.join(raw, "TRI", f"{y}_us.csv")
            step(f"TRI {y}", t, lambda: tri(a.base, y, t))
    if "sod" in only:
        for y in years(a.sod_years):
            t = os.path.join(raw, "SOD", f"ALL_{y}.csv")
            step(f"SOD {y}", t, lambda: sod(a.base, y, t))
    print("----")
    print("Failed: " + (", ".join(failures) if failures else "none"))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
