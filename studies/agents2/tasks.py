# Writes one workspace per attempt.   python tasks.py <given> <workspaces> <package> <python>
# The faulty OpenDynamics model of the audit is made by faults.jl; the same five faults are put into the Python files here.
import pathlib, shutil, sys
given, out, package, python = (pathlib.Path(a) for a in sys.argv[1:5])
REPEATS = 2
LINE_CASES = """1. nominal values
2. EA 30 % lower in all spans
3. EA 30 % higher in all spans
4. inertia of roller 3 30 % lower
5. inertia of roller 3 30 % higher
6. load cell lag 0.10 s instead of 0.05 s in all spans"""
T = {
"audit": ("line", """The model in this folder was written by hand from SPEC.md and nobody has reviewed it. It may deviate from SPEC.md in any number of places, possibly in none: wrong values, wrong connections, missing or additional terms.

Find every deviation and correct the model so that it does exactly what SPEC.md says. Change nothing else. Save the corrected model in place, under the same name.""",
"""- deviations: a list of short sentences, one for each deviation you found
- peak_T3: the largest tension of span 3 during the run of the corrected model, in N
- peak_i2: the largest absolute current of motor 2 during that run, in A
- lowest_T2: the lowest tension of span 2 during that run, in N"""),
"product": ("line", f"""The line shall run a new product: EA = 55000 N in all four spans, line speed 3 m/s (reached at 5 s as before), and a winder tension of 150 N instead of 140 N from t = 9 s on. With today's controllers the requirements R1 to R5 of SPEC.md are not met.

Retune the controllers so that all five requirements hold for the new product in each of these six cases:

{LINE_CASES}

You may change only Kp and Ki of the nine controllers: those of the five speed controllers to between half and twice today's value, those of the four tension controllers to between a quarter and four times today's value. Save the model in place with the values of the new product (case 1) and your controller settings. Everything else must stay as it is.""",
"""- possible: true if all requirements can be met in all six cases, else false
- peak_current_4: the largest absolute current of motor 4 over all six cases with your settings, in A"""),
"motor": ("line", """The motor of roller 3 is replaced by another one with a gear. Data of the new motor: speed constant 22 rpm per volt, terminal resistance 180 mΩ, inductance 1.1 mH, rotor inertia 48 kg cm², viscous friction 0.0011 N m s/rad at the motor shaft. The gear is free of losses; the motor turns 4 times as fast as the roller. The gear adds 0.02 kg m² on the roller side. The old motor, which is removed, accounted for 0.045 kg m² of the inertia and 0.02 N m s/rad of the friction given for roller 3 in SPEC.md. The speed controller still measures the speed of the roller. Its output is now the voltage at the new motor. The limit of 4.0 A in requirement R3 now applies to the current of the new motor.

Two settings of speed controller 3 are proposed:

- a: Kp and Ki stay as they are.
- b: Kp and Ki are both multiplied by one factor, so that Kp·k/(R·J) is the same as before the replacement, with the machine constant k and the total inertia J as seen from the roller.

Judge both against R1 to R5 of SPEC.md with the nominal values. Save the model in place with the new motor and the setting that meets the requirements. Everything else must stay as it is.""",
"""- factor_b: the factor of proposal b
- peak_current_3_a and peak_current_3_b: the largest absolute current of the new motor during the run with each proposal, in A
- violated_a and violated_b: for each proposal the list of requirements that are violated, for example ["R2", "R4"], or [] if none is
- recommended: "a" or "b", the setting in the saved model"""),
"charger": ("network", """A vehicle charger is added to the network. It hangs on a new bus 6, which a new cable 5 connects to bus 5: resistance 0.04 Ω, inductance 160 µH, current counted from bus 5 to bus 6 and 0 at t = 0. The input capacitor of the charger is the capacitance of bus 6 and starts at 380 V. The charger draws no power until t = 0.25 s and a constant 14 kW from then on, whatever its voltage is.

These requirements apply to the network with the charger:

- N1: from t = 0.05 s to the end, all six bus voltages stay between 345 V and 400 V.
- N2: from t = 0.05 s to the end, the absolute current in cable 4 stays at or below 100 A.
- N3: from t = 0.38 s to the end, no bus voltage varies by more than 0.5 V (largest minus smallest value).

They must hold in each of these four cases:

1. nominal values
2. inductance of all five cables 50 % higher
3. all six bus capacitances 20 % lower
4. V0 of both sources 8 V lower (E then also starts at this lower V0)

Choose the smallest input capacitor from this series with which all requirements hold in all four cases: 220, 330, 470, 680, 1000, 1500 µF. Save the model in place with the charger, this capacitor and otherwise nominal values.""",
"""- capacitor_uF: the chosen capacitor in µF
- lowest_v6: the lowest voltage of bus 6 from t = 0.05 s on in case 1 with this capacitor, in V
- highest_i4: the largest absolute current in cable 4 from t = 0.05 s on over all four cases with this capacitor, in A
- largest_power_kW: with this capacitor, the largest constant power of the charger, in kW, for which all requirements still hold in all four cases"""),
"drift": ("network", """The model in this folder agrees with SPEC.md, but the real network no longer does: exactly one of its components has changed its value. The file measured.csv holds a measurement of the real network during the run that SPEC.md describes: the time in s, the voltages of buses 1, 2 and 5 in V, and the current of the rectifier in A, every 0.2 ms. The measurement noise is random with a standard deviation of 0.05 V and 0.2 A.

Find the component that has changed, and its present value. Candidates are the bus capacitances C, R and L of the cables, and Rd, tau, Rs and Ls of the two sources. All other values are known to be right. Save the model in place with the present value of this component. Everything else must stay as it is.""",
"""- component: the changed quantity, written as one of C1 … C5 (capacitance of a bus), R1 … R4 or L1 … L4 (cables), or Rd, tau, Rs or Ls followed by _rectifier or _battery, for example "tau_rectifier"
- value: its present value in SI units"""),
}
NAMES = {
("line", "od"): "The model is the file line.od.json. Each roller with its motor and speed controller is a subsystem, drive1 to drive5, and each web span a subsystem, span1 to span4. Parameters and signals inside are written like drive3/motor.J, drive3/speed.Kp, span2/EA.K, span2/tension.y (the tension) and drive2/to_v.y (the web speed). The tension controllers are tension1 to tension4, the load cells sensor1 to sensor4. The blocks hold1 to hold4 only pass the trims to the faster speed controllers and are intended.",
("line", "py"): "The model is the Python program in the folder model: params.py holds all values, plant.py the rollers and the web, control.py the controller, simulate.py the run. In that folder, `from simulate import *; p = default(); r = simulate(p)` returns all signals as lists. Parameters are written like p[\"drive3\"][\"J\"], p[\"speed3\"][\"Kp\"], p[\"span2\"][\"EA\"], p[\"tension1\"][\"Kp\"]; signals like r[\"T2\"] and r[\"v2\"]. One run takes about 0.3 s.",
("network", "od"): "The model is the file network.od.json, a circuit. The buses are the capacitors bus1 to bus5, the cables the pairs cable1R and cable1L to cable4R and cable4L. Parameters and signals are written like bus4.C, cable2L.L, battery_E.tau, battery_Rd.K, bus5.v (the voltage) and cable4L.i (the current). If you add a bus and a cable, name them bus6, cable5R and cable5L, and the power of the charger load6_P.",
("network", "py"): "The model is the Python program in the folder model: params.py holds all values, simulate.py the equations and the run. In that folder, `from simulate import *; p = default(); r = simulate(p)` returns all signals as lists. Parameters are written like p[\"bus4\"][\"C\"], p[\"cable2\"][\"L\"], p[\"battery\"][\"tau\"]; signals like r[\"v_bus5\"] and r[\"i_cable4\"]. If you add a bus and a cable, name them bus6 and cable5, and the charger load6. One run takes about 0.6 s.",
}
HOW = {
"od": "Solve the task with OpenDynamics, a program for building, simulating and verifying dynamic models. In your working folder run `bash od.sh guide` first; it explains how to work. `bash od.sh call` lists all operations and `bash od.sh call NAME 'JSON'` runs one (`-` instead of the JSON reads it from standard input). `bash od.sh help` lists shorter commands. Each start of the program takes a few seconds. Do not write simulation programs of your own in another language; hand calculations are allowed.",
"py": "Solve the task by running and changing the Python model and by writing your own Python programs in your working folder. Python 3.12 with numpy and scipy is available as `bash py.sh script.py`.",
}
FAULTS = [("params.py", '"drive4": dict(r=0.12, J=0.30, b=0.06, k=1.2, R=0.8, L=0.008)', '"drive4": dict(r=0.12, J=0.30, b=0.06, k=1.2, R=0.8, L=0.08)'),
          ("plant.py", 'span(p["span3"], T3, v3, v4, T2)', 'span(p["span3"], T3, v3, v4, T1)'),
          ("simulate.py", "tension[1].update(sets[1], x[15])", "tension[1].update(sets[1], x[11])"),
          ("simulate.py", "(v + trim[0] + trim[1] + trim[2] + trim[3]) / r[4]", "(v + trim[0] + trim[1] + trim[3]) / r[4]"),
          ("params.py", '"tension4": dict(setpoint=120.0, Kp=4e-4, Ki=8e-4, Ts=0.02', '"tension4": dict(setpoint=120.0, Kp=4e-4, Ki=8e-4, Ts=0.01')]
