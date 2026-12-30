# How the OpenDynamics engine grows with model size.   julia --project=. test/benchmarks/scaling/native.jl
using OpenDynamics, JSON
const OD = OpenDynamics
include("models.jl")
function chain(n)
    m = Model("chain")
    _, _, tau = chainmatrix(n)
    add_block!(m, "u", "control.step")
    for i in 1:n
        add_block!(m, "s$i", "control.first_order"; tau = tau[i])
        connect!(m, (i == 1 ? "u.y" : "s$(i-1).y") => "s$i.u")
    end
    experiment!(m; tStop = 5, outputInterval = 0.5, reltol = 1e-8, abstol = 1e-10)
    return m
end
function ladder(n)
    m = Model("ladder")
    add_block!(m, "u", "control.step")
    add_block!(m, "src", "electrical.voltage_source")
    add_block!(m, "g0", "electrical.ground")
    connect!(m, "u.y" => "src.u")
    connect!(m, "src.n" => "g0.p")
    prev = "src.p"
    for k in 1:n
        add_block!(m, "R$k", "electrical.resistor"; R = LADDER.R)
        add_block!(m, "L$k", "electrical.inductor"; L = LADDER.L)
        add_block!(m, "C$k", "electrical.capacitor"; C = LADDER.C)
        add_block!(m, "G$k", "electrical.resistor"; R = 1 / LADDER.G)
        foreach(w -> connect!(m, w),
            (prev => "R$k.p", "R$k.n" => "L$k.p", "L$k.n" => "C$k.p",
                "C$k.n" => "g0.p", "L$k.n" => "G$k.p", "G$k.n" => "g0.p"))
        prev = "L$k.n"
    end
    experiment!(m; tStop = 0.05, outputInterval = 0.005, reltol = 1e-8, abstol = 1e-10)
    return m
end
rows = Any[]
function measure(kind, n, m, exact, sig)
    GC.gc()
    cm = compile(m)
    first = @elapsed simulate(cm)
    r = simulate(cm)
    warm = minimum(@elapsed(simulate(cm)) for _ in 1:5)
    err = maximum((abs(OD.sampleat(r.t, r[sig], t) - x) for (t, x) in exact); init = 0.0)
    push!(rows,
        Dict("family" => kind, "size" => n, "assemble" => cm.timing["assemble"],
            "native" => cm.timing["native"], "first" => first, "warm" => warm,
            "error" => err, "steps" => r.meta["accepted"], "rhs" => r.meta["rhsCalls"]))
    println(
        rpad(kind, 8), lpad(n, 5), "  assemble ", round(cm.timing["assemble"]; digits = 2),
        " s  native ", round(cm.timing["native"]; digits = 2), " s  first ",
        round(first; digits = 2), " s  warm ", round(1e3warm; digits = 2),
        " ms  error ", round(err; sigdigits = 2), "  steps ", r.meta["accepted"])
end
sizes = isempty(ARGS) ? (10, 100, 300, 1000) : parse.(Int, split(ARGS[1], ','))
measure("warm-up", 3, chain(3), [], "s3.y")
for n in sizes
    A, b, _ = chainmatrix(n)
    ts = 0.5:0.5:5
    k = min(n, 5)                                   # stages far down the chain have not moved yet
    measure("chain", n, chain(n),
        collect(zip(ts, [x[k] for x in exactstep(A, b, ts)])), "s$k.y")
end
for n in (isempty(ARGS) ? (5, 20, 60) :
          length(ARGS) > 1 ? parse.(Int, split(ARGS[2], ',')) : ())
    A, b = laddermatrix(n)
    ts = 0.005:0.005:0.05
    measure("ladder", n, ladder(n),
        collect(zip(ts, [x[2n] for x in exactstep(A, b, ts)])), "C$n.v")
end
open(io -> JSON.print(io, rows, 1), joinpath(@__DIR__, "..", "results", "scaling-native.json"), "w")
