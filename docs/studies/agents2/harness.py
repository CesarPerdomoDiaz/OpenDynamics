# Runs the Python model of one attempt.   python harness.py <model folder> <line|network> <out.json>
import json, sys
sys.path.insert(0, sys.argv[1])
from simulate import default, simulate
out = {}
p = default(); out["params"] = p; r = simulate(default()); out["nominal"] = {k: list(map(float, v)) for k, v in r.items()}
p = default()
if sys.argv[2] == "line":
    for s in range(1, 5): p[f"span{s}"]["EA"] *= 0.8; p[f"span{s}"]["sensor"] = 0.08
    p["winder"]["after"] = 165.0
else:
    p["load2"]["after"] = 20e3
    for s in ("rectifier", "battery"): p[s]["V0"] -= 5
r = simulate(p); out["hidden"] = {k: list(map(float, v)) for k, v in r.items()}
json.dump(out, open(sys.argv[3], "w"))
