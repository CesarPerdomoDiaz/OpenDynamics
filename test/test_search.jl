# Signals inside subsystems, limits of a parameter and fitting to data, against exact solutions and independent calculations.
using OpenDynamics, LinearAlgebra, Random, JSON
const OS = OpenDynamics
function judge1(m, c; kw...)
    only(verify(m, Dict{String, Any}("checks" => [c], (String(k) => v
    for (k, v) in kw)...))["checks"])
end
function peak(m, s; limit = 1e9, kw...)
    judge1(m,
        Dict{String, Any}("kind" => "maximum", "signal" => s, "limit" => limit,
            (String(k) => v for (k, v) in kw)...))
end
refusal(f) =
    try
        f()
        ""
    catch e
        e isa ModelError ? sprint(showerror, e) : rethrow()
    end
function lag(; K = 1.0, tau = 1.0, u = 2.0, T = 5)
    (m = Model("lag"); add_block!(m, "u", "control.step"; final = u);
        add_block!(m, "p", "control.first_order"; K, tau);
        connect!(m, "u.y" => "p.u"); experiment!(m; tStop = T); m)
end

@testset "V10 signals inside subsystems" begin
    # y = 2(1 − e^−3t)/3 inside two levels, and a subsystem and a block that make "pi/g.y" ambiguous
    m = Model("nested")
    add_block!(m, "ref", "control.step")
    add_block!(m, "err", "control.sum")
    add_block!(m, "sys", "core.subsystem")
    add_block!(m, "g", "control.gain"; K = 4)
    add_block!(m, "sys/u", "core.inport")
    add_block!(m, "sys/y", "core.outport")
    add_block!(m, "sys/both", "core.outport")
    add_block!(m, "sys/ctl", "core.subsystem")
    add_block!(m, "sys/ctl/in", "core.inport")
    add_block!(m, "sys/ctl/out", "core.outport")
    add_block!(m, "sys/ctl/gain", "control.gain"; K = 2.0)
    add_block!(m, "sys/plant", "control.first_order")
    add_block!(m, "sys/mux", "control.mux")
    add_block!(m, "pi", "core.subsystem")
    add_block!(m, "pi/x", "core.inport")
    add_block!(m, "pi/g", "control.gain"; K = 3)
    add_block!(m, "x-1", "control.gain"; K = 5)
    foreach(w -> connect!(m, w),
        ("ref.y" => "err.u1", "sys.y" => "err.u2", "err.y" => "sys.u",
            "sys/u.y" => "sys/ctl.in", "sys/ctl/in.y" => "sys/ctl/gain.u",
            "sys/ctl/gain.y" => "sys/ctl/out.u",
            "sys/ctl.out" => "sys/plant.u", "sys/plant.y" => "sys/y.u",
            "sys/plant.y" => "sys/mux.u1", "sys/ctl.out" => "sys/mux.u2", "sys/mux.y" => "sys/both.u", "ref.y" => "g.u",
            "ref.y" => "pi.x", "pi/x.y" => "pi/g.u", "ref.y" => "x-1.u"))
    experiment!(m; tStop = 5)
    r = simulate(m)
    for (name, same) in ("sys.y" => "sys/plant.y", "sys/ctl.out" => "sys/ctl/gain.y",
        "sys/u.y" => "err.y", "sys/ctl/in.y" => "err.y", "sys.both[1]" => "sys/plant.y",
        "sys.both[2]" => "sys/ctl/gain.y", "pi/x.y" => "ref.y")
        @test r[name] == r[same]
        @test OS.signalindex(simulate(m; keep = [name]), name) == 1
    end
    @test !any(q -> q.name == "sys.y", r.signals)                                       # another name, not another signal
    yend = 2(1 - exp(-15)) / 3
    value(s; kw...) = peak(m, s; from = 4.999, kw...)["measured"]
    for (s, v) in (
        "sys.y" => yend, "sys/plant.y" => yend, "ref.y - sys/plant.y" => 1 - yend,
        "ref.y/sys/plant.y" => 1 / yend, "2/sys.y" => 2 / yend,
        "sys/ctl.out/sys/plant.y" => 2(1 - yend) / yend, "abs(sys.y-ref.y)" => 1 - yend,
        "x-1.y - 1" => 4, " sys.y " => yend, "sys.both[2]*2" => 4(1 - yend),
        "pi*sys.y" => pi * yend, "t*sys.y" => 5yend, "pi / g.y" => pi / 4)
        c = peak(m, s; from = 4.999)
        @test c["status"] == "passed" && abs(c["measured"] - v) < 3e-3
    end
    @test abs(value("k/sys/plant.y"; where = Dict("k" => "g.y")) - 4 / yend) < 1e-3 &&
          value("a"; where = Dict("a" => "pi/g.y")) == 3 &&
          abs(value("a + sys.y"; where = Dict("a" => "sys.y")) - 2yend) < 1e-3
    c = peak(m, "pi/g.y + 1")
    @test c["status"] == "invalid" && occursin("could also mean pi / g.y", c["message"]) &&
          occursin("spaces", c["message"])       # 3 or π/4: not guessed
    @test peak(m, "pi/g.y")["measured"] == 3                                            # the whole text is a name
    for (s, w) in ("sys/plnt.y - ref.y" => "sys/plant.y",
        "sys.z + 1" => "sys.y", "sys.both + 1" => "sys.both[1]")
        c = peak(m, s)
        @test c["status"] == "invalid" && occursin(w, c["message"])
    end
    for s in ("sys.y; 1", "run(ref.y)", "sys.y = 1", "ref.y[1]", "\"a\"", "", "/", "sys/", "a/b/c", "sys/.y")
        @test peak(m, s)["status"] == "invalid"
    end
    pm(s) = judge1(m, Dict("kind" => "phase_margin", "signal" => s, "limit" => 5))["measured"]
    @test pm("sys.y") == pm("sys/plant.y") > 90
    c = peak(m, "sys/plant.y - ref.y"; limit = -10)
    @test c["blocks"][1] == "sys/plant"     # the failed formula leads to its blocks
    # an open input inside, and the same names after a change of the wiring
    add_block!(m, "sys/open", "core.inport")
    @test !haskey(simulate(m), "sys/open.y")
    # energy dispatch: formulas of what that level computes
    b = loadmodel(joinpath(@__DIR__, "..", "examples", "labs", "lab2-solution.od.json"))
    merge!(b.experiment, Dict{String, Any}("mode" => "dispatch", "dispatchInterval" => 1.0))
    q = simulate(b)
    k = [s.name for s in q.signals if endswith(s.name, ".p")][1:2]
    @test abs(peak(b, "$(k[1]) + $(k[2])")["measured"] - maximum(q[k[1]] .+ q[k[2]])) <
          1e-9 && occursin("dynamic level", peak(b, "bus.v + 1")["message"])
