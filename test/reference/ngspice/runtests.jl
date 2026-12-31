# Circuits against ngspice.   julia --project=test/reference/ngspice test/reference/ngspice/runtests.jl
# This environment holds ngspice and nothing of the program. ngspice is used for these tests only.
using Test, LinearAlgebra, Random
include("ngspice.jl")
const PACKAGE = joinpath(@__DIR__, "../../../lib/ElectricalBlocks")
include(joinpath(PACKAGE, "src/ElectricalBlocks.jl"))
using .ElectricalBlocks
using .ElectricalBlocks.Circuits
using .ElectricalBlocks: Circuits, inports
include(joinpath(PACKAGE, "test/record.jl"))
include(joinpath(PACKAGE, "test/circuits/run.jl"))

# ---------------------------------------------------------------- switches and diodes with a straight characteristic: the same circuit in both programs

const OFF = 1e6                                            # resistance of an open switch in ngspice, which knows no other kind
number(v) = string(Float64(v))
"The netlist of a circuit whose switches follow `edges[k]`, the times at which gate k changes, beginning with an open switch."
function netlist(ps, s::Waves, edges, tend)
    lines, probes = String[], String[]
    for (k, p) in enumerate(ps)
        ends = "$(p.a) $(p.b)"
        if p.kind === :R
            push!(lines, "R$k $ends $(number(p.val))")
        elseif p.kind === :C
            push!(lines, "C$k $ends $(number(p.val)) IC=0")
        elseif p.kind === :L
            push!(lines, "L$k $ends $(number(p.val)) IC=0")
            push!(probes, "l$k#branch")
        elseif p.kind === :V
            f = s.w[p.k] / 2pi
            push!(lines,
                f == 0 ? "V$k $ends DC $(number(s.offset[p.k]))" :
                "V$k $ends SIN($(number(s.offset[p.k])) $(number(s.amplitude[p.k])) $(number(f)) 0 0 $(number(rad2deg(s.phase[p.k]))))")
        elseif p.kind === :D
            push!(lines, "B$k $ends I=max(0,(V($(p.a))-V($(p.b))-$(number(p.vf)))/$(number(p.val)))")
        elseif p.kind === :S
            points, v, w = ["0 0"], 0, 1e-11              # the gate voltage passes one half at the edge; with 1 ns here, the converter below differs by 1e-5
            for t in edges[p.k]
                push!(points, "$(number(t - w / 2)) $v", "$(number(t + w / 2)) $(1 - v)")
                v = 1 - v
            end
            push!(lines, "Vg$k g$k 0 PWL($(join(points, " ")) $(number(2tend)) $v)",
                "S$k $ends g$k 0 M$k",
                ".model M$k SW(RON=$(number(p.val)) ROFF=$(number(OFF)) VT=0.5 VH=0)")
        elseif p.kind === :VV
            push!(lines, "E$k $ends $(p.c) $(p.d) $(number(p.val))")
        elseif p.kind === :VI
            push!(lines, "G$k $ends $(p.c) $(p.d) $(number(p.val))")
        elseif p.kind in (:IV, :II)              # the current that controls flows through a source of 0 V
            push!(lines, "Vc$k $(p.c) $(p.d) 0",
                "$(p.kind === :IV ? "H" : "F")$k $ends Vc$k $(number(p.val))")
        elseif p.kind === :T
            push!(lines, "Et$k $(p.a) m$k $(p.c) $(p.d) $(number(p.val))",
                "Vt$k m$k $(p.b) 0",
                "Ft$k $(p.c) $(p.d) Vt$k $(number(-p.val))")
        elseif p.kind === :G
            push!(lines, "Ga$k $ends $(p.c) $(p.d) $(number(-1 / p.val))",
                "Gb$k $(p.c) $(p.d) $ends $(number(1 / p.val))")
        end
    end
    return replace(join(lines, "\n"), "V(0)" => "0"), probes
end
"The same circuit for the core: the leakage of an open switch is a resistor beside it, so a closed one gets a little more than RON."
function beside(ps)
    reduce(vcat,
        [p.kind === :S ?
         [switch(p.name, p.a, p.b; gate = p.k, r = 1 / (1 / p.val - 1 / OFF)),
             resistor(p.name * " open", p.a, p.b, OFF)] : [p] for p in ps])
