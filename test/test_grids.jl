# Drawn grids for studies with phasors, against the same studies written with the package, and mistakes in a drawing.
using OpenDynamics
isdefined(Main, :LibraryRuns) || include("library.jl")
using .LibraryRuns: Host, EB
const GD, GR = OpenDynamics, EB.Grids
include(joinpath(@__DIR__, "..", "lib", "ElectricalBlocks", "test", "grids", "systems.jl"))
tie!(m, list...) = foreach(w -> connect!(m, w), list)
ran(r) = (r.status === :success || error(r.message); r)
faultsof(m) = [d for d in check(m) if d.severity === :error]

"Buses, lines and loads of a system in per unit on 100 MVA. A branch with a ratio, or without charging, is a transformer."
function grid!(m, q; loads...)
    foreach(k -> add_block!(m, "bus$k", "grid.bus"; name = "Bus $k"), eachindex(q.voltage))
    for (k, (a, b, R, X, B, ratio, shift)) in enumerate(eachrow(q.lines))
        if B == 0 || ratio != 1
            add_block!(m, "branch$k", "grid.transformer"; R, X,
                ratio, shift, name = "Transformer $k")
        else
            add_block!(m, "branch$k", "grid.line"; R, X, B, name = "Line $k")
        end
        tie!(m, "branch$k.a" => "bus$(Int(a)).bus", "branch$k.b" => "bus$(Int(b)).bus")
    end
    for (k, (bus, P, Q)) in enumerate(eachrow(q.loads))
        add_block!(m, "load$k", "grid.load"; P = 100P, Q = 100Q, loads...)
        connect!(m, "load$k.bus" => "bus$(Int(bus)).bus")
    end
    return m
end

"The nine buses with three machines of different kinds, their controllers, a short circuit and a line that opens."
function nine(; stop = 5.0)
    m = grid!(Model("nine"), NINE; current = 0.3, power = 0.2)
    machines = (
        ("salient_pole_machine", 250.0,
            (; inertia = 9.0, q_subtransient_reactance = 0.25, balances = true)),
        ("round_rotor_machine", 200.0, (;)), ("transient_machine", 120.0, (;)))
    for (k, (type, rating, prm)) in enumerate(machines)
        _, P, V = NINE.generators[k, :]
        add_block!(m, "m$k", "library.$type"; name = "Machine $k", rating,
            start_active_power = 100P / rating, start_voltage = V, prm...)
        connect!(m, "m$k.bus" => "bus$k.bus")
    end
    for (k, (exciter, governor, prm, power)) in enumerate((
        ("static_exciter", "hydro_governor", (; upper = 8.0), "power"),
        ("dc_exciter", "steam_turbine_governor", (;), "first_power"),
        ("source_controlled_exciter", "steam_governor", (;), "power")))
        add_block!(m, "e$k", "library.$exciter"; prm...)
        add_block!(m, "g$k", "library.$governor")
        tie!(m, "m$k.terminal_voltage" => "e$k.terminal_voltage",
            "e$k.field_voltage" => "m$k.field_voltage",
            "m$k.speed" => "g$k.speed", "g$k.$power" => "m$k.mechanical")
        k == 2 || connect!(m, "m$k.field_current" => "e$k.field_current")
    end
    add_block!(m, "s", "library.speed_stabiliser")
    tie!(m, "m2.speed" => "s.in", "s.signal" => "e2.stabiliser")
    for (k, v) in (("fault", "three phases"), ("fault_from", 1.0), ("fault_to", 1.08))
        setparam!(m, "bus7.$k", v)
    end
    setparam!(m, "branch3.out", true)
    setparam!(m, "branch3.out_from", 1.08)
    experiment!(m; tStop = stop, outputInterval = 0.01,
        reltol = 1e-12, abstol = 1e-13, limits = "none")
    return m
