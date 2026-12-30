# Converters with known answers.   julia --project=editor/server docs/studies/switching/cases.jl
using OrdinaryDiffEqRosenbrock
include("run.jl")
report(name, measured, limit, note="") = println("| ", name, " | ", measured isa Bool ? (measured ? "yes" : "no") : string(round(measured; sigdigits=2)), " | ", limit isa Bool ? "yes" : limit, " | ", (measured isa Bool ? measured : measured <= limit) ? "pass" : "**FAIL**", " | ", note, " |")
after(A, b, x, h) = (n = length(x); (exp([A b; zeros(1, n + 1)] * h)*[x; 1.0])[1:n])        # exact solution of x' = A x + b
constant(v...) = (u, t) -> (for (i, q) in enumerate(v); u[i] = q; end)
pulses(T, D, N) = (t -> [mod(t, T) < D * T], sort!([k * T for k in 0:N] ∪ [(k + D) * T for k in 0:N]))
# A switched interval that ends early when the current x[1] reaches zero; `rest` continues without it. Written by hand, independent of the study's solver.
function untilzero(A, b, x, h, rest)
    after(A, b, x, h)[1] >= 0 && return after(A, b, x, h)
    lo, hi = 0.0, h
    for _ in 1:90; m = (lo + hi) / 2; after(A, b, x, m)[1] > 0 ? (lo = m) : (hi = m); end
    return rest(after(A, b, x, lo), h - lo)
end
println("| Case | Measured | Limit | | |\n|---|--:|--:|---|---|")

let V = 48.0, L = 100e-6, C = 100e-6, R = 4.0, Rs = 0.01, Rd = 0.02, Vf = 0.7, T = 2e-5, D = 0.4, N = 400
    net = Net([part(:V, 1, 0; k=1), part(:S, 1, 2, Rs; k=1), part(:D, 0, 2, Rd; vf=Vf), part(:L, 2, 3, L), part(:C, 3, 0, C), part(:R, 3, 0, R)])
    x = zeros(2)
    for _ in 1:N
        x = after([-Rs/L -1/L; 1/C -1/(R*C)], [V / L, 0], x, D * T)
        x = untilzero([-Rd/L -1/L; 1/C -1/(R*C)], [-Vf / L, 0], x, (1 - D) * T, (y, h) -> [0.0, y[2] * exp(-h / (R * C))])
    end
    gate, inst = pulses(T, D, N)
    simulate(net, zeros(2), constant(V), gate, inst, 2T)
    s = simulate(net, zeros(2), constant(V), gate, inst, N * T)
    t = minimum(@elapsed(simulate(net, zeros(2), constant(V), gate, inst, N * T)) for _ in 1:7)
    report("Buck converter, 400 periods from rest, largest relative error", maximum(abs.(s.x - x) ./ abs.(x)), 1e-6, "$(s.changes) changes, $(round(1e3t; digits=1)) ms")
end
let V = 12.0, L = 10e-6, C = 200e-6, R = 50.0, T = 1e-5, D = 0.4, N = 300
    idle(y, h) = [0.0, y[2] * exp(-h / (R * C))]
    x = [0.0, 20.0]
    for _ in 1:N; x = untilzero([0 -1/L; 1/C -1/(R*C)], [V / L, 0], [x[1] + V / L * D * T, idle(x, D * T)[2]], (1 - D) * T, idle); end
    gate, inst = pulses(T, D, N)
    boost(ron, roff) = Net([part(:V, 1, 0; k=1); part(:L, 1, 2, L); part(:S, 2, 0, ron; k=1); part(:D, 2, 3, ron); part(:C, 3, 0, C); part(:R, 3, 0, R); isfinite(roff) ? [part(:R, 2, 0, roff), part(:R, 2, 3, roff)] : Part[]])
    go(net, alg, tol) = (simulate(net, [0.0, 20.0], constant(V), gate, inst, 3T; alg, reltol=tol, abstol=tol); run() = simulate(net, [0.0, 20.0], constant(V), gate, inst, N * T; alg, reltol=tol, abstol=tol, maxsteps=100_000); s = run(); (abs(s.x[2] - x[2]) / x[2], s, minimum(@elapsed(run()) for _ in 1:7)))
    e, s, t = go(boost(0.0, Inf), Tsit5(), 1e-8)
    report("Boost converter whose current reaches zero, ideal parts, relative error", e, 1e-6, "$(s.changes) changes, $(round(1e3t; digits=1)) ms")
    println("\nThe same converter with small resistances and leakages instead of ideal parts:\n\n| Parts | Solver | Relative error | Time |\n|---|---|--:|--:|")
    for (name, net, alg, solver) in (("ideal", boost(0.0, Inf), Tsit5(), "explicit"), ("ideal", boost(0.0, Inf), implicit(), "implicit"), ("1 mΩ, 1 MΩ", boost(1e-3, 1e6), Tsit5(), "explicit"), ("1 mΩ, 1 MΩ", boost(1e-3, 1e6), implicit(), "implicit"), ("0.1 mΩ, 100 MΩ", boost(1e-4, 1e8), implicit(), "implicit"))
        try e, s, t = go(net, alg, 1e-8); println("| $name | $solver | $(round(e; sigdigits=2)) | $(round(1e3t; digits=1)) ms |") catch err; println("| $name | $solver | – | gives up: $(first(sprint(showerror, err), 24)) |") end
    end
    println("\n| Case | Measured | Limit | | |\n|---|--:|--:|---|---|")
