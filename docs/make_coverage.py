# Keeps everything we say about the electrical library in step with one list, docs/design/coverage.csv.
#   python docs/make_coverage.py            rewrite the marked parts of the documents and the picture
#   python docs/make_coverage.py --check    change nothing, fail if something is out of date or names a block that does not exist
# After finishing a block in lib/ElectricalBlocks: write its type into the column library_block, then run this. The status says what the program itself can do.
import csv, html, json, pathlib, re, sys
from collections import Counter
ROOT = pathlib.Path(__file__).resolve().parent.parent
STATUS = ["covered", "partly", "buildable", "missing"]
STAGES = {1: "Circuit solver", 2: "Signals and control", 3: "Power electronics", 4: "Three-phase networks and converters", 5: "Machines and drives", 6: "Power stations and grids", 7: "Heat, magnetism and motion", 8: "Electronics"}
BRINGS = {1: "Circuits with switches, diodes and nonlinear parts", 2: "Pulse generators, transforms, filters and measurements", 3: "Converters, thyristors, relays, batteries and solar cells in a circuit",
          4: "Three phases one by one: faults, unbalance, harmonics, rectifiers and inverters", 5: "Saturation, brushless DC, stepper and switched reluctance machines, and their control", 6: "Exciters, governors, load flow and long lines", 7: "Heat sinks, magnetic circuits, gears and loads", 8: "Transistors, amplifiers and logic"}
NEEDS = {1: "–", 2: "–", 3: "1, 2", 4: "3", 5: "4", 6: "2; 4 for single-phase faults", 7: "1", 8: "1"}
rows = list(csv.DictReader(open(ROOT / "docs/design/coverage.csv", encoding="utf-8")))
catalog = json.loads((ROOT / "editor/public/catalog.json").read_text(encoding="utf-8"))
ours = {b["type"] for b in (catalog if isinstance(catalog, list) else catalog["blocks"])}
types = {m for f in (ROOT / "lib/ElectricalBlocks/src").rglob("*.jl") for m in re.findall(r"^struct (\w+)", f.read_text(encoding="utf-8"), re.M)}
problems = []
for r in rows:
    problems += [f"{r['simscape_electrical_block']}: the package has no type {b}" for b in r["library_block"].split() if b not in types]
    n = r["simscape_electrical_block"]
    if r["status"] not in STATUS: problems.append(f"{n}: status \"{r['status']}\"")
    if bool(r["our_blocks"].split()) == (r["status"] == "missing"): problems.append(f"{n}: a missing block names none of ours, any other names at least one")
    problems += [f"{n}: we have no block {b}" for b in r["our_blocks"].split() if b not in ours]
    if r["stage"] not in ("0", "-") and int(r["stage"]) not in STAGES: problems.append(f"{n}: stage {r['stage']}")
    if r["stage"] == "0" and r["status"] != "covered": problems.append(f"{n}: stage 0 is for blocks covered before the roadmap")
total, count = len(rows), Counter(r["status"] for r in rows)
ready = lambda q: sum(bool(r["library_block"]) and r["status"] in ("missing", "buildable") for r in q)      # finished in the package, not yet entered here
partly = lambda q: sum(r["status"] == "partly" for r in q)
areas = list(dict.fromkeys(r["area"] for r in rows))
by = {a: Counter(r["status"] for r in rows if r["area"] == a) for a in areas}

def table(head, align, body): return "\n".join(["| " + " | ".join(head) + " |", "|" + "|".join(align) + "|"] + ["| " + " | ".join(map(str, b)) + " |" for b in body])
def picture():
    ink, soft, fill = "#191919", "#666666", {"covered": "#0f4a96", "partly": "#257de0", "buildable": "#84b9f3", "missing": "#e4e4e4"}
    word = {"covered": "covered", "partly": "partly", "buildable": "can be put together from existing blocks", "missing": "missing"}
    short = {"Additional Components (SPICE)": "SPICE parts", "Electromechanical": "Machines and actuators", "Connectors and References": "Connections", "DQ0 Components": "Rotating coordinates"}
    order = sorted(areas, key=lambda a: -sum(by[a].values()))
    left, unit, rowh, top = 216, 4.0, 27, 92
    w, h = 900, top + rowh * len(order) + 18
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img" aria-label="{count["covered"]} of {total} blocks are covered. Bars show each area." font-family="system-ui, Segoe UI, Helvetica, Arial, sans-serif">',
         f'<rect x="0.5" y="0.5" width="{w - 1}" height="{h - 1}" rx="10" fill="#ffffff" stroke="#dddddd"/>',
         f'<text x="24" y="36" font-size="18" font-weight="600" fill="{ink}">{count["covered"]} of {total} blocks covered so far</text>']
    x = 24
    for k in STATUS:
        s.append(f'<rect x="{x}" y="54" width="12" height="12" rx="3" fill="{fill[k]}"/><text x="{x + 18}" y="64.5" font-size="13" fill="{soft}">{word[k]}</text>')
        x += 18 + 7.0 * len(word[k]) + 26
    for i, a in enumerate(order):
        y, n, x = top + i * rowh, sum(by[a].values()), left
        s.append(f'<text x="{left - 12}" y="{y + 13}" font-size="13" text-anchor="end" fill="{ink}">{html.escape(short.get(a, a))}</text>')
        parts = [k for k in STATUS if by[a][k]]
        for j, k in enumerate(parts):
            b = by[a][k] * unit; gap = 2 if j < len(parts) - 1 else 0; e = max(b - gap, 1.5); r = 4 if j == len(parts) - 1 and e > 5 else 0
            s.append(f'<path d="M{x:g} {y} h{e - r:g} ' + (f"a{r} {r} 0 0 1 {r} {r} v{16 - 2 * r} a{r} {r} 0 0 1 -{r} {r} " if r else "v16 ") + f'h-{e - r:g} z" fill="{fill[k]}"/>')
            x += b
        s.append(f'<text x="{x + 8:g}" y="{y + 13}" font-size="13" fill="{soft}">{by[a]["covered"]} of {n}</text>')
    return "\n".join(s + ["</svg>", ""])