end
"The same study, written with the package as in its own tests."
function written(; stop, stops)
    f = GR.load_flow(; buses = 9, NINE.lines, NINE.loads, NINE.generators)
    ratings = [2.5, 2.0, 1.2]
    machines = [
        EB.SalientPoleMachine(; GR.terminal(f, 1; rating = 2.5)...,
            inertia = 9.0, q_subtransient_reactance = 0.25),
        EB.RoundRotorMachine(; GR.terminal(f, 2; rating = 2.0)...),
        EB.TransientMachine(; GR.terminal(f, 3; rating = 1.2)...)]
    points = GR.operating_point.(machines)
    net = EB.GridNetwork(
        f, machines; ratings, constant_current = 0.3, constant_power = 0.2,
        bus_faults = [7 1.0 1.08 0 0], open_lines = [3 1.08 99])
    exciters = (GR.at_rest(EB.StaticExciter, points[1]; upper = 8.0),
        GR.at_rest(EB.DCExciter, points[2]),
        GR.at_rest(EB.SourceControlledExciter, points[3]))
    governors = (GR.at_rest(EB.HydroGovernor, points[1]),
        GR.at_rest(EB.SteamTurbineGovernor, points[2]),
        GR.at_rest(EB.SteamGovernor, points[3]))
    blocks, wires = Any["n" => net, "s" => EB.SpeedStabiliser()],
    Pair{String, String}["m2.speed" => "s.in", "s.signal" => "e2.stabiliser"]
    inputs = Any["e1.stabiliser" => (t -> 0.0), "e3.stabiliser" => (t -> 0.0)]
    for k in 1:3
        append!(blocks,
            ["m$k" => machines[k], "x$k" => EB.GridMachineMeter(),
                "e$k" => exciters[k], "g$k" => governors[k]])
        append!(wires,
            ["m$k.rotor" => "n.machine_$k",
                "n.stator_$k" => "m$k.stator", "m$k.rotor" => "x$k.rotor",
                "n.stator_$k" => "x$k.stator", "x$k.terminal_voltage" => "e$k.terminal_voltage",
                "e$k.field_voltage" => "m$k.field_voltage", "m$k.speed" => "g$k.speed",
                (k == 2 ? "g2.first_power" : "g$k.power") => "m$k.mechanical"])
        k == 2 || push!(wires, "x$k.field_current" => "e$k.field_current")
        push!(inputs, "e$k.reference" => (t -> 0.0), "g$k.load_reference" => (t -> 0.0))
    end
    return f,
    Host.simulate(blocks, wires, stop; inputs, stops, reltol = 1e-12, abstol = 1e-13)
end

@testset "nine buses, drawn and written" begin
    m = nine()
    flow = loadflow(m)
    f, _ = written(; stop = 0.001, stops = [0.001])
    record("GD01", "load flow of the drawing against the package",
        maximum(k -> abs(flow["buses"]["bus$k"]["v"] - abs(f.voltage[k])), 1:9), 1e-12)
    record("GD01", "  against the published voltages",
        maximum(k -> abs(flow["buses"]["bus$k"]["v"] - NINE.voltage[k]), 1:9), 6e-6)
    r = ran(simulate(m))
    rest = findall(<(1.0), r.t)
    record("GD02", "voltages before the fault against the load flow",
        maximum(k -> maximum(abs, r["bus$k.v"][rest] .- abs(f.voltage[k])), 1:9), 1e-9)
    record("GD02", "  speed of the machines", maximum(k -> maximum(abs, r["m$k.speed"][rest]), 1:3), 1e-9)
    # power of the lines at rest, against the load flow
    record("GD02", "  power into both ends of lines and transformers [MW]",
        maximum(maximum(abs, r["branch$k.$q$side"][rest] .-
                             flow["branches"]["branch$k"][side][q])
        for k in 1:9, side in ("a", "b"), q in ("P", "Q")), 1e-7)
    @test all(iszero, r["branch3.Pa"][findall(>(1.081), r.t)])          # open from 1.08 s on
    times = [t for t in 0.05:0.05:5.0 if !(t in (1.0,))]
    _, h = written(; stop = 5.0, stops = collect(times))
    voltage = worst = 0.0
    for t in times
        i, j = findlast(q -> abs(q - t) < 1e-9, r.t), findlast(q -> abs(q - t) < 1e-9, h.t)
        voltage = max(voltage, maximum(
            k -> abs(r["bus$k.v"][i] -
                     h.signals["n.voltage"][j][k]), 1:9))
        worst = max(worst, maximum(k -> abs(r["m$k.speed"][i] - h.signals["m$k.speed"][j]), 1:3))
    end
    record("GD03", "voltages through short circuit and open line, drawn and written", voltage, 1e-9)
    record("GD03", "  speed of the machines", worst, 1e-9)
