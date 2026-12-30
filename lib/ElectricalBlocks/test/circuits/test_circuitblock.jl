# Whole circuits as one block.

"A signal that keeps its value between two `edges`. `f` is asked in the middle."
function held(f, edges, stop)
    ts = edges[end] < stop ? [edges; stop] : [edges; 2stop]
    return function (t)
        k = searchsortedlast(ts, t)
        return k == 0 ? f(ts[1] / 2) : f((ts[k] + ts[min(k + 1, end)]) / 2)
    end
end

@testset "converter against its exact solution" begin
    _, _, gate, ts, tend, x = buck(; N = 200)
    b = CircuitBlock(namedbuck(); outputs = ("load.voltage", "coil.current"))
    @test EB.feedthrough(b) == [false, false]           # a controller can close the loop
    given = ["b.supply_voltage" => t -> 48.0]
    r = simulate(["b" => b], [], tend; stops = ts,
        inputs = [given; "b.valve_gate" => held(t -> Float64(gate(t)[1]), ts, tend)])
    off(r) = max(abs(last(r, "b.load_voltage") - x[2]), abs(last(r, "b.coil_current") -
                                                            x[1]))
    record("E21", "buck converter as one block, 200 periods from rest", off(r) / x[2], 1e-9)
    record("E21", "  its energy balance", r.energy["b"], 1e-9)
    # The gate of the first valve is on from the beginning. The block notices it just after.
    r = simulate(["b" => b], [], 1e-6; inputs = [given; "b.valve_gate" => t -> 1.0])
    @test last(r, "b.coil_current") ≈ 48 / 0.01 * (1 - exp(-0.01 * 1e-6 / 100e-6)) rtol = 1e-4
    @test check(b; inputs = [(fill(48.0), fill(g)) for g in (0.0, 1.0)])
    # settings there and back give the same block
    again = EB.build(CircuitBlock, EB.setting_values(b))
    @test isequal(EB.setting_values(again), EB.setting_values(b))
    @test again.network.E == b.network.E && again.rows == b.rows

    # the same pulses from the modulator, whose edges are known in advance
    pwm = PulseWidthModulator(frequency = 50e3, alignment = "start")
    worst = 0.0
    for edges in (false, true)
        r = simulate(["b" => b, "pwm" => pwm], ["pwm.gate" => "b.valve_gate"], tend; edges,
            inputs = [given; "pwm.duty" => t -> 0.4])
        worst = max(worst, off(r) / x[2])
    end
    record("E25", "modulator and converter, 200 periods", worst, 1e-9)
end

"Asks for a duty cycle that falls with the measured voltage."
struct TestControl <: EB.SignalBlock
    wanted::Float64
    gain::Float64
end
function EB.about(::Type{TestControl})
    EB.About("Control"; group = "Test", help = "Proportional control.", source = "None")
end
function EB.settings(::Type{TestControl})
    return [EB.Setting("wanted", :number, 0.0; help = "Voltage"),
        EB.Setting("gain", :number, 0.0; help = "Duty cycle per volt")]
end
EB.inports(::TestControl) = [EB.Port("voltage")]
EB.outports(::TestControl) = [EB.Port("duty")]
function EB.outputs!(y, b::TestControl, x, z, u, t)
    y[1][] = b.gain * (b.wanted - u[1][])
    return nothing
end

@testset "a converter in a closed loop" begin
    # The modulator reads the duty cycle when a period begins, so each period can be followed by
    # hand. A gate has no feedthrough, or the simulator would see an algebraic loop.
    V, L, C, R, Rs, Rd, Vf, T, N = 48.0, 100e-6, 100e-6, 4.0, 0.01, 0.02, 0.7, 2e-5, 300
    x = zeros(2)
    for _ in 1:N
        d = clamp(0.05 * (24 - x[2]), 0, 1)
        x = after([-Rs/L -1/L; 1/C -1/(R * C)], [V / L, 0], x, d * T)
        x = untilzero([-Rd/L -1/L; 1/C -1/(R * C)], [-Vf / L, 0], x, (1 - d) * T,
            (y, h) -> [0.0, y[2] * exp(-h / (R * C))])
    end
    r = simulate(
        ["converter" => CircuitBlock(namedbuck(); outputs = "load.voltage"),
            "control" => TestControl(24.0, 0.05),
            "pwm" => PulseWidthModulator(frequency = 1 / T, alignment = "start")],
        ["converter.load_voltage" => "control.voltage", "control.duty" => "pwm.duty",
            "pwm.gate" => "converter.valve_gate"], N * T;
        inputs = ["converter.supply_voltage" => t -> V])
    record("E25", "  with a controller in a closed loop, 300 periods",
        maximum(abs, r.x["converter"][1:2] - x) / x[2], 1e-8)
end

# Is a diode at the top of a sine seen? It conducts for a fiftieth of a period.
@testset "the longest step" begin
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "rectifier", IdealDiode())
    place!(c, "wire", Resistor(1.0))
    place!(c, "battery", Capacitor(1e-3, 99.8))
    place!(c, "load", Resistor(1e6))
    join!(c, "supply.p", "rectifier.anode")
    join!(c, "rectifier.cathode", "wire.p")
    join!(c, "wire.n", "battery.p", "load.p")
    ground!(c, "supply.n", "battery.n", "load.n")
    w, tend = 2pi * 50, 0.02
    exact = travel(EB.network(c)[1], Waves([0.0], [100.0], [w], [0.0]), t -> Bool[],
        Float64[], tend; rates = false)
    @test exact.changes == 3                            # start, on and off
    function off(; kw...)
        b = CircuitBlock(c; outputs = "battery.voltage", kw...)
        r = simulate(["b" => b], [], tend; inputs = ["b.supply_voltage" =>
            t -> 100sin(w * t)])
        return abs(last(r, "b.battery_voltage") - exact.x[1])
    end
    free, limited = off(), off(largest_step = tend / 1000)
    println("      without a limit off by $free V, with a thousandth of a period $limited V")
    @test free > 1e-3                                   # stepped over
    record("E22", "short conduction with a thousandth of a period, V", limited, 1e-6)
    @test occursin("missed", EB.settings(CircuitBlock)[3].help)
