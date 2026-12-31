# Parts with a law of their own, against exact solutions, and in random circuits against their law.

const HEAT_VOLTAGE = 1.380649e-23 / 1.602176634e-19 * 300.15
junction(v, s) = (e = exp(v / HEAT_VOLTAGE); (1e-14 * (e - 1), 1e-14 / HEAT_VOLTAGE * e))
steep(v, s) = (g = 1e-3 / 30 * (abs(v) / 30)^29; (g * v, 30g))
kinked(v, s) = v > 5 ? (100(v - 5), 100.0) : v < -5 ? (100(v + 5), 100.0) : (0v, 0.0)
sunny(v, s) = ((i, g) = junction(v, s); (i - 3.0, g))               # gives current without any voltage
signalled(i, s) = (s[1] * i, s[1] + 0i)
"The zero of a rising function."
function zero_of(f, lo, hi)
    for _ in 1:300
        m = (lo + hi) / 2
        f(m) > 0 ? (hi = m) : (lo = m)
    end
    return (lo + hi) / 2
end

@testset "one part with a law" begin
    # A diode behind a resistor, over ten powers of ten of the current
    c = Network([source("V", 1, 0; input = 1), resistor("R", 1, 2, 100.0),
        law("D", 2, 0, junction; usual = 10.0)])
    x, z, off = initialstates(c), initialmemory(c), 0.0
    for V in (0.3, 0.7, 5.0, 100.0, 1e4)
        v, i = branch(c, 3, x, z, [V])
        exact = zero_of(v -> v + 100 * junction(v, ())[1] - V, 0.0, min(V, 1.5))
        off = max(off, abs(v / exact - 1), abs(i / junction(exact, ())[1] - 1))
    end
    # The smallest current is known no better than the rounding of the 3 mA that the voltage could
    # drive, and the largest one no better than 38 times the voltage of the diode.
    record("E38", "diode behind a resistor, 1 nA to 100 A", off, 1e-8)
    # A coil through a resistor that a signal sets: i = I·exp(-∫R/L)
    c = Circuit()
    place!(c, "coil", Inductor(0.1, 3.0))
    place!(c, "load", VariableResistor())
    join!(c, "coil.b", "load.p")
    ground!(c, "coil.a", "load.n")
    r = simulate(["b" => CircuitBlock(c; outputs = "coil.current")], [], 0.05;
        inputs = ["b.load_resistance" => t -> 5 + 4sin(300t)], maxstep = 1e-3, reltol = 1e-11)
    area = 5 * 0.05 + 4 * (1 - cos(300 * 0.05)) / 300
    record("E38", "coil in a resistor that a signal sets",
        abs(last(r, "b.coil_current") / (3exp(-area / 0.1)) - 1), 1e-8)
    record("E38", "  energy balance", r.energy["b"], 1e-8)
    # A varistor takes over the current of a coil that a switch interrupts. With v = V (i/I)^(1/α)
    # the current to the power 1 - 1/α falls in a straight line.
    V, I0, a, L, I1 = 200.0, 1e-3, 25.0, 0.02, 4.0
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "valve", IdealSwitch())
    place!(c, "coil", Inductor(L, I1))
    place!(c, "arrester", Varistor(V, I0, a))
    join!(c, "supply.p", "valve.a")
    join!(c, "valve.b", "coil.a", "arrester.p")
    ground!(c, "supply.n", "coil.b", "arrester.n")
    b = CircuitBlock(c; outputs = ("coil.current", "arrester.voltage"))
    r = simulate(["b" => b], [], 2e-4;
        inputs = ["b.supply_voltage" => t -> 0.0, "b.valve_gate" => t -> 0.0], reltol = 1e-12)
    q = 1 - 1 / a
    exact = (I1^q - q * V / L / I0^(1 / a) * 2e-4)^(1 / q)
    record(
        "E38", "coil discharged by a varistor", abs(last(r, "b.coil_current") / exact -
                                                    1), 1e-7)
    record("E38", "  energy balance", r.energy["b"], 1e-8)
    # A potentiometer at every place, also at both ends
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "track", Potentiometer(1e3, 0.0))
    place!(c, "load", Resistor(500.0))
    join!(c, "supply.p", "track.a")
    join!(c, "track.wiper", "load.p")
    ground!(c, "supply.n", "track.b", "load.n")
    b = CircuitBlock(c; outputs = "load.voltage")
    y, x, z = (fill(0.0),), EB.initial_continuous(b), [0.0]
    off = maximum((0.0, 1e-9, 0.25, 0.5, 1.0)) do s
        EB.outputs!(y, b, x, z, (fill(10.0), fill(s)), 1.0)
        below = s == 1 ? 0.0 : 1 / (1 / 500 + 1 / (1e3 * (1 - s)))
        exact = s == 0 ? 10.0 : 10 * below / (below + 1e3s)
        return abs(y[1][] - exact)
    end
    record("E38", "potentiometer with a load, V", off, 1e-11)
