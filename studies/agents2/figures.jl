# The requirements of the specification and of each task, evaluated on reference runs.
include("reference.jl")
module Figures
using ..Reference2
const GAINS = (Kp=[4.0, 6.0, 8.0, 6.0, 4.0], Ki=[40.0, 50.0, 60.0, 50.0, 40.0], Kpt=[4e-4, 8e-4, 6e-4, 4e-4], Kit=[8e-4, 1.2e-3, 1.0e-3, 8e-4])
const DT = [12.5, 7.5, 10.0, 26.0]; const IMAX = [3.0, 7.5, 4.0, 3.9, 3.2]
"figure divided by its limit for R1 … R5: above 1 is a violation"
function ratios(r)
    q = r.q; any(!isfinite, r.T) && return fill(99.0, 5)
    w = findall(>=(1.0 - 1e-9), r.t); a = findall(>=(10.5 - 1e-9), r.t)
    return [maximum(maximum(abs, r.T[s, w] .- q.Tset[s]) / DT[s] for s in 1:4), maximum(maximum(abs, r.T[s, a] .- q.Tset[s]) / 4 for s in 1:4),
        maximum(maximum(abs, r.i[j, :]) / IMAX[j] for j in 1:5), maximum(abs, r.v[2, w] .- r.vref[w]) / 0.02, 40 / minimum(r.T)]
end
set(v, k, x) = (u = copy(v); u[k] = x; u)
# ---- new product
const PRODUCT = (; EA=55000.0, vline=3.0, T5=(110.0, 150.0))
const CASES = [(;), (; EA=0.7 * 55000), (; EA=1.3 * 55000), (; J=set(LINE.J, 3, 0.42)), (; J=set(LINE.J, 3, 0.78)), (; tauf=fill(0.1, 4))]
product(g; h=0.001) = [ratios(line(; h, PRODUCT..., c..., g...)) for c in CASES]
# ---- other motor on roller 3
const KE = 60 / (2pi * 22); const JN = 0.60 - 0.045 + 0.02 + 16 * 48e-4; const BN = 0.10 - 0.02 + 16 * 0.0011
const SCALE = (1.5 / (0.6 * 0.60)) / (4KE / (0.18 * JN))
motor3(f) = line(; GAINS..., k=set(LINE.k, 3, 4KE), R=set(LINE.R, 3, 0.18), L=set(LINE.L, 3, 1.1e-3), J=set(LINE.J, 3, JN), b=set(LINE.b, 3, BN), Kp=set(GAINS.Kp, 3, 8f), Ki=set(GAINS.Ki, 3, 60f))
# ---- charger behind bus 5
const LIST = [220, 330, 470, 680, 1000, 1500] .* 1e-6
const NCASES = [(;), (; dL=1.5), (; dC=0.8), (; dV=-8.0)]
charger(C6, P; dL=1.0, dC=1.0, dV=0.0, h=1e-5) = net(; h, from=[NET.from; 5], to=[NET.to; 6], R=[NET.R; 0.04], L=[NET.L; 160e-6] .* dL, C=[NET.C; C6] .* dC, V0=NET.V0 .+ dV, P0=[NET.P0; 0.0], P1=[NET.P1; P], ts=[NET.ts; 0.25], G=[NET.G; 0.0])
"figure divided by limit: lowest voltage, highest voltage, current of cable 4, ripple at the end"
function chargerratios(r)
    r.ok || return fill(99.0, 4)
    w = findall(>=(0.05 - 1e-9), r.t); e = findall(>=(0.38 - 1e-9), r.t)
    return [345 / minimum(r.v[:, w]), maximum(r.v[:, w]) / 400, maximum(abs, r.ic[4, w]) / 100, maximum(maximum(r.v[j, e]) - minimum(r.v[j, e]) for j in axes(r.v, 1)) / 0.5]
end
good(C6, P) = all(c -> maximum(chargerratios(charger(C6, P; c...))) <= 1, NCASES)
function largest(C6)
    lo, hi = 5e3, 60e3
    for _ in 1:30; m = (lo + hi) / 2; good(C6, m) ? (lo = m) : (hi = m); end
    return lo
end
end
