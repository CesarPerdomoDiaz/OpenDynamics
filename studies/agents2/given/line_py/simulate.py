"""Simulation of the whole line. Other programs call default() and simulate(p)."""
import csv
import sys

from control import SampledPI
from params import default
from plant import derivative

COLUMNS = ["t", "v_line", "i1", "i2", "i3", "i4", "i5", "v1", "v2", "v3", "v4", "v5", "T1", "T2", "T3", "T4",
           "u1", "u2", "u3", "u4", "u5", "trim1", "trim2", "trim3", "trim4"]


def line_speed(p, t):
    q = p["line"]
    return q["speed"] * min(max((t - q["ramp_start"]) / (q["ramp_end"] - q["ramp_start"]), 0.0), 1.0)


def simulate(p=None):
    """Run the line with fourth-order Runge-Kutta steps. Returns a dict with one list per column."""
    p = p or default()
    h = p["run"]["step"]
    steps = round(p["run"]["stop"] / h)
    speed = [SampledPI(**p[f"speed{j}"]) for j in range(1, 6)]
    tension = [SampledPI(**p[f"tension{s}"]) for s in range(1, 5)]
    speed_every = [round(c.Ts / h) for c in speed]
    tension_every = [round(c.Ts / h) for c in tension]
    r = [p[f"drive{j}"]["r"] for j in range(1, 6)]
    sets = [p[f"tension{s}"]["setpoint"] for s in range(1, 5)]
    x = [0.0] * 10 + sets + sets
    T0 = p["unwinder"]["tension"]
    out = {c: [] for c in COLUMNS}
    for n in range(steps + 1):
        t = n * h
        # tension controllers first, then the speed controllers
        if n % tension_every[0] == 0:
            tension[0].update(sets[0], x[14])
        if n % tension_every[1] == 0:
            tension[1].update(sets[1], x[15])
        if n % tension_every[2] == 0:
            tension[2].update(sets[2], x[16])
        if n % tension_every[3] == 0:
            tension[3].update(sets[3], x[17])
        trim = [c.output for c in tension]
        v = line_speed(p, t)
        if n % speed_every[0] == 0:
            speed[0].update(v / r[0], x[5])
        if n % speed_every[1] == 0:
            speed[1].update((v + trim[0]) / r[1], x[6])
        if n % speed_every[2] == 0:
            speed[2].update((v + trim[0] + trim[1]) / r[2], x[7])
        if n % speed_every[3] == 0:
            speed[3].update((v + trim[0] + trim[1] + trim[2]) / r[3], x[8])
        if n % speed_every[4] == 0:
            speed[4].update((v + trim[0] + trim[1] + trim[2] + trim[3]) / r[4], x[9])
        u = [c.output for c in speed]
        row = [t, v, *x[0:5], *(a * b for a, b in zip(r, x[5:10])), *x[10:14], *u, *trim]
        for c, value in zip(COLUMNS, row):
            out[c].append(value)
        if n == steps:
            break
        Tw = p["winder"]["after"] if t >= p["winder"]["time"] - 1e-9 else p["winder"]["before"]
        k1 = derivative(p, x, u, T0, Tw)
        k2 = derivative(p, [a + h / 2 * b for a, b in zip(x, k1)], u, T0, Tw)
        k3 = derivative(p, [a + h / 2 * b for a, b in zip(x, k2)], u, T0, Tw)
        k4 = derivative(p, [a + h * b for a, b in zip(x, k3)], u, T0, Tw)
        x = [a + h / 6 * (b + 2 * c + 2 * d + e) for a, b, c, d, e in zip(x, k1, k2, k3, k4)]
    return out


if __name__ == "__main__":
    result = simulate()
    name = sys.argv[1] if len(sys.argv) > 1 else "trace.csv"
    with open(name, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(COLUMNS)
        w.writerows(zip(*(result[c] for c in COLUMNS)))
    print("wrote", name)