end

@testset "V11 how much a signal varies" begin
    m = lag(; T = 5)
    c = judge1(m, Dict(
        "kind" => "variation", "signal" => "p.y", "limit" => 0.1, "from" => 3, "to" => 4.5))
    @test c["status"] == "passed" && c["unit"] == ""
    record("V11", "first order from 3 to 4.5 s against 2(e^−3 − e^−4.5)",
        abs(c["measured"] - 2(exp(-3) - exp(-4.5))), 1e-5)
    @test abs(c["measured"] - 2(exp(-3) - exp(-4.5))) <= c["uncertainty"]
    s = Model("sine")
    add_block!(s, "a", "control.sine"; amplitude = 3, frequency = 2pi, bias = 400)
    add_block!(s, "g", "control.gain")
    connect!(s, "a.y" => "g.u")
    experiment!(s; tStop = 4, outputInterval = 1)
    v(l) = judge1(s, Dict("kind" => "variation", "signal" => "g.y", "limit" => l))
    c = v(6.1)
    record(
        "V11", "400 + 3 sin 2πt, plotted once a second, against 6", abs(c["measured"] -
                                                                        6), 4e-3)
    @test c["status"] == "passed" && v(5.9)["status"] == "failed" &&
          v(6)["status"] == "inconclusive" && abs(c["measured"] - 6) <= c["uncertainty"] &&
          occursin("from 397.0 to 403.0", c["message"])
    k = Model("constant")
    add_block!(k, "u", "control.constant"; value = 1 / 3)
    add_block!(k, "g", "control.gain"; K = 700)
    connect!(k, "u.y" => "g.u")
    experiment!(k; tStop = 1)
    @test judge1(k, Dict("kind" => "variation", "signal" => "g.y", "limit" => 0))["status"] ==
          "passed"
    a, b = Dict("checks" =>
        [Dict("id" => "v", "kind" => "variation", "signal" => "p.y", "limit" => 1)]),
    Dict("checks" =>
        [Dict("id" => "v", "kind" => "variation", "signal" => "p.y", "limit" => 2)])
    @test OS.compareexperiments(a, b)[1]["change"] == "loosened"
end

