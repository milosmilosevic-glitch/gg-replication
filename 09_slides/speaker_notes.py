"""Speaker notes for GG_replication_defence.pptx.

Each slide keeps the short keyword bullets (with time marks) at the top and adds
a spoken script in four parts: what this slide is about (plain words), what the
audience sees, why it matters, and the bridge to the next slide.

Usage (Terminal, from the project root):
    python3 09_slides/speaker_notes.py            # writes notes into the deck
    python3 09_slides/speaker_notes.py --md       # also writes speaker_notes.md
Run it again after every rebuild with build_slides.py, which only writes the
keyword bullets.
"""

import sys
from pathlib import Path

from pptx import Presentation

HERE = Path(__file__).resolve().parent
DECK = HERE / "GG_replication_defence.pptx"
MD = HERE / "speaker_notes.md"

SECTIONS = [
    ("about", "WHAT THIS IS ABOUT"),
    ("see", "WHAT YOU SEE"),
    ("why", "WHY IT MATTERS"),
    ("bridge", "BRIDGE TO NEXT SLIDE"),
]

SLIDES = [
    # 1 ------------------------------------------------------------------
    {
        "title": "Can an AI rebuild a stacked DiD?",
        "time": "0:00–0:45",
        "keywords": [
            "Paper: bank regulatory oversight and environmental enforcement (JAR 2026)",
            "Two questions: does the result reproduce, and how far does an AI get from the written description?",
        ],
        "about": (
            "My replication is about Gallemore and Giese, Journal of Accounting Research, this "
            "year. Two questions. Does the published result come out again with the authors' "
            "own code on my own data pull? And how far does an AI get when it rebuilds the "
            "estimate from the written description alone?"
        ),
        "see": (
            "The title, and below it the paper and the table I focus on. The question is meant "
            "literally: a stacked difference-in-differences design has many small steps, and "
            "each one can go wrong."
        ),
        "why": (
            "If we use AI to rebuild results, we need to know where it fails, and whose fault "
            "that is."
        ),
        "bridge": "First, in one minute, what the paper is about.",
    },
    # 2 ------------------------------------------------------------------
    {
        "title": "The paper in a nutshell",
        "time": "0:45–1:55",
        "keywords": [
            "Setting the scene before any numbers",
            "Environmental enforcement only works if firms can invest in cleaner technology; many need bank credit",
            "Bank supervisors' severe enforcement actions restrict lending → spillover onto environmental goals",
            "Paper's three findings: attenuation on average, small-business lending as channel, weaker with well-capitalized banks",
            "My focus: the first finding, in its preferred specification",
        ],
        "about": (
            "When the EPA puts a US county into nonattainment under the Clean Air Act, the air "
            "there misses the federal standard, and local plants have to cut emissions. That "
            "costs money, and many firms, above all smaller ones, need bank loans for it. Now a "
            "second regulator comes in. When bank supervisors take severe enforcement actions "
            "against local banks, these banks lend less, and firms have less money to clean up."
        ),
        "see": (
            "The chain runs from left to right: enforcement, clean-up, credit, lower emissions. "
            "The box below is bank oversight, which cuts into the credit link. At the bottom are "
            "the three findings: weaker reductions on average, small-business lending as the "
            "likely channel, and less of it when the sanctioned banks are well capitalized."
        ),
        "why": (
            "Two regulators each do their job, and one partly cancels out the other. I focus on the first finding only."
        ),
        "bridge": (
            "The next slide shows how the paper measures this in one regression. That "
            "regression is the number I follow for the rest of the talk."
        ),
    },
    # 3 ------------------------------------------------------------------
    {
        "title": "Focal target: Table 3, column 2",
        "time": "1:55–3:05",
        "keywords": [
            "How the paper operationalizes shock, moderator and design",
            "Table 3 col. 2: −7.3 under low oversight, +6.2 interaction, sum insignificant (p .180)",
            "This one coefficient pair is my focal target; N 251,008 is the first checkpoint",
        ],
        "about": (
            "Three ingredients. The shock is a county switching into nonattainment. The "
            "moderator is High Oversight: before the shock, the county's lenders were more "
            "exposed to severe enforcement actions than the sample median. The design is a "
            "stacked DiD. Every year with new nonattainment counties becomes its own small "
            "experiment against counties that never switch, five years before and after. All "
            "experiments are stacked and estimated together. This avoids a known bias of the "
            "standard approach when counties are treated at different times."
        ),
        "see": (
            "The published numbers. Minus 7.3: in low-oversight counties, emissions per capita "
            "fall clearly, about 31 percent according to the authors. Plus 6.2: in "
            "high-oversight counties most of this is offset. The sum is minus 1.07 with p .180, "
            "which the authors call economically small."
        ),
        "why": (
            "The whole message sits in the interaction. If the plus 6.2 holds, the spillover "
            "holds."
        ),
        "bridge": (
            "So the target is clear. Next is how I check it, and how I bring in the AI without "
            "mixing up its errors with mine or with the paper's."
        ),
    },
    # 4 ------------------------------------------------------------------
    {
        "title": "Design: same data, two codes, two AI runs",
        "time": "3:05–4:30",
        "keywords": [
            "Stage 1 tells me whether the number reproduces at all",
            "Stage 2: same data, new code from the AI → any gap is a code gap",
            "Run 1 blind: no title, no hypothesis, no results; Run 2 adds the full paper",
            "Thresholds and stress test pre-registered; 7 gaps where the text is silent listed before Run 1 (from an AI-assisted reading of the code, so not independent of the answer)",
        ],
        "about": (
            "Two stages on the same data. In Stage 1, I pulled the data from ten sources, two "
            "of them licensed, and ran the authors' code. In Stage 2, the code comes from Claude "
            "Opus 5.5. Run 1 is blind: a specification sheet with the research question, variable "
            "definitions, the design in words and the data structure, but no title, hypothesis or results. Run 2 adds the "
            "full paper and its own Run 1 code, and the model has to justify every change."
        ),
        "see": (
            "On the right is what I fixed beforehand. One message per run, script run "
            "unchanged. Same data, so any difference to Stage 1 comes from the code. Thresholds "
            "pre-registered. And seven points where the paper's text is silent: a deviation "
            "traced to one of them is a gap of the paper; one that contradicts my sheet is an AI "
            "error."
        ),
        "why": (
            "This separates three sources of error: data, code and the paper's text. One caveat: "
            "the sheet and prompts were drafted with another Claude model, and "
            "the gap list rests on an AI-assisted reading of the authors' code. So the line "
            "between gap and error was fixed in advance, but it is not independent of the answer."
        ),
        "bridge": "So first, the basic question: does the published number come out at all?",
    },
    # 5 ------------------------------------------------------------------
    {
        "title": "Stage 1: the published estimate reproduces",
        "time": "4:30–5:30",
        "keywords": [
            "Authors' code on my data pull: coefficients within 4 %, N within 0.02 %",
            "Newer data vintages: county-year counts +5 to +43 along the sample steps; county counts identical",
            "Small coefficient differences attributed to vintages (TRI, BLS, SEA matching), since the code is the authors' own",
            "Only flag: interaction jumps from ** to *** on a p-difference of ~.003",
            "Authors' log (arrived after the verdicts): all treatment counts match; +43 rows come from +10 county-years in 2019–2021",
            "Package flaw: capture around ebalance hid a failure in my run; only the weighted columns are affected, not my target",
            "So Stage 1 is a valid benchmark for the AI runs",
        ],
        "about": (
            "Yes, it does. With the authors' code on my own data pull, the result comes out "
            "almost exactly."
        ),
        "see": (
            "N is off by 0.02 percent, both coefficients by at most 4 percent, the sum stays "
            "insignificant. On the right, checkpoints that match exactly, like 292 switching "
            "counties and 332 shocks. The dagger: the interaction moves from two stars to three, "
            "because p drops from about .012 to .0092. By the rule that is partial; in substance "
            "I count it as reproduced and report both. At the bottom, a package flaw: a "
            "weighting step failed silently, but column 2 is unweighted."
        ),
        "why": (
            "I attribute the small differences to newer versions of the data files, and the authors' log confirms the counts. Therefore, "
            "Stage 1 is a reliable benchmark."
        ),
        "bridge": (
            "With this benchmark, I can now put the AI next to it. That is the centerpiece of "
            "the project."
        ),
    },
    # 6 ------------------------------------------------------------------
    {
        "title": "Original vs. reconstructed",
        "time": "5:30–7:05",
        "keywords": [
            "Centerpiece: original vs. reconstructed",
            "Run 1 blind: main effect right (−8.05***), interaction halves and loses significance, sum turns significant at 10 %",
            "→ blind AI would tell the opposite story about bank oversight",
            "Run 2 with paper: interaction back (7.67**), sum insignificant again; N still 6.6 % short",
            "Stress test sits on top of Stage 1 (next-but-one slide)",
        ],
        "about": (
            "This is the comparison the assignment asks for: original against independently "
            "reconstructed result. Stage 1 and both AI runs use the same data; only the code "
            "differs."
        ),
        "see": (
            "The chart shows the interaction with its 95 percent interval. Published and "
            "Stage 1 are almost on top of each other. Run 1, the blind run, comes out at 3.33; "
            "its interval is much wider and crosses zero, p .413. Run 2, with the paper, is back "
            "in the band at 7.67. "
            "In the table: Run 1 gets the environmental effect right, minus 8.05 at 1 percent. "
            "However, the interaction halves and loses significance, and the sum becomes minus "
            "4.72, now significant at 10 percent. Run 2 recovers the interaction at 5 percent, and the sum is "
            "insignificant again. Still, its coefficients are 16 to 18 percent larger and the "
            "sample 6.6 percent short. By the rules, the coefficients are a partial "
            "reproduction, and the sample has diverged."
        ),
        "why": (
            "Run 1 did not crash. It wrote code that ran without any fix, and that code suggests "
            "the opposite story: emissions fall even where banks are under scrutiny, so no "
            "evidence of a spillover. Without a benchmark, this would be hard to notice."
        ),
        "bridge": (
            "The obvious question is why. Where exactly does the blind run go wrong, and what is "
            "left over in Run 2? That is the diagnosis."
        ),
    },
    # 7 ------------------------------------------------------------------
    {
        "title": "Diagnosis: two open design steps",
        "time": "7:05–8:50",
        "keywords": [
            "I switched each AI choice to the authors' choice, one at a time",
            "Run 1: one sentence in the text ('above the sample median in the pre-period') → AI took the mean; median restores 7.85",
            "Run 2: AI read \"not designated as having nonattainment status in the prior five years\" literally → drops early switchers and panel gaps; the table notes' \"switch\" wording leans to the authors' rule",
            "Both are on my list of gaps fixed before Run 1; gap 1 is not fully silent: fn. 13 hints at the median. Check: all switches on authors' side = Stage 1 to the digit",
        ],
        "about": (
            "I did not correct the AI's code. Instead, a separate script has eight switches; "
            "each sets one design step the AI's way or the authors' way. As a check, the AI "
            "settings reproduce Run 1 and Run 2 exactly, and the authors' settings reproduce "
            "Stage 1 to the digit."
        ),
        "see": (
            "Left, Run 1. The paper says exposure above the sample median in the pre-period. "
            "The AI averaged the pre-event years; the authors take their median. This one switch "
            "moves the interaction from 3.33 to 7.85, p from .413 to .009. With the mean, half "
            "of all units are high, and one strong year can be enough. With the median, the "
            "threshold is zero, and a unit is high only if exposure is positive in at least about "
            "half of the pre-event years. "
            "Right, Run 2. Treated means not in nonattainment in the prior five years. The AI "
            "read this literally and demanded five observed clean years; the authors compare "
            "with the previous observation. So the AI loses early switchers and counties with "
            "panel gaps, 235 instead of 292 treated. With the authors' rule, the interaction "
            "moves from 7.67 to 6.51, against 6.48 in Stage 1."
        ),
        "why": (
            "Two design details that the main text leaves open explain almost all of the "
            "deviation. The first decides whether the moderation shows up at all; the second "
            "mainly moves the size. The problem is not computing. It is reading."
        ),
        "bridge": (
            "So far: can the number be rebuilt? The stress test asks something else: does it "
            "survive if I remove one questionable choice of the authors?"
        ),
    },
    # 8 ------------------------------------------------------------------
    {
        "title": "Stress test: the result holds",
        "time": "8:50–9:50",
        "keywords": [
            "My one pre-registered robustness test",
            "211 control counties were in NAS at some point; 75 % of their cohort-county units are high oversight (others 41 %) → could bias the split",
            "Dropping them: interaction 6.57, 101 % of Stage 1 → holds",
            "Open: 2004 cohort carries half the shocks; not part of the registered test",
        ],
        "about": (
            "In the paper, a control county is one that never switches into nonattainment. That "
            "also includes counties that are in nonattainment the whole time. They are under "
            "ongoing Clean Air Act enforcement, so they are not clean controls."
        ),
        "see": (
            "211 of 2,096 controls are affected, and 75 percent of their cohort-county units, "
            "that is, each county once per cohort, are high oversight, against 41 percent for the others. So a bias was "
            "plausible. Without them, the interaction is 6.57, 101 percent of Stage 1, "
            "significant at 1 percent, at a cost of 10.8 percent of N. "
            "By the pre-registered reading: holds."
        ),
        "why": (
            "It supports the authors' control group for this result. Open: the 2004 cohort "
            "carries 173 of 332 shocks. My fallback would have tested it only below 50 affected "
            "controls, so it stays a stated limitation."
        ),
        "bridge": (
            "Back to the AI runs: are the deviations the paper's fault or the AI's?"
        ),
    },
    # 9 ------------------------------------------------------------------
    {
        "title": "Paper gaps vs. AI errors",
        "time": "9:50–10:55",
        "keywords": [
            "Pre-registered rule: contradicts the sheet = AI error; silent point = paper gap",
            "The model's genuine errors barely move the estimate",
            "What moves it are the points the main text leaves open",
            "Honest caveat: gap list made by someone who had read the code; fn. 13 was not in my sheet",
        ],
        "about": (
            "I sort every deviation by the rule fixed before Run 1: listed gap means paper, "
            "contradicting my sheet means AI."
        ),
        "see": (
            "Left, the decisive deviations are documentation gaps: mean or median, and event "
            "dating. A third gap, controls observed in the cohort year, only changes the sample "
            "size. Middle, the AI errors are minor. In Run 1 "
            "the model defined controls as never in nonattainment, against my sheet, and on "
            "purpose: the same concern as my stress test. Correcting it alone does not bring the "
            "interaction back. Right: logged input decisions, but no intervention on "
            "code or output. "
            "At the bottom, my self-critique. Footnote 13 speaks of a positive median value. "
            "My sheet did not pass that hint on, so Run 1's loss is partly my own design."
        ),
        "why": (
            "The model's real mistakes hardly matter. What matters are the design steps the "
            "main text leaves open."
        ),
        "bridge": "Let me pull this together in three takeaways.",
    },
    # 10 -----------------------------------------------------------------
    {
        "title": "Takeaways and questions for discussion",
        "time": "10:55–12:00",
        "keywords": [
            "Three takeaways, one sentence each",
            "Lesson for authors: one sentence plus a footnote can erase the central result in a reimplementation",
            "Hand over to discussion with the three questions",
        ],
        "about": "Three takeaways, and then three questions I would like to discuss with you.",
        "see": (
            "One, the result reproduces, and the stress test holds. Two, a blind AI gets the "
            "environmental effect right but misses the moderation; with the paper it recovers "
            "it. Three, the decisive deviations come from gaps in the text, not from computing. "
            "Below are the discussion questions. First, is Run 1's divergence substantive or "
            "only technical? The sign stays, but the story flips. Second, should a verdict hinge "
            "on a p-value difference of .003? I would set future thresholds on the confidence "
            "interval rather than on stars. Third, who is responsible when a paper settles its "
            "key choice in a footnote: the authors, the replicator or the AI?"
        ),
        "why": (
            "The lesson is for authors as much as for AI tools: a median split described in one "
            "sentence and settled in a footnote can erase a paper's central result in a "
            "reimplementation."
        ),
        "bridge": "With that, I would like to open the discussion.",
    },
    # 11 -----------------------------------------------------------------
    {
        "title": "Thank you",
        "time": "discussion (8 min)",
        "keywords": [
            "Backup: Stage 1 to stress test in the report (sections 4–7); verdict files in 07_comparison and 05_stage2",
        ],
        "about": "Short answers for likely questions, from the report and the paper.",
        "see": (
            "Only one model, one draw? Yes: one prompt per run and one execution each. Another "
            "draw could choose differently on the open points; I name this as a limitation. "
            "Did the model know the paper? A knowledge test on 28 October in the same setting "
            "found no retrievable knowledge. "
            "Is the sum really zero? Stage 1 sum minus 0.935, SE 0.777, 95 percent interval "
            "about minus 2.46 to 0.59. Not rejecting zero is not the same as a small effect. "
            "Licensed data? No AI tool had access to the licensed data files; they sit outside "
            "the project folder. A few screenshots that showed licensed content are disclosed in "
            "the Integrity Appendix. "
            "AI use beyond the runs? Substantial, and logged: code reading, scripts, drafts. "
            "Every decision and every verdict is mine, and I ran all code that touches the data. "
            "According to their AI declaration, the authors used ChatGPT to develop code for "
            "downloading bank enforcement actions, to evaluate those actions for a supplemental "
            "analysis, and to improve the manuscript's clarity."
        ),
        "why": "",
        "bridge": "",
    },
]


