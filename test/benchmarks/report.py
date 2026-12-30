# Turns test/benchmarks/results/*.json into the tables of test/benchmarks/README.md.   python test/benchmarks/report.py
import json, pathlib, re
R = pathlib.Path(__file__).parent / "results"
def load(n): return json.loads((R / f"{n}.json").read_text(encoding="utf8"))
def f(x, d=3): return f"{x:.{d}g}" if x < 1000 else f"{x:.0f}"
L = []
def row(*c): L.append("| " + " | ".join(str(x) for x in c) + " |")
def head(*c): row(*c); row(*["---"] + ["---:"] * (len(c) - 1))
def verdict(ok): return "met" if ok else "**missed**"
a, t, c, s, lo, sc, mg, S, SL = (load(n) for n in ("first-use", "tuning", "canvas", "sweep", "long", "scaling", "microgrid", "simulink", "simulink-long"))
L.append("## In the editor\n"); head("Measure", "Median", "p95", "Runs", "Target", "")
q = a["launcherToCanvasMs"]; row("Launcher to canvas", f"{q['median']/1e3:.1f} s", f"{q['p95']/1e3:.1f} s", q["n"], "5 s", verdict(q["p95"] <= 5000))
q = a["launcherToFirstPlotMs"]; row("Launcher to first plot", f"{q['median']/1e3:.1f} s", f"{q['p95']/1e3:.1f} s", q["n"], "20 s", verdict(q["p95"] <= 20000))
q = t["editToPlotMs"]; row("Gain edit to new plot, 501 samples", f"{q['median']:.0f} ms", f"{q['p95']:.0f} ms", q["n"], "100 / 250 ms", verdict(q["median"] <= 100 and q["p95"] <= 250))
for k, v in c["cases"].items():
    for n, w in (("panFrameMs", "pan"), ("dragFrameMs", "drag a block")):
        q = v[n]; row(f"500 blocks, {k}, {w}", f"{q['median']:.0f} ms", f"{q['p95']:.0f} ms", q["n"], "p95 33 ms", verdict(q["p95"] <= 33))