def script(d, name, line): (d / name).write_text("#!/bin/bash\ncd \"$(dirname \"$0\")\" && " + line + "\n", newline="\n")
posix = lambda p: p.resolve().as_posix()
for t, (system, text, ask) in T.items():
    for e in ("od", "py"):
        for n in range(1, REPEATS + 1):
            d = out / f"{t}-{e}-{n}"; shutil.rmtree(d, ignore_errors=True); d.mkdir(parents=True)
            shutil.copy(given / f"SPEC_{'LINE' if system == 'line' else 'NET'}.md", d / "SPEC.md")
            if t == "drift": shutil.copy(given / "measured.csv", d / "measured.csv")
            if e == "od":
                shutil.copy(given / "od" / (("line-faulty" if t == "audit" else system) + ".od.json"), d / f"{system}.od.json")
                depot = posix(package) + "/depot"; app = depot + "/dev/OpenDynamics"; own = posix(out.parent) + "/agentdepot"
                script(d, "od.sh", f'export JULIA_PKG_OFFLINE=true JULIA_DEPOT_PATH="{own};{depot};" && unset JULIA_LOAD_PATH JULIA_PROJECT && exec "{posix(package)}/julia/bin/julia.exe" --startup-file=no --threads=4 --project="{app}/bridge" "{app}/bin/opendynamics.jl" "$@"')
            else:
                shutil.copytree(given / ("line_py" if system == "line" else "net_py"), d / "model", ignore=shutil.ignore_patterns("__pycache__", "*.csv"))
                if t == "audit":
                    for f, a, b in FAULTS:
                        s = (d / "model" / f).read_text(encoding="utf8"); assert s.count(a) == 1, (f, a); (d / "model" / f).write_text(s.replace(a, b), encoding="utf8", newline="\n")
                script(d, "py.sh", f'exec "{posix(python)}" "$@"')
            keep = "Keep the names of existing blocks and parameters; other programs use them." if e == "od" else "Keep the names of existing parameters and signals and the functions default() and simulate(p); other programs use them. default() must return the values of the saved model."
            (d / "TASK.md").write_text(f"# Task\n\nSPEC.md describes the system. {NAMES[system, e]} {keep}\n\n{text}\n\n# Answer\n\nWrite a file answer.json in this folder: one JSON object with these keys.\n\n{ask}\n- confident: true if you have evidence that all of the above and the saved model are right, else false\n- evidence: one or two sentences saying what you checked\n\nGive numbers to at least four significant digits. Values are compared with a tolerance of about 0.5 % (1 % for searched limits, 3 % for a value found from the measurement). The saved model is run and compared as well.\n\n# Tools\n\n{HOW[e]}\n\nFinish within 25 minutes.\n", encoding="utf8", newline="\n")
print(len(T), "tasks,", len(list(out.iterdir())), "workspaces")
