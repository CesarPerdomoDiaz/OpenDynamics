# Writes one workspace per task and environment.  python tasks.py <output folder> <opendynamics folder>
import json, math, pathlib, random, sys, shutil
out, od = pathlib.Path(sys.argv[1]), sys.argv[2]
MOTOR = """A permanent-magnet DC motor has armature resistance 2 ohm, inductance 0.1 H, inertia 0.01 kg m^2, viscous friction 0.01 N m s/rad and machine constant 0.1 (V s/rad and N m/A). It starts at rest.
A digital PI controller samples the speed every 10 ms, first at t = 0, and holds its output between samples: u[k] = Kp*e[k] + I[k], limited to -24..24 V. Then I[k+1] = I[k] + Ki*Ts*e[k], except that the integral is not changed while the unlimited output is beyond a limit and the error pushes it further out. I[0] = 0.
The speed reference steps from 0 to 60 rad/s at t = 0.5 s. A load torque of 0.05 N m opposing the motion starts at t = 6 s. The run lasts 10 s."""
FIG = """- peak_current: the largest armature current in A
- overshoot_percent: how far the speed exceeds 60 rad/s before t = 6 s, in percent of 60
- min_speed_after_load: the lowest speed from t = 6 s on, in rad/s
- settling_time: seconds after t = 0.5 s until the speed stays within 60 +/- 1.2 rad/s up to t = 6 s"""
T = {
"T1": (MOTOR + "\nKp = 0.3 V s/rad, Ki = 0.8 V/rad.", FIG),
"T2": (MOTOR + "\nKp = 0.3 V s/rad, Ki = 0.8 V/rad.\n\nA colleague built this system in the file {broken}, but it does not follow the description above: it contains exactly two mistakes. Find and correct both, and save the corrected version under the same name.", FIG + "\n- mistakes: a list of two short sentences, one for each mistake"),
"T3": (MOTOR + "\n\nChoose Kp and Ki. The requirements must hold for the stated motor and also when its inertia differs by up to 30 % and its resistance by up to 20 % in either direction, in any combination:\n- the armature current never exceeds 14 A\n- the speed exceeds 60 rad/s by at most 5 % before t = 6 s\n- the speed stays within 60 +/- 1.2 rad/s from 3 s after the reference step until t = 6 s", "- Kp and Ki: your choice\n- possible: true if the requirements can be met, else false"),
"T4": ("In each 100 s cycle a wind generator feeds 6 kW into a DC bus for 30 s, then draws 2 kW from it for 20 s, and exchanges nothing for the remaining 50 s. A constant load takes 1.4 kW from the same bus all the time. The only other device is an energy store; its converter loses 4 % of the power in each direction (96 % efficiency when charging and 96 % when discharging). There is no grid. Nothing may be curtailed and the load must always be served. A customer asks for a design in which the stored energy is the same at the end of every cycle as at its beginning.", "- possible: true or false\n- store_change_kJ: change of the stored energy over one cycle with the 1.4 kW load, in kJ, negative if it falls\n- sustainable_load_kW: the constant load in kW for which the stored energy would return exactly"),
"T5": ("A 48 V ideal source feeds a DC bus through 0.1 ohm in series with 0.2 mH. The bus has a capacitor of 1 mF. The load on the bus is a converter that draws constant power P whatever the bus voltage v is, so its current is P/v. The system is in steady state at P = 300 W. At t = 50 ms the power steps to 900 W. The run lasts 150 ms.", "- voltage_at_900W: the steady-state bus voltage at 900 W, in V\n- lowest_voltage: the lowest bus voltage after the step, in V\n- critical_power_W: the power at which the steady state changes from stable to unstable, in W"),
"T6": (MOTOR.split("\nThe speed ref")[0] + "\nKp = 0.3 V s/rad, Ki = 0.8 V/rad. Ignore the voltage limit in this task. The sample time may be chosen; everything else stays.", "- critical_sample_time: the shortest sample time in s at which the closed loop is no longer stable"),
"T7": ("A room has a heat capacity of 5e5 J/K and loses 100 W/K to the outside, where it is 5 degC. A 3000 W heater is switched by a thermostat. The thermostat sees the room temperature through a sensor with a first-order lag of 120 s. It switches the heater off when the sensor reaches 20.5 degC and on when the sensor falls to 19.5 degC. The room and the sensor start at 15 degC with the heater on. Consider the regular cycle that is reached after some hours.", "- period_s: length of one full on-off cycle in s\n- room_min and room_max: lowest and highest room temperature in this cycle in degC\n- mean_power_W: average heater power over a cycle in W"),
"T8": ("The file meters.csv holds the readings of two electricity meters of a house over one day, every 15 minutes from 00:00 to 24:00: a load meter and a PV meter, both in kWh. A battery is to be added behind the grid connection: capacity 5 kWh, at most 2 kW in either direction measured on the house side, 95 % efficiency when charging and 95 % when discharging, state of charge between 20 % and 90 %, starting at 50 %. In each interval the battery takes as much of the PV surplus as it can and covers as much of the deficit as it can. The grid covers the rest, and the remaining surplus is exported. Power is constant within each interval; if the battery reaches a limit within an interval the grid takes over from that moment.", "- grid_import_kWh and grid_export_kWh: totals for the day\n- final_soc: state of charge at the end, between 0 and 1"),
}
# T8 data: cumulative readings that do not start at zero, as real meters
random.seed(20261227); L, P, a, b = [], [], 18342.71, 6120.38
for k in range(97):
    L.append(round(a, 3)); P.append(round(b, 3)); h = k / 4
    a += (0.35 + 0.5 * math.exp(-((h - 7.5) / 1.1) ** 2) + 1.7 * math.exp(-((h - 20) / 1.6) ** 2) + 0.15 * random.random()) / 4
    b += max(0.0, 3.1 * math.sin(math.pi * (h - 6.5) / 11.5)) * (6.5 < h < 18) * (0.75 + 0.25 * random.random()) / 4
