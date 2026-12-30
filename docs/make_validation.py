# Writes docs/validation.md and docs/validation/evidence.json from the results of the last test runs.
#   python docs/make_validation.py
# The packages in lib/ and the comparison with ngspice write their values if EVIDENCE names the folder build/evidence.
# Nothing here is typed in by hand except the requirement texts: a missing result shows as "not run".
import json, pathlib, re, subprocess
ROOT = pathlib.Path(__file__).resolve().parent.parent; EV = ROOT / "build" / "evidence"
CASES = [
    ("G01", "Build the first loop in the editor, undo, save, reopen, run in the command line and as exported Julia", "G01", "test/, browser"), ("G02", "Invalid models are explained at the block before running", "G02", ""),
    ("G03", "Subsystems, extensions, migration, interrupted save, cancellation, crash", "G03", ""), ("C01", "First loop, y(t) = 2(1 − e^−3t)/3", None, ""), ("C02", "Gain 4: final value 0.8, no rebuild", None, ""),
    ("C03", "Sampled integrator, x[k] = 1 − 0.9^k", None, ""), ("C04", "Two clocks, 51 and 21 ticks", None, ""), ("C05", "Motor against a matrix exponential", None, ""), ("C06", "Saturating PI with anti-windup", None, ""),
    ("C07", "Bode, LQR, uncontrollable case", None, ""), ("P01", "RC circuit", None, ""), ("P02", "Stiff solver", None, ""), ("M01", "Store efficiencies", None, ""), ("M02", "Cumulative meter readings", None, ""), ("M03", "Lossless wind cycle", None, ""),
    ("M04", "Shortage: import cap and unserved energy", None, ""), ("M05", "Bus energy", None, ""), ("M06", "Supercapacitor cell", None, ""), ("M07", "Reversible drive, both directions", None, ""), ("M08", "Two-slot optimal dispatch", None, ""),
    ("M09", "Ten dynamic cycles under refinement", None, ""), ("levels", "Dispatch and dynamic models agree where both apply", None, ""), ("X01", "Random linear networks", None, ""), ("X02", "Random direct loops are found", None, ""), ("X03", "5,000 switches", None, ""),
    ("X04", "Error follows the tolerance", None, ""), ("X05", "Order of the fixed-step solver", None, ""), ("X06", "Runs end exactly at the stop time", None, ""), ("X07", "Random demands judged against exact responses", None, ""), ("FIX", "Checked-in fixtures and exported scripts", None, ""),
    ("V01", "Checks measure what the solution does between plot samples", None, ""), ("V02", "The stated uncertainty covers the true error", None, ""), ("V04", "Stability and margins, continuous and sampled", None, ""), ("V05", "Worst case over variations", None, ""), ("V06", "Which parameter moves a value", None, ""), ("V07", "Tuning finds a known optimum", None, ""), ("V09", "Stability of a continuous PI loop", None, ""),
    ("V10", "Signals inside subsystems in checks and formulas", "V10", ""), ("V11", "How much a signal varies", None, ""), ("V12", "Limits of a parameter against exact solutions and the charger of the agent study", "V12", ""), ("V13", "Values at the times of measured readings", None, ""),
    ("V14", "Fitting against an independent solution of the same problem", "V14", ""), ("V15", "What a fit claims: coverage of its intervals, wrong and undetermined models, the changed component of the agent study", None, ""),
    ("A04", "Automatic layout of 60 random diagrams and all examples", None, ""), ("A09", "Nonsense from an agent is explained, never fatal", None, ""), ("A10", "Metered data through the operations agents use", None, ""), ("B01", "Switches and comparisons", None, ""), ("B02", "Tables, steps and rate limits", None, ""), ("B03", "Delays", None, ""), ("B04", "Cart and pole", None, ""), ("B05", "Permanent-magnet machine", None, ""), ("B06", "PV module, against its published data sheet", None, ""),
    ("D01", "Induction machine against its equivalent circuit", None, ""), ("D02", "Induction machine against a model in phase quantities", None, ""), ("D03", "Synchronous machine: load angle, limit, no load", None, ""), ("D04", "Permanent-magnet machine in two formulations", None, ""), ("D05", "Torque per ampere and field weakening", None, ""), ("D06", "Three-phase network against phasors, grid converter", None, ""), ("D07", "Gears and torsional vibration", None, ""), ("D08", "Vehicle coasting, drive cycle lengths", None, ""), ("D09", "Electric car on the urban cycle", None, ""), ("D10", "Field-oriented induction motor", None, ""), ("D11", "Wound rotor, reluctance and DC machines, wind turbine", None, ""), ("D13", "Synchronous machine against a model in phase quantities", None, ""), ("D14", "Export, linear analysis and layout of machine models", None, ""),
    ("E01", "ElectricalBlocks: buck converter", None, ""), ("E02", "ElectricalBlocks: boost converter with interrupted current", None, ""), ("E03", "ElectricalBlocks: flyback converter with an ideal transformer", None, ""), ("E04", "ElectricalBlocks: coupled coils", None, ""), ("E05", "ElectricalBlocks: three-phase inverter with 12 switches and diodes", None, ""), ("E06", "ElectricalBlocks: diode bridge with overlap", None, ""), ("E07", "ElectricalBlocks: thyristor bridge at 30°", None, ""), ("E08", "ElectricalBlocks: thyristor bridge at 75°", None, ""), ("E09", "ElectricalBlocks: thyristor bridge at 120°", None, ""), ("E10", "ElectricalBlocks: thyristor after one short pulse", None, ""), ("E11", "ElectricalBlocks: open switches in series", None, ""), ("E12", "ElectricalBlocks: closed switches in parallel", None, ""), ("E13", "ElectricalBlocks: a circuit in a simulator with states and events only", None, ""), ("E14", "ElectricalBlocks: which outputs depend at once on which sources", None, ""), ("E15", "ElectricalBlocks: random circuits", None, ""), ("E16", "ElectricalBlocks: random circuits with thyristors", None, ""), ("E17", "ElectricalBlocks: random circuits without the slope of the sources", None, ""), ("E18", "ElectricalBlocks: repeated events", None, ""), ("E19", "ElectricalBlocks: blocks of several parts", None, ""), ("E20", "ElectricalBlocks: coupled inductors as a block", None, ""), ("E21", "ElectricalBlocks: converter and inverter as one signal block", None, ""), ("E22", "ElectricalBlocks: short conduction and the longest step", None, ""), ("E23", "ElectricalBlocks: random circuits as one signal block", None, ""), ("E24", "ElectricalBlocks: random circuits with thyristors as one signal block", None, ""), ("E25", "ElectricalBlocks: converter with a modulator and in a closed loop", None, ""), ("E26", "ElectricalBlocks: fuse, a block with a behaviour of its own", None, ""), ("E27", "ElectricalBlocks: battery whose voltage falls with its charge", None, ""), ("E28", "ElectricalBlocks: a behaviour that switches", None, ""), ("E29", "ElectricalBlocks: machine at an inverter in one circuit, against its signal form", None, ""), ("E30", "ElectricalBlocks: any parts between any nodes", None, ""), ("N01", "ElectricalBlocks: converter against ngspice", None, ""), ("N02", "ElectricalBlocks: three-phase rectifier against ngspice", None, ""), ("N03", "ElectricalBlocks: random circuits against ngspice", None, ""), ("N04", "ElectricalBlocks: exponential diodes in a bridge against ngspice", None, ""), ("N05", "ElectricalBlocks: exponential diodes without a capacitor against ngspice", None, "")]