def sections_for(sl):
    if sl["title"] == "Thank you":
        return [("about", "Q&A BACKUP (NOT TO READ OUT)"), ("see", "LIKELY QUESTIONS")]
    return SECTIONS


def notes_text(sl):
    lines = [f"[{sl['time']}]  KEYWORDS"]
    lines += ["• " + k for k in sl["keywords"]]
    for key, head in sections_for(sl):
        if sl.get(key):
            lines += ["", head, sl[key]]
    return lines


def write_deck():
    prs = Presentation(DECK)
    assert len(prs.slides) == len(SLIDES), (len(prs.slides), len(SLIDES))
    for slide, sl in zip(prs.slides, SLIDES):
        tf = slide.notes_slide.notes_text_frame
        tf.clear()
        lines = notes_text(sl)
        heads = {h for _, h in sections_for(sl)}
        for i, line in enumerate(lines):
            p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
            r = p.add_run()
            r.text = line
            if line in heads or line.endswith("KEYWORDS"):
                r.font.bold = True
    prs.save(DECK)
    print(f"notes written to {DECK.name} ({len(SLIDES)} slides)")


def spoken_words(sl):
    if sl["title"] == "Thank you":
        return 0
    return sum(len(sl[k].split()) for k, _ in SECTIONS if sl.get(k))


def write_md():
    out = ["# Speaker notes: Can an AI rebuild a stacked DiD?", ""]
    total = 0
    for i, sl in enumerate(SLIDES, 1):
        w = spoken_words(sl)
        total += w
        out.append(f"## Slide {i}: {sl['title']} ({sl['time']}, ~{w} words)")
        out.append("")
        out += ["- " + k for k in sl["keywords"]]
        for key, head in sections_for(sl):
            if sl.get(key):
                out += ["", f"**{head.capitalize()}**", "", sl[key]]
        out.append("")
    out.insert(1, f"\nSpoken script: ~{total} words, about {total / 135:.1f} min at 135 words per minute.\n")
    MD.write_text("\n".join(out), encoding="utf-8")
    print(f"{MD.name}: ~{total} spoken words")


if __name__ == "__main__":
    if "--count" in sys.argv:
        t = 0
        for i, sl in enumerate(SLIDES, 1):
            w = spoken_words(sl)
            t += w
            print(i, sl["time"], w)
        print("total", t, round(t / 135, 1), "min")
        sys.exit()
    write_deck()
    if "--md" in sys.argv:
        write_md()
