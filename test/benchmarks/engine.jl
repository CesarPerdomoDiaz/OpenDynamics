# Engine benchmarks without the editor: parameter sweep, microgrid, numerical scaling.
#   julia --project=editor/server --threads=6 --gcthreads=1 test/benchmarks/engine.jl [sweep|long|scaling|microgrid]
# Writes raw results to test/benchmarks/results/. Nothing else should be running.
using OpenDynamics, JSON, LinearAlgebra, Statistics, Random
const OD = OpenDynamics
const OUT = joinpath(@__DIR__, "results")
BLAS.set_num_threads(1)
function stats(v)
    Dict("n" => length(v), "median" => median(v), "p95" => quantile(v, 0.95),
        "min" => minimum(v), "max" => maximum(v),
        "std" => length(v) > 1 ? std(v) : 0.0, "raw" => v)
end
sec(f) = (a = time_ns(); f(); (time_ns() - a) / 1e9)
function save(name, d)
    open(io -> JSON.print(io, merge(d, Dict("environment" => environment())), 1),
        joinpath(OUT, "$name.json"), "w")
end
function environment()
    Dict("cpu" => Sys.cpu_info()[1].model, "logicalProcessors" => Sys.CPU_THREADS,
        "memoryGiB" => round(Sys.total_memory() / 2^30; digits = 1),
        "os" => string(Sys.KERNEL, " ", Sys.MACHINE),
        "julia" => string(VERSION), "threads" => Threads.nthreads(),
        "solver" => "OrdinaryDiffEqTsit5 $(pkgversion(OD.OrdinaryDiffEqTsit5))",
        "revision" => readchomp(`git -C $(dirname(@__DIR__)) rev-parse --short HEAD`))
end

# ---------------------------------------------------------------- 1,000 motor runs
# The motor of acceptance test C05 with 1,000 resistance and inertia pairs, 12 V, 5 s, 501 samples.
const T = collect(0:0.01:5)
function motor()
    m = Model("motor")
    add_block!(m, "supply", "control.constant"; value = 12)
    add_block!(m, "motor", "control.dc_motor")
    connect!(m, "supply.y" => "motor.v")
    experiment!(m; tStop = 5, outputInterval = 0.01, reltol = 1e-6, abstol = 1e-8)
    return m
end
function exactmotor(R, J)
    (A = [-R/0.1 -0.1/0.1; 0.1/J -0.01/J]; xs = -(A \ [12/0.1, 0.0]);
        reduce(hcat, (xs - exp(A * t) * xs for t in T)))
end
function hand!(dx, x, p, t)
    dx[1] = (12.0 - p[1] * x[1] - 0.1 * x[2]) / 0.1
    dx[2] = (0.1 * x[1] - 0.01 * x[2]) / p[2]
    return nothing