end

"Largest difference of all node voltages and coil currents at the end, relative to the largest of the run."
function difference(ps, s, edges, tend; step, method = "trap")
    c = Network(beside(ps))
    q = travel(c, s, t -> [isodd(count(<(t), e)) for e in edges],
        sort!(reduce(vcat, edges; init = Float64[])), tend)
    u = inputs(s, tend)
    text, coils = netlist(ps, s, edges, tend)
    nodes = 1:c.nodes
    out = NgSpice.transient(text, [string.(nodes); coils]; tstop = tend, step,
        options = "reltol=1e-6 abstol=1e-11 vntol=1e-8 method=$method")
    A, b = zeros(length(c.parts), c.nodes), zeros(length(c.parts))
    for (k, p) in enumerate(c.parts)
        p.a > 0 && (A[k, p.a] += 1)
        p.b > 0 && (A[k, p.b] -= 1)
        b[k] = branch(c, k, q.x, q.z, u)[1]
    end
    potential = A \ b
    volts = maximum(abs(out[1 + n][end] - potential[n]) for n in nodes) /
            maximum(maximum(abs, out[1 + n]) for n in nodes)
    amps = [out[1 + c.nodes + j][end] - branch(c, k, q.x, q.z, u)[2]
            for (j, k) in enumerate(findall(p -> p.kind === :L, c.parts))]
    full = maximum(maximum(abs, out[1 + c.nodes + j]) for j in eachindex(coils); init = 1e-12)
    return max(volts, maximum(abs, amps; init = 0.0) / full), q.changes
end

@testset "converter with a switch and a diode" begin
    T, N = 2e-5, 12
    ps = [source("V1", 1, 0; input = 1), switch("S1", 1, 2; gate = 1, r = 0.02),
        diode("D1", 0, 2; r = 0.03, vf = 0.7), inductor("L1", 2, 3, 100e-6),
        capacitor("C1", 3, 0, 20e-6), resistor("R1", 3, 0, 4.0), resistor("R2", 2, 0, 1e4)]
    e, n = difference(ps, constant(48.0),
        [reduce(vcat, [[(k + 0.05) * T, (k + 0.45) * T] for k in 0:(N - 1)])],
        N * T; step = "0.01u")
    record("N01", "buck converter, $n changes of position", e, 1e-5)
end
@testset "three-phase rectifier" begin
    w = 2pi * 50
    ps = [[source("V$j", j, 0; input = j) for j in 1:3];
          [inductor("L$j", j, 3 + j, 2e-3) for j in 1:3];
          [diode("DH$j", 3 + j, 7; r = 0.02, vf = 0.7) for j in 1:3];
          [diode("DL$j", 8, 3 + j; r = 0.02, vf = 0.7) for j in 1:3];
          resistor("R1", 7, 8, 20.0); capacitor("C1", 7, 8, 200e-6);
          [resistor("RG$j", 3 + j, 0, 1e5) for j in 1:3]; resistor("RG7", 7, 0, 1e5);
          resistor("RG8", 8, 0, 1e5)]
    e, n = difference(
        ps, Waves(zeros(3), fill(325.0, 3), fill(w, 3), [0, -2pi / 3, 2pi / 3]),
        Vector{Float64}[], 0.03; step = "2u")
    record("N02", "diode bridge with coils and a capacitor, $n changes", e, 1e-5)
end
@testset "random circuits" begin
    worst, ran, changes = 0.0, 0, 0
    for seed in 1:40
        rng = Xoshiro(seed)
        nn, tend = rand(rng, 3:5), 2e-3
        between(lo, hi) = 10.0^(lo + (hi - lo) * rand(rng))
        ps, edges = [
            source("V1", nn + 1, 0; input = 1), resistor("Rs", nn + 1, 1, between(-0.5, 1))],
        Vector{Float64}[]
        for n in 1:nn
            push!(ps, resistor("R$n", n, 0, between(1, 3)))
        end
        for k in 1:rand(rng, 5:9)
            a = rand(rng, 0:nn)
            b = rand(rng, setdiff(0:nn, a))
            q = rand(rng)
            if q < 0.2
                push!(ps, inductor("L$k", a, b, between(-3.5, -2)))
            elseif q < 0.4
                push!(ps, capacitor("C$k", a, b, between(-6, -4.5)))
            elseif q < 0.8
                push!(ps, diode(
                    "D$k", a, b; r = between(-2, 0), vf = rand(rng, (0.0, 0.7))))
            else
                push!(edges, sort!(tend .* rand(rng, 4)))
                push!(ps, switch("S$k", a, b; gate = length(edges), r = between(-2, 0)))
            end
        end
        e, n = try
            difference(ps,
                Waves([0.0], [10 + 90rand(rng)], [2pi * rand(rng, (400.0, 1000.0))], [0.0]),
                edges,
                tend;
                step = "0.05u")
        catch err
            println("      $seed: ", first(sprint(showerror, err), 200))
            continue
        end
        ran += 1
        changes += n
        e > 1e-5 && println("      $seed: $e after $n changes")
        worst = max(worst, e)
    end
    println("      $ran circuits, $changes changes of position")
    record("N03", "random circuits, largest difference", worst, 1e-5)
    @test ran == 40
