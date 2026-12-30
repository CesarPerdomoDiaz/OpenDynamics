import numpy as np

R, L, J, b, k = 2.0, 0.1, 0.01, 0.01, 0.1
KP, KI, TS, UMAX = 0.3, 0.8, 0.01, 24.0
SUB = 50


def controller(e, integral):
    v = KP * e + integral
    u = min(max(v, -UMAX), UMAX)
    if not ((v > UMAX and e > 0) or (v < -UMAX and e < 0)):
        integral += KI * TS * e
    return u, integral


def motor(x, u, load):
    i, w = x
    return np.array([(u - R * i - k * w) / L, (k * i - b * w + load) / J])


def run(tstop=10.0):
    x, integral, t = np.zeros(2), 0.0, 0.0
    out = []
    u = 0.0
    for n in range(int(round(tstop / TS))):
        ref = 60.0 if t >= 0.5 - 1e-9 else 0.0
        held = u
        u, integral = controller(ref - x[1], integral)
        load = 0.05 if t >= 6.0 - 1e-9 else 0.0
        h = TS / SUB
        for _ in range(SUB):
            out.append((t, x[0], x[1], held))
            a = motor(x, held, load)
            c = motor(x + h / 2 * a, held, load)
            d = motor(x + h / 2 * c, held, load)
            e = motor(x + h * d, held, load)
            x = x + h / 6 * (a + 2 * c + 2 * d + e)
            t += h
        t = (n + 1) * TS
    out.append((t, x[0], x[1], u))
    return np.array(out)


if __name__ == "__main__":
    r = run()
    print("peak current", r[:, 1].max(), "final speed", r[-1, 2])