end

@testset "a lamp gets warm" begin
    V, P, T1, T0, C = 12.0, 21.0, 2700.0, 293.15, 2e-3
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "lamp", IncandescentLamp(V, P, T1, T0, C, 1.2))
    join!(c, "supply.p", "lamp.p")
    ground!(c, "supply.n", "lamp.n")
    b = CircuitBlock(c; outputs = ("lamp.current", "lamp.temperature"))
    r = simulate(["b" => b], [], 0.02; inputs = ["b.supply_voltage" => t -> V],
        reltol = 1e-11)
    # the same heat balance alone, in small steps of a classical method
    hot = V^2 / P
    rate(T) = (V^2 / (hot * (T / T1)^1.2) - P * (T^4 - T0^4) / (T1^4 - T0^4)) / C
    T, n = T0, 4000
    for _ in 1:n
        h = 0.02 / n
        k1 = rate(T)
        k2 = rate(T + h / 2 * k1)
        k3 = rate(T + h / 2 * k2)
        T += h / 6 * (k1 + 2k2 + 2k3 + rate(T + h * k3))
    end
    record(
        "E39", "lamp, temperature after 20 ms", abs(last(r, "b.lamp_temperature") / T -
                                                    1), 1e-8)
    record("E39", "  its energy balance", r.energy["b"], 1e-8)
    @test r["b.lamp_current"][1] ≈ P / V * (T1 / T0)^1.2
    r = simulate(["b" => b], [], 1.0; inputs = ["b.supply_voltage" => t -> V])
    @test last(r, "b.lamp_current") ≈ P / V rtol = 1e-6
end

"""
The laws of all parts and Kirchhoff's laws for the values that the network gives. The largest error,
relative to the largest voltage and current.
"""
function wrongness(c, x, z, u)
    w = [branch(c, k, x, z, u) for k in eachindex(c.parts)]
    volts, amps = maximum(abs ∘ first, w), maximum(abs ∘ last, w)
    amps = max(amps, volts *
                     maximum((1 / p.val for p in c.parts if p.kind === :R); init = 0.0))
    nodes, worst = zeros(c.nodes), 0.0
    incidence, over = zeros(0, c.nodes), Float64[]
    flow!(a, b, i) = (a > 0 && (nodes[a] += i); b > 0 && (nodes[b] -= i))
    for (k, p) in enumerate(c.parts)
        v, i = w[k]
        sides = Circuits.twosided(p) ?
                [(p.a, p.b, v, i), (p.c, p.d, Circuits.across(p, v, i)...)] :
                [(p.a, p.b, v, i)]
        for (a, b, v, i) in sides
            flow!(a, b, i)
            incidence = [incidence;
                         [Float64(n == a) - (n == b) for _ in 1:1, n in 1:c.nodes]]
            push!(over, v)
        end
        p.kind === :R && (worst = max(worst, abs(v - p.val * i) / volts))
        haslaw = p.law !== nothing
        haslaw || continue
        s = u[p.law.signals]
        if p.kind !== :N
            q = Tuple(w[m][quantity === :v ? 1 : 2] for (m, quantity) in p.law.reads)
            value = p.law.f(q, s)[1]
            worst = max(worst,
                p.kind === :FV ? abs(v - value) / max(volts, abs(value)) :
                abs(i - value) / max(amps, abs(value)))
        elseif p.law.over === :current
            worst = max(worst, abs(v - p.law.f(i, s)[1]) / volts)
        else
            # the law gives a current for a voltage within rounding
            low, high = p.law.f(v - 1e-11volts, s)[1], p.law.f(v + 1e-11volts, s)[1]
            worst = max(worst, max(low - i, i - high, 0.0) / amps)
        end
    end
    return max(worst, maximum(abs, nodes) / amps,
        maximum(abs, incidence * (incidence \ over) - over) / volts)