@testset "V12 limits of a parameter" begin
    y5 = 2(1 - exp(-5))
    e = Dict("checks" =>
        [Dict("id" => "top", "kind" => "maximum", "signal" => "p.y", "limit" => 3),
            Dict("id" => "end", "kind" => "final", "signal" => "p.y",
                "target" => 2, "tolerance" => 1.5)])
    r = findlimits(lag(), e, "p.K", [0, 5])
    q = only(r["parts"])
    record(
        "V12", "largest gain with a peak below 3, relative to 3/y(5)", abs(q["to"] * y5 /
                                                                           3 - 1), 1e-4)
    record("V12", "smallest gain with an end above 0.5", abs(q["from"] * y5 / 0.5 - 1), 1e-4)
    @test r["status"] == "found" && q["above"]["checks"][1]["id"] == "top" &&
          q["below"]["checks"][1]["id"] == "end" && occursin("top fails", r["message"]) &&
          r["evaluations"] < 100
    good(k) = verify(OS.withparams(lag(), Dict("p.K" => k)), e)["status"] == "passed"
    @test good(q["to"]) && good(q["from"]) && !good(1.0002q["to"]) &&
          !good(0.9998q["from"]) && OS.paramat(lag(), "p.K") == 1
    r = findlimits(lag(), e, "p.K", [0.01, 5])
    @test abs(only(r["parts"])["to"] * y5 / 3 - 1) < 1e-4                 # the same limit when searched by factors
    @test findlimits(lag(), e, "p.K", [0.5, 1.2])["status"] == "all-pass" &&
          findlimits(lag(), e, "p.K", [2, 5])["status"] == "none-pass" &&
          occursin("closest is 2.0", findlimits(lag(), e, "p.K", [2, 5])["message"])
    # L = K / (s (s + 1) (0.2 s + 1)) is stable below K = 6, and a scenario with a slower lag lowers the limit: 1 + 1/T = 3
    m = Model("third")
    add_block!(m, "r", "control.step")
    add_block!(m, "e", "control.sum")
    add_block!(m, "g", "control.gain"; K = 1)
    add_block!(m, "i", "control.integrator")
    add_block!(m, "a", "control.first_order")
    add_block!(m, "b", "control.first_order"; tau = 0.2)
    foreach(w -> connect!(m, w),
        ("r.y" => "e.u1", "b.y" => "e.u2", "e.y" => "g.u",
            "g.y" => "i.u", "i.y" => "a.u", "a.y" => "b.u"))
    experiment!(m; tStop = 2)
    s = Dict{String, Any}("checks" => [Dict("id" => "s", "kind" => "stable")])
    record("V12", "stability limit of a third-order loop against 6",
        abs(only(findlimits(m, s, "g.K", [1, 15])["parts"])["to"] - 6), 1e-3)
    s["scenarios"] = [
        Dict("id" => "fast"), Dict("id" => "slow", "set" => Dict("b.tau" => 0.5))]
    r = findlimits(m, s, "g.K", [1, 15])
    record(
        "V12", "the same with a slower lag as a scenario against 3", abs(only(r["parts"])["to"] -
                                                                         3), 1e-3)
    @test only(r["parts"])["above"]["checks"][1]["scenario"] == "slow"
    # sin(9K) ≤ 1/2 holds in several parts of [0, 1]: K ≤ π/54, 5π/54 ≤ K ≤ 13π/54
    k = Model("parts")
    add_block!(k, "u", "control.constant"; value = 1)
    add_block!(k, "g", "control.gain"; K = 0.5)
    add_block!(k, "f", "control.gain")
    connect!(k, "u.y" => "g.u")
    connect!(k, "g.y" => "f.u")
    experiment!(k; tStop = 1)
    r = findlimits(k,
        Dict("checks" =>
            [Dict("kind" => "maximum", "signal" => "sin(9*g.y)", "limit" => 0.5)]),
        "g.K",
        [0, 0.8])
    ends = [x for p in r["parts"] for x in (p["from"], p["to"])]
    @test length(ends) == 4 && any(contains("not one range"), r["notes"])
    record("V12", "ends of the parts against π/54, 5π/54 and 13π/54",
        maximum(abs, ends .- [0, pi / 54, 5pi / 54, 13pi / 54]), 3e-5)
    # whole numbers: a delay of n samples
    d = Model("delay")
    add_block!(d, "r", "control.step"; time = 1)
    add_block!(d, "z", "control.discrete_delay"; Ts = 0.1, n = 3)
    connect!(d, "r.y" => "z.u")
    experiment!(d; tStop = 4)
    r = findlimits(d,
        Dict("checks" =>
            [Dict("kind" => "reach", "signal" => "z.y", "limit" => 0.5, "to" => 2.05)]),
        "z.n",
        [1, 40])
    @test only(r["parts"])["to"] == 10 && only(r["parts"])["above"]["value"] == 11
    # requests that would search in vain
    for (x, w) in (Dict("vary" => Dict("p.K" => Dict("relative" => 0.1))) => "variations",
        Dict("scenarios" => [Dict("id" => "a", "set" => Dict("p.K" => 2))]) => "no effect")
        @test occursin(w, refusal(() -> findlimits(lag(), merge(e, x), "p.K", [0, 5]))) &&
              occursin(w, refusal(() -> sweep(lag(), merge(e, x), Dict("p.K" =>
                  [1, 2])))) &&
              occursin(w, refusal(() -> tune(lag(), merge(e, x, Dict("tunable" =>
                  Dict("p.K" => [1, 2]))))))
    end
    @test occursin("lowest", refusal(() -> findlimits(lag(), e, "p.K", [5, 0]))) &&
          occursin("checks", refusal(() -> findlimits(lag(), Dict(), "p.K", [0, 5]))) &&
          occursin("Did you mean tau", refusal(() -> findlimits(lag(), e, "p.tua", [0, 5])))
    # the network of the second agent study: the largest power of the charger. An independent program gave 14.61 kW.
    net = loadmodel(joinpath(
        @__DIR__, "..", "docs", "studies", "agents2", "given", "od", "network.od.json"))
    A(id, type; kw...) = Dict{String, Any}("op" => "add_block", "id" => id, "type" => type,
        "params" => Dict{String, Any}(String(k) => v for (k, v) in kw))
    W(a, b) = Dict{String, Any}("op" => "connect", "from" => a, "to" => b)
    c = applyedits(net,
        [A("bus6", "electrical.capacitor"; C = 680e-6, x0 = 380.0),
            A("cable5R", "electrical.resistor"; R = 0.04),
            A("cable5L", "electrical.inductor"; L = 160e-6),
            A("load6_P", "control.step"; time = 0.25, initial = 0.0, final = 10e3),
            A("load6_i", "control.expression"; expr = "u1/u2", n = 2),
            A("load6", "electrical.current_source"),
            W("bus5.p", "cable5R.p"), W("cable5R.n", "cable5L.p"), W("cable5L.n", "bus6.p"), W(
                "bus6.n", "gnd.p"),
            W("load6_P.y", "load6_i.u1"), W("bus6.v", "load6_i.u2"),
            W("load6_i.y", "load6.u"), W("load6.n", "bus6.p"), W("load6.p", "gnd.p")])
    p(k) = OS.paramat(c, k)
    buses = ["bus$i" for i in 1:6]
    demands = [[Dict("id" => "range_$b", "kind" => "between", "signal" => "$b.v",
                    "lower" => 345, "upper" => 400, "from" => 0.05) for b in buses];
               [Dict("id" => "steady_$b", "kind" => "variation",
                    "signal" => "$b.v", "limit" => 0.5, "from" => 0.38) for b in buses];
               Dict("id" => "cable4", "kind" => "magnitude",
                   "signal" => "cable4L.i", "limit" => 100, "from" => 0.05)]
    cases = [Dict("id" => "nominal"),
        Dict("id" => "inductance", "set" =>
            Dict("cable$(i)L.L" => 1.5p("cable$(i)L.L") for i in 1:5)),
        Dict("id" => "capacitance", "set" => Dict("$b.C" => 0.8p("$b.C") for b in buses)),
        Dict("id" => "low",
            "set" => Dict(k => p(k) - 8 for s in ("battery", "rectifier")
            for k in ("$(s)_V0.value", "$(s)_E.x0")))]
    r = findlimits(c, Dict("checks" => demands, "scenarios" => cases),
        "load6_P.final", [5e3, 30e3]; points = 9)
    record("V12", "charger of the agent study: largest power against 14.61 kW",
        abs(only(r["parts"])["to"] / 1e3 - 14.61), 0.01)
