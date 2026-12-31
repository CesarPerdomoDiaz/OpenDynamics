# The moments at which a fuse melts and a relay moves.

@testset "fuse" begin
    M, H = 80.0, 12.0
    heat(M, H) = inside(Fuse(melting_integral = M, holding_current = H))
    # the first time at which it is no longer whole
    melts(s, name = "f.whole") = s.t[findfirst(==(0), s[name])]
    worst = 0.0
    for I in (12.5, 40.0, 3000.0)
        t = -M / H^2 * log(1 - (H / I)^2)              # heating and cooling, constant current
        s = simulate(["f" => heat(M, H)], [], 1.5t; inputs = ["f.current" => t -> I])
        worst = max(worst, abs(melts(s) / t - 1))
        s = simulate(["f" => heat(M, 0.0)], [], 1.5M / I^2; inputs = ["f.current" =>
            t -> -I])
        worst = max(worst, abs(melts(s) * I^2 / M - 1))
    end
    s = simulate(["f" => heat(M, H)], [], 100.0; inputs = ["f.current" => t -> 0.999H])
    @test last(s, "f.whole") == 1 && last(s, "f.heat") ≈ 0.999^2
    record("PE34", "time after which a fuse melts", worst, 1e-8)
    # A short circuit of a sine: the integral of sin² is known, and the breaker ends the current
    # at its next zero.
    V, w, R = 325.0, 2pi * 50, 1.0
    s = alone(
        Fuse(melting_integral = 500.0, holding_current = 0.0, resistance = 0.1,
            opens = "at zero"),
        ["supply" => VoltageSource(), "wire" => Resistor(R - 0.1)],
        ["supply.p cell.a", "cell.b wire.p"], "supply.n wire.n"; stop = 0.05, maxstep = 2e-4,
        outputs = ["cell.current", "cell.whole", "cell.heat"],
        inputs = ["c.supply_voltage" => t -> V * sin(w * t)])
    t = root(t -> (V / R)^2 * (t / 2 - sin(2w * t) / 4w) - 500, 0.0, 0.05)
    record("PE34", "  in a circuit with a sine", abs(melts(s, "c.cell_whole") / t - 1), 1e-9)
    record("PE34", "  energy balance", s.energy["c"], 1e-9)
    record("PE34", "  end of the current, s",
        abs(ending(s, "c.cell_current") - ceil(t / 0.01) * 0.01), 1e-9)
    # "At once" in front of a coil: the diode takes over the current at the same instant.
    V, R, L, M = 24.0, 2.0, 5e-3, 0.05
    s = alone(
        Fuse(melting_integral = M, holding_current = 0.0, resistance = 0.0),
        ["supply" => VoltageSource(), "coil" => Inductor(L), "load" => Resistor(R),
            "freewheel" => IdealDiode()],
        ["supply.p cell.a", "cell.b coil.a freewheel.cathode", "coil.b load.p"],
        "supply.n load.n freewheel.anode"; stop = 0.01,
        outputs = ["coil.current", "cell.current"], inputs = ["c.supply_voltage" => t -> V])
    q = R / L
    t = root(t -> (V / R)^2 * (t - 2(1 - exp(-q * t)) / q + (1 - exp(-2q * t)) / 2q) - M, 0.0, 1.0)
    record("PE34", "  at once, with a coil and a diode",
        abs(last(s, "c.coil_current") / (V / R * (1 - exp(-q * t)) * exp(-q * (0.01 - t))) -
            1),
        1e-8)
    @test last(s, "c.cell_current") == 0
end