end

"Why the laws have no answer in the position q for the states x."
function refused(c, q, x, u)
    f = Circuits.Feed(c, u)
    Circuits.feed!(f, c, q.joint, x) && error("there is an answer")
    return Circuits.unanswered(c, f)
end

"A random circuit in which some parts have laws. The last input is the signal of all that need one."
function lawful(seed; nudge = 0)
    q = randomcase(seed; thyristors = true, twosided = isodd(seed), nudge)
    rng, ps = Xoshiro(seed + 10^6), copy(q.circuit.parts)
    n, signal = q.circuit.nodes, q.circuit.inputs + 1
    for k in 1:rand(rng, 1:6)
        a = rand(rng, 0:n)
        b, usual = rand(rng, setdiff(0:n, a)), 10.0^rand(rng, -1:2)
        f = rand(rng, (junction, junction, steep, kinked, sunny, signalled))
        over = f === signalled ? :current : :voltage
        # Straight across a source, a junction would need a current without limit.
        push!(ps, resistor("Beside$k", a, n + k, 10.0^(2rand(rng) - 2)),
            law("Law$k", n + k, b, f; usual, over,
                signals = f === signalled ? [signal] : Int[]))
        # and a coil that drives its current into a part that blocks needs another way
        rand(rng, Bool) && push!(ps, resistor("Leak$k", a, b, 1e4))
    end
    return Network(ps; steady = findall(q.circuit.steady)), rng
end

"Random circuits with laws, each with its last digits: `(seed, nudge)`. What became of them, and the largest error."
function lawcampaign(cases)
    seen, worst, bad, lk = Dict{Symbol, Int}(), 0.0, String[], ReentrantLock()
    Threads.@threads :dynamic for (seed, nudge) in cases
        outcome, off = :solved, 0.0
        try
            c, rng = lawful(seed; nudge)
            x, z = initialstates(c), initialmemory(c)
            for _ in 1:4
                gates = rand(rng, Bool, ngates(c))
                u = [100randn(rng, ninputs(c) - 1); 10.0^(8rand(rng) - 4)]
                commutate!(x, z, c, u, gates)
                off = max(off, wrongness(c, x, z, u))
                # states that something has changed, with the coils that a position leaves free
                q = Circuits.position(c, z)
                x = q.P * [k === :C ? 50randn(rng) : 5randn(rng)
                     for k in (c.parts[j].kind for j in c.stores)]
                w = wrongness(c, x, z, u)
                if isnan(w)          # no answer: then an event at the same instant has to say why
                    e = refusal(() -> throw(refused(c, q, x, u)))
                    occursin("does not let the current pass", e.reason) || (w = Inf)
                end
                off = max(off, isnan(w) ? 0.0 : w)
            end
        catch e
            e isa Refusal || rethrow()
            outcome = e.code
            outcome === :law && occursin("does not let the current pass", e.reason) &&
                (outcome = :blocked)
            outcome in (:undecided, :law) &&
                lock(() -> push!(bad, "seed $seed: " * first(sprint(showerror, e), 150)), lk)
        end
        lock(lk) do
            seen[outcome] = get(seen, outcome, 0) + 1
            worst = max(worst, off)
            off > 1e-8 && push!(bad, "seed $seed: laws $off")
        end
    end
    println("      ", join(
        ["$n $k"
         for (k, n) in sort!(collect(seen); by = last, rev = true)], ", "))
    foreach(f -> println("      ! ", f), first(sort!(bad), 10))
    return length(bad), worst
end
@testset "laws in random circuits" begin
    bad, worst = lawcampaign([(seed, 0) for seed in 1:1500])
    record("E40", "1,500 random circuits with laws, not solved or wrong", bad, 0)
    record("E40", "  laws of all parts", worst, 1e-8)
    # In the circuit 938 a coil drives its current into a part that blocks. In every fourth case the
    # refusal named the opposite reason, and only the last digits decided about that.
    bad, worst = lawcampaign([[(seed, seed) for seed in 1:1500]; [(938, k) for k in 1:60]])
    record("E40", "  the same with other last digits, not solved or wrong", bad, 0)
    record("E40", "  laws of all parts", worst, 1e-8)
end

"A number with a derivative, for the functions that laws need."
struct Slope <: Real
    v::Float64
    d::Float64
