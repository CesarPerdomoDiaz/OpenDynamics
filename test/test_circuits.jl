# Circuits on the canvas: every block with terminals gives the same as in a circuit that is put together by hand from the
# package, the new way gives the same as the old one, and mistakes in a drawing are explained at the block.
using OpenDynamics, LinearAlgebra, Random
isdefined(Main, :LibraryRuns) || include("library.jl")
using .LibraryRuns: source!, settingsof, someinput, Wave, Host, EB
const LC = OpenDynamics

wires!(m, list...) = foreach(w -> connect!(m, w), list)
problems(m) = [d for d in check(m) if d.severity === :error]
"The values in a run at the instants `at`, a matrix with a row for each value of the signal."
function traces(r, key)
    haskey(r, key) && return permutedims(r[key])
    return reduce(vcat, permutedims(r["$key[$k]"])
    for k in 1:count(startswith("$key["), keys(r.index)))
end

# the resistor with which the package checks its blocks: it fits to every kind of terminal, as friction to a shaft
haskey(LC.REGISTRY, "library.leak") ||
    LC.register_block!(LC.partdef(EB.Leak))

"""
A block with a resistor from each of its terminals to the reference, drawn and put together by hand. Returns the largest
difference of a measured value relative to the largest value (at least 1), where it was, and the run of the Studio.
"""
function beside(b; stop = 0.02, points = 23)
    m, c = Model("circuit"), EB.Circuit()
    add_block!(m, "b", LC.librarytype(EB.blocktype(b)); settingsof(b)...)
    add_block!(m, "earth", "electrical.ground")
    EB.place!(c, "b", b)
    for (k, q) in enumerate(EB.terminals(b))
        add_block!(m, "r$k", "library.leak"; resistance = 10.0 + k)
        wires!(m, "b.$q" => "r$k.p", "r$k.n" => "earth.p")
        EB.place!(c, "r$k", EB.Leak(10.0 + k))
        EB.join!(c, "b.$q", "r$k.p")
        EB.ground!(c, "r$k.n")
    end
    inputs = [p.name => get(LibraryRuns.SPECIAL, (nameof(typeof(b)), p.name), someinput(p))
              for p in EB.outside(b)]
    for (name, waves) in inputs
        if waves isa Wave
            connect!(m, source!(m, name, waves) => "b.$name")
        else
            add_block!(m, "all_" * name, "control.mux"; n = length(waves))
            foreach(k -> connect!(m, source!(m, "$(name)_$k", waves[k]) => "all_$name.u$k"), eachindex(waves))
            connect!(m, "all_$name.y" => "b.$name")
        end
    end
    experiment!(m; tStop = stop, outputInterval = stop / points,
        reltol = 1e-10, abstol = 1e-12, limits = "none")
    r = simulate(m)
    r.status === :success || error("$(nameof(typeof(b))): $(r.message)")
    block = EB.CircuitBlock(c)
    h = Host.simulate(
        ["c" => block], [], stop; reltol = 1e-10, abstol = 1e-12, stops = r.t[2:end],
        inputs = ["c.b_$name" => (w isa Wave ? w : t -> [q(t) for q in w])
                  for (name, w) in inputs],
        maxstep = min(stop / 50, 1 / 50 / 12))
    at = [findlast(k == 1 ? <=(t + 1e-12) : ==(t), h.t) for (k, t) in enumerate(r.t)]
    worst, place = 0.0, ""
    names = [q.name for q in LC.partports(b, EB.about(b).group)[2] if q.kind === :signal]
    for (k, name) in enumerate(names)
        wanted = h.signals["c." * EB.outports(block)[k].name]
        got, largest = traces(r, "b.$name"), max(1.0, maximum(v -> maximum(abs, v), wanted))
        for i in eachindex(r.t)
            d = maximum(abs, got[:, i] .- vec(collect(wanted[at[i]]))) / largest
            d > worst && ((worst, place) = (
                d, "$name at t = $(r.t[i]): $(got[:, i]) instead of $(wanted[at[i]])"))
        end
    end
    return worst, place, r