end

"A machine behind a line at a stiff grid, with a load in between."
function small(; machine = (;), line = (;), load = (;), plant = (;),
        stop = 1.0, type = "library.round_rotor_machine")
    m = Model("small")
    add_block!(m, "one", "grid.bus"; name = "Plant", plant...)
    add_block!(m, "two", "grid.bus"; name = "Town")
    add_block!(m, "m", type; name = "Machine", start_active_power = 0.6, machine...)
    add_block!(m, "line", "grid.line"; name = "Long line", X = 0.3, line...)
    add_block!(m, "load", "grid.load"; name = "Houses", load...)
    add_block!(m, "stiff", "grid.source"; name = "Rest of the grid")
    tie!(m, "m.bus" => "one.bus", "line.a" => "one.bus",
        "line.b" => "two.bus", "load.bus" => "two.bus",
        "stiff.bus" => "two.bus")
    experiment!(m; tStop = stop, outputInterval = 0.01)
    return m
end

@testset "without exciter and governor, a machine is held as it is" begin
    r = ran(simulate(small()))
    record("GD04", "voltages at rest", maximum(abs, r["one.v"] .- r["one.v"][1]), 1e-9)
    record(
        "GD04", "power of the machine on its rating", maximum(abs, r["m.active_power"] .-
                                                                   0.6), 1e-9)
    # so does every other machine of the library that fits to a bus
    worst, list = 0.0, filter(T -> T <: GR.GridMachine, EB.blocks())
    for T in list
        r = ran(simulate(small(; type = GD.librarytype(T), stop = 0.2)))
        worst = max(worst, maximum(abs, r["one.v"] .- r["one.v"][1]), maximum(abs, r["m.speed"]))
    end
    record("GD04", "$(length(list)) kinds of machines at rest, voltage and speed", worst, 1e-9)
end

@testset "faults, open lines and lost loads" begin
    # a short circuit in the middle of a line, against two lines with a bus between them
    between(kind) = begin
        m = small(; machine = (; X2 = 0.25, X0 = 0.1))
        removeblock!(m, "line")
        add_block!(m, "place", "grid.bus"; fault = kind, fault_from = 0.1, fault_to = 0.2)
        for (k, a, b) in ((1, "one", "place"), (2, "place", "two"))
            add_block!(
                m, "l$k", "grid.line"; R = 0.005, X = 0.15, B = 0.0, R0 = 0.015, X0 = 0.45)
            tie!(m, "l$k.a" => "$a.bus", "l$k.b" => "$b.bus")
        end
        ran(simulate(m))
    end
    worst = 0.0
    for kind in GR.KINDS
        r = ran(simulate(small(; machine = (; X2 = 0.25, X0 = 0.1),
            line = (; fault = kind, fault_from = 0.1, fault_to = 0.2, R0 = 0.03, X0 = 0.9))))
        q = between(kind)
        @test minimum(r["one.v"]) < 0.98 * r["one.v"][1]
        worst = max(worst, maximum(abs, r["one.v"] .- q["one.v"]), maximum(abs, r["m.speed"] .-
                                                                                q["m.speed"]))
    end
    record("GD05", "faults of all kinds in the middle of a line, against a bus there", worst, 1e-8)
    # what goes into the line at both ends is lost in it; here it has no resistance, so nothing is
    r = ran(simulate(small(; line = (; R = 0.0))))
    record("GD05", "active power into both ends of a line without resistance [MW]",
        maximum(abs, r["line.Pa"] .+ r["line.Pb"]), 1e-10)
    # with the line open, the machine keeps its power and speeds up: 2 H dω/dt = P
    r = ran(simulate(small(; line = (; out = true, out_from = 0.5), machine = (;
        mechanical_input = "torque"))))
    k = findlast(==(0.75), round.(r.t; digits = 9))
    record("GD05", "speed after the line has opened, against P t / 2 H",
        abs(r["m.speed"][k] - 0.6 * 0.25 / 8), 1e-9)
    # A load at the machine goes off. At this instant the voltage behind the reactance 0.25 of the machine stands still,
    # and so does the stiff grid behind the line, whose reactance is 0.3.
    m = small(; line = (; R = 0.0))
    add_block!(m, "near", "grid.load"; P = 40.0, Q = 10.0, out = true, out_from = 0.5, out_to = 0.6)
    connect!(m, "near.bus" => "one.bus")
    r = ran(simulate(m))
    before, after = findfirst(==(0.5), r.t), findlast(==(0.5), r.t)
    v = r["one.v"][before] * cis(deg2rad(r["one.angle"][before]))
    inner = v + 0.25im * conj(complex(r["m.active_power"][before], r["m.reactive_power"][before]) / v)
    stiff = r["two.v"][before] * cis(deg2rad(r["two.angle"][before]))
    wanted = abs((inner / 0.25 + stiff / 0.3) / (1 / 0.25 + 1 / 0.3))
    @test abs(r["one.v"][after] - r["one.v"][before]) > 1e-3
    record("GD05", "voltage right after a load has gone off, against the formula",
        abs(r["one.v"][after] - wanted), 1e-9)