end
Slope(v::Real) = Slope(v, 0.0)
Base.convert(::Type{Slope}, v::Real) = Slope(Float64(v))
Base.convert(::Type{Slope}, v::Slope) = v
Base.promote_rule(::Type{Slope}, ::Type{<:Real}) = Slope
Base.Float64(a::Slope) = a.v
for (f, d) in ((:+, :(a.d + b.d)), (:-, :(a.d - b.d)), (:*, :(a.v * b.d + a.d * b.v)),
    (:/, :((a.d - a.v / b.v * b.d) / b.v)))
    @eval Base.$f(a::Slope, b::Slope) = Slope($f(a.v, b.v), $d)
end
Base.:-(a::Slope) = Slope(-a.v, -a.d)
Base.exp(a::Slope) = Slope(exp(a.v), exp(a.v) * a.d)
Base.expm1(a::Slope) = Slope(expm1(a.v), exp(a.v) * a.d)
Base.abs(a::Slope) = a.v < 0 ? -a : a
Base.sqrt(a::Slope) = Slope(sqrt(a.v), a.d / 2sqrt(a.v))
Base.:^(a::Slope, n::Integer) = Slope(a.v^n, n * a.v^(n - 1) * a.d)
Base.:^(a::Slope, n::Real) = Slope(a.v^n, n * a.v^(n - 1) * a.d)
Base.:<(a::Slope, b::Slope) = a.v < b.v
Base.:(<=)(a::Slope, b::Slope) = a.v <= b.v
Base.:(==)(a::Slope, b::Slope) = a.v == b.v
Base.isfinite(a::Slope) = isfinite(a.v)
Base.isnan(a::Slope) = isnan(a.v)
Base.zero(::Type{Slope}) = Slope(0.0)
Base.one(::Type{Slope}) = Slope(1.0)
Base.floatmin(::Type{Slope}) = Slope(floatmin())
Base.round(a::Slope) = round(a.v)

@testset "what a law relies on" begin
    # Numbers with derivatives go through all laws. Against differences.
    c = Network([
        source("V", 1, 0; input = 1), resistor("R1", 1, 2, 3.0), capacitor("C", 3, 4, 1e-4),
        resistor("R2", 3, 4, 100.0), resistor("R3", 4, 0, 1e3), law(
            "D1", 2, 3, junction; usual = 10.0),
        law("D2", 0, 3, junction; usual = 10.0), law("D3", 4, 2, junction; usual = 10.0),
        law("D4", 4, 0, junction; usual = 10.0),
        law("P", 3, 4, signalled; over = :current, signals = [2]), inductor("L", 2, 0, 0.1)])
    x, z, u = [15.0, 0.4], initialmemory(c), [20.0, 30.0]
    rates(x, u) = derivatives!(similar(x, promote_type(eltype(x), eltype(u))), c, x, z, u)
    off = 0.0
    for j in 1:4
        w = [x; u]
        s = [Slope(w[k], Float64(k == j)) for k in 1:4]
        found = [q.d for q in rates(s[1:2], s[3:4])]
        h = 1e-4 * w[j]
        near(t) = (y = copy(w); y[j] += t * h; rates(y[1:2], y[3:4]))
        difference = (8(near(1) - near(-1)) - (near(2) - near(-2))) / 12h
        off = max(off, maximum(abs, found - difference) / maximum(abs, difference))
    end
    record("E41", "derivatives through laws, against differences", off, 1e-7)
    @test [q.v for q in rates(Slope.(x), Slope.(u))] ≈ rates(x, u) rtol = 1e-12
    # The same question has the same answer, whatever was asked before and in any thread.
    first_ = rates(x, u)
    rates([-300.0, 5.0], [1e4, 1e-3])
    @test rates(x, u) == first_
    @test all(==(first_), fetch.([Threads.@spawn rates(x, u) for _ in 1:8]))
    # States that are no numbers are handed on.
    @test all(isnan, rates([NaN, NaN], u)[1:1])
end

