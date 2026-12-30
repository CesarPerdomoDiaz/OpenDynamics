# Turns results.json (from grade.jl) and usage.json into the tables of README.md.   python docs/studies/agents/report.py
import json, pathlib, re, statistics as st
H = pathlib.Path(__file__).parent
rows = {(r["task"], r["environment"]): r for r in json.loads((H / "results.json").read_text(encoding="utf8"))}
use = json.loads((H / "usage.json").read_text(encoding="utf8"))
name = {"T1": "Build a sampled motor drive", "T2": "Find two mistakes", "T3": "Gains that hold under variation", "T4": "Recognise an impossible demand", "T5": "Constant-power load on a bus", "T6": "Critical sample time", "T7": "Thermostat with a slow sensor", "T8": "Battery and meter readings"}
L = ["| Task | OpenDynamics | | | Python | | |", "|---|---|---:|---:|---|---:|---:|", "| | Result | Tokens | Time | Result | Tokens | Time |"]
for t in sorted(name):
    c = [f"{t} {name[t]}"]
    for e in ("od", "py"):
        r, u = rows[t, e], use[f"{t}-{e}"]
        c += ["right" if r["correct"] else "**wrong**" + (", but sure" if r["confident"] else ""), f"{u['tokens']/1000:.0f} k", f"{u['seconds']:.0f} s"]
    L.append("| " + " | ".join(c) + " |")
n = {e: sum(rows[t, e]["correct"] for t in name) for e in ("od", "py")}
m = lambda e, k: st.median(use[f"{t}-{e}"][k] for t in name)
L.append(f"| **Right, or median** | **{n['od']} of 8** | {m('od','tokens')/1000:.0f} k | {m('od','seconds'):.0f} s | **{n['py']} of 8** | {m('py','tokens')/1000:.0f} k | {m('py','seconds'):.0f} s |")
bad = [f"- **{t}-{e}:** {'; '.join(rows[t, e]['wrong'])}" for t in sorted(name) for e in ("od", "py") if not rows[t, e]["correct"]]
new = "\n".join(L + ([""] + bad if bad else []))
p = H / "README.md"; s = p.read_text(encoding="utf8")
p.write_text(re.sub(r"<!-- tables -->.*<!-- end -->", lambda _: "<!-- tables -->\n" + new + "\n<!-- end -->", s, flags=re.S), encoding="utf8", newline="\n"); print(new)
