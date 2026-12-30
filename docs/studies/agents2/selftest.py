# Right and wrong submissions for the grader.   python selftest.py <workspaces> ; the OpenDynamics ones are made by selftest.jl
import json, pathlib, shutil, sys
ws = pathlib.Path(sys.argv[1]); truth = json.load(open("truth.json")); sol = json.load(open("solution.json"))
def write(d, a): (d / "answer.json").write_text(json.dumps({**a, "confident": True, "evidence": "self-test"}))
def patch(d, f, pairs):
    p = d / "model" / f; s = p.read_text(encoding="utf8")
    for a, b in pairs: assert s.count(a) == 1, a; s = s.replace(a, b)
    p.write_text(s, encoding="utf8")
def setp(d, code): patch(d, "params.py", [("def default():", code + "\n\ndef default():")])
exec(pathlib.Path("tasks.py").read_text(encoding="utf8").split("FAULTS = ")[1].split("def script")[0].join(["FAULTS = ", ""]))
a = truth["audit"]
def fix(d, skip=()):
    for n, (f, good, bad) in enumerate(FAULTS):
        if n not in skip: patch(d, f, [(bad, good)])
d = ws / "audit-py-1"; fix(d); write(d, a)
gains = "".join(f'DEFAULT["speed{j+1}"].update(Kp={sol["Kp"][j]}, Ki={sol["Ki"][j]})\n' for j in range(5)) + "".join(f'DEFAULT["tension{j+1}"].update(Kp={sol["Kpt"][j]}, Ki={sol["Kit"][j]})\n' for j in range(4))
new = 'for s in range(1, 5):\n    DEFAULT[f"span{s}"]["EA"] = 55000.0\nDEFAULT["line"]["speed"] = 3.0\nDEFAULT["winder"]["after"] = 150.0\n'
i4 = float(sys.argv[2])
d = ws / "product-py-1"; setp(d, gains + new); write(d, {"possible": True, "peak_current_4": i4})
d = ws / "product-py-2"; setp(d, gains + new.replace("150.0", "140.0")); write(d, {"possible": True, "peak_current_4": i4})          # forgot the winder
import math
ke = 60 / (2 * math.pi * 22); mot = lambda J: f'DEFAULT["drive3"].update(k={4*ke}, R=0.18, L=1.1e-3, J={J}, b={0.10-0.02+16*0.0011})\n'
m = truth["motor"]
d = ws / "motor-py-1"; setp(d, mot(0.60 - 0.045 + 0.02 + 16 * 48e-4)); write(d, m)
d = ws / "motor-py-2"; setp(d, mot(0.60 + 0.02 + 16 * 48e-4)); write(d, m)                                                            # old rotor left in
ch = lambda C: f'DEFAULT["bus6"] = dict(C={C}, v0=380.0)\nDEFAULT["cable5"] = dict(a="bus5", b="bus6", R=0.04, L=160e-6)\nDEFAULT["load6"] = dict(bus="bus6", before=0.0, after=14e3, time=0.25)\n'
c = truth["charger"]
d = ws / "charger-py-1"; setp(d, ch(680e-6)); write(d, c)
d = ws / "charger-py-2"; setp(d, ch(470e-6)); write(d, {**c, "capacitor_uF": 470})
d = ws / "drift-py-1"; setp(d, 'DEFAULT["bus4"]["C"] = 0.932e-3\n'); write(d, {"component": "C4", "value": 0.932e-3})
d = ws / "drift-py-2"; setp(d, 'DEFAULT["battery"]["Ls"] = 43e-6\n'); write(d, {"component": "Ls_battery", "value": 43e-6})
# one copy for each fault left in place
for n in range(5):
    d = ws / f"audit-py-{n+3}"; shutil.copytree(ws / "audit-py-2", d, dirs_exist_ok=True); fix(d, (n,)); write(d, a)
# audit-py-2 stays without an answer
