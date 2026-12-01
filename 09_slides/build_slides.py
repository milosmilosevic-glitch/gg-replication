"""Build the seminar-defence deck (1 Dec 2026) from the WU 16:9 template.

All numbers are aggregate regression outputs already reported in
08_report/report.qmd (Stage 1, Run 1, Run 2, diagnosis, stress test).
No data file is read. Usage:
    python3 09_slides/build_slides.py
"""
import copy
import zipfile
from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Emu, Inches, Pt

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "00_admin" / "WU Präsentationsvorlage 16-9.potx"
OUT = ROOT / "09_slides" / "GG_replication_defence.pptx"
TMP = ROOT / "09_slides" / "_template_as_pptx.pptx"

NAVY = RGBColor(0x00, 0x23, 0x50)
BLUE = RGBColor(0x00, 0x96, 0xD3)
MID = RGBColor(0x45, 0x7A, 0xA0)
LIGHT = RGBColor(0xE5, 0xF5, 0xFA)
GREY = RGBColor(0x4A, 0x4E, 0x54)
LGREY = RGBColor(0xD9, 0xDE, 0xE4)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
BLACK = RGBColor(0x00, 0x00, 0x00)
VERDICT = {  # used only for verdict labels
    "Reproduced": RGBColor(0x1B, 0x7F, 0x3B),
    "Partially": RGBColor(0xB8, 0x6E, 0x00),
    "Diverged": RGBColor(0xB0, 0x3A, 0x2E),
    "holds": RGBColor(0x1B, 0x7F, 0x3B),
}
FONT = "Verdana"
FOOTER = "Gallemore & Giese (2026) · AI-assisted replication"

L_TITLE, L_CONTENT, L_DIVIDER = 0, 7, 12