end

@testset "V13 values at the times of the readings" begin
    ts = [0.0, 0.013, 0.5, 0.99999, 1.0, 1.7, 3.1415, 5.0]
    m = Model("late")
    add_block!(m, "u", "control.step"; time = 1, final = 2.0)
    add_block!(m, "p", "control.first_order"; K = 1.5, tau = 0.7)
    add_block!(m, "h", "control.zoh"; Ts = 0.5)
    connect!(m, "u.y" => "p.u")
    connect!(m, "p.y" => "h.u")
    experiment!(m; tStop = 5)
    r = Base.invokelatest(simulate, compile(m); at = ts, keep = ["p.y", "u.y", "h.y"])
    y(t) = t < 1 ? 0.0 : 3(1 - exp(-(t - 1) / 0.7))
    @test r.t == ts && r["u.y"] == [0, 0, 0, 0, 2, 2, 2, 2]                                  # at a jump the value after it
    record(
        "V13", "irregular times against the exact response", maximum(abs, r["p.y"] .-
                                                                          y.(ts)), 1e-7)
    record("V13", "a sampled signal, at and between its samples",
        maximum(abs, r["h.y"] .- y.(floor.(2 .* ts) ./ 2)), 1e-7)
    q = Base.invokelatest(simulate, compile(m); at = ts, keep = ["u.y", "h.y"])
    @test q["u.y"] == r["u.y"] && q["h.y"] == r["h.y"]        # all signals or some, in any order
    @test simulate(m; reltol = 1e-8).data == simulate(m).data                                  # an ordinary run is as before
end

const TT = collect(0:0.05:5)
answer(K, τ) = 2K .* (1 .- exp.(-TT ./ τ))
function csvof(cols; head)
    join([head; [join((TT[k], (c[k] for c in cols)...), ",") for k in eachindex(TT)]], "\n")