end

@testset "controlled sources, transformers and gyrators" begin
    # An amplifier with a strong feedback, a filter and a diode at its output
    ps = [
        source("V1", 1, 0; input = 1), resistor("R1", 1, 2, 1e3), resistor("R2", 2, 3, 1e4),
        capacitor("C2", 2, 3, 1e-9), voltage_to_voltage("A", 3, 0, 0, 2, 1e4),
        diode("D1", 3, 4; r = 1.0, vf = 0.7), capacitor("C1", 4, 0, 1e-7),
        resistor("R3", 4, 0, 5e3)]
    e, n = difference(
        ps, Waves([0.0], [1.0], [2pi * 3e3], [0.0]), Vector{Float64}[], 1e-3; step = "0.05u")
    record("N06", "rectifier behind an amplifier, $n changes", e, 1e-5)
    worst, ran, kinds, changes = 0.0, 0, Dict{Symbol, Int}(), 0
    for seed in 1:25
        rng = Xoshiro(seed)
        nn, tend = rand(rng, 4:6), 2e-3
        between(lo, hi) = 10.0^(lo + (hi - lo) * rand(rng))
        ps = [
            source("V1", nn + 1, 0; input = 1), resistor("Rs", nn + 1, 1, between(-0.5, 1))]
        for n in 1:nn
            push!(ps, resistor("R$n", n, 0, between(1, 3)))
        end
        pair() = (a = rand(rng, 0:nn); (a, rand(rng, setdiff(0:nn, a))))
        for k in 1:rand(rng, 6:9)
            q, name, ends = rand(rng), "P$k", pair()
            if q < 0.2
                push!(ps, inductor(name, ends..., between(-3.5, -2)))
            elseif q < 0.4
                push!(ps, capacitor(name, ends..., between(-6, -4.5)))
            elseif q < 0.55 || count(Circuits.twosided, ps) == 3      # with more, ngspice may not come to an end
                push!(ps, diode(name, ends...; r = between(-2, 0), vf = 0.7))
            else
                make, g = rand(rng,
                    ((voltage_to_voltage, 1.0), (voltage_to_current, 0.01),
                        (current_to_voltage, 10.0), (current_to_current, 0.5),
                        (transformer, 1.0), (gyrator, 30.0)))
                push!(ps, make(name, ends..., pair()..., g * between(-1, 0.5)))
            end
        end
        c = try
            Network(ps)
        catch err
            err isa Refusal ? continue : rethrow()
        end
        # Some of these oscillate and grow without end. Those that stay small are compared.
        s = Waves([0.0], [10 + 90rand(rng)], [2pi * rand(rng, (400.0, 1000.0))], [0.0])
        y = try
            travel(c, s, t -> Bool[], Float64[], tend)
        catch err
            println("      $seed: ", first(sprint(showerror, err), 200))
            continue
        end
        maximum(abs, y.x; init = 0.0) < 1e4 || continue
        e, n = try
            difference(ps, s, Vector{Float64}[], tend; step = "0.05u")
        catch err
            # Loops of capacitors with sources or transformers stop ngspice, not the core.
            message = replace(first(sprint(showerror, err), 160), '\n' => ' ')
            println("      $seed: no comparison, $message")
            continue
        end
        e > 1e-5 && println("      $seed: $e after $n changes")
        ran += 1
        changes += n
        foreach(p -> kinds[p.kind] = get(kinds, p.kind, 0) + 1, ps)
        worst = max(worst, e)
    end
    println("      $ran circuits, $changes changes of position, ",
        join(
            ["$(get(kinds, k, 0)) $k" for k in (:VV, :VI, :IV, :II, :T, :G)], ", "))
    record("N07", "random circuits with them, largest difference", worst, 1e-5)
    @test ran >= 20
