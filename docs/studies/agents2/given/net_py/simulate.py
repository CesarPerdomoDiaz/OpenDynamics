"""Simulation of the DC network. Other programs call default() and simulate(p)."""
import csv
import sys

from params import default


def value(q, t):
    """A quantity that switches once, at q['time']."""
    return q["after"] if t >= q["time"] - 1e-12 else q["before"]


def simulate(p=None):
    """Fourth-order Runge-Kutta steps. Returns a dict with one list per signal.

    Signals: t, v_bus1 ..., i_cable1 ..., i_rectifier, i_battery, E_rectifier, E_battery, p_pv.
    """
    p = p or default()
    buses = sorted(k for k in p if k.startswith("bus"))
    cables = sorted(k for k in p if k.startswith("cable"))
    loads = sorted(k for k in p if k.startswith("load"))
    sources = ["rectifier", "battery"]
    nb, nc, ns = len(buses), len(cables), len(sources)
    at = {b: n for n, b in enumerate(buses)}
    C = [p[b]["C"] for b in buses]
    lines = [(at[p[c]["a"]], at[p[c]["b"]], p[c]["R"], p[c]["L"], nb + n) for n, c in enumerate(cables)]
    feeds = [(at[p[s]["bus"]], p[s]["V0"], p[s]["Rd"], p[s]["tau"], p[s]["Rs"], p[s]["Ls"], nb + nc + n, nb + nc + ns + n)
             for n, s in enumerate(sources)]
    load_at = [at[p[q]["bus"]] for q in loads]
    heater, pv = p["heater"], p["pv"]
    heater_at, pv_at, pv_state = at[heater["bus"]], at[pv["bus"]], nb + nc + 2 * ns

    def derivative(x, power, command):
        cur = [0.0] * nb
        d = [0.0] * len(x)
        for n, w in zip(load_at, power):
            cur[n] -= w / x[n]
        cur[heater_at] -= x[heater_at] / heater["R"]
        cur[pv_at] += x[pv_state] / x[pv_at]
        for a, b, R, L, k in lines:
            i = x[k]
            d[k] = (x[a] - x[b] - R * i) / L
            cur[a] -= i
            cur[b] += i
        for b, V0, Rd, tau, Rs, Ls, k, e in feeds:
            i = x[k]
            d[k] = (x[e] - x[b] - Rs * i) / Ls
            d[e] = (V0 - Rd * i - x[e]) / tau
            cur[b] += i
        for n in range(nb):
            d[n] = cur[n] / C[n]
        d[pv_state] = (command - x[pv_state]) / pv["tau"]
        return d

    x = [p[b]["v0"] for b in buses] + [0.0] * (nc + ns) + [p[s]["V0"] for s in sources] + [pv["before"]]
    names = [f"v_{b}" for b in buses] + [f"i_{c}" for c in cables] + [f"i_{s}" for s in sources] + [f"E_{s}" for s in sources] + ["p_pv"]
    out = {c: [] for c in ["t", *names]}
    h, every = p["run"]["step"], p["run"]["every"]
    steps = round(p["run"]["stop"] / h)
    for n in range(steps + 1):
        t = n * h
        if n % every == 0:
            out["t"].append(t)
            for c, v in zip(names, x):
                out[c].append(v)
        if n == steps or min(x[:nb]) < 50.0:
            break
        power = [value(p[q], t) for q in loads]
        command = value(pv, t)
        k1 = derivative(x, power, command)
        k2 = derivative([a + h / 2 * b for a, b in zip(x, k1)], power, command)
        k3 = derivative([a + h / 2 * b for a, b in zip(x, k2)], power, command)
        k4 = derivative([a + h * b for a, b in zip(x, k3)], power, command)
        x = [a + h / 6 * (b + 2 * c + 2 * d + e) for a, b, c, d, e in zip(x, k1, k2, k3, k4)]
    return out


if __name__ == "__main__":
    result = simulate()
    name = sys.argv[1] if len(sys.argv) > 1 else "trace.csv"
    with open(name, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(result)
        w.writerows(zip(*result.values()))
    print("wrote", name)