# --------------------------------------------------------------------------- setup
def template_as_pptx():
    """python-pptx cannot open .potx; rewrite the main content type."""
    zin = zipfile.ZipFile(TEMPLATE)
    with zipfile.ZipFile(TMP, "w", zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename == "[Content_Types].xml":
                data = data.replace(
                    b"presentationml.template.main+xml",
                    b"presentationml.presentation.main+xml",
                )
            zout.writestr(item, data)
    return Presentation(TMP)


def drop_sample_slides(prs):
    sld_ids = prs.slides._sldIdLst
    for sld_id in list(sld_ids):
        prs.part.drop_rel(sld_id.rId)
        sld_ids.remove(sld_id)


# --------------------------------------------------------------------------- helpers
def new_slide(prs, layout_idx, title=None, footer=True):
    layout = prs.slide_layouts[layout_idx]
    s = prs.slides.add_slide(layout)
    if title is not None:
        s.shapes.title.text = title
    if footer:
        for lph in layout.placeholders:
            if lph.placeholder_format.idx == 12:
                el = copy.deepcopy(lph._element)
                s.shapes._spTree.append(el)
                for t in el.iter(qn("a:t")):
                    if t.text.strip() == "Seite":
                        t.text = "Slide "
                if lph.placeholder_format.idx == 11:
                    for t in el.iter(qn("a:t")):
                        t.text = ""
                    first = next(el.iter(qn("a:t")), None)
                    if first is not None:
                        first.text = FOOTER
    return s


def remove_placeholder(slide, idx):
    for ph in list(slide.placeholders):
        if ph.placeholder_format.idx == idx:
            ph._element.getparent().remove(ph._element)


def flat(ph, size=None, color=None):
    """Remove bullet and indent from a template placeholder's paragraphs."""
    for p in ph.text_frame.paragraphs:
        pPr = p._p.get_or_add_pPr()
        pPr.set("marL", "0")
        pPr.set("indent", "0")
        for old in pPr.findall(qn("a:buNone")):
            pPr.remove(old)
        pPr.insert(0, pPr.makeelement(qn("a:buNone"), {}))
        for r in p.runs:
            if size:
                r.font.size = Pt(size)
            if color is not None:
                r.font.color.rgb = color


def text(slide, x, y, w, h, paras, size=14, color=BLACK, bold=False, align=PP_ALIGN.LEFT,
         anchor=MSO_ANCHOR.TOP, name=None, space_after=0, font=FONT, italic=False):
    """paras: str | list of paragraphs; a paragraph is str or list of (text, opts) runs."""
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    if name:
        tb.name = name
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = Inches(0)
    tf.margin_top = tf.margin_bottom = Inches(0.02)
    tf.vertical_anchor = anchor
    if isinstance(paras, str):
        paras = [paras]
    for i, para in enumerate(paras):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        if space_after:
            p.space_after = Pt(space_after)
        runs = [(para, {})] if isinstance(para, str) else para
        for rtext, opts in runs:
            r = p.add_run()
            r.text = rtext
            f = r.font
            f.name = opts.get("font", font)
            f.size = Pt(opts.get("size", size))
            f.bold = opts.get("bold", bold)
            f.italic = opts.get("italic", italic)
            f.color.rgb = opts.get("color", color)
    return tb


def box(slide, x, y, w, h, fill=LIGHT, line=None, shape=MSO_SHAPE.RECTANGLE, name=None):
    s = slide.shapes.add_shape(shape, Inches(x), Inches(y), Inches(w), Inches(h))
    if name:
        s.name = name
    if fill is None:
        s.fill.background()
    else:
        s.fill.solid()
        s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line
        s.line.width = Pt(1)
    s.shadow.inherit = False
    if shape == MSO_SHAPE.ROUNDED_RECTANGLE:
        s.adjustments[0] = 0.08
    s.text_frame.text = ""
    return s


def line(slide, x1, y1, x2, y2, color=GREY, width=1.0, dash=False, arrow=False, name=None):
    c = slide.shapes.add_connector(MSO_CONNECTOR.STRAIGHT, Inches(x1), Inches(y1), Inches(x2), Inches(y2))
    if name:
        c.name = name
    c.line.color.rgb = color
    c.line.width = Pt(width)
    ln = c.line._get_or_add_ln()
    if dash:
        d = ln.makeelement(qn("a:prstDash"), {"val": "dash"})
        ln.append(d)
    if arrow:
        t = ln.makeelement(qn("a:tailEnd"), {"type": "triangle", "w": "med", "len": "med"})
        ln.append(t)
    return c


def circle_num(slide, x, y, n, d=0.42, fill=NAVY):
    c = box(slide, x, y, d, d, fill=fill, shape=MSO_SHAPE.OVAL, name=f"Step {n}")
    tf = c.text_frame
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = str(n)
    r.font.size = Pt(14)
    r.font.bold = True
    r.font.name = FONT
    r.font.color.rgb = WHITE
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    return c


def chip(slide, x, y, label, w=None, size=10):
    col = VERDICT.get(label.split()[0].rstrip("†"), NAVY)
    w = w or (0.16 + 0.085 * len(label))
    c = box(slide, x, y, w, 0.27, fill=col, shape=MSO_SHAPE.ROUNDED_RECTANGLE, name=f"Verdict {label}")
    c.adjustments[0] = 0.5
    tf = c.text_frame
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = label
    r.font.size = Pt(size)
    r.font.bold = True
    r.font.name = FONT
    r.font.color.rgb = WHITE
    return c


def notes(slide, bullets):
    slide.notes_slide.notes_text_frame.text = "\n".join("• " + b for b in bullets)


# --------------------------------------------------------------------------- slides
def s1_title(prs):
    s = new_slide(prs, L_TITLE, footer=False)
    s.shapes.title.text = "Can an AI rebuild a stacked DiD?"
    body = [ph for ph in s.placeholders if ph.placeholder_format.idx == 1][0]
    body.text = "Gallemore & Giese (2026, JAR), Table 3\nMilos Milosevic · WU Vienna · 1 Dec 2026"
    flat(body, size=14)
    notes(s, [
        "0:00–0:20 · Paper: bank regulatory oversight and environmental enforcement (JAR 2026)",
        "Two questions: does the result reproduce, and how far does an AI get from the written description?",
    ])


def s_nutshell(prs):
    s = new_slide(prs, L_CONTENT, "The paper in a nutshell")
    remove_placeholder(s, 1)
    steps = [
        ("Environmental enforcement", "County falls into nonattainment under the Clean Air Act", LIGHT, NAVY),
        ("Firms must clean up", "New equipment and production processes", LIGHT, NAVY),
        ("Investment needs credit", "Bank loans, above all for small firms", LIGHT, NAVY),
        ("Emissions fall", "...but by less where local banks are under scrutiny", LIGHT, NAVY),
    ]
    bw, gap, y, bh = 2.34, 0.21, 1.45, 1.2
    for k, (head, body, fill, col) in enumerate(steps):
        x = 0.56 + k * (bw + gap)
        box(s, x, y, bw, bh, fill=fill, name=f"Chain {head}")
        text(s, x + 0.15, y, bw - 0.3, bh, [[(head, {"bold": True, "size": 12, "color": col})], body],
             size=10, color=BLACK, anchor=MSO_ANCHOR.MIDDLE)
        if k:
            line(s, x - gap + 0.02, y + bh / 2, x - 0.02, y + bh / 2, color=NAVY, width=1.5, arrow=True,
                 name=f"Arrow {k}")
    # bank oversight feeding into step 3
    ox = 0.56 + 2 * (bw + gap)
    box(s, ox, 3.1, bw, 0.95, fill=NAVY, name="Bank oversight")
    text(s, ox + 0.15, 3.1, bw - 0.3, 0.95, [[("Bank regulatory oversight", {"bold": True, "size": 12, "color": WHITE})],
                                            [("Severe enforcement actions against local lenders", {"size": 10, "color": WHITE})]],
         anchor=MSO_ANCHOR.MIDDLE)
    line(s, ox + bw / 2, 3.1, ox + bw / 2, y + bh + 0.02, color=VERDICT["Diverged"], width=2, arrow=True, name="Arrow oversight")
    text(s, ox + bw / 2 + 0.1, y + bh + 0.08, 1.1, 0.3, "restricts lending", size=9, bold=True,
         color=VERDICT["Diverged"])
    text(s, 0.56, 3.2, 4.9, 0.8,
         [[("A regulatory spillover: ", {"bold": True, "color": NAVY}),
           ("what bank supervisors do can weaken what environmental regulators achieve.", {})]],
         size=13, color=BLACK, anchor=MSO_ANCHOR.MIDDLE)
    findings = [
        "On average, the emission reduction after a NAS designation is weaker in counties exposed to bank oversight",
        "Likely channel: less lending to small businesses in the affected counties",
        "The effect is mitigated when the targeted banks are well capitalized",
    ]
    fw = 3.2
    for i, f in enumerate(findings, 1):
        x = 0.56 + (i - 1) * (fw + 0.2)
        circle_num(s, x, 4.4, i, d=0.38)
        text(s, x + 0.5, 4.36, fw - 0.55, 1.15, f, size=11, color=BLACK)
    notes(s, [
        "0:20–1:30 · Setting the scene before any numbers",
        "Environmental enforcement only works if firms can invest in cleaner technology; many need bank credit",
        "Bank supervisors' severe enforcement actions restrict lending → spillover onto environmental goals",
        "Paper's three findings: attenuation on average, small-business lending as channel, weaker with well-capitalized banks",
        "My focus: the first finding, in its preferred specification",
    ])


def s2_target(prs):
    s = new_slide(prs, L_CONTENT, "Focal target: Table 3, column 2")
    remove_placeholder(s, 1)
    rows = [
        ("Shock", "County designated as nonattainment (NAS) under the Clean Air Act: enforcement tightens, emissions fall"),
        ("Moderator", "High Oversight: local lenders exposed to severe bank enforcement actions before the shock"),
        ("Design", "Stacked DiD over yearly cohorts of NAS switches, ±5 years, cohort×county and cohort×year FE, SE clustered by cohort-county"),
    ]
    y = 1.45
    for i, (head, body) in enumerate(rows, 1):
        circle_num(s, 0.56, y + 0.02, i)
        text(s, 1.12, y, 4.0, 1.1, [[(head, {"bold": True, "color": NAVY, "size": 14})], body],
             size=12, color=BLACK, name=f"Claim {head}")
        y += 1.3
    # stat cards (2x2)
    cards = [
        ("−7.299***", "Nonattain", "emissions fall under low oversight"),
        ("+6.231**", "Nonattain × High Oversight", "the effect is largely offset"),
        ("−1.068", "Sum, p = .180", "authors: \"economically small\""),
        ("251,008", "stacked obs., 2,389 counties", "R² 0.915"),
    ]
    x0, y0, cw, ch, gap = 5.55, 1.45, 2.4, 1.72, 0.2
    for k, (big, lab, sub) in enumerate(cards):
        cx = x0 + (k % 2) * (cw + gap)
        cy = y0 + (k // 2) * (ch + gap)
        box(s, cx, cy, cw, ch, fill=LIGHT, name=f"Card {lab}")
        text(s, cx + 0.18, cy + 0.15, cw - 0.3, 0.6, big, size=24, bold=True, color=NAVY)
        text(s, cx + 0.18, cy + 0.78, cw - 0.3, 0.9,
             [[(lab, {"bold": True, "size": 11, "color": BLACK})], [(sub, {"size": 10, "color": GREY})]])
    text(s, 5.55, 5.25, 5.0, 0.3,
         "DV: CAA emissions (TRI) per capita, t+1 · ***p<.01, **p<.05",
         size=10, color=GREY, italic=True)
    notes(s, [
        "1:30–2:30 · How the paper operationalizes shock, moderator and design",
        "Table 3 col. 2: −7.3 under low oversight, +6.2 interaction, sum insignificant (p .180)",
        "This one coefficient pair is my focal target; N 251,008 is the first checkpoint",
    ])


def s3_design(prs):
    s = new_slide(prs, L_CONTENT, "Design: same data, two codes, two AI runs")
    remove_placeholder(s, 1)
    # data box
    b = box(s, 0.56, 2.25, 1.9, 1.6, fill=NAVY, name="Original data")
    text(s, 0.7, 2.4, 1.65, 1.35, [[("Original data", {"bold": True, "size": 13, "color": WHITE})],
                                   [("10 sources, 2 licensed (WRDS, Capital IQ); every run by me", {"size": 10, "color": WHITE})]],
         size=10, color=WHITE)
    # stage 1
    box(s, 3.0, 1.45, 3.1, 1.25, fill=LIGHT, name="Stage 1")
    text(s, 3.15, 1.45, 2.85, 1.25, anchor=MSO_ANCHOR.MIDDLE, paras= [[("Stage 1 · authors' code", {"bold": True, "color": NAVY, "size": 13})],
                                    "Reference estimate, original pipeline in Stata and R"], size=11)
    # stage 2 runs
    box(s, 3.0, 3.05, 3.1, 1.25, fill=LIGHT, name="Run 1")
    text(s, 3.15, 3.05, 2.85, 1.25, anchor=MSO_ANCHOR.MIDDLE, paras= [[("Stage 2 · Run 1 (blind)", {"bold": True, "color": NAVY, "size": 13})],
                                    "Spec sheet: RQ, Appendix B, design in words, panel schema"], size=11)
    box(s, 3.0, 4.45, 3.1, 1.15, fill=LIGHT, name="Run 2")
    text(s, 3.15, 4.45, 2.85, 1.15, anchor=MSO_ANCHOR.MIDDLE, paras= [[("Stage 2 · Run 2", {"bold": True, "color": NAVY, "size": 13})],
                                    "Full paper + own Run 1 code; revise and justify"], size=11)
    line(s, 2.46, 2.6, 3.0, 2.08, color=NAVY, width=1.5, arrow=True, name="Arrow data-stage1")
    line(s, 2.46, 3.4, 3.0, 3.68, color=NAVY, width=1.5, arrow=True, name="Arrow data-run1")
    line(s, 4.55, 4.3, 4.55, 4.45, color=NAVY, width=1.5, arrow=True, name="Arrow run1-run2")
    # right column: rules
    text(s, 6.55, 1.45, 4.0, 0.35, [[("Fixed before the AI runs", {"bold": True, "color": NAVY, "size": 14})]])
    rules = [
        ("Model", "Claude Opus 5.5, claude.ai, incognito, no web; one message per run, script run unchanged"),
        ("Attribution", "Stage 2 − Stage 1 = code difference only (same data)"),
        ("Thresholds", "N ±1 % / ±5 % · coefficients ±10 % · inference by star level"),
        ("Gap vs. error", "7 documentation gaps listed before Run 1; contradicting the sheet = AI error"),
        ("Inputs", "Spec sheet and prompts drafted with Claude (Fable 5.2); revised and frozen by me"),
    ]
    y = 1.9
    for head, body in rules:
        text(s, 6.55, y, 4.0, 0.75, [[(head, {"bold": True, "size": 11, "color": BLACK})], body], size=10.5, color=GREY)
        y += 0.76
    notes(s, [
        "2:30–3:45 · Stage 1 tells me whether the number reproduces at all",
        "Stage 2: same data, new code from the AI → any gap is a code gap",
        "Run 1 blind: no title, no hypothesis, no results; Run 2 adds the full paper",
        "Thresholds and stress test pre-registered; 7 gaps where the text is silent listed before Run 1 (from an AI-assisted reading of the code, so not independent of the answer)",
    ])


def s4_stage1(prs):
    s = new_slide(prs, L_CONTENT, "Stage 1: the published estimate reproduces")
    remove_placeholder(s, 1)
    hdr = ["", "Published", "Stage 1", "Δ", "Verdict"]
    data = [
        ("N (stacked)", "251,008", "251,051", "+0.02 %", "Reproduced"),
        ("Nonattain", "−7.299***", "−7.416***", "−1.6 %", "Reproduced"),
        ("× High Oversight", "6.231**", "6.480***", "+4.0 %", "Reproduced | Partially†"),
        ("Sum (p)", "−1.068 (.180)", "−0.935 (.229)", "same side", "Reproduced"),
    ]
    widths = [1.6, 1.25, 1.25, 0.9, 1.75]
    x0, y0, rh = 0.56, 1.5, 0.62
    xs = [x0]
    for w in widths[:-1]:
        xs.append(xs[-1] + w)
    box(s, x0, y0, sum(widths), 0.45, fill=NAVY, name="Header row")
    for j, h in enumerate(hdr):
        text(s, xs[j] + 0.08, y0, widths[j] - 0.1, 0.45, h, size=11, bold=True, color=WHITE, anchor=MSO_ANCHOR.MIDDLE)
    for i, row in enumerate(data):
        y = y0 + 0.45 + i * rh
        box(s, x0, y, sum(widths), rh, fill=LIGHT if i % 2 == 0 else WHITE, name=f"Row {row[0]}")
        for j, v in enumerate(row[:4]):
            text(s, xs[j] + 0.08, y, widths[j] - 0.1, rh, v, size=11, bold=(j == 0), color=BLACK, anchor=MSO_ANCHOR.MIDDLE)
        runs = []
        for k, vlab in enumerate(row[4].split(" | ")):
            if k:
                runs.append((" | ", {"color": GREY}))
            runs.append((vlab, {"color": VERDICT[vlab.rstrip("†")], "bold": True}))
        text(s, xs[4] + 0.08, y, widths[4] - 0.1, rh, [runs], size=10, anchor=MSO_ANCHOR.MIDDLE)
    text(s, x0, 4.55, sum(widths), 0.9,
         "Coefficient | inference. † By rule one star level off: p ≈ .012 → .0092 with coefficient +4.0 % and SE +0.5 %. "
         "In substance reproduced (my judgement); both verdicts are reported.",
         size=10, color=GREY)
    box(s, x0, 5.05, sum(widths), 0.62, fill=WHITE, line=VERDICT["Partially"], name="Package flaw")
    text(s, x0 + 0.15, 5.05, sum(widths) - 0.3, 0.62,
         [[("Package flaw: ", {"bold": True, "color": VERDICT["Partially"]}),
           ("ebalance failed silently in my run (weights for 11,221 vs. 238,459 rows in the authors' log). "
            "Column 2 is unweighted, so unaffected.", {})]],
         size=10, color=BLACK, anchor=MSO_ANCHOR.MIDDLE)
    # right: exact checkpoints
    bx = 7.45
    box(s, bx, 1.5, 3.1, 4.17, fill=LIGHT, name="Checkpoints")
    text(s, bx + 0.2, 1.62, 2.75, 0.4, [[("Exact checkpoints", {"bold": True, "color": NAVY, "size": 13})]])
    cps = [("292", "counties with a switch into NAS"), ("332", "NAS shocks (2004: 173)"),
           ("565", "counties ever in NAS (from 1999)"), ("2,551", "counties after filters")]
    y = 2.1
    for big, lab in cps:
        text(s, bx + 0.2, y, 2.8, 0.75, [[(big, {"bold": True, "size": 20, "color": NAVY})], lab], size=10, color=GREY)
        y += 0.8
    notes(s, [
        "3:45–4:30 · Authors' code on my data pull: coefficients within 4 %, N within 0.02 %",
        "Newer data vintages: county-year counts +5 to +43 along the sample steps; county counts identical",
        "Small coefficient differences attributed to vintages (TRI, BLS, SEA matching), since the code is the authors' own",
        "Only flag: interaction jumps from ** to *** on a p-difference of ~.003",
        "Authors' log (arrived after the verdicts): all treatment counts match; +43 rows come from +10 county-years in 2019–2021",
        "Package flaw: capture around ebalance hid a failure in my run; only the weighted columns are affected, not my target",
        "So Stage 1 is a valid benchmark for the AI runs",
    ])


def s5_centrepiece(prs):
    s = new_slide(prs, L_CONTENT, "Original vs. reconstructed")
    remove_placeholder(s, 1)
    # ---- coefficient plot (left)
    text(s, 0.56, 1.35, 4.5, 0.3, [[("Nonattain × High Oversight, 95 % CI", {"bold": True, "color": NAVY, "size": 12})]])
    est = [("Published", 6.231, 2.475, NAVY), ("Stage 1", 6.480, 2.488, NAVY),
           ("Run 1 (blind)", 3.325, 4.062, VERDICT["Diverged"]), ("Run 2 (paper)", 7.667, 2.994, VERDICT["Partially"]),
           ("Stress test", 6.572, 2.497, MID)]
    px0, px1, vmin, vmax = 1.9, 4.4, -6.0, 14.0
    def X(v):
        return px0 + (v - vmin) / (vmax - vmin) * (px1 - px0)
    top, step = 1.95, 0.62
    bottom = top + step * (len(est) - 1) + 0.3
    line(s, X(0), top - 0.25, X(0), bottom, color=GREY, width=1, dash=True, name="Zero line")
    line(s, X(6.480), top - 0.25, X(6.480), bottom, color=LGREY, width=1, name="Stage 1 reference")
    for i, (lab, b, se, col) in enumerate(est):
        y = top + i * step
        lo, hi = b - 1.96 * se, b + 1.96 * se
        text(s, 0.56, y - 0.14, 1.35, 0.3, lab, size=10, bold=True, color=BLACK)
        line(s, X(lo), y, X(hi), y, color=col, width=2.25, name=f"CI {lab}")
        d = 0.15
        box(s, X(b) - d / 2, y - d / 2, d, d, fill=col, shape=MSO_SHAPE.OVAL, name=f"Point {lab}")
        text(s, X(b) - 0.45, y - 0.33, 0.9, 0.2, f"{b:.2f}", size=9, color=col, align=PP_ALIGN.CENTER, bold=True)
    for v in (-5, 0, 5, 10):
        text(s, X(v) - 0.3, bottom + 0.05, 0.6, 0.25, f"{v}", size=9, color=GREY, align=PP_ALIGN.CENTER)
    text(s, 0.56, bottom + 0.4, 3.95, 0.7,
         "Run 1 keeps the sign but its CI spans zero (p .413). Run 2 is back in the band (p .0105).",
         size=10, color=GREY)
    # ---- table (right)
    cols = ["", "Published", "Stage 1", "Run 1 (blind)", "Run 2 (paper)"]
    widths = [0.95, 1.15, 1.15, 1.25, 1.3]
    rows = [
        ("N", ["251,008", "251,051", "209,223", "234,508"], [None, None, [("Diverged", 0)], [("Diverged", 0)]]),
        ("Nonattain", ["−7.30***", "−7.42***", "−8.05***", "−8.61***"], [None, None, [("Reproduced", 0), ("Reproduced", 1)], [("Partially", 0), ("Reproduced", 1)]]),
        ("× High", ["6.23**", "6.48***", "3.33", "7.67**"], [None, None, [("Partially", 0), ("Diverged", 1)], [("Partially", 0), ("Partially†", 1)]]),
        ("Sum (p)", ["−1.07 (.180)", "−0.94 (.229)", "−4.72 (.085)", "−0.94 (.405)"], [None, None, [("Diverged", 0)], [("Reproduced", 0)]]),
    ]
    x0, y0, hh, rh = 4.75, 1.35, 0.42, 0.78
    xs = [x0]
    for w in widths[:-1]:
        xs.append(xs[-1] + w)
    box(s, x0, y0, sum(widths), hh, fill=NAVY, name="Table header")
    for j, c in enumerate(cols):
        text(s, xs[j] + 0.06, y0, widths[j] - 0.08, hh, c, size=10, bold=True, color=WHITE, anchor=MSO_ANCHOR.MIDDLE)
    for i, (lab, vals, verd) in enumerate(rows):
        y = y0 + hh + i * rh
        box(s, x0, y, sum(widths), rh, fill=LIGHT if i % 2 == 0 else WHITE, name=f"Row {lab}")
        text(s, xs[0] + 0.06, y + 0.08, widths[0] - 0.08, 0.3, lab, size=10, bold=True)
        for j, v in enumerate(vals, 1):
            text(s, xs[j] + 0.06, y + 0.08, widths[j] - 0.08, 0.3, v, size=10, bold=(j >= 3))
            if verd[j - 1]:
                runs = []
                for k, (vlab, _) in enumerate(verd[j - 1]):
                    if k:
                        runs.append((" | ", {"color": GREY, "size": 8}))
                    runs.append((vlab, {"color": VERDICT[vlab.rstrip("†")], "bold": True, "size": 8}))
                text(s, xs[j] + 0.06, y + 0.4, widths[j] - 0.08, 0.3, [runs], size=8)
    ty = y0 + hh + len(rows) * rh + 0.1
    text(s, x0, ty, sum(widths), 0.75,
         "Verdicts vs. Stage 1 by the pre-registered rule; for coefficients: coefficient | inference. "
         "*** p < .01, ** p < .05. † One star level off by rule; in substance reproduced (my judgement).",
         size=9, color=GREY)
    notes(s, [
        "4:30–6:50 · Centrepiece: original vs. reconstructed",
        "Run 1 blind: main effect right (−8.05***), interaction halves and loses significance, sum turns significant at 10 %",
        "→ blind AI would tell the opposite story about bank oversight",
        "Run 2 with paper: interaction back (7.67**), sum insignificant again; N still 6.6 % short",
        "Stress test sits on top of Stage 1 (next-but-one slide)",
    ])


def s6_diagnosis(prs):
    s = new_slide(prs, L_CONTENT, "Diagnosis: two open design steps")
    remove_placeholder(s, 1)
    cards = [
        ("RUN 1 (BLIND)", "Pre-exposure: mean or median?", "Documentation gap 1",
         "3.33 → 7.85", "interaction, only mean → median changed; p .413 → .009",
         "Mean: threshold 0.021, half the units 'high'. Median: threshold 0, so 'high' needs positive exposure in at least about half of the years before the event."),
        ("RUN 2 (WITH PAPER)", "Event dating: which rule?", "Documentation gap 6",
         "7.67 → 6.51", "interaction with the authors' event rule (Stage 1: 6.48)",
         "AI: five observed clean years → 235 treated, 12 cohorts. Authors: switch vs. previous observation → 292 treated, 13 cohorts."),
    ]
    cw, gap = 4.85, 0.3
    for k, (kick, head, gaptag, big, biglab, detail) in enumerate(cards):
        x = 0.56 + k * (cw + gap)
        box(s, x, 1.4, cw, 3.55, fill=LIGHT, name=f"Card {kick}")
        text(s, x + 0.25, 1.52, cw - 0.5, 0.3, kick, size=10, bold=True, color=BLUE)
        text(s, x + 0.25, 1.82, cw - 0.5, 0.4, head, size=14, bold=True, color=NAVY)
        chip(s, x + 0.25, 2.27, gaptag, w=2.1, size=9)
        text(s, x + 0.25, 2.7, cw - 0.5, 0.6, big, size=30, bold=True, color=NAVY)
        text(s, x + 0.25, 3.35, cw - 0.5, 0.5, biglab, size=10, color=BLACK)
        text(s, x + 0.25, 3.95, cw - 0.5, 0.95, detail, size=10, color=GREY)
    text(s, 0.56, 5.1, 10.0, 0.55,
         [[("Method: ", {"bold": True, "color": NAVY}),
           ("8 switches (AI choice vs. authors' code), 15 variants; all switches set to the authors' choices reproduce Stage 1 exactly. "
            "No effect: winsorizing, threshold base, sample via e(sample), period.", {})]],
         size=10, color=BLACK)
    notes(s, [
        "6:50–8:40 · I switched each AI choice to the authors' choice, one at a time",
        "Run 1: one sentence in the text ('above the sample median in the pre-period') → AI took the mean; median restores 7.85",
        "Run 2: AI read \"not designated as having nonattainment status in the prior five years\" literally → drops early switchers and panel gaps; the table notes' \"switch\" wording leans to the authors' rule",
        "Both are on my list of gaps fixed before Run 1; gap 1 is not fully silent: fn. 13 hints at the median. Check: all switches on authors' side = Stage 1 to the digit",
    ])


def s7_stress(prs):
    s = new_slide(prs, L_CONTENT, "Stress test: the result holds")
    remove_placeholder(s, 1)
    text(s, 0.56, 1.45, 5.0, 0.35, [[("Why test it", {"bold": True, "color": NAVY, "size": 14})]])
    text(s, 0.56, 1.85, 5.0, 1.3,
         "Controls are counties without a switch into NAS. Counties in NAS throughout stay in the control group, "
         "although they are under ongoing Clean Air Act enforcement.", size=12, color=BLACK)
    text(s, 0.56, 3.05, 5.0, 0.35, [[("211 of 2,096 controls affected; High Oversight share (units)", {"bold": True, "size": 11})]])
    bars = [("Ever-NAS controls", 0.75), ("Other controls", 0.41)]
    y = 3.5
    for lab, v in bars:
        text(s, 0.56, y, 1.8, 0.3, lab, size=10, color=GREY, anchor=MSO_ANCHOR.MIDDLE)
        box(s, 2.4, y + 0.03, 2.6, 0.26, fill=LGREY, name=f"Track {lab}")
        box(s, 2.4, y + 0.03, 2.6 * v, 0.26, fill=NAVY if v > 0.5 else MID, name=f"Bar {lab}")
        text(s, 2.4 + 2.6 * v + 0.08, y, 0.6, 0.3, f"{int(v*100)} %", size=10, bold=True, color=NAVY, anchor=MSO_ANCHOR.MIDDLE)
        y += 0.45
    text(s, 0.56, 4.55, 5.0, 0.9,
         "Not tested: the weight of the 2004 cohort (173 of 332 shocks). The pre-registered fallback applied only below 50 affected controls.",
         size=10, color=GREY)
    # right card
    bx = 6.0
    box(s, bx, 1.45, 4.55, 3.95, fill=LIGHT, name="Result card")
    text(s, bx + 0.3, 1.6, 4.0, 0.3, "INTERACTION WITHOUT EVER-NAS CONTROLS", size=10, bold=True, color=BLUE)
    text(s, bx + 0.3, 1.95, 4.0, 0.8, "6.572***", size=36, bold=True, color=NAVY)
    text(s, bx + 0.3, 2.8, 4.0, 0.3, "101 % of Stage 1 (6.480), SE 2.497, p .0085", size=11, color=BLACK)
    stats = [("−7.401***", "Nonattain"), ("−10.8 %", "N: 223,989")]
    for k, (big, lab) in enumerate(stats):
        text(s, bx + 0.3 + k * 2.1, 3.3, 2.0, 0.8, [[(big, {"bold": True, "size": 18, "color": NAVY})], lab], size=10, color=GREY)
    text(s, bx + 0.3, 4.48, 1.9, 0.3, "Pre-registered reading:", size=10, color=BLACK, anchor=MSO_ANCHOR.MIDDLE)
    chip(s, bx + 2.3, 4.5, "holds", w=0.9, size=10)
    notes(s, [
        "8:40–9:30 · My one pre-registered robustness test",
        "211 control counties were in NAS at some point; 75 % of their cohort-county units are high oversight (others 41 %) → could bias the split",
        "Dropping them: interaction 6.57, 101 % of Stage 1 → holds",
        "Open: 2004 cohort carries half the shocks; not part of the registered test",
    ])


def s8_errors(prs):
    s = new_slide(prs, L_CONTENT, "Paper gaps vs. AI errors")
    remove_placeholder(s, 1)
    cols = [
        ("Decisive", "Documentation gaps", NAVY, [
            "Gap 1: mean or median of exposure before the event (Run 1)",
            "Gap 6: dating of treatment events (Run 1 and 2)",
            "Gap 7: controls observed in cohort year (N only)"]),
        ("Minor", "AI errors", VERDICT["Partially"], [
            "By the rule (Run 1): controls 'never in NAS', against the sheet; deliberate, fixed in Run 2",
            "Other model errors: median computed before a drop (Run 1, fixed); false fixest claim (Run 2, no effect)"]),
        ("None on code or output", "Human interventions", MID, [
            "Input decisions logged: 5 (Run 1), 2 (Run 2)",
            "One message per run, no follow-up, 0 code changes",
            "≈ 1 h per run (wall clock, upper bound)"]),
    ]
    cw, gap = 3.2, 0.2
    for k, (kick, head, col, items) in enumerate(cols):
        x = 0.56 + k * (cw + gap)
        box(s, x, 1.45, cw, 3.2, fill=LIGHT, name=f"Column {head}")
        text(s, x + 0.2, 1.57, cw - 0.4, 0.3, kick.upper(), size=10, bold=True, color=col)
        text(s, x + 0.2, 1.85, cw - 0.4, 0.4, head, size=14, bold=True, color=NAVY)
        text(s, x + 0.2, 2.35, cw - 0.4, 2.25, items, size=11, color=BLACK, space_after=8)
    box(s, 0.56, 4.85, 10.0, 0.75, fill=WHITE, line=NAVY, name="Self-critique")
    text(s, 0.75, 4.9, 9.65, 0.65,
         [[("Self-critique: ", {"bold": True, "color": NAVY}),
           ("footnote 13 hints at the median (\"positive median value\"). My spec sheet followed the main text and did not pass the hint on, "
            "so Run 1's loss is partly a product of my design.", {})]],
         size=10, color=BLACK, anchor=MSO_ANCHOR.MIDDLE)
    notes(s, [
        "9:30–10:40 · Pre-registered rule: contradicts the sheet = AI error; silent point = paper gap",
        "The model's genuine errors barely move the estimate",
        "What moves it are the points the main text leaves open",
        "Honest caveat: gap list made by someone who had read the code; fn. 13 was not in my sheet",
    ])


def s9_conclusion(prs):
    s = new_slide(prs, L_CONTENT, "Takeaways and questions for discussion")
    remove_placeholder(s, 1)
    tk = [
        ("Reproduces", "With the original code: coefficients within 4 %, N within 0.02 %; stress test holds."),
        ("Blind AI misses the moderation", "Main effect right, interaction lost. With the paper, the AI recovers it."),
        ("Gaps, not computing", "The decisive deviations sit in design steps the main text does not state."),
    ]
    y = 1.45
    for i, (head, body) in enumerate(tk, 1):
        circle_num(s, 0.56, y + 0.02, i)
        text(s, 1.12, y, 4.1, 1.15, [[(head, {"bold": True, "color": NAVY, "size": 14})], body], size=12)
        y += 1.2
    box(s, 5.6, 1.45, 4.95, 3.45, fill=NAVY, name="Discussion questions")
    text(s, 5.85, 1.6, 4.5, 0.35, "FOR DISCUSSION", size=10, bold=True, color=LIGHT)
    qs = [
        "Is Run 1's divergence substantive or technical?",
        "Should a verdict hinge on a difference in p of .003 (** vs. ***)?",
        "Who is responsible when a paper settles its key choice in a footnote: authors, replicator or AI?",
    ]
    text(s, 5.85, 2.0, 4.5, 3.4, [[(f"{i}  ", {"bold": True, "color": BLUE, "size": 14}), (q, {"color": WHITE, "size": 14})]
                                 for i, q in enumerate(qs, 1)], space_after=18)
    notes(s, [
        "10:40–12:00 · Three takeaways, one sentence each",
        "Lesson for authors: one sentence plus a footnote can erase the central result in a reimplementation",
        "Hand over to discussion with the three questions",
    ])


def s10_close(prs):
    s = new_slide(prs, L_DIVIDER, "Thank you", footer=False)
    remove_placeholder(s, 10)
    body = [ph for ph in s.placeholders if ph.placeholder_format.idx == 1][0]
    body.text = "Questions and discussion"
    flat(body, size=16)
    notes(s, ["Backup: diagnosis table and verdict files in the report (sections 5–7)"])


def main():
    prs = template_as_pptx()
    drop_sample_slides(prs)
    for build in (s1_title, s_nutshell, s2_target, s3_design, s4_stage1, s5_centrepiece,
                  s6_diagnosis, s7_stress, s8_errors, s9_conclusion, s10_close):
        build(prs)
    prs.core_properties.title = "Replicating Gallemore & Giese (2026) with an AI model"
    prs.save(OUT)
    TMP.unlink()
    print(f"saved {OUT} with {len(prs.slides)} slides")


if __name__ == "__main__":
    main()