end

# ---------------------------------------------------------------- parts with a law of their own

using .ElectricalBlocks: VOLT_PER_KELVIN
const EB = ElectricalBlocks
"The circuit from its start values, with the classical Runge-Kutta method and a fixed step."
function march(c, voltage, tend, steps)
    x, z, h = initialstates(c), initialmemory(c), tend / steps
    rates(x, t) = derivatives!(similar(x), c, x, z, voltage(t))
    commutate!(x, z, c, voltage(0.0), Bool[])
    for n in 0:(steps - 1)
        t = n * h
        k1 = rates(x, t)
        k2 = rates(x + h / 2 * k1, t + h / 2)
        k3 = rates(x + h / 2 * k2, t + h / 2)
        k4 = rates(x + h * k3, t + h)
        x += h / 6 * (k1 + 2k2 + 2k3 + k4)
    end
    return x, z
end
# ngspice adds 1e-12 S to each junction.
const DIODE = EB.ExponentialDiode()
diodelaw(v, s) = ((i, g) = EB.law(DIODE, 1, v, s); (i + 1e-12v, g + 1e-12))
exponential(name, a, b) = law(name, a, b, diodelaw; usual = 2.6)
const MODEL = ".model D D(IS=1e-14 N=1)"
const FINE = "reltol=1e-6 abstol=1e-11 vntol=1e-8 method=gear maxord=2"

@testset "exponential diodes" begin
    c = Network([source("V1", 1, 0; input = 1), resistor("R1", 1, 2, 1.0),
        capacitor("C1", 3, 4, 100e-6), resistor("R2", 3, 4, 100.0), resistor("R3", 4, 0, 1e3),
        exponential("D1", 2, 3), exponential("D2", 0, 3), exponential("D3", 4, 2), exponential("D4", 4, 0)])
    x, = march(c, t -> [20sin(2pi * 50t)], 0.055, 5500)
    t, a, b = NgSpice.transient(
        "V1 1 0 SIN(0 20 50)\nR1 1 2 1\nC1 3 4 100u IC=0\nR2 3 4 100\nR3 4 0 1k\nD1 2 3 D\nD2 0 3 D\nD3 4 2 D\nD4 4 0 D\n$MODEL",
        ["3", "4"]; tstop = 0.055, step = "1u", options = FINE)
    record("N04", "rectifier bridge with a smoothing capacitor",
        abs(x[1] / (a[end] - b[end]) - 1), 1e-5)
    c = Network([source("V1", 1, 0; input = 1), resistor("R1", 1, 2, 1e3),
        resistor("R2", 2, 3, 100.0), inductor("L1", 3, 0, 0.1), exponential("D1", 2, 0),
        exponential("D2", 0, 2)])
    u = t -> [5sin(2pi * 200t)]
    x, z = march(c, u, 0.0112, 5600)
    t, v, i = NgSpice.transient(
        "V1 1 0 SIN(0 5 200)\nR1 1 2 1k\nR2 2 3 100\nL1 3 0 0.1 IC=0\nD1 2 0 D\nD2 0 2 D\n$MODEL",
        ["2", "l1#branch"]; tstop = 0.0112, step = "0.2u", options = FINE)
    record("N05", "voltage limiter without any capacitor",
        max(abs(branch(c, 5, x, z, u(0.0112))[1] / v[end] - 1), abs(x[1] / i[end] - 1)), 1e-5)
end