end
function sweep()
    rng = Xoshiro(1)
    cases = [(1 + 2rand(rng), 0.005 + 0.015rand(rng)) for _ in 1:1000]
    open(io -> (println(io, "R,J"); foreach(c -> println(io, c[1], ",", c[2]), cases)),
        joinpath(OUT, "sweep-cases.csv"), "w")
    truth = [exactmotor(c...) for c in cases]
    m0 = motor()
    structural = sec(() -> compile(m0))
    models = [(m = motor(); setparam!(m, "motor.R", R); setparam!(m, "motor.J", J); m)
              for (R, J) in cases]
    studio(k) = simulate(models[k])
    prob = OD.SciMLBase.ODEProblem{true, OD.SciMLBase.FullSpecialize}(
        hand!, zeros(2), (
            0.0, 5.0), [2.0, 0.01])
    hand(k; rt = 1e-6, at = 1e-8) = OD.SciMLBase.solve(
        OD.SciMLBase.remake(prob; p = [cases[k]...]),
        OD.Tsit5(); reltol = rt, abstol = at, saveat = T)
    firststudio, firsthand = sec(() -> studio(1)), sec(() -> hand(1))
    err(a, k) = maximum(abs.(a .- truth[k]) ./ maximum(abs, truth[k]; dims = 2))
    estudio = maximum(
        k -> (
            r = studio(k); err(permutedims([r["motor.i"] r["motor.w"]]), k)), eachindex(cases))
    ehand = maximum(k -> err(reduce(hcat, hand(k).u), k), eachindex(cases))
    # the same code with the loosest tolerance that is at least as accurate as the studio's run
    matched = first(rt
    for rt in 10.0 .^ (-6:-0.25:-10)
    if maximum(k -> err(reduce(hcat, hand(k; rt, at = rt / 100).u), k), eachindex(cases)) <=
       estudio)
    ematched = maximum(k -> err(reduce(hcat, hand(k; rt = matched, at = matched / 100).u), k), eachindex(cases))
    single(f) = (GC.gc(); sec(() -> foreach(f, eachindex(cases))))
    function many(f)
        GC.gc()
        return sec() do
            Threads.@threads for k in eachindex(cases)
                f(k)
            end
        end
    end
    d = Dict("runs" => 1000, "samples" => 501, "reltol" => 1e-6,
        "abstol" => 1e-8, "structuralCompileSeconds" => structural,
        "firstRunSeconds" => Dict("studio" => firststudio, "handwritten" => firsthand),
        "largestRelativeError" => Dict("studio" => estudio, "handwritten" => ehand), "structuralRebuilds" =>
            count(m -> compile(m).key != compile(m0).key, models),
        "allocatedBytesPerRun" =>
            Dict("studio" => (@allocated foreach(studio, 1:100)) / 100,
                "handwritten" => (@allocated foreach(hand, 1:100)) / 100),
        "acceptedStepsMedian" =>
            Dict("studio" => median([studio(k).meta["accepted"] for k in 1:100]),
                "handwritten" => median([hand(k).stats.naccept for k in 1:100])))
    d["singleThreadSeconds"] = Dict("studio" => stats([single(studio) for _ in 1:30]),
        "handwritten" => stats([single(hand) for _ in 1:30]),
        "handwrittenMatched" =>
            stats([single(k -> hand(k; rt = matched, at = matched / 100)) for _ in 1:30]))
    d["matched"] = Dict("reltol" => matched, "largestRelativeError" => ematched)
    d["threadedSeconds"] = Dict(
        "threads" => Threads.nthreads(), "studio" => stats([many(studio) for _ in 1:30]),
        "handwritten" => stats([many(hand) for _ in 1:30]))
    save("sweep", d)
    println("sweep: compile ", structural, " s, 1000 runs ",
        d["singleThreadSeconds"]["studio"]["median"], " s / hand ",
        d["singleThreadSeconds"]["handwritten"]["median"],
        " s; ", Threads.nthreads(), " threads ",
        d["threadedSeconds"]["studio"]["median"], " / ", d["threadedSeconds"]["handwritten"]["median"],
        "; error ", estudio, " / ", ehand)
end

# ---------------------------------------------------------------- one long run, matched by simulink_long.m
function long()
    m = Model("long")
    add_block!(m, "supply", "control.pulse"; amplitude = 12, period = 1, duty = 0.5)
    add_block!(m, "motor", "control.dc_motor")
    connect!(m, "supply.y" => "motor.v")
    experiment!(
        m; tStop = 2000, outputInterval = 0.1, reltol = 1e-6, abstol = 1e-8, limits = "off")       # no extra samples at the switches
    A = [-20.0 -1.0; 10.0 -1.0]
    xs = -(A \ [120.0, 0.0])
    E = exp(0.1A)
    z = zeros(2)
    truth = zeros(2, 20001)
    for i in 1:20000
        s = xs * (mod(i - 1, 10) < 5)
        z = E * (z - s) + s
        truth[:, i + 1] = z
    end
    first = sec(() -> simulate(m))
    r = simulate(m)
    y = permutedims([r["motor.i"] r["motor.w"]])
    ts = [(GC.gc(); sec(() -> simulate(m))) for _ in 1:30]
    d = Dict("simulatedSeconds" => 2000,
        "samples" => length(r.t),
        "firstRunSeconds" => first,
        "seconds" => stats(ts),
        "largestRelativeError" =>
            maximum(maximum(abs, y .- truth; dims = 2) ./ maximum(abs, truth; dims = 2)),
        "accepted" => r.meta["accepted"])
    save("long", d)
    println("long run: ", d["seconds"]["median"], " s, first ", first,
        " s, error ", d["largestRelativeError"], ", steps ", d["accepted"])
end