end
let V = 24.0, Lm = 50e-6, n = 2.0, C = 100e-6, R = 10.0, T = 2e-5, D = 0.45, N = 400
    net = Net([part(:V, 1, 0; k=1), part(:L, 1, 2, Lm), part(:T, 1, 2, n; c=0, d=3), part(:S, 2, 0; k=1), part(:D, 3, 4), part(:C, 4, 0, C), part(:R, 4, 0, R)])
    idle(y, h) = [0.0, y[2] * exp(-h / (R * C))]
    x = zeros(2)
    for _ in 1:N; x = untilzero([0 -n/Lm; n/C -1/(R*C)], zeros(2), [x[1] + V / Lm * D * T, idle(x, D * T)[2]], (1 - D) * T, idle); end
    gate, inst = pulses(T, D, N)
    s = simulate(net, zeros(2), constant(V), gate, inst, N * T)
    report("Flyback converter with an ideal transformer, relative error", abs(s.x[2] - x[2]) / x[2], 1e-6)
end
let Vll = 400.0, f = 50.0, L = 2e-3, Id = 20.0, w = 2pi * f, Vp = Vll * sqrt(2 / 3)
    ps = [[part(:V, j, 0; k=j) for j in 1:3]; [part(:L, j, 3 + j, L) for j in 1:3]; [part(:D, 3 + j, 7) for j in 1:3]; [part(:D, 8, 3 + j) for j in 1:3]; part(:I, 7, 8; k=4)]
    source!(u, t) = (for j in 1:3; u[j] = Vp * sin(w * t - 2pi * (j - 1) / 3); end; u[4] = Id)
    s = simulate(Net(ps), [0.0, -Id, Id], source!, t -> Bool[], Float64[], 0.06; mean=2length(ps) - 1, from=0.04, dtmax=5e-4)
    v = 3sqrt(2) / pi * Vll - 3w * L / pi * Id
    report("Three-phase rectifier with overlapping diodes, mean voltage, relative error", abs(s.mean - v) / v, 1e-6, "$(round(s.mean; digits=4)) V, textbook formula $(round(v; digits=4)) V")
end
let Vdc = 600.0, R = 5.0, L = 5e-3, fs = 10e3, f = 50.0, m = 0.8, tend = 0.1, T = 1 / fs, N = 1000
    ps = Part[part(:V, 1, 0; k=1)]
    for j in 1:3; push!(ps, part(:S, 1, 1 + j; k=2j - 1), part(:S, 1 + j, 0; k=2j), part(:D, 1 + j, 1), part(:D, 0, 1 + j), part(:L, 1 + j, 4 + j, L), part(:R, 4 + j, 8, R)); end
    duty(j, n) = 0.5 + m / 2 * sin(2pi * f * n * T - 2pi * (j - 1) / 3)
    high(j, t) = (n = floor(Int, t * fs + 1e-9); abs(t - (n + 0.5) * T) < duty(j, n) * T / 2)
    gates(t) = (g = Bool[]; for j in 1:3; h = high(j, t); push!(g, h, !h); end; g)
    inst = sort!([[n * T for n in 0:N]; [(n + 0.5 + s * duty(j, n) / 2) * T for n in 0:N-1 for j in 1:3 for s in (-1, 1)]])
    x, ts = zeros(3), [inst; tend]
    for k in 1:length(ts)-1
        h = ts[k+1] - ts[k]
        h > 0 || continue
        s = [high(j, (ts[k] + ts[k+1]) / 2) for j in 1:3]; v = Vdc .* (s .- sum(s) / 3)
        x = v ./ R .+ (x .- v ./ R) .* exp(-R * h / L)
    end
    net = Net(ps)
    simulate(net, zeros(3), constant(Vdc), gates, inst, 3T)
    t = minimum(@elapsed(simulate(net, zeros(3), constant(Vdc), gates, inst, tend)) for _ in 1:3)
    s = simulate(net, zeros(3), constant(Vdc), gates, inst, tend)
    report("Three-phase inverter with 6 switches and 6 diodes, 10 kHz, 0.1 s, relative error", maximum(abs.(s.x - x)) / maximum(abs, x), 1e-6, "$(s.changes) changes, $(s.positions) positions, $(round(1e3t; digits=0)) ms")
    o = fill(false, 12); position(net, o); q = minimum(@elapsed(position(net, o)) for _ in 1:20)
    report("Time to work out one new position of that inverter, ms", 1e3q, 5.0, "done once per position")
end
let net = Net([part(:V, 1, 0; k=1), part(:S, 1, 2; k=1), part(:L, 2, 3, 1e-3), part(:R, 3, 0, 2.0)])
    message = try simulate(net, [0.0], constant(10.0), t -> [t < 0.01], [0.01], 0.02); "" catch e; e isa Refused ? e.reason : rethrow() end
    report("A switch that interrupts 5 A in 1 mH is refused and the 0.0125 J are named", occursin("lose 0.0125 J", message), true, message)
end
let q = position(Net([part(:V, 1, 0; k=1), part(:S, 1, 2; k=1), part(:S, 2, 0; k=2)]), [false, false])
    report("Two open switches in series share 10 V equally, error in V", abs((q.D*[10.0, 1.0])[3] - 5), 1e-9)
end
