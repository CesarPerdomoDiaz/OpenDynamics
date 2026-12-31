# Magnetic circuits with one or two windings, against their inductances.

@testset "two windings on a core are coupled coils" begin
    # The flux of the first winding goes through the core and the second winding, or astray.
    N1, N2, common, stray = 200.0, 50.0, 2e5, 5e6
    function circuit_with(transformer, joints, bridge)
        blocks = ["supply" => VoltageSource(), "wire" => Resistor(0.8),
            "load" => Resistor(3.0), "smooth" => Capacitor(2e-3)]
        c = Circuit()
        foreach(((name, b),) -> place!(c, name, b), [blocks; transformer])
        if bridge
            foreach(k -> place!(c, "d$k", IdealDiode(0.7, 0.01)), 1:4)
            append!(joints,
                ["{p} d1.anode d2.cathode", "{n} d3.anode d4.cathode",
                    "d1.cathode d3.cathode load.p smooth.p"])
            ends = "d2.anode d4.anode load.n smooth.n"
        else
            append!(joints, ["{p} load.p smooth.p", "{n} load.n smooth.n"])
            ends = "load.n"
        end
        return c, joints, ends
    end
    # Both windings in a row around one loop of the core, and stray paths beside each winding.
    L1 = N1^2 * (1 / common + 1 / stray)
    L2 = N2^2 * (1 / common + 1 / stray)
    M = N1 * N2 / common
    value(R) = Reluctance(given_by = "value", reluctance = R)
    onacore = ["first" => Winding(N1, 0.0), "second" => Winding(N2, 0.0),
        "core" => value(common), "stray1" => value(stray), "stray2" => value(stray),
        "zero" => MagneticGround()]
    # Flux of the first winding: out of north into the core and into its stray path.
    # The second one takes the flux of the core from its south to its north end.
    magnetic = ["first.north core.a stray1.a", "core.b second.south stray2.a",
        "first.south second.north stray1.b stray2.b zero.a"]
    coils = CoupledInductors(L1, L2, M / sqrt(L1 * L2), 0.0, 0.0)
    for bridge in (false, true)
        c1, j1, ends = circuit_with(onacore,
            [magnetic; "supply.p wire.p"; "wire.n first.p"], bridge)
        c2, j2, _ = circuit_with(["pair" => coils], ["supply.p wire.p", "wire.n pair.a1"], bridge)
        foreach(q -> join!(c1, split(replace(q, "{p}" => "second.n", "{n}" => "second.p"))...), j1)
        foreach(q -> join!(c2, split(replace(q, "{p}" => "pair.b2", "{n}" => "pair.a2"))...), j2)
        ground!(c1, "supply.n", "first.n", split(ends)...)
        ground!(c2, "supply.n", "pair.b1", split(ends)...)
        wave(t) = 60sin(2pi * 50 * t)
        r = simulate(
            ["m" => CircuitBlock(c1; outputs = ("first.current", "load.voltage")),
                "e" => CircuitBlock(c2; outputs = ("pair.current1", "load.voltage"))],
            [], 0.05; maxstep = 2e-4, most = 50_000, reltol = 1e-10,
            inputs = ["m.supply_voltage" => wave, "e.supply_voltage" => wave])
        what = bridge ? "transformer on a core behind a bridge" : "transformer on a core"
        record("HM21", "$what, voltage of the load",
            off(r["m.load_voltage"], r["e.load_voltage"]), 1e-7)
        record("HM21", "  current of the supply",
            off(r["m.first_current"], r["e.pair_current1"]), 1e-7)
        bridge && @test maximum(r["m.load_voltage"]) > 5
        record("HM21", "  balance", r.energy["m"], 1e-9)
    end
end

@testset "a coil on a core with an air gap" begin
    N, r_, V, A = 150.0, 2.0, 12.0, 4e-4
    iron = Reluctance(given_by = "geometry", length = 0.3, area = A, relative_permeability = 3000.0)
    gap = Reluctance(length = 1e-3, area = A)
    eddy = EddyCurrents(given_by = "geometry", resistivity = 1e-7, path_length = 0.08,
        path_area = 1e-4)
    c = circuit(
        ["supply" => VoltageSource(true),
            "coil" => Winding(N, r_), "iron" => iron, "gap" => gap,
            "eddy" => eddy, "meter" => MagneticMeter(0.0), "zero" => MagneticGround()],
        ["supply.p coil.p", "coil.north iron.a", "iron.b gap.a", "gap.b meter.a",
            "meter.b eddy.a", "eddy.b coil.south zero.a"], "supply.n coil.n")
    r = run(c,
        ("coil.current", "gap.flux", "gap.flux_density", "meter.flux", "eddy.mmf",
            "coil.induced_voltage"),
        0.1;
        inputs = ["supply_voltage" => t -> V])
    R = 0.3 / (MU0 * 3000 * A) + 1e-3 / (MU0 * A)
    G = 1e-4 / (1e-7 * 0.08)
    # N i = R F + G F', V = r i + N F'
    rate = (r_ * R / N) / (N + r_ * G / N)
    flux(t) = V * N / (r_ * R) * (1 - exp(-rate * t))
    record("HM22", "coil on a core with a gap and eddy currents, flux",
        along(r, "c.gap_flux", flux), 1e-8)
    record("HM22", "  flux of the meter", along(r, "c.meter_flux", flux), 1e-8)
    record("HM22",
        "  current",
        along(r, "c.coil_current",
            t -> (R * flux(t) + G * rate * (V * N / (r_ * R) - flux(t))) / N),
        1e-8)
    @test r["c.gap_flux_density"] ≈ r["c.gap_flux"] ./ A
    record("HM22", "  balance", r.energy["c"], 1e-9)
