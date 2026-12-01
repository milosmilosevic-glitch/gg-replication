#!/usr/bin/env python3
"""Stage 1: sort the files the user downloaded in the browser (FFIEC, BLS).

Run by the user:
  python3 03_stage1/place_manual_downloads.py --from ~/Downloads/gg-manual
Expected in that folder, named as the websites name them:
  FFIEC CRA disclosure zips   (name starts with the year, contains "discl")
  FFIEC CRA transmittal zips  (name starts with the year, contains "trans")
  BLS LAUS county files       (laucntyYY.xlsx)
Writes to <base>/0_Raw Data under the names the authors' code expects. Never
overwrites, never deletes; stops on ambiguous files (e.g. original and revised
zip of one year). Prints file counts and record lengths only, no records.
All .dat members of a disclosure zip are written into one file, member by
member: the code keeps table D1-1 only, so the other tables drop out there.
Checks before a file is placed: D1-1 in exactly one member, year field of every
D1-1 record equal to the file year, record length at least what the R code cuts.
Transmittal files that are not valid UTF-8 are converted from Latin-1 to UTF-8,
because the R code reads them as UTF-8 and would stop at the first invalid byte
with a warning only (log as intervention; the manifest says which years).
WARN lines (quotes, tabs, other non-ASCII) are reported and nothing is changed.
"""
import argparse, collections, datetime, hashlib, os, re, shutil, sys, zipfile

problems = []


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def full_year(text):
    n = int(text)
    return n if n > 99 else (1900 + n if n >= 90 else 2000 + n)


def layout(year):
    """Table mark, slice of the year field, record length cut by 1_Data_Import_Cleaning.R."""
    if year == 1996:
        return b"D1-1", slice(15, 19), 113
    return b"D1-1 ", slice(16, 20), 114 if year <= 2003 else 145


def disclosure(source, part, year):
    mark, field, need = layout(year)
    warn = collections.Counter()
    with zipfile.ZipFile(source) as z, open(part, "wb") as out:
        members = sorted(n for n in z.namelist() if n.lower().endswith(".dat"))
        if not members:
            raise ValueError(f"no .dat member, zip holds {z.namelist()}")
        lines, d11, lengths, wrong = 0, collections.Counter(), collections.Counter(), 0
        for n in members:
            with z.open(n) as f:
                line = b"\n"
                for line in f:
                    out.write(line)
                    lines += 1
                    warn["quote"] += b'"' in line
                    warn["tab"] += b"\t" in line
                    warn["non-ASCII"] += not line.isascii()
                    if line.startswith(b"D1-1"):
                        d11[n] += 1
                        lengths[len(line.rstrip(b"\r\n"))] += 1
                        wrong += not line.startswith(mark) or line[field] != str(year).encode()
                if not line.endswith(b"\n"):
                    out.write(b"\r\n")
    if len(d11) != 1:
        raise ValueError(f"D1-1 records found in {len(d11)} members ({list(d11)}), expected exactly 1")
    if wrong:
        raise ValueError(f"{wrong} of {sum(d11.values())} D1-1 records do not carry year {year} where the R code reads it")
    if max(lengths) < need:
        raise ValueError(f"longest D1-1 record has {max(lengths)} characters, the R code cuts up to {need}")
    note = f"{len(members)} .dat member(s), {lines:,} records, {sum(d11.values()):,} in D1-1, length(s) {dict(lengths.most_common(3))}"
    return note, warn


