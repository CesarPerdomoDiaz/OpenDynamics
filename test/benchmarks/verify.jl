# Time to judge, sweep and tune a small model.   julia --project=. --threads=4 test/benchmarks/verify.jl
using OpenDynamics, JSON, Statistics
m = loadmodel(joinpath(@__DIR__, "..", "..", "examples", "control", "motor-speed.od.json"))
c = [
    Dict("id" => "settle", "kind" => "settling", "signal" => "motor.w", "target" => 60,
        "tolerance" => 1.2, "from" => 0.5, "to" => 5.9, "limit" => 3),
    Dict("id" => "over", "kind" => "overshoot", "signal" => "motor.w",
        "target" => 60, "limit" => 10, "to" => 6),
    Dict("id" => "current", "kind" => "maximum", "signal" => "motor.i", "limit" => 14), Dict(
        "id" => "dip", "kind" => "minimum",
        "signal" => "motor.w", "limit" => 58, "from" => 6),
    Dict("id" => "stable", "kind" => "stable")]
one = Dict("checks" => c);
vary = merge(one,
    Dict(
        "vary" => Dict("motor.J" => Dict("relative" => 0.3), "motor.R" =>
            Dict("relative" => 0.2)),
        "samples" => 95))
tun = merge(one,
    Dict("tunable" => Dict("pi.Kp" => [0.015, 6], "pi.Ki" => [0.04, 16]),
        "objective" => Dict("minimize" => "settle")))
rows = Any[]
function take(name, f, n)
    f()
    t = [@elapsed(f()) for _ in 1:n]
    push!(rows, Dict("name" => name, "median" => median(t), "p95" => quantile(t, 0.95), "n" =>
        n))
    println(rpad(name, 60), round(1e3median(t); digits = 1), " ms")
end
take("Judge the model (2 runs)", () -> verify(m, one), 30)
take("Judge it in 100 variations (200 runs)", () -> verify(m, vary), 15)
take("Try typical mistakes on the checks", () -> strength(m, one), 10)
take("Sweep two gains over 13 × 13 values",
    () -> sweep(m, one, Dict("pi.Kp" => range(0.1, 1; length = 13), "pi.Ki" =>
        range(0.1, 2; length = 13))),
    10)
take("Tune two gains, 400 evaluations", () -> tune(m, tun; evaluations = 400), 10)
open(io -> JSON.print(io, Dict("threads" => Threads.nthreads(), "rows" => rows), 1),
    joinpath(@__DIR__, "results", "verify.json"), "w")