@testset "which outputs depend at once on signals and sources, through laws" begin
    missed = needless = entries = 0
    for seed in 1:150
        c, rng = try
            lawful(seed)
        catch e
            e isa Refusal ? continue : rethrow()
        end
        table, seen = immediate(c), falses(2length(c.parts), ninputs(c))
        for _ in 1:12
            x, z = initialstates(c), initialmemory(c)
            u = [100randn(rng, ninputs(c) - 1); 10.0^(4rand(rng) - 1)]
            try
                commutate!(x, z, c, u, rand(rng, Bool, ngates(c)))
            catch e
                e isa Refusal ? continue : rethrow()
            end
            q = Circuits.position(c, z)
            x = q.P * randn(rng, nstates(c))
            y = branches!(zeros(2length(c.parts)), c, x, z, u)
            size_ = [isodd(i) ? maximum(abs, y[1:2:end]) : maximum(abs, y[2:2:end])
                     for i in eachindex(y)]
            for j in eachindex(u)
                v = copy(u)
                v[j] *= 1.1
                seen[:, j] .|= abs.(branches!(zeros(length(y)), c, x, z, v) - y) .>
                               1e-6 * size_
            end
        end
        missed += count(seen .& .!table)
        needless += count(table .& .!seen)
        entries += length(table)
    end
    println("      $entries entries, $needless count as dependent and did not move in 12 trials")
    record("E41", "dependences through laws that are missing", missed, 0)
end

@testset "what no law can answer is refused" begin
    V, R = source("V", 1, 0; input = 1), resistor("R", 1, 2, 1.0)
    ask(ps, u) = (
        c = Network(ps); commutate!(initialstates(c), initialmemory(c), c, u, Bool[]))
    e = refusal(() -> ask([V, R, law("X", 2, 0, (v, s) -> (-v, -1.0))], [1.0]))
    @test e.code === :law && says(e, "current of X falls", "state")
    e = refusal(() -> ask([V, law("D", 1, 0, junction; usual = 10.0)], [1000.0]))
    @test e.code === :law && says(e, "D conducts so well", "small resistor")
    e = refusal(() -> ask(
        [
            currentsource("I", 0, 1; input = 1), law("D", 0, 1, junction; usual = 10.0)], [2.0]))
    @test e.code === :law && says(e, "D does not let the current pass", "another path")
    # v = 1 + v²: no answer
    e = refusal(() -> ask(
        [V, R, resistor("R2", 2, 0, 1.0),
            voltage_function(
                "F", 3, 0, (q, s) -> (1 + q[1]^2, (2q[1],)); reads = [(4, :v)])],
        [1.0]))
    @test e.code === :law && says(e, "law of F", "act back on itself")
    @test refusal(() -> Network([V, R, law("X", 2, 0)])).code === :value
    # Within a step the rates are no numbers, so a solver tries a shorter one.
    c = Network([V, law("D", 1, 0, junction; usual = 10.0),
        capacitor("C", 2, 0, 1.0), resistor("R", 1, 2, 1.0)])
    @test isnan(branch(c, 2, [0.0], initialmemory(c), [1000.0])[1])
    @test says(refusal(() -> CurveResistor([0.0, 1.0, 2.0], [0.0, 2.0, 1.0])), "falls")
end

@testset "a curve through points" begin
    c = EB.Curve([0.0, 1.0, 2.0, 5.0, 6.0], [0.0, 0.1, 4.0, 4.0, 9.0])
    q = range(-2, 8; length = 5001)
    v, d = first.(c.(q)), last.(c.(q))
    @test all(>=(0), diff(v)) && all(>=(0), d) && EB.rises(c)
    @test first.(c.(c.x)) == c.y && all(==(4.0), first.(c.(2.0:0.1:5.0)))
    h = 1e-6
    record("E41", "slope of a curve against differences",
        maximum(abs(d[k] - (c(t + h)[1] - c(t - h)[1]) / 2h) for (k, t) in enumerate(q)), 1e-4)
    # It comes near a smooth function with the third power of the distance, or better.
    off(n) = (p = range(0, 3; length = n + 1); f = EB.Curve(p, exp.(p));
        maximum(t -> abs(f(t)[1] - exp(t)), range(0.5, 2.5; length = 997)))
    @test off(40) < off(20) / 7
    @test isnan(c(NaN)[1])
end