end

"A random network as a circuit by names."
function byname(net::Network)
    c, pins = Circuit(), Dict{Int, Vector{String}}()
    for p in net.parts
        b = p.kind === :R ? Resistor(p.val) :
            p.kind === :C ? Capacitor(p.val, p.x0) :
            p.kind === :L ? Inductor(p.val, p.x0) :
            p.kind === :V ? VoltageSource() :
            p.kind === :S ? IdealSwitch(p.val) :
            p.kind === :D ? IdealDiode(p.vf, p.val) : IdealThyristor(p.vf, p.val)
        place!(c, p.name, b)
        for (n, t) in zip((p.a, p.b), EB.terminals(b))
            push!(get!(pins, n, String[]), "$(p.name).$t")
        end
    end
    ground!(c, pins[0]...)
    for (n, ts) in pins
        n == 0 && continue
        length(ts) == 1 && (place!(c, "end$n", OpenEnd()); push!(ts, "end$n.a"))
        join!(c, ts...)
    end
    return c
end

@testset "three-phase inverter as one block" begin
    T, N = 1e-4, 40
    duty(j, n) = 0.5 + 0.4sin(2pi * 50 * n * T - 2pi * (j - 1) / 3)
    high(j, t) = (n = floor(Int, t / T + 1e-9); abs(t - (n + 0.5) * T) < duty(j, n) * T / 2)
    gate(t) = [high(j, t) == upper for j in 1:3 for upper in (true, false)]
    ts = sort!([(n + 0.5 + s * duty(j, n) / 2) * T for n in 0:(N - 1) for j in 1:3
                for s in (-1, 1)])
    exact = travel(inverter(), constant(600.0), gate, ts, N * T; rates = false)
    b = CircuitBlock(byname(inverter()); outputs = ("R1.voltage", "L2.current"))
    names_ = [p.name for p in EB.inports(b)]
    @test length(names_) == 7 && !any(EB.feedthrough(b))
    r = simulate(["b" => b], [], N * T; stops = ts,
        inputs = ["b.$(names_[k])" => (k == 1 ? t -> 600.0 :
                   held(t -> Float64(gate(t)[k - 1]), ts, N * T)) for k in 1:7])
    record("E21", "three-phase inverter as one block, 40 pulse periods",
        maximum(abs, r.x["b"][1:3] - exact.x) / maximum(abs, exact.x), 1e-9)
    record("E21", "  its energy balance", r.energy["b"], 1e-9)
end

"""
How far a random circuit as a block differs from the exact propagation, of full scale. Refusals
have to be the same. Nothing for a circuit that cannot be built.
"""
function asblock(seed; thyristors, perperiod)
    q = try
        randomcase(seed; thyristors)
    catch e
        e isa Refusal ? (return nothing) : rethrow()
    end
    outcome(f) =
        try
            f()
        catch e
            e isa Refusal ? e.code : rethrow()
        end
    a = outcome(() -> run(q; rates = false))
    b = CircuitBlock(byname(q.circuit); largest_step = 1e-3 / perperiod)
    n = ninputs(q.circuit)
    source(i) = findfirst(==((i, 1)), b.sources)
    gate(i) = findfirst(==((i, 1)), b.gates)
    function input(i, t, m)
        k = source(i)
        k === nothing || return inputs(q.sources, t)[k]
        return Float64(gates(q, m)[gate(i)])
    end
    s = outcome(() -> Stiff.simulate(b, input, instants(q), 0.02))
    (a isa Symbol || s isa Symbol) && return a === s ? -1.0 : Inf
    full = [k === :C ? a.z[end - 1] : a.z[end]
            for k in (q.circuit.parts[k].kind for k in q.circuit.stores)]
    return maximum(abs(a.x[j] - s.x[j]) / full[j] for j in eachindex(full); init = 0.0)
end

@testset "random circuits as one block" begin
    for (id, thyristors, what) in (("E23", false, "random circuits as one block"),
        ("E24", true, "random circuits with thyristors as one block"))
        off = Vector{Any}(nothing, 130)
        Threads.@threads :dynamic for seed in eachindex(off)
            off[seed] = asblock(seed; thyristors, perperiod = 60)
        end
        # A short conduction inside one step can be missed. Then smaller steps have to find it.
        for seed in eachindex(off)
            off[seed] !== nothing && 1e-5 < off[seed] < Inf || continue
            println("      circuit $seed is off by $(off[seed]) with 60 steps per period")
            off[seed] = asblock(seed; thyristors, perperiod = 1000)
        end
        ran = [v for v in off if v !== nothing && v >= 0]
        same = count(==(-1.0), filter(!isnothing, off))
        println("      $what: $(length(ran)) ran, $same refused by both")
        @test length(ran) >= 95
        record(id, "$what, largest difference", maximum(ran), 1e-5)
    end
end