@testset "varistor, polynomial sources and a variable resistor" begin
    zno = EB.Varistor(30.0, 1e-3, 25.0)
    c = Network([source("V1", 1, 0; input = 1),
        resistor("R1", 1, 2, 10.0), inductor("L1", 2, 3, 1e-3),
        law("Z1", 3, 0, (v, s) -> EB.law(zno, 1, v, s); usual = 30.0), capacitor("C1", 3, 0, 1e-6),
        # two controls, with the products of both, that act back on their own circuit
        voltage_function(
            "E1", 4, 0, (q, s) -> EB.polynomial([0.5, 0.2, 100.0, 1e-3, 0.4, -20.0], q);
            reads = [(5, :v), (2, :i)]),
        resistor("R2", 4, 3, 200.0),
        current_function("G1", 0, 3, (q, s) -> EB.polynomial([0.0, -1e-3, 0.0, -2e-6], q);
            reads = [(5, :v)]),
        law("P1", 3, 0, (i, s) -> EB.ohm(s[1], i);
            usual = 100.0, over = :current, signals = [2])])
    w = 2pi * 1e3
    u = t -> [60sin(w * t), 100 + 80sin(3w * t)]
    x, z = march(c, u, 2.3e-3, 23_000)
    t, v, i = NgSpice.transient(
        """V1 1 0 SIN(0 60 1000)
R1 1 2 10
Vs 2 5 0
L1 5 3 1m IC=0
B1 3 0 I=1m*sgn(V(3))*(abs(V(3))/30)^25
C1 3 0 1u IC=0
B2 4 0 V=0.5+0.2*V(3)+100*I(Vs)+1m*V(3)*V(3)+0.4*V(3)*I(Vs)-20*I(Vs)*I(Vs)
R2 4 3 200
B3 0 3 I=-1m*V(3)-2u*V(3)*V(3)*V(3)
B4 3 0 I=V(3)/(100+80*sin(6283.185307179586*3*time))""", ["3", "l1#branch"];
        tstop = 2.3e-3, step = "0.02u", options = FINE)
    record("N09", "varistor, sources that are polynomials, variable resistor",
        max(abs(x[2] - v[end]) / maximum(abs, v), abs(x[1] - i[end]) / maximum(abs, i)), 1e-5)
end

# The small simulator of the package's own tests. It loads the package by name, which this
# environment does not know.
module Runs
load(e) = e == :(using ElectricalBlocks) ? :(using ..ElectricalBlocks) : e
include(load, joinpath(@__DIR__, "../../../lib/ElectricalBlocks/test/host.jl"))
end

@testset "blocks with laws beside ideal switches" begin
    # A converter whose freewheeling diode has the exponential law, and a controlled switch with a
    # hysteresis that loads the output while it overshoots. The output settles near 19 V.
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "valve", IdealSwitch(0.02))
    place!(c, "freewheel", ExponentialDiode(1e-12, 1.0, 0.01, 300.15))
    place!(c, "coil", Inductor(100e-6))
    place!(c, "output", Capacitor(20e-6))
    place!(c, "load", Resistor(4.0))
    place!(c, "guard", VoltageControlledSwitch(; threshold = 21.0, hysteresis = 2.0, resistance = 0.5))
    place!(c, "drain", Resistor(3.0))
    join!(c, "supply.p", "valve.a")
    join!(c, "valve.b", "coil.a", "freewheel.cathode")
    join!(c, "coil.b", "output.p", "load.p", "guard.p", "guard.control_p")
    join!(c, "guard.n", "drain.p")
    ground!(c, "supply.n", "freewheel.anode", "output.n",
        "load.n", "drain.n", "guard.control_n")
    b = CircuitBlock(c; outputs = ("load.voltage", "coil.current", "guard.current"))
    T, N, D = 2e-5, 25, 0.45
    edges = [(k + d) * T for k in 0:(N - 1) for d in (0.05, D)]
    r = Runs.simulate(["b" => b], [], N * T; stops = edges, maxstep = T / 50,
        inputs = ["b.supply_voltage" => t -> 48.0,
            "b.valve_gate" => t -> Float64(isodd(count(<=(t), edges)))])
    points = ["0 0"]
    for (k, t) in enumerate(edges)
        push!(points, "$(t - 5e-12) $(1 - isodd(k))", "$(t + 5e-12) $(Int(isodd(k)))")
    end
    _, v, i = NgSpice.transient(
        """V1 1 0 DC 48
Vg g 0 PWL($(join(points, " ")) 1 0)
S1 1 2 g 0 M1
.model M1 SW(RON=0.02 ROFF=1e9 VT=0.5 VH=0)
D1 0 2 DX
.model DX D(IS=1e-12 N=1 RS=0.01)
L1 2 3 100u IC=0
C1 3 0 20u IC=0
R1 3 0 4
S2 3 4 3 0 M2
.model M2 SW(RON=0.5 ROFF=1e9 VT=21 VH=1)
R2 4 0 3""", ["3", "l1#branch"]; tstop = N * T, step = "0.5n", options = FINE)
    # ngspice turns a switch at the end of a step. With 4, 2, 1 and 0.5 ns the difference is
    # 1.9e-5, 1.0e-5, 2.2e-6 and 7.8e-8, so its step has to be short here.
    turned = count(!=(0), diff(r["b.guard_current"] .> 0))
    record("N10",
        "exponential diode and controlled switch in a converter, turned $turned times",
        max(abs(last(r, "b.load_voltage") / v[end] - 1), abs(last(r, "b.coil_current") -
                                                             i[end]) / maximum(i)), 1e-5)
    @test turned >= 2
