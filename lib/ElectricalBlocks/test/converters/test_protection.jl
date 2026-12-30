# The moments at which a fuse melts and a relay moves.

@testset "fuse" begin
    M, H = 80.0, 12.0
    # the first time at which the gate is off
    melts(s, name = "f.gate") = s.t[findfirst(==(0), s[name])]
    worst = 0.0
    for I in (12.5, 40.0, 3000.0)
        t = -M / H^2 * log(1 - (H / I)^2)              # heating and cooling, constant current
        s = simulate(["f" => Fuse(M, H)], [], 1.5t; inputs = ["f.current" => t -> I])
        worst = max(worst, abs(melts(s) / t - 1))
        s = simulate(["f" => Fuse(M, 0.0)], [], 1.5M / I^2; inputs = ["f.current" =>
            t -> -I])
        worst = max(worst, abs(melts(s) * I^2 / M - 1))
    end
    s = simulate(["f" => Fuse(M, H)], [], 100.0; inputs = ["f.current" => t -> 0.999H])
    @test last(s, "f.gate") == 1 && last(s, "f.heat") ≈ 0.999^2
    record("PE34", "time after which a fuse melts", worst, 1e-8)
    # A short circuit of a sine: the integral of sin² is known, and the breaker ends the current
    # at its next zero.
    V, w, R = 325.0, 2pi * 50, 1.0
    c = circuit(
        ["supply" => VoltageSource(), "contact" => Breaker(), "wire" => Resistor(R)],
        ["supply.p contact.a", "contact.b wire.p"], "supply.n wire.n")
    s = simulate(
        ["f" => Fuse(500.0, 0.0),
            "c" => CircuitBlock(c; outputs = "contact.current", largest_step = 2e-4)],
        ["f.gate" => "c.contact_gate", "c.contact_current" => "f.current"], 0.05;
        inputs = ["c.supply_voltage" => t -> V * sin(w * t)])
    t = root(t -> (V / R)^2 * (t / 2 - sin(2w * t) / 4w) - 500, 0.0, 0.05)
    record("PE34", "  in a circuit with a sine", abs(melts(s) / t - 1), 1e-9)
    record("PE34", "  end of the current, s",
        abs(ending(s, "c.contact_current") - ceil(t / 0.01) * 0.01), 1e-9)
end

@testset "contacts of a relay" begin
    up, down, op, rel, way = 0.06, 0.02, 9e-3, 6e-3, 1.5e-3
    b = RelayContact(up, down, op, rel, way)
    # The coil has a resistance and an inductance, so its current passes both limits at known times.
    R, L, V, on, off_ = 200.0, 2.0, 24.0, 0.01, 0.05
    tau = L / R
    c = circuit(
        ["supply" => VoltageSource(), "coil" => Inductor(L), "wire" => Resistor(R)],
        ["supply.p coil.a", "coil.b wire.p"], "supply.n wire.n")
    pulse = ProgrammedSignal(times = [0.0, on, off_], values = [0.0, V, 0.0], shape = "steps")
    pull = on - tau * log(1 - up * R / V)
    top = V / R * (1 - exp(-(off_ - on) / tau))
    let_go = off_ + tau * log(top / down)
    worst = 0.0
    for edges in (false, true)
        s = simulate(
            ["b" => b, "c" => CircuitBlock(c; outputs = "coil.current"), "pulse" => pulse],
            ["pulse.value" => "c.supply_voltage", "c.coil_current" => "b.current"], 0.12; edges)
        first_, second = switchings(s, "b.gates", 1), switchings(s, "b.gates", 2)
        @test length.([first_...; second...]) == [1, 1, 1, 1]
        worst = max(
            worst, abs(first_[1][1] - pull - op), abs(first_[2][1] - let_go - rel + way),
            abs(second[2][1] - pull - op + way), abs(second[1][1] - let_go - rel))
    end
    record("PE35", "contacts of a relay with its coil in a circuit, s", worst, 1e-10)
    # Pulses that end before the contact moves, or while it is on its way
    moves(t1) = (
        s = simulate(["b" => b], [], 0.05; stops = [0.01, 0.01 + t1],
            inputs = [
                "b.current" => t -> 0.01 <= t < 0.01 + t1 ? -0.1 : 0.0]);
        (switchings(s, "b.gates", 1), switchings(s, "b.gates", 2)))
    a, r = moves(7e-3)
    @test all(isempty, a) && all(isempty, r)
    a, r = moves(8e-3)
    @test all(isempty, a) && r[2] ≈ [0.01 + op - way] && r[1] ≈ [0.018 + way]

    # Its gates move a switch with two positions between two resistors.
    c = circuit(
        ["supply" => VoltageSource(), "turn" => PositionSwitch(), "r1" => Resistor(5.0),
            "r2" => Resistor(8.0)],
        ["supply.p turn.a", "turn.a1 r1.p", "turn.a2 r2.p"], "supply.n r1.n r2.n")
    s = simulate(
        ["b" => b, "c" => CircuitBlock(c; outputs = ("r1.current", "r2.current"))],
        ["b.gates" => "c.turn_gates"], 0.05; stops = [0.01],
        inputs = [
            "c.supply_voltage" => t -> 40.0, "b.current" => t -> t < 0.01 ? 0.0 : 0.1])
    between = findfirst(>(0.01 + op - way / 2), s.t)
    @test s["c.r2_current"][3] ≈ 5 && s["c.r1_current"][3] == 0
    @test abs(s["c.r1_current"][between]) + abs(s["c.r2_current"][between]) < 9
    @test last(s, "c.r1_current") ≈ 8 && last(s, "c.r2_current") == 0
end
