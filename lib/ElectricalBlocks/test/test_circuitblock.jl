# Whole circuits as one block, in the minimal simulator.

@testset "converter against its exact solution" begin
    _, _, gate, ts, tend, x = buck(; N = 200)
    input(i, t, m) = i == 1 ? 48.0 : Float64(gate(m)[1])
    b = CircuitBlock(namedbuck(); outputs = ("load.voltage", "coil.current"))
    @test feedthrough(b) == [false, false]              # a controller can close the loop
    s = simulate(b, input, ts, tend)
    record("E21", "buck converter as one block, 200 periods from rest",
        maximum(abs, s.x[1:2] - x) / maximum(x), 1e-9)
    @test outputs(s, tend) ≈ [x[2], x[1]]
    # The gate of the first valve is on from the beginning. The block notices it just after.
    @test Circuits.isclosed(b.network, 1, simulate(b, input, Float64[], 1e-6).x[3:end])
    checkblock(b, input, ts, 20 * 2e-5)
end

# Is a diode at the top of a sine seen? It conducts for a fiftieth of a period.
@testset "the longest step" begin
    c = Circuit()
    add!(c, "supply", VoltageSource())
    add!(c, "rectifier", IdealDiode())
    add!(c, "wire", Resistor(1.0))
    add!(c, "battery", Capacitor(1e-3, 99.8))
    add!(c, "load", Resistor(1e6))
    join!(c, "supply.p", "rectifier.anode")
    join!(c, "rectifier.cathode", "wire.p")
    join!(c, "wire.n", "battery.p", "load.p")
    ground!(c, "supply.n", "battery.n", "load.n")
    w, tend = 2pi * 50, 0.02
    exact = travel(EB.network(c)[1], Waves([0.0], [100.0], [w], [0.0]), t -> Bool[],
        Float64[], tend; rates = false)
    @test exact.changes == 3                            # start, on and off
    run(; kw...) = simulate(CircuitBlock(c; outputs = "battery.voltage", kw...),
        (i, t, m) -> 100sin(w * t), Float64[], tend).x[1]
    off = [abs(run(; kw...) - exact.x[1]) for kw in ((;), (; largest_step = 0.02 / 1000))]
    println("      without a limit off by $(off[1]) V, with a thousandth of a period $(off[2]) V")
    @test off[1] > 1e-3                                 # stepped over
    record("E22", "short conduction with a thousandth of a period, V", off[2], 1e-6)
    @test occursin("missed", settings(CircuitBlock)[3].help)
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
        add!(c, p.name, b)
        for (n, t) in zip((p.a, p.b), EB.terminals(b))
            push!(get!(pins, n, String[]), "$(p.name).$t")
        end
    end
    ground!(c, pins[0]...)
    for (n, ts) in pins
        n == 0 && continue
        length(ts) == 1 && (add!(c, "end$n", OpenEnd()); push!(ts, "end$n.a"))
        join!(c, ts...)
    end
    return c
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
    source(i) = findfirst(==(i), b.sources)
    gate(i) = findfirst(==(i), b.gates)
    function input(i, t, m)
        k = source(i)
        k === nothing || return inputs(q.sources, t)[k]
        return Float64(gates(q, m)[gate(i)])
    end
    s = outcome(() -> simulate(b, input, instants(q), 0.02))
    (a isa Symbol || s isa Symbol) && return a === s ? -1.0 : Inf
    full = [k === :C ? a.z[end - 1] : a.z[end]
            for k in (q.circuit.parts[k].kind for k in q.circuit.stores)]
    return maximum(abs(a.x[j] - s.x[j]) / full[j] for j in eachindex(full); init = 0.0)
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
    @test length(b.inputs) == 7 && feedthrough(b) == fill(false, 7)
    s = simulate(b, (i, t, m) -> i == 1 ? 600.0 : Float64(gate(m)[i - 1]), ts, N * T)
    record("E21", "three-phase inverter as one block, 40 pulse periods",
        maximum(abs, s.x[1:3] - exact.x) / maximum(abs, exact.x), 1e-9)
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
