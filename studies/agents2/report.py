# Joins the grader's output with the cost of each attempt, and writes the tables of README.md.
# python report.py            tables from results.json
# python report.py <folder>   first builds results.json from <folder>/*.json (grader) and <folder>/usage.txt
import json, pathlib, re, statistics as st, sys
H = pathlib.Path(__file__).parent
if len(sys.argv) > 1:
    F = pathlib.Path(sys.argv[1]); use = {}
    for line in (F / "usage.txt").read_text().splitlines():
        a, _, tokens, calls, seconds = line.split(); use[a] = dict(tokens=int(tokens), calls=int(calls), seconds=float(seconds))
    rows = [dict(r, **use[r["attempt"]]) for f in sorted(F.glob("*.json")) for r in json.loads(f.read_text(encoding="utf8"))]
    assert len(rows) == 20 and len(use) == 20
    (H / "results.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False) + "\n", encoding="utf8", newline="\n")
rows = json.loads((H / "results.json").read_text(encoding="utf8"))
name = {"audit": "Find every deviation from a specification", "product": "Retune 18 gains for six cases", "motor": "Replace a motor, judge two settings", "charger": "Add equipment, find its limits", "drift": "Find the changed component from a measurement"}
L = ["| Task | OpenDynamics | | | Python | | |", "|---|---|---:|---:|---|---:|---:|", "| | Right | Tokens | Time | Right | Tokens | Time |"]
pick = lambda e, t=None: [r for r in rows if r["environment"] == e and t in (None, r["task"])]
for t in name:
    c = [name[t]]
    for e in ("od", "py"):
        q = pick(e, t); c += [f"{sum(r['correct'] for r in q)} of {len(q)}", " / ".join(f"{r['tokens']/1000:.0f} k" for r in q), " / ".join(f"{r['seconds']:.0f} s" for r in q)]
    L.append("| " + " | ".join(c) + " |")
c = ["**All, and median**"]
for e in ("od", "py"):
    q = pick(e); c += [f"**{sum(r['correct'] for r in q)} of {len(q)}**", f"{st.median(r['tokens'] for r in q)/1000:.0f} k", f"{st.median(r['seconds'] for r in q):.0f} s"]
L.append("| " + " | ".join(c) + " |"); new = "\n".join(L); print(new)
for e in ("od", "py"): q = pick(e); print(e, "tokens", sum(r["tokens"] for r in q), "minutes", round(sum(r["seconds"] for r in q) / 60, 1), "wrong but confident", sum(not r["correct"] and r["confident"] is True for r in q))
print("all tokens", sum(r["tokens"] for r in rows))
p = H / "README.md"
if p.exists(): p.write_text(re.sub(r"<!-- tables -->.*<!-- end -->", lambda _: "<!-- tables -->\n" + new + "\n<!-- end -->", p.read_text(encoding="utf8"), flags=re.S), encoding="utf8", newline="\n")