end

"The same problem solved another way: the best K for each τ in closed form, and the best τ by golden section. Returns K, τ and their standard deviations."
function byhand(d, σ)
    g(τ) = 2 .* (1 .- exp.(-TT ./ τ))
    K(τ) = dot(g(τ), d) / dot(g(τ), g(τ))
    S(τ) = sum(abs2, d .- K(τ) .* g(τ))
    a, b = 0.2, 2.0
    φ = (sqrt(5) - 1) / 2
    for _ in 1:90
        c, q = b - φ * (b - a), a + φ * (b - a)
        S(c) < S(q) ? (b = q) : (a = c)
    end
    τ = (a + b) / 2
    k = K(τ)
    J = [g(τ) (-2k .* TT ./ τ^2 .* exp.(-TT ./ τ))]
    return k, τ, σ .* sqrt.(diag(inv(J' * J)))...
end

@testset "V14 fitting against an independent solution" begin
    wide = Dict("p.K" => [0.05, 20], "p.tau" => [0.05, 20])
    r = fitdata(lag(), csvof([answer(1.7, 0.6)]; head = "time [s],p.y"), wide)
    record("V14", "exact data give back K = 1.7", abs(r["set"]["p.K"] - 1.7), 1e-6)
    record("V14", "exact data give back τ = 0.6 s", abs(r["set"]["p.tau"] - 0.6), 1e-6)
    @test r["status"] == "fitted"
    d = answer(1.7, 0.6) .+ 0.05 .* randn(Xoshiro(1), length(TT))
    k, τ, sk, sτ = byhand(d, 0.05)
    r = fitdata(lag(), csvof([d]; head = "time,out"), wide;
        signals = Dict("out" => "p.y"), noise = Dict("out" => 0.05))
    record("V14", "noisy data: K against the separate solution", abs(r["set"]["p.K"] - k), 1e-6)
    record("V14", "noisy data: τ against the separate solution", abs(r["set"]["p.tau"] - τ), 1e-6)
    record("V14", "half width of the interval of K, relative",
        abs(r["uncertainty"]["p.K"] / 1.959964sk - 1), 1e-3)
    record("V14", "half width of the interval of τ, relative",
        abs(r["uncertainty"]["p.tau"] / 1.959964sτ - 1), 1e-3)
    @test r["status"] == "fitted" && OS.paramat(lag(), "p.K") == 1 &&
          Set(q["param"] for q in r["edits"]) == Set(["p.K", "p.tau"])
    @test r == merge(
        fitdata(lag(), csvof([d]; head = "time,out"), wide;
            signals = Dict("out" => "p.y"), noise = Dict("out" => 0.05)),
        Dict())                       # repeatable
    # a unit in the head, a formula, a decimal comma, missing readings and a time of day
    rpm = 30 / pi
    mot = loadmodel(joinpath(@__DIR__, "..", "examples", "control", "motor-speed.od.json"))
    setparam!(mot, "motor.J", 0.013)
    q = simulate(mot; tStop = 3)
    setparam!(mot, "motor.J", 0.01)
    keep = [k for k in eachindex(q.t) if k == length(q.t) || q.t[k + 1] > q.t[k]]
    comma(x) = replace(string(x), '.' => ',')
    text = "# a comment\ntime;speed [rpm];power\n" * join(
        (string(comma(q.t[k]), ";", k % 7 == 0 ? "" : comma(q["motor.w"][k] * rpm),
             ";", comma(q["motor.i"][k] * q["pi.u"][k])) for k in keep),
        "\r\n")
    r = fitdata(mot, text, Dict("motor.J" => [0.002, 0.1]);
        signals = Dict("speed" => "motor.w", "power" => "motor.i*pi.u"))
    record("V14", "inertia of a motor from speed in rpm and power, relative",
        abs(r["set"]["motor.J"] / 0.013 - 1), 1e-5)
    @test any(contains("missing"), r["notes"])
    @test OS.readrecording("t,a\n07:45,1\n08:00,2\n").t == [0, 900] &&
          OS.readrecording("t [ms]\ta\n0\t1\n20\t2\n").t == [0, 0.02] &&
          OS.readrecording("t,\"a, b [V]\",x[2]\n0,1,2\n1,1,2\n").names == ["a, b", "x[2]"]
    r = OS.readrecording("t,a\n0,1\n1,1\n1,5\n2,5\n")
    @test r.t == [0, 1, 2] && r.cols[1] == [1, 5, 5] && occursin("repeated", r.notes[1])
end

"Fit `n` noisy copies of one response, with the noise stated and without. Counts the intervals with the truth in them and the fits that doubt the model."
function claims(n)
    hits, called, m, guard = zeros(Int, 2), zeros(Int, 2), lag(; K = 1.5, tau = 0.7),
    ReentrantLock()
    OS.overthreads(n) do i
        text = csvof([answer(1.7, 0.6) .+ 0.05 .* randn(Xoshiro(100 + i), length(TT))]; head = "time,p.y")
        for (j, noise) in enumerate((Dict("p.y" => 0.05), Dict{String, Any}()))
            q = fitdata(m, text, Dict("p.K" => [0.3, 5], "p.tau" => [0.1, 3]); noise)
            lock(guard) do
                hits[j] += (abs(q["set"]["p.K"] - 1.7) <= q["uncertainty"]["p.K"]) +
                           (abs(q["set"]["p.tau"] - 0.6) <= q["uncertainty"]["p.tau"])
                called[j] += q["status"] != "fitted"
            end
        end
    end
    return hits, called
end

@testset "V15 what a fit claims is true" begin
    # the 95 % interval contains the truth in about 95 % of many repetitions, and a right model is not called wrong
    n = 200
    hits, called = claims(n)
    @test (hits, called) == claims(n)                                                        # the same seeds, the same answers, on any number of threads
    println("      truth inside the 95 % interval in $(hits[1]) (noise known) and $(hits[2]) (estimated) of $(2n) cases; right model doubted in $(called[1]) and $(called[2]) of $n")
    # 380 expected; the two parameters of one fit are correlated, so allow four standard deviations of 200 independent pairs
    record("V15", "known noise: share of intervals with the truth against 0.95",
        abs(hits[1] / 2n - 0.95), 0.045)
    record("V15", "estimated noise: share of intervals with the truth against 0.95",
        abs(hits[2] / 2n - 0.95), 0.045)
    record("V15", "share of right models called wrong", maximum(called) / n, 0.02)
    # a wrong model is noticed, with and without the noise stated: two lags fitted with one
    two = Model("two")
    add_block!(two, "u", "control.step"; final = 2.0)
    add_block!(two, "q", "control.first_order"; tau = 0.3)
    add_block!(two, "p", "control.first_order"; K = 1.7, tau = 0.6)
    connect!(two, "u.y" => "q.u")
    connect!(two, "q.y" => "p.u")
    experiment!(two; tStop = 5)
    d = Base.invokelatest(simulate, compile(two); at = TT, keep = ["p.y"])["p.y"] .+
        0.03 .* randn(Xoshiro(3), length(TT))
    wide = Dict("p.K" => [0.05, 20], "p.tau" => [0.05, 20])
    a, b = fitdata(lag(), csvof([d]; head = "time,p.y"), wide; noise = Dict("p.y" => 0.03)),
    fitdata(lag(), csvof([d]; head = "time,p.y"), wide)
    @test a["status"] == b["status"] == "unexplained" &&
          occursin("its noise is", a["message"]) &&
          occursin("follows a pattern", b["message"])
    @test fitdata(two, csvof([d]; head = "time,p.y"), merge(wide, Dict("q.tau" =>
        [0.01, 5])))["status"] == "fitted"
    # what the data cannot tell apart, and what they do not show at all
    d = answer(1.7, 0.6) .+ 0.05 .* randn(Xoshiro(1), length(TT))
    text = csvof([d]; head = "time,p.y")
    r = fitdata(lag(), text, ["p.K", "p.tau", "u.final"])
    @test r["status"] == "undetermined" && r["uncertainty"]["p.K"] === nothing &&
          r["uncertainty"]["u.final"] === nothing && r["uncertainty"]["p.tau"] < 0.02 &&
          any(contains("p.K and u.final together"), r["notes"])
    x = lag()
    add_block!(x, "idle", "control.gain"; K = 3)
    connect!(x, "p.y" => "idle.u")
    r = fitdata(x, text, ["p.K", "p.tau", "idle.K"])
    @test r["status"] == "undetermined" &&
          any(contains("idle.K has no influence"), r["notes"])
    r = fitdata(lag(), text, ["p.K", "u.final"]; each = true)
    @test r["status"] == "undetermined" && occursin("cannot tell it from", r["message"])
    r = fitdata(x, text, ["idle.K"]; each = true)
    @test r["status"] == "undetermined" &&
          occursin("do not determine its value", r["message"])
    # a column of zeros does not drown the others
    r = fitdata(lag(), csvof([d, zeros(length(TT))]; head = "time,p.y,z"),
        Dict("p.K" => [0.1, 10], "p.tau" => [0.1, 10]);
        signals = Dict("p.y" => "p.y", "z" => "p.y*1e-9"))
    @test abs(r["set"]["p.K"] - byhand(d, 0.05)[1]) < 1e-3
    r = fitdata(lag(), text, Dict("p.K" => [2.0, 5.0], "p.tau" => [0.1, 3]))
    @test any(contains("p.K ended at the edge"), r["notes"])
    # the measurement of the second agent study: which of 21 components has changed? Capacitor 4, by the factor 0.62
    net = loadmodel(joinpath(
        @__DIR__, "..", "docs", "studies", "agents2", "given", "od", "network.od.json"))
    data = read(
        joinpath(
            @__DIR__, "..", "docs", "studies", "agents2", "given", "measured.csv"), String)
    all_ = [["bus$i.C" for i in 1:5]; ["cable$i$k" for i in 1:4 for k in ("R.R", "L.L")];
            [s * k for s in ("rectifier", "battery")
             for k in ("_Rd.K", "_E.tau", "_Rs.R", "_Ls.L")]]
    r = fitdata(net,
        data,
        all_;
        each = true,
        signals = Dict("v_bus1" => "bus1.v", "v_bus2" => "bus2.v",
            "v_bus5" => "bus5.v", "i_rectifier" => "rectifier_Ls.i"),
        noise = Dict("v_bus1" => 0.05, "v_bus2" => 0.05, "v_bus5" => 0.05, "i_rectifier" =>
            0.2))
    @test r["status"] == "fitted" && r["ranking"][1]["parameter"] == "bus4.C" &&
          !r["ranking"][2]["explained"] && r["ranking"][2]["behind"] > 1000 &&
          length(r["ranking"]) == 21
    record("V15", "changed component: distance to the truth in half intervals",
        abs(r["set"]["bus4.C"] - 0.62 * 1.5e-3) / r["uncertainty"]["bus4.C"], 1.6)
end

@testset "V16 data and requests that cannot be used are refused" begin
    m = lag()
    ok = csvof([answer(1.7, 0.6)]; head = "time,p.y")
    wide = Dict("p.K" => [0.1, 10])
    for (text, w) in (
        "" => "at least two lines", "1,2\n3,4\n5,6" => "must name the columns",
        "t,a\n0,1\n1" => "fields", "t,a\n0,1\n1,x" => "not a number",
        "t,a\n1,1\n0,1" => "must increase", "t,a,a\n0,1,1\n1,1,1" => "same name",
        "t [V],a\n0,1\n1,1" => "no unit of time", "t\n0\n1" => "several columns",
        "t,a\nx,1\ny,1" => "not a time", "t,a\n1,1\n1,2" => "two different times")
        @test occursin(w, refusal(() -> OS.readrecording(text)))
    end
    for (f, w) in ((() -> fitdata(m, ok, Dict("p.K" => [1, 0]))) => "lowest",
        (() -> fitdata(m, ok, Dict())) => "at least one",
        (() -> fitdata(m, ok, Dict("p.Q" => [0, 1]))) => "no parameter",
        (() -> fitdata(m, ok, wide; signals = Dict("zz" => "p.y"))) => "no column",
        (() -> fitdata(m, replace(ok, "p.y" => "speed"), wide)) => "named like a signal",
        (() -> fitdata(m, ok, wide; signals = Dict("p.y" => "p.z"))) => "no signal", (() -> fitdata(
        m, ok, wide; noise = Dict("p.y" => 0))) => "positive",
        (() -> fitdata(m, ok, wide; noise = Dict("q" => 1))) => "not among",
        (() -> fitdata(m, "t,p.y\n-1,0\n1,1", wide)) => "before the run",
        (() -> fitdata(m, "t,p.y\n0,0\n1,", wide)) => "fewer than two readings",
        (() -> fitdata(m, ok, ["u.initial"])) => "is 0", (() -> fitdata(
        m, Dict("t" => [0, 1], "columns" => Dict("p.y" => [1])),
        wide)) => "as many values",
        (() -> fitdata(m, ok, wide; settings = Dict("mode" => "dispatch"))) => "dynamic level",
        (() -> fitdata(m, "t,p.y\n0,0\n1,1", Dict("p.K" => [0, 1], "p.tau" =>
        [0.1, 1]))) => "only 2 readings",
        (() -> fitdata(
        loadmodel(joinpath(
            @__DIR__, "..", "examples", "control", "motor-speed.od.json")),
        "t,s [V]\n0,0\n1,1\n2,2",
        Dict("motor.J" => [0.001, 0.1]);
        signals = Dict("s" => "motor.w"))) => "is in V")
        @test occursin(w, refusal(f))
    end
    r = fitdata(m, ok, Dict("p.tau" => [-5, -1]))
    @test r["status"] == "no-run" && occursin("must be at least", r["message"]) &&
          isempty(r["edits"])
    c = Threads.Atomic{Bool}(true)
    @test fitdata(m, ok, wide; cancel = c)["status"] == "cancelled" &&
          findlimits(
        m, Dict("checks" => [Dict("kind" => "stable")]), "p.K", [1, 2]; cancel = c)["status"] ==
          "cancelled"
end

@testset "A11 limits and fits from the command line, for agents and for the editor" begin
    dir = mktempdir()
    savemodel(joinpath(dir, "m.od.json"), lag())
    savemodel(joinpath(dir, "other.od.json"), lag(; K = 1.7, tau = 0.6))
    open(
        io -> write(io, csvof([answer(1.7, 0.6) .+ 0.05 .* randn(Xoshiro(1), length(TT))]; head = "time,out")),
        joinpath(dir, "d.csv"),
        "w")
    write(joinpath(dir, "e.json"),
        JSON.json(Dict("checks" =>
            [Dict("id" => "top", "kind" => "maximum", "signal" => "p.y", "limit" => 3)])))
    run_(a...) = cd(dir) do ;
        o, e = IOBuffer(), IOBuffer()
        c = OS.main(collect(String, a); out = o, err = e)
        (c, String(take!(o)), String(take!(e)))
    end
    c, o, _ = run_("limits", "m", "e.json", "--over", "p.K=0,5")
    @test c == 0 && occursin("to 1.5101", o)
    @test run_("limits", "m", "e.json", "--over", "p.K=2,5")[1] == 3 &&
          run_("limits", "m", "--over", "p.K=0,5")[1] == 1 &&
          run_("limits", "m", "e.json", "--over", "p.K=0,5", "--over", "p.tau=1,2")[1] == 1
    c, o, _ = run_("fit", "m", "d.csv", "--free", "p.K,p.tau", "--match",
        "out=p.y", "--noise", "out=0.05", "--json")
    d = JSON.parse(o)
    @test c == 0 && d["result"]["status"] == "fitted" &&
          abs(d["result"]["set"]["p.K"] - 1.7) < 0.02 && !haskey(d["result"], "traces")
    @test run_("fit", "m", "d.csv", "--range", "p.K=0.1,10", "--match", "out=p.y")[1] ==
          3 &&
          run_("fit", "m", "d.csv", "--free", "p.K,u.final",
              "--match", "out=p.y", "--each")[1] == 4 &&
          run_("fit", "m", "d.csv", "--match", "out=p.y")[1] == 2 &&
          run_("fit", "m", "nope.csv", "--free", "p.K")[1] == 1
    # what one run writes, another can be fitted to without naming anything; the step at 0 repeats a time
    @test run_("run", "other", "--csv", "own.csv", "--quiet")[1] == 0
    c, o, _ = run_(
        "fit", "m", "own.csv", "--range", "p.K=0.1,10", "--range", "p.tau=0.1,10", "--json")
    @test c == 0 && abs(JSON.parse(o)["result"]["set"]["p.tau"] - 0.6) < 1e-6
    s = OS.Service(dir)
    before = read(joinpath(dir, "m.od.json"))
    ok, r = OS.calltool(s, "fit", Dict("model" => "m", "data" => "../d.csv", "parameters" =>
        ["p.K"]))
    @test !ok && r["code"] == "outside-workspace"
    ok, r = OS.calltool(s,
        "fit",
        Dict("model" => "m",
            "data" => Dict("t" => TT, "columns" => Dict("p.y" => answer(1.7, 0.6))),
            "parameters" => ["p.K", "p.tau"]))
    @test ok &&
          OS.calltool(s, "edit_model", Dict("model" => "m", "edits" => r["edits"], "dry_run" =>
        true))[1]
    ok, r = OS.calltool(s, "find_limits",
        Dict("model" => "m", "experiment" => "e.json", "over" => Dict("p.K" => [0, 5])))
    @test ok && r["parts"][1]["to"] == 1.5101 &&
          JSON.parse(OS.mcpjson(r))["status"] == "found"
    ok, r = OS.calltool(s, "simulate", Dict("model" => "m", "settings" =>
        Dict("tstop" => 3)))
    @test !ok && r["code"] == "bad-setting"
    @test read(joinpath(dir, "m.od.json")) == before &&
          occursin("find_limits", OS.guidetext("search"))
    M = OS.Worker.METHODS
    q = Dict{String, Any}("model" => OS.todict(lag()))
    OS.Worker.REALOUT[] = devnull
    @test M["recording"](Dict("text" => "t,a [V],b\n0,1,\n1,2,3\n")) == Dict("from" => 0,
        "to" => 1,
        "columns" => [Dict("name" => "a", "unit" => "V", "points" => 2),
            Dict("name" => "b", "unit" => "", "points" => 1)])
    r = M["fit"](merge(q,
        Dict("data" => read(joinpath(dir, "d.csv"), String),
            "ranges" => Dict("p.K" => [0.1, 10], "p.tau" => [0.1, 10]),
            "signals" => Dict("out" => "p.y"), "noise" => Dict())))
    t = only(r["traces"])
    @test length(t["t"]) == length(t["measured"]) == length(t["before"]) ==
          length(t["after"]) == length(TT)
    r = M["limits"](merge(q,
        Dict("experiment" => JSON.parsefile(joinpath(dir, "e.json")), "parameter" => "p.K", "range" =>
            [0, 5])))
    @test r["parts"][1]["to"] == 1.5101
end