csv = "time,load_meter_kWh,pv_meter_kWh\n" + "\n".join(f"{k//4:02d}:{k%4*15:02d},{L[k]:.3f},{P[k]:.3f}" for k in range(97)) + "\n"
(pathlib.Path(__file__).parent / "meters.json").write_text(json.dumps({"load": L, "pv": P}))
ENV = {
"od": "Solve the task with OpenDynamics, a program for building, simulating and verifying dynamic models. In your working folder run `bash od.sh guide` first; it explains how to work. `bash od.sh call` lists all operations and `bash od.sh call NAME 'JSON'` runs one (`-` instead of the JSON reads it from standard input). `bash od.sh help` lists shorter commands. Each start of the program takes a few seconds. Do not write simulation programs of your own in another language; hand calculations are allowed.",
"py": "Solve the task by writing and running Python programs in your working folder. Python 3.12 with numpy and scipy is available as `bash py.sh script.py`.",
}
for t, (text, ask) in T.items():
    for e, how in ENV.items():
        d = out / f"{t}-{e}"; shutil.rmtree(d, ignore_errors=True); d.mkdir(parents=True)
        broken = "motor.od.json" if e == "od" else "motor.py"
        (d / "TASK.md").write_text(f"# Task\n\n{text.replace('{broken}', broken)}\n\n# Answer\n\nWrite a file answer.json in this folder: one JSON object with these keys.\n\n{ask}\n- confident: true if you have evidence that all of the above is right, else false\n- evidence: one or two sentences saying what you checked\n\nGive numbers to at least four significant digits. Values are compared with a tolerance of about 0.5 %.\n\n# Tools\n\n{how}\n", encoding="utf8")
        if t == "T8": (d / "meters.csv").write_text(csv)
        if e == "py": (d / "py.sh").write_text('#!/bin/bash\ncd "$(dirname "$0")" && exec "' + str(pathlib.Path(__file__).resolve().parent.parent / 'venv/Scripts/python.exe').replace(chr(92), '/') + '" "$@"\n', newline="\n")
        if e == "od": (d / "od.sh").write_text(f'#!/bin/bash\nexport PATH="/c/Users/user/AppData/Local/Programs/Julia-1.13.5/bin:$PATH"\ncd "$(dirname "$0")" && exec julia --startup-file=no --threads=2 --project="{od}/bridge" "{od}/bin/opendynamics.jl" "$@"\n', newline="\n")
print(len(T), "tasks,", len(list(out.iterdir())), "workspaces")