@testset "contacts of a relay" begin
    up, down, op, rel, way = 0.06, 0.02, 9e-3, 6e-3, 1.5e-3
    # The coil has a resistance and an inductance, so its current passes both limits at known times.
    R, L, V, on, off_ = 200.0, 2.0, 24.0, 0.01, 0.05
    relay(; more...) = RelaySwitch(; pick_up_current = up, drop_out_current = down,
        operate_time = op, release_time = rel, travel_time = way, coil_resistance = R,
        coil_inductance = L, more...)
    b = inside(relay())
    tau = L / R
    pulse = ProgrammedSignal(times = [0.0, on, off_], values = [0.0, V, 0.0], shape = "steps")
    pull = on - tau * log(1 - up * R / V)
    top = V / R * (1 - exp(-(off_ - on) / tau))
    let_go = off_ + tau * log(top / down)
    # Two poles between the resistors of a second circuit
    c = circuit(
        ["relay" => relay(poles = 2, contact_resistance = 0.05),
            "drive" => VoltageSource(),
            "supply" => VoltageSource(), "r1" => Resistor(4.95), "r2" => Resistor(7.95),
            "r3" => Resistor(9.95), "end" => OpenEnd()],
        ["drive.p relay.p", "supply.p relay.a relay.b", "relay.a1 r1.p", "relay.a2 r2.p",
            "relay.b1 r3.p", "relay.b2 end.a"], "drive.n relay.n supply.n r1.n r2.n r3.n")
    outputs = ["relay.gates", "relay.current", "relay.current_a1", "relay.current_a2",
        "r3.current"]
    worst = energy = 0.0
    for edges in (false, true)
        s = simulate(["c" => CircuitBlock(c; outputs), "pulse" => pulse],
            ["pulse.value" => "c.drive_voltage"], 0.12; edges,
            inputs = ["c.supply_voltage" => t -> 40.0])
        first_, second = switchings(s, "c.relay_gates", 1),
        switchings(s, "c.relay_gates", 2)
        @test length.([first_...; second...]) == [1, 1, 1, 1]
        worst = max(
            worst, abs(first_[1][1] - pull - op), abs(first_[2][1] - let_go - rel + way),
            abs(second[2][1] - pull - op + way), abs(second[1][1] - let_go - rel))
        energy = max(energy, s.energy["c"])
        # 8 A and 4 A through the contacts that are closed, nothing in between
        for (t, i1, i2, i3) in ((0.02, 0, 5, 0), (pull + op - way / 2, 0, 0, 0),
            (0.045, 8, 0, 4), (let_go + rel - way / 2, 0, 0, 0), (0.119, 0, 5, 0))
            k = findlast(<(t), s.t)
            @test s["c.relay_current_a1"][k] ≈ i1 atol = 1e-9
            @test s["c.relay_current_a2"][k] ≈ i2 atol = 1e-9
            @test s["c.r3_current"][k] ≈ i3 atol = 1e-9
        end
    end
    record("PE35", "contacts of a relay with its coil in a circuit, s", worst, 1e-10)
    record("PE35", "  energy balance", energy, 1e-9)
    # Pulses that end before the contact moves, or while it is on its way
    function moves(t1)
        s = simulate(["b" => b], [], 0.05; stops = [0.01, 0.01 + t1],
            inputs = ["b.current" => t -> 0.01 <= t < 0.01 + t1 ? -0.1 : 0.0])
        return switchings(s, "b.gates", 1), switchings(s, "b.gates", 2)
    end
    a, r = moves(7e-3)
    @test all(isempty, a) && all(isempty, r)
    a, r = moves(8e-3)
    @test all(isempty, a) && r[2] ≈ [0.01 + op - way] && r[1] ≈ [0.018 + way]
    # A single contact that opens at the zero of an alternating current
    s = alone(relay(contacts = "closing", opens = "at zero"),
        ["drive" => VoltageSource(), "supply" => VoltageSource(), "load" => Resistor(10.0)],
        ["drive.p cell.p", "supply.p cell.a", "cell.a1 load.p"], "drive.n supply.n load.n";
        stop = 0.12, stops = [on, off_], maxstep = 2e-4, outputs = ["cell.current_a1"],
        inputs = ["c.drive_voltage" => t -> on <= t < off_ ? V : 0.0,
            "c.supply_voltage" => t -> 325sin(314t)])
    told = let_go + rel - way
    record("PE35", "  opening at the next zero, s",
        abs(ending(s, "c.cell_current_a1") - ceil(told * 314 / pi) * pi / 314), 1e-9)
end