end

# ---------------------------------------------------------------- blocks of the electronics

"The parts of a circuit made of blocks. Each diode gets a resistance, because ngspice needs one."
function flat(blocks, joints, ground)
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b), blocks)
    foreach(q -> join!(c, split(q)...), joints)
    ground!(c, split(ground)...)
    return map(ElectricalBlocks.network(c)[1].parts) do p
        p.kind === :D ? diode(p.name, p.a, p.b; r = 1.0, p.vf) : p
    end
end
@testset "amplifiers at their limit" begin
    # An inverting amplifier with a gain of 10 and 1 MHz, fed with 3 V. It is at its limit for most
    # of the time. Once with fixed limits, once between two supplies.
    joints = ["in.p r1.p", "r1.n amp.in_n r2.p", "r2.n amp.out load.p"]
    rest = ["in" => VoltageSource(), "r1" => Resistor(1e3), "r2" => Resistor(1e4),
        "load" => Resistor(2e3)]
    w = 2pi * 1e4
    for (supply, extra, wires, more, offset) in (("fixed", [], String[], "", Float64[]),
        ("terminals", ["plus" => VoltageSource(), "minus" => VoltageSource()],
        ["plus.p amp.p", "minus.p amp.n"], " plus.n minus.n", [12.0, -12.0]))
        ps = flat(
            [rest; "amp" => OperationalAmplifier(; gain = 1e4, supply); extra],
            [joints; wires], "in.n amp.in_p load.n" * more)
        n = length(offset)
        s = Waves([0.0; offset], [3.0; zeros(n)], [w; zeros(n)], zeros(n + 1))
        # Only the end of a run is compared. At the limit the voltages follow from the rails alone,
        # so two runs end just after the amplifier has left it, and in the middle of the swing.
        for (tend, place) in ((1.45e-4, "after leaving it"), (1.5e-4, "in the swing"), (
            1.7e-4, "at it"))
            e, changes = difference(ps, s, Vector{Float64}[], tend; step = "0.01u")
            record("EL20", "amplifier and its limit, $supply, $place, $changes changes", e, 1e-5)
        end
    end
end