SUITES = {"engine": (["engine.txt"] if (ROOT / "build" / "engine.txt").exists() else ["engine1.txt", "engine2.txt", "engine3.txt"], "julia --project=. test/runtests.jl"), "predictive": (["predictive.txt"], "julia --project=editor/server test/runtests.jl predictive stiff"), "extended": (["extended.txt"], "julia --project=. test/runtests.jl extended"),
    "electrical": (["electrical.txt"] if (ROOT / "build" / "electrical.txt").exists() else sorted(p.name for p in (ROOT / "build").glob("electrical[0-9].txt")) or ["electrical1.txt"], "julia --project=lib/ElectricalBlocks -e \"using Pkg; Pkg.test()\"")}      # the engine groups may be run in parts
def num(x): return "0" if x == 0 else f"{x:.3g}"
rec = {}
for f in EV.glob("*.json"):
    d = json.loads(f.read_text(encoding="utf8"))
    if isinstance(d, list) and d and "id" in d[0]: rec[f.stem] = d
CASES += [(i, "ElectricalBlocks: " + rec[i][0]["check"], None, "") for i in sorted(rec) if re.fullmatch(r"(BA|SC|MD|GR|PE|TP|HM|EL)\d\d", i)]      # the libraries of the package name their cases themselves
CASES += [(i, "The electrical library in the program: " + rec[i][0]["check"], None, "") for i in sorted(rec) if re.fullmatch(r"LB\d\d", i)]
browser = []
def walk(s, file):
    for t in s.get("specs", []): browser.append({"file": file, "title": t["title"], "pass": t["ok"]})
    for q in s.get("suites", []): walk(q, file)
for f in EV.glob("*.json"):
    d = json.loads(f.read_text(encoding="utf8"))
    if isinstance(d, dict) and "suites" in d and f.stem != "e2e": walk(d, f.stem)