end

@testset "every block with terminals, drawn and by hand" begin
    list = [T for T in EB.blocks() if T <: EB.TerminalBlock && T !== EB.OpenEnd]
    results = map(list) do T
        worst, place, r = beside(T())
        worst > 1e-7 && println(nameof(T), ": ", place)
        (worst, nameof(T))
    end
    worst, T = maximum(results)
    record("LB20", "$(length(list)) blocks with terminals against the package, worst: $T", worst, 1e-7)
end

"A random network of the older elements, or the same with an open end, which the package then calculates."
function network(rng; new)
    m, n = Model("network"), rand(rng, 3:6)
    add_block!(m, "earth", "electrical.ground")
    add_block!(m, "u", "control.sine"; amplitude = 5.0, frequency = 400.0)
    add_block!(m, "supply", "electrical.voltage_source")
    wires!(m, "u.y" => "supply.u", "supply.n" => "earth.p")
    pin = Dict{Int, String}(0 => "earth.p", 1 => "supply.p")
    k = 0
    function part!(a, b, kind)
        k += 1
        v = exp(randn(rng))
        type, prm = kind == 1 ? ("resistor", (; R = 100v)) :
                    kind == 2 ? ("capacitor", (; C = 1e-5v, x0 = randn(rng))) :
                    kind == 3 ? ("inductor", (; L = 0.05v, x0 = 0.01randn(rng))) :
                    ("resistor", (; R = 1000v))
        add_block!(m, "e$k", "electrical.$type"; prm...)
        for (node, q) in ((a, "p"), (b, "n"))
            haskey(pin, node) ? connect!(m, pin[node] => "e$k.$q") : (pin[node] = "e$k.$q")
        end
    end
    # a resistor from each node to the one before keeps every network solvable
    foreach(
        node -> (
            part!(node, node - 1, 1); part!(node, rand(rng, 0:(node - 1)), rand(rng, 1:4))), 2:n)
    part!(n, 0, 1)
    add_block!(m, "look", "electrical.voltmeter")
    wires!(m, "look.p" => pin[n], "look.n" => "earth.p")
    new && (add_block!(m, "end", "library.open_end"); connect!(m, "end.a" => pin[n]))
    experiment!(m; tStop = 0.02, outputInterval = 1e-3, reltol = 1e-10, abstol = 1e-12)
    return m
end

@testset "older elements, solved the old and the new way" begin
    worst = 0.0
    for seed in 1:20
        a, b = simulate(network(Xoshiro(seed); new = false)),
        simulate(network(Xoshiro(seed); new = true))
        # only a model with a block of the package counts switchings
        @test a.status === b.status === :success &&
              haskey(b.meta, "switchings") && !haskey(a.meta, "switchings")
        for s in a.signals
            worst = max(worst, maximum(abs, a[s.name] .- b[s.name]) /
                               max(1.0, maximum(abs, a[s.name])))
        end
    end
    record("LB21", "20 random networks, all voltages and currents", worst, 1e-7)
    # the other elements and their signs, in one circuit with a source of current
    function sensors(new)
        local m = Model("sensors")
        for (id, type, prm) in (("i", "current_source", (;)),
            ("r", "resistor", (; R = 50.0)), ("a", "ammeter", (;)),
            ("v", "voltmeter", (;)), ("earth", "ground", (;)))
            add_block!(m, id, "electrical.$type"; prm...)
        end
        add_block!(m, "u", "control.sine"; amplitude = 0.2, frequency = 100.0)
        wires!(m, "u.y" => "i.u", "i.p" => "a.p", "a.n" => "r.p",
            "v.p" => "r.p", "v.n" => "earth.p",
            "r.n" => "earth.p", "i.n" => "earth.p")
        new && (add_block!(m, "end", "library.open_end"); connect!(m, "end.a" => "r.p"))
        experiment!(m; tStop = 0.1)
        return simulate(m)
    end
    a, b = sensors(false), sensors(true)
    record("LB21", "sensors and a source of current",
        maximum(maximum(abs, a[s.name] .- b[s.name]) for s in a.signals), 1e-12)