@testset "timer and crystal" begin
    # The timer as an oscillator. In ngspice the discharge is a switch with two thresholds.
    V, Ra, Rb, C, Rd = 9.0, 4.7e3, 1e4, 1e-8, 20.0
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b),
        ["t" => ThresholdTimer(; delay = 0.0, discharge_resistance = Rd),
            "rail" => SupplyRail(voltage = V), "a" => Resistor(Ra), "b" => Resistor(Rb),
            "c" => Capacitor(C), "e1" => OpenEnd(), "e2" => OpenEnd()])
    foreach(q -> join!(c, split(q)...),
        ["rail.v t.p t.reset a.p", "a.n b.p t.discharge",
            "b.n c.p t.trigger t.threshold",
            "t.control e1.a", "t.out e2.a"])
    ground!(c, "t.n", "c.n")
    worst = 0.0
    for tend in (9.3e-4, 1e-3)              # while it falls, and while it rises
        s = Runs.simulate(["c" => CircuitBlock(c; outputs = "c.voltage")], [], tend)
        out = NgSpice.transient(
            """
            V1 1 0 DC $V
            R1 1 2 $Ra
            R2 2 3 $Rb
            C1 3 0 $C IC=0
            S1 2 0 3 0 M1
            .model M1 SW(RON=$Rd ROFF=1e12 VT=$(V / 2) VH=$(V / 6))""",
            ["3"]; tstop = tend, step = "5n",
            options = "reltol=1e-6 abstol=1e-11 vntol=1e-8 method=trap")
        worst = max(worst, abs(out[2][end] - last(s, "c.c_voltage")) / V)
    end
    record("EL22", "timer as an oscillator, voltage of its capacitor", worst, 1e-4)
    # A crystal near its series resonance, for 50 periods. The nodes of its meters have no voltage
    # that `difference` could know, so voltage and current are compared here.
    f, R = 1e5, 2e4
    b = Crystal(series_frequency = f, resistance = 2e3, series_capacitance = 1e-13,
        parallel_capacitance = 5e-12)
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b),
        ["in" => VoltageSource(), "r" => Resistor(R), "q" => b])
    foreach(q -> join!(c, split(q)...), ["in.p r.p", "r.n q.a"])
    ground!(c, "in.n", "q.b")
    tend = 50.2 / f
    s = Runs.simulate(
        ["c" => CircuitBlock(c; outputs = ("q.voltage", "q.motion_current"))], [], tend;
        inputs = ["c.in_voltage" => t -> sin(2pi * 1.0002f * t)])
    out = NgSpice.transient(
        """
        V1 1 0 SIN(0 1 $(1.0002f))
        R1 1 2 $R
        C1 2 0 5e-12 IC=0
        L1 2 3 $(1 / ((2pi * f)^2 * 1e-13)) IC=0
        C2 3 4 1e-13 IC=0
        R2 4 0 2e3""", ["2", "l1#branch"]; tstop = tend, step = "4n",
        options = "reltol=1e-6 abstol=1e-11 vntol=1e-8 method=trap")
    record("EL23", "crystal near its resonance, 50 periods",
        max(abs(out[2][end] - last(s, "c.q_voltage")) / maximum(abs, out[2]),
            abs(out[3][end] - last(s, "c.q_motion_current")) / maximum(abs, out[3])), 1e-4)
end
@testset "controlled switches" begin
    # A sine closes and opens the switch, which charges a capacitor beside a resistor. The run ends
    # while the switch is closed, and while it is open.
    E, R, C, r, open_, mid, half = 10.0, 100.0, 2e-7, 5.0, 1e5, 0.8, 0.3
    worst = 0.0
    for (T, source, control) in (
            (VoltageControlledSwitch, VoltageSource(), "S1 1 2 3 0 M1\nVc 3 0"),
            (CurrentControlledSwitch, CurrentSource(), "W1 1 2 Vm M1\nIc 0 3")),
        tend in (2.2e-4, 2.7e-4)

        b = T(; threshold = mid, hysteresis = 2half, resistance = r, open_resistance = open_)
        c = Circuit()
        foreach(((name, b),) -> place!(c, name, b),
            ["in" => source, "k" => b, "rail" => SupplyRail(voltage = E),
                "load" => Resistor(R), "cap" => Capacitor(C)])
        first_, second = source isa CurrentSource ? ("n", "p") : ("p", "n")
        foreach(q -> join!(c, split(q)...),
            ["in.$first_ k.control_p", "rail.v k.p", "k.n load.p cap.p"])
        ground!(c, "in.$second", "k.control_n", "load.n", "cap.n")
        block = CircuitBlock(c; outputs = "cap.voltage")
        s = Runs.simulate(["c" => block], [], tend; maxstep = 2e-6,
            inputs = ["c." * inports(block)[1].name => t -> 3sin(2pi * 1e4 * t)])
        kind, unit = T === VoltageControlledSwitch ? ("SW", "V") : ("CSW", "I")
        out = NgSpice.transient(
            """
            V1 1 0 DC $E
            $control SIN(0 3 1e4)
            $(unit == "I" ? "Vm 3 0 DC 0" : "R3 3 0 1k")
            R1 2 0 $R
            C1 2 0 $C IC=0
            .model M1 $kind(RON=$(1 / (1 / r + 1 / open_)) ROFF=$open_ $(unit)T=$mid $(unit)H=$half)""",
            ["2"]; tstop = tend, step = "2n",
            options = "reltol=1e-6 abstol=1e-11 vntol=1e-8 method=trap")
        worst = max(worst, abs(out[2][end] - last(s, "c.cap_voltage")) / E)
    end
    record("EL27", "switches controlled by a voltage and a current", worst, 1e-4)