end

@testset "mistakes in a drawn grid" begin
    # a load that the line cannot carry: the bus is named
    m = small(; load = (; P = 900.0))
    removeblock!(m, "stiff")
    d = only(faultsof(m))
    @test d.code == "load-flow" && occursin("Town", d.message) && d.block == "two" &&
          loadflow(m) !== nothing
    # nothing balances the grid, two do
    m = small()
    removeblock!(m, "stiff")
    add_block!(m, "n", "library.classical_machine"; name = "Other")
    connect!(m, "n.bus" => "two.bus")
    d = only(faultsof(m))
    @test d.code == "no-balance" && occursin("Machine, Other", d.message)
    setparam!(m, "n.balances", true)
    @test isempty(faultsof(m)) && loadflow(m)["balances"] == ["n"]
    setparam!(m, "m.balances", true)
    @test only(faultsof(m)).code == "no-balance"
    # a line with an open end, two buses in one, a grid without a source
    m = small()
    add_block!(m, "l2", "grid.line"; name = "New line")
    connect!(m, "l2.a" => "one.bus")
    @test only(faultsof(m)).block == "l2"
    m = small()
    connect!(m, "one.bus" => "two.bus")
    @test any(d -> d.code == "two-buses" && occursin("Plant and Town", d.message), faultsof(m))
    m = small()
    removeblock!(m, "stiff")
    removeblock!(m, "m")
    @test only(faultsof(m)).code == "no-source"
    # the exciter cannot give what the load flow asks for
    m = small(; machine = (; start_voltage = 1.05))
    add_block!(m, "e", "library.static_exciter"; name = "Weak exciter", upper = 1.0)
    tie!(m, "m.terminal_voltage" => "e.terminal_voltage",
        "e.field_voltage" => "m.field_voltage",
        "m.field_current" => "e.field_current")
    d = only(faultsof(m))
    @test d.block == "e" && occursin("load flow", d.hint)
    # a ground fault needs the zero sequence of the line, and the line is named
    d = only(faultsof(small(; plant = (; fault = "one phase to ground"))))
    @test occursin("Long line", d.message)
    # a machine without subtransient values says nothing about its negative sequence
    m = small(; plant = (; fault = "two phases"))
    add_block!(m, "n", "library.classical_machine"; name = "Old machine")
    connect!(m, "n.bus" => "one.bus")
    @test only(faultsof(m)).block == "n"
    # a machine that nothing is joined to
    m = Model("alone")
    add_block!(m, "m", "library.classical_machine")
    @test only(faultsof(m)).code == "missing-input"
end

@testset "the load flow for agents and in a terminal" begin
    dir = mktempdir()
    savemodel(joinpath(dir, "small.od.json"), small())
    ok, r = GD.calltool(GD.Service(dir), "load_flow", Dict("model" => "small"))
    @test ok && r["generators"]["m"]["P"] ≈ 60 && r["balances"] == ["stiff"]
    out = IOBuffer()
    @test GD.main(["loadflow", joinpath(dir, "small.od.json")]; out) == 0
    @test occursin("balances", String(take!(out)))
end