end

@testset "three phases on one wire" begin
    function grid(how)
        local m = Model("three phases")
        for (id, type, prm) in (("wave", "library.three_phase_sine", (; amplitude = 325.0)),
            ("grid", "library.three_phase_voltage_source", (;)), (
            "line", "library.three_phase_impedance", (;)),
            ("load", "library.three_phase_load", (;)), ("earth", "electrical.ground", (;)))
            add_block!(m, id, type; prm...)
        end
        wires!(m, "wave.phases" => "grid.voltage", "grid.n" => "earth.p", "line.abc2" => "load.abc")
        if how == :thick
            connect!(m, "grid.abc" => "line.abc1")
        elseif how == :single
            wires!(m, "grid.a" => "line.a1", "grid.b" => "line.b1", "line.c1" => "grid.c")
        else                                # through two splitters, straight or with two phases exchanged
            add_block!(m, "x", "electrical.phase_splitter")
            add_block!(m, "y", "electrical.phase_splitter")
            wires!(m, "grid.abc" => "x.abc", "y.abc" => "line.abc1", "x.a" => "y.a")
            how == :crossed ? wires!(m, "x.b" => "y.c", "x.c" => "y.b") :
            wires!(m, "x.b" => "y.b", "x.c" => "y.c")
        end
        experiment!(m; tStop = 0.04, outputInterval = 1e-3)
        return m
    end
    r = Dict(q => simulate(grid(q)) for q in (:thick, :single, :straight, :crossed))
    i(q) = traces(r[q], "load.current")
    @test i(:thick) == i(:single) == i(:straight)
    @test maximum(abs, i(:crossed)[[1, 3, 2], :] .- i(:crossed)) > 1 &&
          !(i(:crossed) ≈ i(:thick))
    # inside a subsystem, with one thick wire in and one out
    m = grid(:thick)
    delete!(m.graph.wires, only(k
    for (k, w) in m.graph.wires if w.from[1] == "grid" && w.to[1] == "line"))
    add_block!(m, "s", "core.subsystem")
    add_block!(m, "s/in", "core.inport"; kind = "phases")
    add_block!(m, "s/out", "core.outport"; kind = "phases")
    add_block!(m, "s/x", "electrical.phase_splitter")
    connect!(m, "in.t" => "x.abc"; within = "s")
    connect!(m, "x.abc" => "out.t"; within = "s")
    wires!(m, "grid.abc" => "s.in", "s.out" => "line.abc1")
    @test traces(simulate(m), "load.current") == i(:thick)
    @test r[:thick].ledger["relativeResidual"] < 1e-8
end

@testset "controllers and circuits" begin
    function loop(measured)
        local m = Model("loop")
        for (id, type) in (("supply", "voltage_source"), ("coil", "inductor"), (
            "load", "resistor"))
            add_block!(m, id, "library.$type")
        end
        add_block!(m, "earth", "electrical.ground")
        add_block!(m, "wanted", "control.constant"; value = 1.0)
        add_block!(m, "error", "control.sum"; signs = "+-")
        add_block!(m, "gain", "control.gain"; K = 50.0)
        wires!(m, "wanted.y" => "error.u1", measured => "error.u2",
            "error.y" => "gain.u", "gain.y" => "supply.voltage",
            "supply.p" => "coil.a", "coil.b" => "load.p", "load.n" => "earth.p", "supply.n" => "earth.p")
        experiment!(m; tStop = 0.01)
        return m
    end
    # The circuit shows the voltage of its supply too. That depends on the controller, the current of the coil does not.
    m = loop("coil.current")
    @test isempty(problems(m))
    r = simulate(m)
    record(
        "LB22", "current of a coil under control against 50/60 A", abs(r["coil.current"][end] -
                                                                       5 / 6), 1e-6)
    @test maximum(abs, r["supply.voltage_out"] .- r["gain.y"]) < 1e-12
    d = only(problems(loop("supply.voltage_out")))
    @test d.code == "algebraic-loop" &&
          occursin("gain.y → supply.voltage_out", d.message) && "supply" in d.related
    # other values need no new code
    setparam!(m, "load.resistance", 20.0)
    @test simulate(m).meta["structuralCacheHit"]