# ---------------------------------------------------------------- microgrid, one process per case for its memory
function microgridcase(mode, cycles)
    prof(t, v; kw...) = Dict{String, Any}("t" => t, "v" => v, (String(k) => x
    for (k, x) in kw)...)
    m = Model("awe")
    add_block!(m, "bus", "microgrid.bus")
    add_block!(m, "wind", "microgrid.generator";
        profile = prof([0.0, 15, 45, 65, 85], [0.0, 6000, 0, -2000, 0]; period = 100.0))
    add_block!(m, "load", "microgrid.load"; profile = prof([0.0], [1400.0]))
    add_block!(m, "bat", "microgrid.battery")
    add_block!(m, "sc", "microgrid.supercapacitor")
    add_block!(m, "ems", "microgrid.ems"; policy = mode == "dispatch" ? "rule" : "hybrid")
    foreach(q -> connect!(m, "$q.bus" => "bus.bus"), ("wind", "load", "bat", "sc", "ems"))
    experiment!(
        m; mode, tStop = 100.0cycles, outputInterval = mode == "dispatch" ? 5 : 0.1,
        dispatchInterval = 5, reltol = 1e-7, abstol = 1e-9)
    base = Sys.maxrss()
    OD.prepare(m)
    first = sec(() -> simulate(m))
    r = simulate(m)
    ts = [(GC.gc(); sec(() -> simulate(m)))
          for _ in 1:(cycles == 150 && mode == "dynamic" ? 5 : 30)]
    print(JSON.json(Dict("mode" => mode, "cycles" => cycles, "status" => String(r.status),
        "firstSeconds" => first, "seconds" => stats(ts),
        "secondsPerSimulatedSecond" => median(ts) / (100cycles),
        "peakMemoryMiB" => Sys.maxrss() / 2^20,
        "memoryBeforeMiB" => base / 2^20, "samples" => length(r.t), "signals" => OD.nsig(r),
        "residual" => get(r.ledger, "relativeResidual", nothing),
        "accepted" => get(r.meta, "accepted", nothing),
        "rejected" => get(r.meta, "rejected", nothing))))
end
function microgrid()
    rows = [JSON.parse(read(
                `$(Base.julia_cmd()) --startup-file=no --threads=1 --project=$(Base.active_project()) $(@__FILE__) case $mode $n`,
                String)) for mode in ("dynamic", "dispatch"), n in (1, 10, 150)]
    save("microgrid", Dict("cases" => vec(rows)))
    foreach(
        r -> println(rpad("$(r["mode"]) $(r["cycles"])", 14), r["seconds"]["median"],
            " s, ", r["peakMemoryMiB"], " MiB, residual ", r["residual"],
            ", steps ", r["accepted"], "/", r["rejected"]),
        vec(rows))
end

# ---------------------------------------------------------------- sparse plants
function scaling()
    rows = Any[]
    warm = nothing
    for n in (5, 10, 100, 1000)
        A = Matrix(Tridiagonal(fill(1.0, n - 1), fill(-2.0, n), fill(1.0, n - 1)))
        B = zeros(n, 1)
        B[1] = 1
        C = zeros(1, n)
        C[n ÷ 2] = 1
        m = Model("chain")
        add_block!(m, "u", "control.constant"; value = 1)
        add_block!(m, "ss", "control.state_space"; A, B, C, D = [0.0;;], x0 = zeros(n))
        connect!(m, "u.y" => "ss.u")
        experiment!(m; tStop = 10, outputInterval = 0.1, reltol = 1e-8, abstol = 1e-10)
        cm = compile(m)
        assemble, native = cm.timing["assemble"], cm.timing["native"]
        opts = OD.runoptions(m.experiment)
        init = [sec(() -> OD.rundata(cm, opts, OD.EventRecord[])) for _ in 1:30]
        first = sec(() -> simulate(cm))
        r = simulate(cm)
        xs = -(A \ B[:, 1])
        E = exp(0.1A)
        z = -xs
        exact = Float64[]
        for _ in r.t
            push!(exact, (z + xs)[n ÷ 2])
            z = E * z
        end
        ts = [sec(() -> simulate(cm)) for _ in 1:30]
        again = [sec(() -> compile(m)) for _ in 1:(n == 1000 ? 5 : 30)]
        n == 5 && continue                                             # compiles the benchmark itself
        push!(rows,
            Dict("states" => n, "assembleSeconds" => assemble,
                "nativeCompileSeconds" => native, "initSeconds" => stats(init),
                "firstSolveSeconds" => first, "solveSeconds" => stats(ts),
                "reassembleSeconds" => stats(again),
                "maxErrorAgainstMatrixExponential" => maximum(abs, r["ss.y"] .- exact), "accepted" =>
                    r.meta["accepted"]))
        println(n, " states: assemble ", assemble, " compile ", native, " init ",
            median(init), " solve ", median(ts), " reassemble ", median(again),
            " error ", rows[end]["maxErrorAgainstMatrixExponential"])
    end
    save("scaling", Dict("cases" => rows))
end
if !isempty(ARGS) && ARGS[1] == "case"
    microgridcase(ARGS[2], parse(Int, ARGS[3]))
else
    want = isempty(ARGS) ? ["sweep", "long", "scaling", "microgrid"] : ARGS
    "sweep" in want && sweep()
    "long" in want && long()
    "scaling" in want && scaling()
    "microgrid" in want && microgrid()
end
