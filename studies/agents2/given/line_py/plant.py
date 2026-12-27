"""Rollers, motors and web spans: the continuous part of the line.

State vector: i1..i5, w1..w5, T1..T4, Tf1..Tf4.
"""


def drive(p, i, w, u, before, after):
    """Motor current and roller speed. before, after: web tension on either side."""
    di = (u - p["R"] * i - p["k"] * w) / p["L"]
    dw = (p["k"] * i - p["b"] * w + p["r"] * (after - before)) / p["J"]
    return di, dw


def span(p, T, v_in, v_out, inflow):
    """Tension of one web span. inflow: tension of the web that enters it."""
    return (p["EA"] * (v_out - v_in) + v_in * inflow - v_out * T) / p["length"]


def derivative(p, x, u, T0, Tw):
    i1, i2, i3, i4, i5, w1, w2, w3, w4, w5, T1, T2, T3, T4, F1, F2, F3, F4 = x
    v1 = p["drive1"]["r"] * w1
    v2 = p["drive2"]["r"] * w2
    v3 = p["drive3"]["r"] * w3
    v4 = p["drive4"]["r"] * w4
    v5 = p["drive5"]["r"] * w5
    di1, dw1 = drive(p["drive1"], i1, w1, u[0], T0, T1)
    di2, dw2 = drive(p["drive2"], i2, w2, u[1], T1, T2)
    di3, dw3 = drive(p["drive3"], i3, w3, u[2], T2, T3)
    di4, dw4 = drive(p["drive4"], i4, w4, u[3], T3, T4)
    di5, dw5 = drive(p["drive5"], i5, w5, u[4], T4, Tw)
    dT1 = span(p["span1"], T1, v1, v2, T0)
    dT2 = span(p["span2"], T2, v2, v3, T1)
    dT3 = span(p["span3"], T3, v3, v4, T2)
    dT4 = span(p["span4"], T4, v4, v5, T3)
    dF1 = (T1 - F1) / p["span1"]["sensor"]
    dF2 = (T2 - F2) / p["span2"]["sensor"]
    dF3 = (T3 - F3) / p["span3"]["sensor"]
    dF4 = (T4 - F4) / p["span4"]["sensor"]
    return (di1, di2, di3, di4, di5, dw1, dw2, dw3, dw4, dw5, dT1, dT2, dT3, dT4, dF1, dF2, dF3, dF4)