end

# ---------------------------------------------------------------- sources that make their waves themselves

"The six waves: settings of our block, and the same source for ngspice, times s. It counts phases in degrees."
const SPICE_WAVES = [
    ("constant", (; wave = "constant", offset = 3.0), s -> "DC $(3s)"),
    ("sine",
        (; wave = "sine", offset = 1.0, amplitude = 5.0,
            frequency = 7e3, delay = 1e-4, damping = 2e3),
        s -> "SIN($s $(5s) 7k 0.1m 2k)"),
    ("sine with a phase",
        (; wave = "sine", offset = 1.0, amplitude = 5.0,
            frequency = 7e3, damping = 2e3, phase = pi / 6),
        s -> "SIN($s $(5s) 7k 0 2k 30)"),
    ("pulse",
        (; wave = "pulse", offset = -1.0, amplitude = 6.0, delay = 3e-5,
            rise_time = 2e-5, fall_time = 4e-5, width = 5e-5, period = 2.3e-4),
        s -> "PULSE($(-s) $(5s) 30u 20u 40u 50u 230u)"),
    ("exponential",
        (; wave = "exponential", offset = 1.0, amplitude = 4.0, delay = 5e-5,
            width = 3e-4, rise_time_constant = 8e-5, fall_time_constant = 1.5e-4),
        s -> "EXP($s $(5s) 50u 80u 350u 150u)"),
    ("points",
        (; wave = "points", times = [0.0, 1e-4, 1.5e-4, 4e-4],
            values = [1.0, 6.0, -2.0, 3.0]),
        s -> "PWL(0 $s 0.1m $(6s) 0.15m $(-2s) 0.4m $(3s))"),
    ("frequency modulation",
        (; wave = "frequency modulation", offset = 1.0, amplitude = 5.0,
            frequency = 9e3, modulation_index = 4.0, modulation_frequency = 1.5e3),
        s -> "SFFM($s $(5s) 9k 4 1.5k)")]

@testset "sources with a wave" begin
    # Into a resistor and a capacitor, in series for a voltage and side by side for a current.
    # Compared at several moments, some of them just before the end of a pulse or a line.
    R, C, moments = 1e3, 1e-7, [9e-5, 2.4e-4, 3.9e-4, 7.7e-4]
    worst = Dict("V" => 0.0, "I" => 0.0)
    for (name, kw, text) in SPICE_WAVES, (kind, scale) in (("V", 1.0), ("I", 1e-3)),
        tend in moments
        c = Circuit()
        if kind == "V"
            place!(c, "in", WaveVoltageSource(; kw...))
            place!(c, "r", Resistor(R))
            place!(c, "c", Capacitor(C))
            join!(c, "in.p", "r.p")
            join!(c, "r.n", "c.p")
            ground!(c, "in.n", "c.n")
        else
            small = (; kw...,
                (k => getfield(kw, k) * scale
                for k in (:offset, :amplitude, :values) if haskey(kw, k))...)
            place!(c, "in", WaveCurrentSource(; small...))
            place!(c, "r", Resistor(R))
            place!(c, "c", Capacitor(C))
            join!(c, "in.n", "r.p", "c.p")
            ground!(c, "in.p", "r.n", "c.n")
        end
        r = Runs.simulate(["c" => CircuitBlock(c; outputs = "c.voltage")], [], tend)
        lines = kind == "V" ? "V1 1 0 $(text(1.0))\nR1 1 2 1k\nC1 2 0 100n IC=0" :
                "I1 0 2 $(text(1e-3))\nR1 2 0 1k\nC1 2 0 100n IC=0"
        out = NgSpice.transient(lines, ["2"]; tstop = tend, step = "0.02u",
            options = "reltol=1e-6 abstol=1e-13 vntol=1e-9 method=trap")
        e = abs(last(r, "c.c_voltage") - out[2][end]) / 6
        e > 1e-5 &&
            println("      $name, $kind, $tend: ", last(r, "c.c_voltage"), " against ", out[2][end])
        worst[kind] = max(worst[kind], e)
    end
    record("N08", "seven waves of a voltage source, relative", worst["V"], 1e-5)
    record("N08", "seven waves of a current source, relative", worst["I"], 1e-5)
end