@testset "a switch that a voltage or a current turns" begin
    # A relaxation oscillator: the capacitor is charged to the upper level and emptied to the lower.
    V, R, C, Rs, on, off = 10.0, 1e3, 1e-6, 50.0, 6.0, 2.0
    for (control, unit) in (("voltage", 1.0), ("current", 1e-6))
        c = Circuit()
        place!(c, "supply", VoltageSource())
        place!(c, "charge", Resistor(R))
        place!(c, "store", Capacitor(C))
        place!(c,
            "valve",
            (control == "voltage" ? VoltageControlledSwitch : CurrentControlledSwitch)(;
                threshold = (on + off) / 2 * unit, hysteresis = (on - off) * unit,
                resistance = Rs))
        join!(c, "supply.p", "charge.p")
        join!(c, "charge.n", "store.p", "valve.p")
        ground!(c, "supply.n", "store.n", "valve.n", "valve.control_n")
        if control == "voltage"
            join!(c, "store.p", "valve.control_p")
        else                                             # 1 MΩ makes a current of the voltage
            place!(c, "sense", Resistor(1e6))
            join!(c, "store.p", "sense.p")
            join!(c, "sense.n", "valve.control_p")
        end
        r = simulate(
            ["b" => CircuitBlock(c; outputs = ("store.voltage", "valve.current"))],
            [], 5e-3;
            inputs = ["b.supply_voltage" => t -> V])
        G = control == "voltage" ? 0.0 : 1e-6
        rise(a, b) = (g = 1 / R + G; end_ = V / R / g; C / g * log((end_ - a) / (end_ - b)))
        fall(a, b) = (
            g = 1 / R + G + 1 / Rs; end_ = V / R / g; C / g * log((end_ - a) / (end_ - b)))
        edges = [rise(0, on)]
        while edges[end] < 5e-3
            push!(edges, edges[end] +
                         (isodd(length(edges)) ? fall(on, off) : rise(off, on)))
        end
        i = r["b.valve_current"]
        found = [r.t[k] for k in 2:length(i) if (i[k] == 0) != (i[k - 1] == 0)]
        @test length(found) == count(<(5e-3), edges) > 8
        record("E41", "switch turned by a $control, error of its edges in seconds",
            maximum(abs, found - edges[1:length(found)]), 1e-9)
    end
end

"A part whose law is wrong in the way that `fault` names."
struct TestLaw <: TerminalBlock
    fault::String
end
EB.about(::Type{TestLaw}) = inside("Law", "A law with a mistake.")
EB.settings(::Type{TestLaw}) = [EB.Setting("fault", :text, "none"; help = "For a test")]
EB.terminals(::TestLaw) = ["p", "n"]
EB.parts(::TestLaw) = [Circuits.law("", 1, 2; usual = 1.0)]
function EB.law(b::TestLaw, k, v, s)
    b.fault == "falls" && return -v, -one(v)
    b.fault == "slope" && return v^3, 2v^2
    b.fault == "number" && return Float64(v)^3, 3.0
    b.fault == "nowhere" && return v > 1e6 ? (v - v) / (v - v) : v, one(v)
    return v^3, 3v^2
end
"Its resistance follows its own voltage at once."
struct TestSelf <: TerminalBlock end
EB.about(::Type{TestSelf}) = inside("Self", "Sets its own resistance.")
EB.settings(::Type{TestSelf}) = EB.Setting[]
EB.terminals(::TestSelf) = ["p", "n"]
EB.parts(::TestSelf) = [Circuits.law("track", 1, 2; over = :current, signals = [2])]
EB.law(::TestSelf, k, i, s) = (s[1] * i, s[1] + 0i)
EB.behaviour(::TestSelf) = TestFollower(1.0)

@testset "check finds mistakes in laws" begin
    EB.publish!(TestLaw)
    said(b) =
        try
            check(b)
            "nothing"
        catch e
            sprint(showerror, e)
        end
    @test said(TestLaw("none")) == "nothing"
    @test occursin("falls near", said(TestLaw("falls")))
    @test occursin("slope of the law of part 1", said(TestLaw("slope")))
    @test occursin("slope of the law of part 1", said(TestLaw("number")))
    @test occursin("gives no number at", said(TestLaw("nowhere")))
    filter!(!=(TestLaw), EB.CATALOGUE)
    # A behaviour that sets a value at once from what this value changes
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "wire", Resistor(1.0))
    place!(c, "self", TestSelf())
    join!(c, "supply.p", "wire.p")
    join!(c, "wire.n", "self.p")
    ground!(c, "supply.n", "self.n")
    e = refusal(() -> CircuitBlock(c))
    @test e.code === :circle && says(e, "self", "self.track")
end
