# Order of the attempts: five waves of four, two per environment, no task twice in a wave.   python plan.py
import itertools, random
rng = random.Random(20261227); T = ["audit", "product", "motor", "charger", "drift"]
while True:
    left = {e: [f"{t}-{e}-{n}" for t in T for n in (1, 2)] for e in ("od", "py")}
    for e in left: rng.shuffle(left[e])
    waves = [left["od"][2*k:2*k+2] + left["py"][2*k:2*k+2] for k in range(5)]
    if all(len({a.split("-")[0] for a in w}) == 4 for w in waves): break
for k, w in enumerate(waves, 1): rng.shuffle(w); print(k, *w)