def transmittal(source, part, year):
    with zipfile.ZipFile(source) as z:
        members = [n for n in z.namelist() if n.lower().endswith(".dat")]
        if len(members) != 1:
            raise ValueError(f"expected one .dat member, zip holds {z.namelist()}")
        data = z.read(members[0])
    note = ""
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError:
        text = data.decode("latin-1")
        data = text.encode("utf-8")
        note = "CONVERTED Latin-1 to UTF-8; "
    rec = [x.rstrip("\r") for x in text.split("\n") if x.strip()]
    bad = sum(x[11:15] != str(year) for x in rec)
    if not rec or bad:
        raise ValueError(f"{bad} of {len(rec)} records do not carry year {year} where the R code reads it")
    need = 132 if year == 1996 else 152
    if max(map(len, rec)) < need:
        raise ValueError(f"longest record has {max(map(len, rec))} characters, the R code cuts up to {need}")
    warn = collections.Counter(quote=sum('"' in x for x in rec), tab=sum("\t" in x for x in rec))
    with open(part, "wb") as f:
        f.write(data)
    return note + f"{len(rec):,} records, length(s) {dict(collections.Counter(map(len, rec)).most_common(3))}", warn


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--from", dest="src", required=True)
    p.add_argument("--base", default=os.path.expanduser("~/Documents/gg-data/stage1"))
    a = p.parse_args()
    src, raw = os.path.expanduser(a.src), os.path.join(a.base, "0_Raw Data")
    if not os.path.isdir(raw):
        sys.exit(f"Folder not found: {raw}  (run make_dirs.sh first)")
    work = os.path.join(a.base, "_download_originals", "_tmp")   # outside 0_Raw Data
    for d in (os.path.join(a.base, "_log"), work):
        os.makedirs(d, exist_ok=True)
    found = collections.defaultdict(list)
    for n in sorted(os.listdir(src)):
        m = re.match(r"(?:cra[_-]?)?(\d{4}|\d{2}).*?(discl|trans).*\.zip$", n, re.I)
        b = re.match(r"laucnty(\d{2}|\d{4})\.xlsx$", n, re.I)
        if m:
            found[m.group(2).lower(), full_year(m.group(1))].append(n)
        elif b:
            found["bls", full_year(b.group(1))].append(n)
        elif not n.startswith("."):
            print(f"IGNORED  {n}" + ("  (unzipped by the browser? put the .zip here)" if n.lower().endswith(".dat") or os.path.isdir(os.path.join(src, n)) else ""))

    def record(part, target, source, note):
        path = os.path.join(a.base, "_log", "download_manifest.tsv")
        new = not os.path.exists(path)
        with open(path, "a") as f:
            if new:
                f.write("time\ttarget\tsource\tbytes\tsha256_target\tsha256_as_served\tnote\n")
            now = datetime.datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %Z")
            f.write("\t".join([now, os.path.relpath(target, a.base), "browser download " + os.path.basename(source),
                               str(os.path.getsize(part)), sha(part), sha(source), note]) + "\n")

    for (kind, year), names in sorted(found.items()):
        target = os.path.join(raw, {"discl": f"CRA/{year}exp_discl.dat",
                                    "trans": f"CRA/Transmittal files/CRA{year}.dat",
                                    "bls": f"County Controls/Employment/laucnty{year % 100:02d}.xlsx"}[kind])
        label = f"{kind} {year}"
        wanted = range(1990, 2023) if kind == "bls" else range(1996, 2022)
        if year not in wanted:
            print(f"IGNORED  {', '.join(names)} (year outside {wanted[0]}-{wanted[-1]})")
            continue
        if len(names) > 1:
            problems.append(label)
            print(f"STOP     {label}: several files ({', '.join(names)}); keep one and log the choice")
            continue
        if os.path.exists(target):
            print(f"SKIP     {label} (already there)")
            continue
        source = os.path.join(src, names[0])
        part = os.path.join(work, os.path.basename(target))
        try:
            warn = {}
            if kind == "bls":
                shutil.copy2(source, part)
                if not zipfile.is_zipfile(part):
                    raise ValueError("not an .xlsx file")
                info = "copied"
            else:
                info, warn = (disclosure if kind == "discl" else transmittal)(source, part, year)
            record(part, target, source, info)
            os.replace(part, target)
            print(f"OK       {label}  {info}")
            for k, v in warn.items():
                if v:
                    print(f"WARN     {label}: {v} record(s) with {k}; read.delim() may merge or misread these, check the count in R")
        except Exception as e:
            problems.append(label)
            print(f"STOP     {label}: {e}")
    print("----")
    for kind, wanted, sub in [("discl", range(1996, 2022), "CRA/{}exp_discl.dat"),
                              ("trans", range(1996, 2022), "CRA/Transmittal files/CRA{}.dat")]:
        gap = [y for y in wanted if not os.path.exists(os.path.join(raw, sub.format(y)))]
        print(f"Still missing, {kind}: {gap or 'none'}")
    emp = os.path.join(raw, "County Controls/Employment")
    have = {full_year(m.group(1)) for m in (re.match(r"laucnty(\d+)\.xlsx$", n, re.I) for n in os.listdir(emp)) if m}
    print(f"Still missing, BLS 1990-2022: {[y for y in range(1990, 2023) if y not in have] or 'none'}")
    print("Problems: " + (", ".join(problems) if problems else "none"))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