end

@testset "a magnet" begin
    Br, l, A, mu, g = 1.1, 8e-3, 3e-4, 1.05, 2e-3
    F, inside, outside = Br * l / (MU0 * mu), l / (MU0 * mu * A), g / (MU0 * A)
    there = F / (inside + outside)
    @test there / A ≈ Br / (1 + mu * g / l)             # the line of the load, as in textbooks
    magnet(start) = PermanentMagnet(remanence = Br, length = l, area = A,
        relative_permeability = mu, start_flux = start)
    gap(start) = Reluctance(length = g, area = A, start_flux = start)
    # Without any winding the flux has to be right from the start, and then nothing happens.
    alone(start) = circuit(
        ["magnet" => magnet(start), "gap" => gap(start),
            "zero" => MagneticGround()],
        ["magnet.north gap.a", "gap.b magnet.south zero.a"])
    @test_throws "would have to jump" run(alone(0.0), ("gap.flux",), 1.0)
    r = run(alone(there), ("magnet.magnet", "gap.flux_density"), 1.0)
    record("HM23", "magnet and air gap at rest, flux density",
        abs(last(r, "c.gap_flux_density") / (there / A) - 1), 1e-12)
    # The same fault as for the box on a belt in test_motion.jl: beside a steady source, the output of
    # a capacitor is wrong as long as nothing else asks for the source.
    r = run(alone(there), ("gap.flux_density",), 1.0)
    @test_broken last(r, "c.gap_flux_density") ≈ there / A
    # A winding with a shorted resistor: from no flux on it builds up, and the charge is known.
    N, r_ = 80.0, 0.5
    c = circuit(
        ["magnet" => magnet(0.0), "gap" => gap(0.0), "coil" => Winding(N, 0.0),
            "wire" => Resistor(r_), "zero" => MagneticGround()],
        ["magnet.north gap.a", "gap.b coil.south", "coil.north magnet.south zero.a",
            "coil.p wire.p"], "coil.n wire.n")
    rate = (inside + outside) * r_ / N^2
    r = run(c, ("gap.flux", "wire.current"), 5 / rate)
    record("HM24", "flux of a magnet builds up against a shorted winding",
        along(r, "c.gap_flux", t -> there * (1 - exp(-rate * t))), 1e-8)
    record("HM24", "  current of the winding",
        along(r, "c.wire_current", t -> N * there * rate * exp(-rate * t) / r_), 1e-8)
    record("HM24", "  balance", r.energy["c"], 1e-9)
end

@testset "given flux and magnetomotive force" begin
    R, w = 4e5, 200.0
    core_ = Reluctance(given_by = "value", reluctance = R, start_flux = 1e-3)
    c = circuit(["turn" => FluxSource(1e-3), "core" => core_, "zero" => MagneticGround()],
        ["turn.north core.a", "core.b turn.south zero.a"])
    r = run(c, ("core.flux", "turn.flux", "turn.back_mmf"), 0.1;
        inputs = ["turn_flux_rate" => t -> 0.3cos(w * t)])
    flux(t) = 1e-3 + 0.3 / w * sin(w * t)
    record("HM25",
        "flux from a source",
        max(along(r, "c.core_flux", flux),
            along(r, "c.turn_flux", flux), along(r, "c.turn_back_mmf", t -> -R * flux(t))),
        1e-8)
    G = 50.0
    c = circuit(
        ["coil" => MmfSource(false),
            "core" => Reluctance(given_by = "value",
                reluctance = R),
            "eddy" => EddyCurrents(conductance = G), "zero" => MagneticGround()],
        ["coil.north eddy.a", "eddy.b core.a", "core.b coil.south zero.a"])
    r = run(c, ("core.flux",), 0.05; inputs = ["coil_mmf" => t -> 40sin(w * t)])
    s, k = R / G, 40 / G
    record("HM25", "magnetomotive force of a sine at a core with eddy currents",
        along(r, "c.core_flux",
            t -> k / (s^2 + w^2) * (s * sin(w * t) - w * cos(w * t) + w * exp(-s * t))), 1e-7)
end
