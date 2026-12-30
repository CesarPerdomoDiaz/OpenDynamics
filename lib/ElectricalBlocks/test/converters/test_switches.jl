# Switches with positions, the breaker and the fault.

@testset "switch with positions" begin
    # Two poles that turn a load round, as for a motor that runs both ways, driven by a number.
    V, R, r = 24.0, 6.0, 0.05
    b = PositionSwitch(poles = 2, positions = 2, resistance = r)
    @test EB.terminals(b) == ["a", "a1", "a2", "b", "b1", "b2"]
    c = circuit(
        ["supply" => VoltageSource(), "turn" => b, "load" => Resistor(R),
            "leak" => Resistor(1e6)],
        ["turn.a load.p", "turn.b load.n leak.p", "supply.p turn.a1 turn.b2"],
        "supply.n turn.a2 turn.b1 leak.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = ("load.current", "turn.current_b2")),
            "gates" => PositionGates(),
            "number" => ProgrammedSignal(times = [0.0, 1.0, 2.0, 3.0],
                values = [1.0, 2.0, 0.0, 2.0], shape = "steps")],
        ["number.value" => "gates.position", "gates.gates" => "c.turn_gates"], 4.0;
        maxstep = 0.25, inputs = ["c.supply_voltage" => t -> V])
    i = V / (R + 2r)
    # the resistor to the reference takes a little beside the load
    at_(t) = s["c.load_current"][findlast(<=(t), s.t)]
    worst = maximum(abs(at_(t) - q)
    for (t, q) in ((0.5, i), (1.5, -i), (2.5, 0.0), (3.9, -i))) / i
    record("PE12", "two poles turn a load round", worst, 1e-6)
    record("PE12", "  energy balance", s.energy["c"], 1e-9)

    # One pole with five positions, each to a resistor of its own
    n = 5
    b = PositionSwitch(positions = n, resistance = r)
    c = circuit(
        ["supply" => VoltageSource(); "turn" => b; ["r$k" => Resistor(k) for k in 1:n]],
        ["supply.p turn.a"; ["turn.a$k r$k.p" for k in 1:n]],
        "supply.n " * join(("r$k.n" for k in 1:n), " "))
    worst = 0.0
    for k in 0:n
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ["turn.current_a$j" for j in 1:n]),
                "gates" => PositionGates(n)], ["gates.gates" => "c.turn_gates"], 1.0;
            inputs = ["c.supply_voltage" => t -> V, "gates.position" => t -> k + 0.3])
        worst = max(worst,
            maximum(abs(last(s, "c.turn_current_a$j") -
                        (j == k ? V / (k + r) : 0.0)) for j in 1:n))
    end
    record("PE12", "one pole with five positions, A", worst, 1e-12)
end

# A sine V sin(w t) at t = 0 onto a coil and a resistor: phasor and decaying part
struct Lagging
    V::Float64
    w::Float64
    R::Float64
    L::Float64
end
function steady_part(q::Lagging, t)
    q.V / hypot(q.R, q.w * q.L) * sin(q.w * t - atan(q.w * q.L / q.R))
end
"The current at t if it was i0 at t0."
function (q::Lagging)(t, t0 = 0.0, i0 = 0.0)
    return steady_part(q, t) + (i0 - steady_part(q, t0)) * exp(-(t - t0) * q.R / q.L)
end
"The first time after t0 at which f changes its sign."
function nextzero(f, t0; step = 1e-5)
    t = t0
    while sign(f(t + step)) == sign(f(t0))
        t += step
    end
    lo, hi = t, t + step
    while (m = (lo + hi) / 2; lo < m < hi)
        sign(f(m)) == sign(f(t0)) ? (lo = m) : (hi = m)
    end
    return hi
end
"The time from which a signal stays at zero, up to the end of the run."
ending(s, name) = s.t[findlast(v -> abs(v) > 1e-9, s[name]) + 1]

@testset "the breaker opens when its current passes zero" begin
    w, R, L, V = 2pi * 50, 1.0, 10e-3, 325.0
    late = energy = before = 0.0
    for r in (0.0, 0.05), told in (0.031, 0.0375, 0.0443)

        load = Lagging(V, w, R + r, L)
        c = circuit(
            ["supply" => VoltageSource(), "breaker" => Breaker(r), "coil" => Inductor(L),
                "load" => Resistor(R)],
            ["supply.p breaker.a", "breaker.b coil.a", "coil.b load.p"], "supply.n load.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("breaker.current", "breaker.voltage"),
                largest_step = 2e-4)], [], 0.06; stops = [told],
            inputs = ["c.supply_voltage" => t -> V * sin(w * t),
                "c.breaker_gate" => t -> Float64(t < told)])
        zero_at = nextzero(load, told)
        @test zero_at - told > 5e-4
        late = max(late, abs(ending(s, "c.breaker_current") - zero_at))
        ks = findall(<(zero_at - 1e-6), s.t)
        before = max(before, maximum(abs(s["c.breaker_current"][k] - load(s.t[k]))
        for k in ks) / V * R)
        energy = max(energy, s.energy["c"])
        @test last(s, "c.breaker_voltage") ≈ V * sin(w * 0.06) atol = 1e-6
    end
    record("PE13", "breaker: time of opening, s", late, 1e-9)
    record("PE13", "  current until then", before, 1e-8)
    record("PE13", "  energy balance", energy, 1e-9)
    # a direct current has no zero
    c = circuit(
        ["supply" => VoltageSource(), "breaker" => Breaker(), "load" => Resistor(R)],
        ["supply.p breaker.a", "breaker.b load.p"], "supply.n load.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "breaker.current")], [], 1.0; stops = [0.5],
        inputs = [
            "c.supply_voltage" => t -> 5.0, "c.breaker_gate" => t -> Float64(t < 0.5)])
    @test last(s, "c.breaker_current") ≈ 5
end

@testset "a fault behind a line" begin
    # The fault shorts the load from t1 on, in series with its own resistance.
    w, V, R, L, load, Rf = 2pi * 50, 325.0, 0.4, 3e-3, 20.0, 0.1
    t1, t2 = 0.0312, 0.0671
    worst = late = energy = 0.0
    for clears in ("at zero", "at once")
        c = circuit(
            ["supply" => VoltageSource(), "wire" => Resistor(R), "coil" => Inductor(L),
                "load" => Resistor(load), "fault" => Fault(Rf, clears)],
            ["supply.p wire.p", "wire.n coil.a", "coil.b load.p fault.a"],
            "supply.n load.n fault.b")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("coil.current", "fault.current"),
                largest_step = 2e-4)], [], 0.1; stops = [t1, t2],
            inputs = ["c.supply_voltage" => t -> V * sin(w * t),
                "c.fault_gate" => t -> Float64(t1 <= t < t2)])
        sound = Lagging(V, w, R + load, L)
        faulty = Lagging(V, w, R + load * Rf / (load + Rf), L)
        i1 = sound(t1)
        during(t) = faulty(t, t1, i1)
        end_ = clears == "at once" ? t2 : nextzero(during, t2)
        i = sound(0.1, end_, during(end_))
        worst = max(worst, abs(last(s, "c.coil_current") - i) /
                           maximum(abs, s["c.coil_current"]))
        late = max(late, abs(ending(s, "c.fault_current") - end_))
        energy = max(energy, s.energy["c"])
    end
    record("PE14", "current after a fault that has cleared", worst, 1e-8)
    record("PE14", "  time at which it ends, s", late, 1e-9)
    record("PE14", "  energy balance", energy, 1e-9)
end