rev = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
L = ["# Test results", "", f"Written by `docs/make_validation.py` from the last test runs on one computer, at revision {rev}. GitHub repeats the tests [after every change](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml). The requirements began as section 8 of the [first plan](design/004-first-plan.md). Raw values are in [validation/evidence.json](validation/evidence.json).", "",
     "Except for the PV module (B06), all cases are synthetic. They show that the software solves the stated equations, not that a model matches a real machine.", "", "## Suites", "", "| Suite | Command | Result |", "|---|---|---|"]
for n, (logs, cmd) in SUITES.items():
    got = total = 0; ok = found = True
    for log in logs:
        p = ROOT / "build" / log; lines = p.read_text(encoding="utf8", errors="replace").splitlines() if p.exists() else []
        c = next((x for x in lines if x.startswith(("OpenDynamics ", "ElectricalBlocks "))), "").split("|")[-1].split()
        head = next((x for x in lines if x.startswith("Test Summary")), "")
        if len(c) < 2: found = False; continue
        bad_ = "Fail" in head or "Error" in head; ok &= not bad_
        got += int(c[0]); total += int(c[-2] if bad_ else c[1])
    L.append(f"| {n} | `{cmd}` | " + (f"{'pass' if ok else '**FAIL**'}, {got} of {total} checks |" if found else "not run |"))
L.append(f"| browser | `node test/all.mjs` in `editor` | {'pass' if browser and all(b['pass'] for b in browser) else '**FAIL**' if browser else 'not run'}, {sum(b['pass'] for b in browser)} of {len(browser)} tests |")
pk = EV / "package.json"; pack = json.loads(pk.read_text(encoding="utf8")) if pk.exists() else []
for q in pack: q["detail"] = re.sub(r"(?:[A-Za-z]:)?[\\/][^|]*?(?=[\\/]build[\\/])", "…", q["detail"])       # no personal folders in a published report
L.append(f"| clean install, Windows | `node test/package.mjs <folder>` in `editor` | {('pass' if all(q['pass'] for q in pack) else '**FAIL**') + f', {sum(q['pass'] for q in pack)} of {len(pack)} checks' if pack else 'not run'} |")
L += ["", "## Required cases", "", "| ID | Requirement | Check | Measured | Limit | |", "|---|---|---|---:|---:|---|"]
for i, what, gui, _ in CASES:
    rows = [(e["check"], num(e["value"]), num(e["limit"]), e["pass"]) for e in rec.get(i, [])]
    rows += [("browser: " + b["title"].split(": ", 1)[-1], "", "", b["pass"]) for b in browser if gui and gui in b["title"].split(":")[0]]
    if not rows: L.append(f"| {i} | {what} | | | | not run |")
    for k, (c, v, lim, ok) in enumerate(rows): L.append(f"| {i if k == 0 else ''} | {what if k == 0 else ''} | {c.replace('|', '¦')} | {v} | {lim} | {'pass' if ok else '**FAIL**'} |")
mc = EV / "mcp.json"; mcp = json.loads(mc.read_text(encoding="utf8")) if mc.exists() else []
L += ["", "## Agents", "", "The official Model Context Protocol client for JavaScript, connected to a real server process.", "", "| Check | Detail | |", "|---|---|---|"] + ([f"| {q['name']} | {q['detail'][:80].replace('|', '¦')} | {'pass' if q['pass'] else '**FAIL**'} |" for q in mcp] or ["| | | not run |"])
L += ["", "Checks of exact counts, messages and files (ticks, diagnostic codes, migration, atomic save) have no single number. They are part of the suites above.", "", "## Clean install", "", "An empty user profile, a folder name with spaces and accents, no Julia, Node or Git on the path, and all outside addresses blocked by a dead proxy.", "", "| Check | Detail | |", "|---|---|---|"]
L += [f"| {q['name']} | {q['detail'].splitlines()[0][:90].replace('|', '¦') if q['detail'] else ''} | {'pass' if q['pass'] else '**FAIL**'} |" for q in pack] or ["| | | not run |"]
L += ["", "## Platforms", "", "| Platform | Status |", "|---|---|", "| Windows 11, x86-64 | Tested as listed above |", "| Windows, Linux and macOS | The engine suites run on all three on GitHub, the editor on Linux, the download on Windows and Linux. Nobody has used the program by hand on Linux or macOS yet |", ""]
(ROOT / "docs" / "validation").mkdir(exist_ok=True)
(ROOT / "docs" / "validation" / "evidence.json").write_text(json.dumps({"reportRevision": rev, "measured": rec, "browser": browser, "agents": mcp, "cleanInstall": pack}, indent=1, ensure_ascii=False), encoding="utf8", newline="\n")
(ROOT / "docs" / "validation.md").write_text("\n".join(L), encoding="utf8", newline="\n")
bad = [x for x in L if "FAIL" in x or "not run" in x]
print(len(L), "lines;", "problems:" if bad else "no failure and nothing missing"); print("\n".join(bad))