end

@testset "mistakes in a circuit are explained at the block" begin
    function simple()
        local m = Model("simple")
        add_block!(m, "u", "control.constant"; value = 10.0)
        add_block!(m, "supply", "library.voltage_source"; name = "The supply")
        add_block!(m, "load", "library.resistor"; name = "The load")
        add_block!(m, "earth", "electrical.ground")
        wires!(m, "u.y" => "supply.voltage", "supply.p" => "load.p",
            "supply.n" => "load.n", "load.n" => "earth.p")
        return m
    end
    @test isempty(problems(simple()))
    m = simple()
    removeblock!(m, "earth")
    d = only(problems(m))
    @test occursin("The supply", d.message) && occursin("reference", d.message) &&
          d.block in ("supply", "load")
    @test d.code == "no-reference"
    # a wrong name of a port gets a suggestion
    m = simple()
    m.graph.wires["w9"] = OpenDynamics.Wire(
        "w9", ("load", "curent"), ("supply", "voltage"), Dict{String, Any}())
    @test any(d -> d.code == "unknown-port" && occursin("Did you mean current", d.hint), problems(m))
    m = simple()
    add_block!(m, "coil", "library.inductor"; name = "A coil")
    connect!(m, "coil.a" => "load.p")
    d = only(problems(m))
    @test d.code == "open-pin" && d.block == "coil" && d.port == "b" &&
          occursin("Open End", d.hint)
    m = simple()
    add_block!(m, "second", "library.voltage_source"; name = "Another supply")
    wires!(m, "u.y" => "second.voltage", "second.p" => "supply.p", "second.n" => "supply.n")
    d = only(problems(m))
    @test occursin("Another supply and The supply", d.message) ||
          occursin("The supply and Another supply", d.message)
    # kinds of terminals
    m = simple()
    add_block!(m, "three", "library.three_phase_load")
    connect!(m, "three.abc" => "load.p")
    d = first(filter(q -> q.code == "kind-mismatch", problems(m)))
    @test occursin("pin with three phases", d.message) && occursin("Phase Splitter", d.hint)
    connect!(m, "three.a" => "load.p")
    @test any(q -> q.code == "open-pin" && q.block == "three", problems(m))
    # signals at a circuit have units too
    m = simple()
    setparam!(m, "u.unit", "A")
    @test any(q -> q.code == "unit-mismatch" && q.block == "supply", problems(m))
    # a refusal at the start, when the first position of the valves is looked for
    m = simple()
    add_block!(m, "short", "library.ideal_switch"; name = "A short circuit")
    wires!(m, "u.y" => "short.gate", "short.a" => "supply.p", "short.b" => "supply.n")
    e = try
        simulate(m)
        nothing
    catch e
        e
    end
    @test e isa ModelError && occursin("A short circuit", first(e.diagnostics).message)
end