def stage(k): return [r for r in rows if r["stage"] == str(k)]
def stages():
    done, body = sum(r["stage"] == "0" for r in rows), []
    for k, name in STAGES.items():
        q = stage(k); c = sum(r["status"] == "covered" for r in q); done += len(q)
        body.append([k, f"[{name}](#stage-{k}-{name.lower().replace(',', '').replace(' ', '-')})", len(q), c, partly(q), NEEDS[k], f"{done} of {total}"])
    return table(["Stage", "", "Blocks", "Covered", "In a simpler form", "Needs stage", "Covered when finished"], ["--:", "---", "--:", "--:", "--:", "---", "--:"], body)
def progress(): return table(["Stage", "", "What it brings", "Blocks", "Covered", "In a simpler form"], [":-:", "---", "---", "--:", "--:", "--:"], [[k, name, BRINGS[k], len(stage(k)), sum(r["status"] == "covered" for r in stage(k)), partly(stage(k))] for k, name in STAGES.items()])
def done(k):
    names = dict.fromkeys(b for r in stage(k) for b in r["library_block"].split())
    if not names: return "**Done so far:** nothing yet."
    c, p, w = sum(r["status"] == "covered" for r in stage(k)), partly(stage(k)), ready(stage(k))
    where = f"{c} of {len(stage(k))} blocks are covered" + (f", and {p} more are there in a simpler form" if p else "") + (f". Another {w} are finished in the package" if w else "")
    return f"**Done so far:** {where}. Types: " + ", ".join(f"`{b}`" for b in names) + "."
def assignment():
    out = []
    for k, name in STAGES.items():
        groups = dict.fromkeys(r["group"] for r in stage(k))
        out.append(f"**{k} · {name}.** " + " ".join(f"*{g}:* " + ", ".join(r["simscape_electrical_block"] for r in stage(k) if r["group"] == g) + "." for g in groups))
    out.append("**Not planned.** " + ", ".join(r["simscape_electrical_block"] for r in rows if r["stage"] == "-") + ": a link to another company's simulator.")
    return "\n\n".join(out)
def blocks():
    out, area = [], None
    several = {a: len({r["group"] for r in rows if r["area"] == a}) > 1 for a in areas}
    for a in areas:
        out.append(f"### {a}\n")
        for g in dict.fromkeys(r["group"] for r in rows if r["area"] == a):
            if several[a]: out.append(f"**{g}**\n")
            merged = []
            for r in (r for r in rows if r["area"] == a and r["group"] == g):
                key = (r["status"], r["our_blocks"], r["difference"], r["stage"])
                if merged and merged[-1][0] == key: merged[-1][1].append(r["simscape_electrical_block"])
                else: merged.append((key, [r["simscape_electrical_block"]]))
            out.append(table(["Simscape Electrical", "Status", "Ours", "Difference", "Stage"], ["---", "---", "---", "---", "--:"], [[", ".join(n), k[0], ", ".join(f"`{b}`" for b in k[1].split()), k[2], "" if k[3] == "0" else k[3]] for k, n in merged]) + "\n")
    return "\n".join(out).rstrip()
PARTS = {
    "summary": f"**{count['covered']} of its {total} blocks are covered today.** We have {count['partly']} more in a simpler form, and {count['buildable']} can be put together from existing blocks." + (f" Another {ready(rows)} are finished in the library package and wait for their place in the program." if ready(rows) else ""),
    "result": f"**Of {total} blocks, {count['covered']} are covered, {count['partly']} partly, {count['buildable']} can be put together from blocks we have, and {count['missing']} are missing.**",
    "areas": table(["Area", "Blocks", "Covered", "Partly", "Buildable", "Missing"], ["---"] + ["--:"] * 5, [[a, sum(by[a].values())] + [by[a][k] for k in STATUS] for a in areas] + [["**Total**", f"**{total}**"] + [f"**{count[k]}**" for k in STATUS]]),
    "stages": stages(), "progress": progress(), "assignment": assignment(), "blocks": blocks()} | {f"done-{k}": done(k) for k in STAGES}
stale = []
def write(path, text):
    p = ROOT / path
    if p.exists() and p.read_text(encoding="utf-8") == text: return
    stale.append(path)
    if "--check" not in sys.argv: p.write_text(text, encoding="utf-8", newline="\n")
write("docs/images/coverage.svg", picture())
for path in ("README.md", "docs/design/002-roadmap.md", "docs/design/003-coverage.md"):
    s, used = (ROOT / path).read_text(encoding="utf-8"), 0
    for name, text in PARTS.items():
        a, b = f"<!-- coverage:{name} -->", f"<!-- /coverage:{name} -->"
        if a in s: i, j = s.index(a) + len(a), s.index(b); s = s[:i] + "\n" + text + "\n" + s[j:]; used += 1
    if not used: problems.append(f"{path} has no marked part")
    write(path, s)
for p in problems: print("problem:", p)
if "--check" in sys.argv and stale: print("out of date, run python docs/make_coverage.py:", ", ".join(stale))
print(f"{count['covered']} covered, {count['partly']} partly, {count['buildable']} buildable, {count['missing']} missing of {total}" + ("" if "--check" in sys.argv else "; changed: " + (", ".join(stale) or "nothing")))
sys.exit(bool(problems) or ("--check" in sys.argv and bool(stale)))
