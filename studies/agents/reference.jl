# Reference solutions for the agent study. Written without OpenDynamics: exact steps by matrix exponential where the
# system is linear between samples, small fixed Runge-Kutta steps elsewhere, closed forms where they exist.
module Reference
using LinearAlgebra
const MOTOR = (R=2.0, L=0.1, J=0.01, b=0.01, k=0.1, Kp=0.3, Ki=0.8, Ts=0.01, ref=60.0, tref=0.5, load=0.05, tload=6.0, Vmax=24.0, tstop=10.0)
"Sampled PI and DC motor. Exact between samples; `sub` points inside each sample for extremes."
function motor(; sub=20, kw...)
    q = merge(MOTOR, kw)
    M = [-q.R/q.L -q.k/q.L 1/q.L 0; q.k/q.J -q.b/q.J 0 -1/q.J; 0 0 0 0; 0 0 0 0]
    n = round(Int, q.tstop / q.Ts); I = 0.0; x = [0.0, 0.0]; t = Float64[]; w = Float64[]; i = Float64[]; u = Float64[]
    for s in 0:n-1
        t0 = s * q.Ts; r = t0 >= q.tref - 1e-9 ? q.ref : 0.0; e = r - x[2]
        v = q.Kp * e + I; y = clamp(v, -q.Vmax, q.Vmax)
        (v > q.Vmax && e > 0) || (v < -q.Vmax && e < 0) || (I += q.Ki * q.Ts * e)
        # the load may step inside a sample
        cuts = [t0; (t0 < q.tload < t0 + q.Ts - 1e-12 ? [q.tload] : []); t0 + q.Ts]
        for c in 1:length(cuts)-1
            h = (cuts[c+1] - cuts[c]) / sub; F = exp(M * h); tl = cuts[c] >= q.tload - 1e-9 ? q.load : 0.0
            for j in 0:sub-1
                push!(t, cuts[c] + j * h); push!(i, x[1]); push!(w, x[2]); push!(u, y)
                x = (F*[x; y; tl])[1:2]
            end
        end
    end
    push!(t, q.tstop); push!(i, x[1]); push!(w, x[2]); push!(u, u[end])
    return (; t, w, i, u)
end
function motorfigures(; kw...)
    q = merge(MOTOR, kw); r = motor(; kw...)
    a = findall(t -> q.tref <= t < q.tload, r.t); band = 0.02q.ref
    k = findlast(j -> abs(r.w[j] - q.ref) > band, a)
    return (; peak_current=maximum(r.i), overshoot_percent=max(0.0, 100 * (maximum(r.w[a]) / q.ref - 1)), min_speed_after_load=minimum(r.w[r.t.>=q.tload]), settling_time=k === nothing ? 0.0 : k == length(a) ? Inf : r.t[a[k+1]] - q.tref)
end
"Largest stable sample time of the unlimited loop."
function criticalsample(; Kp=0.3, Ki=0.8)
    q = MOTOR
    function ρ(T)
        F = exp([-q.R/q.L -q.k/q.L 1/q.L; q.k/q.J -q.b/q.J 0; 0 0 0] * T); A, B, C = F[1:2, 1:2], F[1:2, 3], [0.0 1.0]
        return maximum(abs, eigvals([A-B*Kp*C B; -Ki*T*C 1.0]))
    end
    Ts = 1e-3:1e-3:10; k = findfirst(T -> ρ(T) >= 1, Ts); lo, hi = Ts[k-1], Ts[k]
    for _ in 1:60; c = (lo + hi) / 2; ρ(c) < 1 ? (lo = c) : (hi = c); end
    return lo
end
storage() = (; store_change_kJ=138 * 0.96 - 138 / 0.96, sustainable_load_kW=(6 * 30 * 0.96 - 40 / 0.96) / (30 * 0.96 + 70 / 0.96))
const BUS = (E=48.0, R=0.1, L=0.2e-3, C=1e-3)
function bus(; P1=300.0, P2=900.0, ts=0.05, T=0.15, h=1e-6)
    V(P) = (BUS.E + sqrt(BUS.E^2 - 4BUS.R * P)) / 2
    f(x, P) = [(BUS.E - BUS.R * x[1] - x[2]) / BUS.L, (x[1] - P / x[2]) / BUS.C]
    x = [P1 / V(P1), V(P1)]; lo = x[2]
    for k in 0:round(Int, (T - ts) / h)-1
        a = f(x, P2); b = f(x + h / 2 * a, P2); c = f(x + h / 2 * b, P2); d = f(x + h * c, P2); x += h / 6 * (a + 2b + 2c + d); lo = min(lo, x[2])
    end
    g(P) = P - BUS.R * BUS.C / BUS.L * V(P)^2; p, q = 1.0, 5000.0
    for _ in 1:80; c = (p + q) / 2; g(c) < 0 ? (p = c) : (q = c); end
    return (; voltage_at_900W=V(900.0), critical_power_W=p, lowest_voltage=lo)
end
"Room with a heater, a lagging sensor and a thermostat."
function thermostat(; C=5e5, UA=100.0, To=5.0, P=3000.0, tau=120.0, on=19.5, off=20.5, h=0.05, T=30 * 3600.0)
    x = [15.0, 15.0]; s = 1.0; sw = Float64[]; lo, hi, e = Inf, -Inf, 0.0; marks = Tuple{Float64,Float64}[]
    # exact step for each state of the heater
    M = [-UA/C 0 1; 1/tau -1/tau 0; 0 0 0]; F = exp(M * h)
    for k in 0:round(Int, T / h)-1
        t = k * h
        x = (F*[x; (s * P + UA * To) / C])[1:2]
        if s == 0 && x[2] <= on; s = 1.0; push!(sw, t + h); elseif s == 1 && x[2] >= off; s = 0.0; end
        if length(sw) >= 1 && t > T - 8 * 3600; lo = min(lo, x[1]); hi = max(hi, x[1]); end
        e += s * P * h; isempty(sw) || (sw[end] == t + h && push!(marks, (t + h, e)))
    end
    a, b = marks[end-3], marks[end]
    return (; period_s=(b[1] - a[1]) / 3, room_min=lo, room_max=hi, mean_power_W=(b[2] - a[2]) / (b[1] - a[1]))
end
"Battery behind a meter; limits reached inside an interval are respected exactly because power is constant in each."
function meters(load, pv; cap=5.0, pmax=2.0, eta=0.95, lo=0.2, hi=0.9, s0=0.5, dt=0.25)
    e = s0 * cap; imp = ex = low = 0.0
    for (a, b) in zip(diff(load), diff(pv))
        p = (b - a) / dt                         # surplus in kW
        if p >= 0
            c = min(p, pmax); room = (hi * cap - e) / eta; q = min(c * dt, room); e += q * eta; ex += p * dt - q
        else
            c = min(-p, pmax); have = (e - lo * cap) * eta; q = min(c * dt, have); e -= q / eta; imp += -p * dt - q
            q < c * dt - 1e-12 && (low += dt - q / c)
        end
    end
    return (; grid_import_kWh=imp, grid_export_kWh=ex, final_soc=e / cap, hours_at_lower_limit=low)
end
end