@testset "a drawn circuit as text" begin
    # a circuit of the library with an older source and sensors: the file gives the same as the drawing
    m = Model("filter")
    add_block!(m, "u", "control.constant"; value = 10.0)
    for (id, type, prm) in (("supply", "electrical.voltage_source", (;)),
        ("amps", "electrical.ammeter", (;)), (
        "coil", "electrical.inductor", (; L = 0.01, x0 = 0.2)),
        ("cap", "library.capacitor", (; capacitance = 1e-3)), (
        "load", "electrical.resistor", (; R = 5.0)),
        ("volts", "electrical.voltmeter", (;)), ("earth", "electrical.ground", (;)))
        add_block!(m, id, type; prm...)
    end
    wires!(m, "u.y" => "supply.u", "supply.p" => "amps.p",
        "amps.n" => "coil.p", "coil.n" => "cap.p",
        "cap.p" => "load.p", "volts.p" => "load.p", "volts.n" => "earth.p", "cap.n" => "earth.p",
        "load.n" => "earth.p", "supply.n" => "earth.p")
    experiment!(m; tStop = 0.05, outputInterval = 1e-3, reltol = 1e-10, abstol = 1e-12)
    text = LC.exportcircuit(m)
    @test occursin("supply_voltage [V] from u.y", text)
    c = EB.readcircuit(text)
    h = Host.simulate(
        ["c" => EB.CircuitBlock(c)], [], 0.05; reltol = 1e-10, abstol = 1e-12,
        stops = [0.05], inputs = ["c.supply_voltage" => (t -> 10.0)])
    r = simulate(m)
    record("LB23", "a circuit from its file against the drawing, voltage and current",
        max(abs(h.signals["c.volts_voltage"][end] - r["volts.v"][end]),
            abs(h.signals["c.amps_current"][end] - r["amps.i"][end])), 1e-8)
    # without any block of the library, calculated the older way: the same file
    old = Model("older")
    add_block!(old, "u", "control.constant"; value = 1.0)
    for (id, type) in (("i", "current_source"), ("r", "resistor"), ("earth", "ground"))
        add_block!(old, id, "electrical.$type")
    end
    wires!(old, "u.y" => "i.u", "i.p" => "r.p", "i.n" => "earth.p", "r.n" => "earth.p")
    c = EB.readcircuit(LC.exportcircuit(old))
    @test sort(c.names) == ["i", "r"] && Set(c.ground) == Set(["i.p", "r.n"])
    # the examples, as scripts that need only the package
    for name in ("buck-converter", "grid-with-fault", "inverter-with-valves")
        m = loadmodel(joinpath(@__DIR__, "..", "examples", "electrical", name * ".od.json"))
        space = Module()
        redirect_stdout(devnull) do
            Base.include_string(space, LC.exportcircuit(m; script = true))
        end
        drawn = EB.circuittext(EB.readcircuit(LC.exportcircuit(m)))
        @test EB.circuittext(Base.invokelatest(getglobal, space, :c)) == drawn
    end
    # two circuits: which one?
    add_block!(old, "u2", "control.constant")
    add_block!(old, "v2", "electrical.voltage_source")
    add_block!(old, "r2", "electrical.resistor")
    add_block!(old, "earth2", "electrical.ground")
    wires!(
        old, "u2.y" => "v2.u", "v2.p" => "r2.p", "v2.n" => "earth2.p", "r2.n" => "earth2.p")
    @test_throws ModelError LC.exportcircuit(old)
    @test occursin("r2 = Resistor", LC.exportcircuit(old; block = "r2"))
end

@testset "events that follow each other at one instant" begin
    # a chain of three flip-flops: each sets the next at the same instant, whatever the order of the blocks
    for ids in (("a", "b", "c"), ("c", "b", "a"))
        m = Model("chain")
        add_block!(m, "go", "control.step"; time = 0.01)
        add_block!(m, "off", "control.constant"; value = 0.0)
        for id in ids
            add_block!(m, id, "library.set_reset_flip_flop")
            connect!(m, "off.y" => "$id.reset")
        end
        wires!(m, "go.y" => "$(ids[1]).set", "$(ids[1]).on" => "$(ids[2]).set",
            "$(ids[2]).on" => "$(ids[3]).set")
        experiment!(m; tStop = 0.02, outputInterval = 1e-3)
        r = simulate(m)
        k = findlast(==(0.01), r.t)
        @test all(r["$id.on"][k] == 1 && r["$id.on"][findfirst(==(0.01), r.t)] == 0
        for id in ids)
    end
end

delete!(LC.REGISTRY, "library.leak")      # other tests compare the list of blocks