L.append(f"\nStructural rebuilds during 50 gain edits: {t['structuralRebuilds']}.\n")
L.append("## 1,000 motor runs\n\nThe DC motor with 1,000 pairs of resistance and inertia, 5 s, 501 samples, relative tolerance 1e-6. Simulink runs the same equations with `ode45`.\n")
head("", "Time per run", "1,000 runs", "Largest error")
st = s["singleThreadSeconds"]; e = s["largestRelativeError"]
row("OpenDynamics, one thread", f"{st['studio']['median']:.2f} ms", f"{st['studio']['median']:.2f} s", f"{e['studio']:.1e}")
th = s["threadedSeconds"]; row(f"OpenDynamics, {th['threads']} threads", f"{th['studio']['median']:.2f} ms", f"{th['studio']['median']:.2f} s", f"{e['studio']:.1e}")
row("Handwritten Julia, one thread", f"{st['handwritten']['median']:.3f} ms", f"{st['handwritten']['median']:.3f} s", f"{e['handwritten']:.1e}")
row("Handwritten Julia, one thread, matched error", f"{st['handwrittenMatched']['median']:.3f} ms", f"{st['handwrittenMatched']['median']:.3f} s", f"{s['matched']['largestRelativeError']:.1e}")
row(f"Handwritten Julia, {th['threads']} threads", f"{th['handwritten']['median']:.3f} ms", f"{th['handwritten']['median']:.3f} s", f"{e['handwritten']:.1e}")
names = [("normal_fastrestart_on", "Simulink Normal, Fast Restart"), ("normal_fastrestart_off", "Simulink Normal"), ("accelerator_fastrestart_on", "Simulink Accelerator, Fast Restart"), ("accelerator_fastrestart_off", "Simulink Accelerator"), ("rapid_no_check", "Simulink Rapid Accelerator, no up-to-date check")]
for k, n in names: v = S[k]; row(n, f"{1e3*v['medianSecondsPerRun']:.0f} ms", f"{1e3*v['medianSecondsPerRun']:.0f} s (scaled from {v['runs']} runs)", f"{v['largestRelativeError']:.1e}")
al = s["allocatedBytesPerRun"]; best = min(S[k]["medianSecondsPerRun"] for k, _ in names)
L.append(f"\nPreparation, once per model: OpenDynamics {s['structuralCompileSeconds']:.2f} s; Simulink Normal {S['normal_fastrestart_on']['firstRunSeconds']:.1f} s, Accelerator {S['accelerator_fastrestart_on']['firstRunSeconds']:.1f} s, Rapid Accelerator {S['rapid_no_check']['buildSeconds']:.0f} s. Loading Simulink took {S['loadSimulinkSeconds']:.0f} s more. Memory allocated per run: {al['studio']/1024:.0f} KiB, handwritten {al['handwritten']/1024:.0f} KiB.\n")
L.append(f"On this workload OpenDynamics was {best/(st['studio']['median']/1e3):.0f} times as fast as the fastest Simulink mode, and {st['studio']['median']/st['handwrittenMatched']['median']:.1f} times as slow as handwritten code of the same accuracy. Its preparation takes as long as {s['structuralCompileSeconds']/best:.0f} runs of that Simulink mode, which itself needs longer to prepare.\n")
L.append("## One long run\n\nMost of a short Simulink run is the fixed cost of a `sim` call. Here the same motor follows a square-wave voltage for 2,000 s, with 4,000 switches and 20,001 samples.\n"); head("", "Median", "p95", "Largest error")
q = lo["seconds"]; row("OpenDynamics", f"{q['median']:.2f} s", f"{q['p95']:.2f} s", f"{lo['largestRelativeError']:.1e}")
for k, n in (("normal", "Simulink Normal, Fast Restart"), ("accelerator", "Simulink Accelerator, Fast Restart")): v = SL[k]; row(n, f"{v['medianSeconds']:.2f} s", f"{v['p95Seconds']:.2f} s", f"{v['largestRelativeError']:.1e}")
v = SL["rapid_no_check"]; row("Simulink Rapid Accelerator, no up-to-date check", f"{v['medianSeconds']:.2f} s", f"{v['p95Seconds']:.2f} s", f"{SL['rapid']['largestRelativeError']:.1e}")
L.append(f"\nHere the advantage is {min(SL['normal']['medianSeconds'], SL['accelerator']['medianSeconds'], v['medianSeconds'])/q['median']:.0f} times, not {best/(st['studio']['median']/1e3):.0f}.\n")
L.append("## Microgrid\n\nThe synthetic wind cycle of 100 s with battery and supercapacitor. *Dynamic* solves bus and converter dynamics; *dispatch* only balances energy, so the two are different models.\n"); head("Mode, cycles", "Time", "Per simulated second", "Peak memory", "Energy residual", "Steps accepted / rejected")
for r in mg["cases"]: row(f"{r['mode']}, {r['cycles']}", f"{f(r['seconds']['median'])} s", f"{f(1e6*r['secondsPerSimulatedSecond'])} µs", f"{r['peakMemoryMiB']:.0f} MiB", f"{r['residual']:.0e}", f"{r['accepted']} / {r['rejected']}" if r["accepted"] else "–")
b = mg["cases"][0]["memoryBeforeMiB"]; L.append(f"\nOf the memory, {b:.0f} MiB is Julia and the program before any run.\n")
L.append("## Larger plants\n\nA chain of first-order stages as one sparse state-space block, 10 s.\n"); head("States", "Assemble", "Compile", "Initialise", "Solve", "Error against exp(At)")
for r in sc["cases"]: row(r["states"], f"{1e3*r['assembleSeconds']:.1f} ms", f"{r['nativeCompileSeconds']:.2f} s", f"{1e6*r['initSeconds']['median']:.1f} µs", f"{f(1e3*r['solveSeconds']['median'])} ms", f"{r['maxErrorAgainstMatrixExponential']:.0e}")
import sys; sys.path.insert(0, str(pathlib.Path(__file__).parent / "scaling")); from summary import table
mt = json.loads((R / "mtk-load.json").read_text())
L.append(f"\n## Growing diagrams, and ModelingToolkit\n\nThe same systems built from single blocks or components, solved with the same method and tolerances (Tsit5, 1e-8) and compared with exact solutions. Size counts stages, or ladder sections with four elements each. *First result* is everything from the finished diagram to the first solution, in a program that is already running and has solved a small model before.\n\n{table()}\n\nStarting the program comes on top: loading ModelingToolkit {mt['mtk']:.1f} s, OpenDynamics {mt['native']:.1f} s (medians of {mt['n']}).")
E_ = s["environment"]
p = pathlib.Path(__file__).parent / "README.md"
txt = p.read_text(encoding="utf8") if p.exists() else "# Benchmarks\n\n<!-- tables -->\n<!-- end -->\n"
new = "\n".join(L) + f"\n\nMeasured on {E_['cpu'].strip()}, {E_['memoryGiB']} GiB, {a['environment']['os']}, Julia {E_['julia']}, MATLAB R{S['release']}, revision {E_['revision']}."
rf = R / "verify.json"
if rf.exists():
    v = json.loads(rf.read_text(encoding="utf8"))
    new = new.replace("\n## Larger plants", "\n## Checking and tuning\n\nThe sampled motor drive of the examples with five checks, " + f"{v['threads']} threads.\n\n| Task | Median | p95 |\n|---|---:|---:|\n" + "\n".join(f"| {q['name']} | {q['median']*1e3:.0f} ms | {q['p95']*1e3:.0f} ms |" for q in v["rows"]) + "\n\n## Larger plants")
p.write_text(re.sub(r"<!-- tables -->.*<!-- end -->", lambda m: "<!-- tables -->\n" + new + "\n<!-- end -->", txt, flags=re.S), encoding="utf8", newline="\n")
print(new)