"Mean value of a signal over the times from a to b, with straight lines between its points."
function meanof(r, v, a, b)
    ks = findall(t -> a <= t <= b, r.t)
    area = sum((v[ks[j]] + v[ks[j + 1]]) / 2 * (r.t[ks[j + 1]] - r.t[ks[j]])
    for j in 1:(length(ks) - 1))
    return area / (r.t[ks[end]] - r.t[ks[1]])
end
function example(name)
    loadmodel(joinpath(@__DIR__, "..", "examples", "electrical", name * ".od.json"))
end

@testset "examples of the electrical library against formulas" begin
    # A link with direct voltage and modules in series. Each arm carries a third of the direct current, which
    # counts out of station 1 here. Half the difference of the arm voltages is what the station gives at 50 Hz:
    # the voltage of the grid and that of the coils between them, for 4 MW.
    r = simulate(example("direct-voltage-link"))
    a, b, w = 0.08, 0.1, 100pi                          # a whole period
    direct = -meanof(r, r["cable.current"], a, b)
    arms = [meanof(r, r["station1.arm_current[$k]"], a, b) for k in 1:6]
    record("LB40", "arms of the converter carry a third of the direct current",
        maximum(abs, arms ./ (direct / 3) .- 1), 0.08)
    half = (r["station1.arm_voltage[2]"] .- r["station1.arm_voltage[1]"]) ./ 2
    found = 2 * (meanof(r, half .* cos.(w .* r.t), a, b) -
             im * meanof(r, half .* sin.(w .* r.t), a, b))
    wanted = 3400 + (0.02 + im * w * 2e-3) * 4e6 / 1.5 / 3400
    record(
        "LB40", "  voltage of a station at 50 Hz, in size and angle", abs(found /
                                                                          wanted - 1), 0.03)

    # A drive: the torque needs a current of its size through the flux of the magnets.
    r = simulate(example("drive-at-weak-grid"))
    turn = 2pi / (4 * 250.0)                             # an electrical turn
    a, b = 0.239 - 8turn, 0.239
    amplitude = sqrt(2meanof(r, r["motor.current[1]"] .^ 2, a, b))
    torque = 18 + 1e-3 * 250                             # load and friction
    record(
        "LB41", "current of the motor for its torque", abs(amplitude /
                                                           (torque / (1.5 * 4 * 0.2)) -
                                                           1), 0.02)
    # What the grid gives goes into the shaft, the resistances and the diodes.
    given = meanof(r, sum(r["meter.current[$k]"] .* r["meter.voltage[$k]"] for k in 1:3), 0.2, 0.24)
    square(id) = meanof(r, sum(r["$id[$k]"] .^ 2 for k in 1:3), 0.2, 0.24)
    needed = torque * 250 + 0.2 * square("motor.current") + 0.05 * square("meter.current") +
             1.0 * meanof(r, sum(abs.(r["meter.current[$k]"]) for k in 1:3), 0.2, 0.24)     # 1 V at each diode
    record("LB41", "  power from the grid", abs(given / needed - 1), 0.02)

    # Solar cells: the largest power of the curve of a diode with two resistors, found by trying all voltages of the diode.
    r = simulate(example("solar-plant-with-fault"))
    n = 1.1 * 60 * 8.617333262145e-5 * 298.15
    best = maximum(range(0, 45; length = 100_001)) do diode
        i = 8 - 1e-9 * expm1(diode / n) - diode / 300
        (diode - 0.3i) * i
    end
    record("LB42", "the search finds the best point of the cells",
        abs(meanof(r, r["from_cells.y"], 0.4, 0.6) / 36best - 1), 0.01)
    # In the dip the support has priority: twice the missing part of the voltage, in rated currents.
    dip = meanof(r, r["loop.amplitude"], 0.68, 0.74)
    support = 1.5 * dip * min(2 * (1 - dip / 325) * 20, 24)
    record("LB42", "  reactive power in the dip",
        abs(meanof(r, r["to_grid.reactive"], 0.68, 0.74) / support - 1), 0.02)
end
