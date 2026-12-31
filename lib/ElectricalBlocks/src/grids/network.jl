# A network of lines, transformers and loads in phasors, with the machines behind their stators.
#
# All voltages follow at once from the voltages behind the stators of the machines. What is linear
# and does not turn stands in one matrix, in which each bus knows only its neighbours. What is left
# are currents at some buses that depend on the voltage there:
#
# - loads with constant current or constant power;
# - the part of a machine that differs between its axes. With the admittances a and b, the stator
#   gives I = a D + b exp(2jδ) conj(D), where D is the voltage across it. The first part stands in
#   the matrix. The second one is zero if both axes have the same reactance.
#
# With them the voltages are found by Newton's method, for all buses together. It begins where all
# loads are impedances, and there the matrix is already prepared. The order of the buses in all
# solutions is found once, when the block is made (see elimination.jl).
#
# A machine whose stator saturates (see saturable.jl) belongs to them with all of its current that
# the matrix does not hold.
#
# Faults and outages have times that are known in advance. Between them the network does not
# change, so there is one solved matrix for each stage.
#
# Faults of one or two phases are described by symmetrical components. Only the positive sequence
# has sources. Where the network is balanced, the three sequences do not know of each other; they
# meet at the faults. So the negative and the zero sequence are solved together with the
# conditions of all faults, for one volt of positive sequence at each of them. What the faults
# then draw is an admittance between their places in the positive sequence, and nothing else
# changes in this block. The torque with which negative sequence currents brake a machine is left
# out, as is usual.

"""
One end of a line: the current into it is `own` times the voltage of its bus plus `far` times that of
the node `next`. This is the bus at the other end, or the nearest short circuit along the line. Such
places have the numbers after the last bus.
"""
struct LineEnd
    bus::Int
    next::Int
    own::ComplexF64
    far::ComplexF64
end
"""
The network in one stage. Its nodes are the buses, and after them the places of short circuits along
lines. For the voltages v of all nodes, the current that flows into the network at node i is the
product of row i of the matrix with v. At nodes that are held the row says v = `right` instead.
"""
struct Stage
    order::Elimination
    matrix::Vector{Pair_{Float64}}     # in the places of the elimination
    ready::Vector{Pair_{Float64}}      # factors of the same with all loads as impedances
    first::Vector{Int}                 # and once more row by row, without the places that stay zero
    column::Vector{Int}
    value::Vector{ComplexF64}
    right::Vector{ComplexF64}
    held::Vector{Bool}
    island::Vector{Int}                # nodes with the same number feel each other
    machines::Vector{Bool}
    loads::Vector{Bool}
    active::Vector{Int}                # buses whose currents depend on their voltage
    places::Vector{Int}                # of the faults of one and two phases
    negative::Matrix{ComplexF64}       # voltages of the negative and the zero sequence at all buses,
    zero::Matrix{ComplexF64}           # for one volt of positive sequence at each of these places
    ends::Vector{NTuple{2, LineEnd}}   # of each line
end
nodes(s::Stage) = length(s.right)
"What a solution needs of memory. One is kept, so that none is allocated between events."
mutable struct GridWork{T}
    const v::Vector{Complex{T}}        # voltages of all nodes
    const source::Vector{Complex{T}}   # currents of the machines that do not depend on them
    const current::Vector{Complex{T}}  # those that do, and their slopes for v and conj(v)
    const own::Vector{Complex{T}}
    const other::Vector{Complex{T}}
    const gap::Vector{Complex{T}}
    const spare::Vector{Complex{T}}
    const factors::Vector{Pair_{T}}
end
function GridWork{T}(nodes_, coefficients) where {T}
    return GridWork{T}((zeros(Complex{T}, nodes_) for _ in 1:7)...,
        fill((zero(T), zero(T), zero(T), zero(T)), coefficients))
end
mutable struct GridPool
    @atomic plain::Union{Nothing, GridWork{Float64}}
end

"Synchronous machines, lines, transformers and loads as one network in phasors."
struct GridNetwork <: SignalBlock
    buses::Int
    lines::Matrix{Float64}
    machines::Matrix{Float64}
    stiff::Matrix{Float64}
    shunts::Matrix{Float64}
    loads::Matrix{Float64}
    lowest_voltage::Float64
    bus_faults::Matrix{Float64}
    bus_fault_kinds::Vector{String}
    line_faults::Matrix{Float64}
    line_fault_kinds::Vector{String}
    open_lines::Matrix{Float64}
    lost_loads::Matrix{Float64}
    lost_machines::Matrix{Float64}
    connections::Vector{String}
    zero_lines::Matrix{Float64}
    sequence_machines::Matrix{Float64}
    grounded_loads::Bool
    saturated_machines::Matrix{Float64}
    saturation_curves::Vector{String}
    line_currents::Bool
    times::Vector{Float64}             # the stage k + 1 begins at times[k]
    stages::Vector{Stage}
    fixed::Vector{ComplexF64}          # admittances of the machines on the base of the network
    turning::Vector{ComplexF64}
    bus::Vector{Int}                   # of each machine
    load_bus::Vector{Int}
    current::Vector{ComplexF64}        # loads: current at the voltage one, and power, conjugated
    power::Vector{ComplexF64}
    saturates::Vector{Bool}            # of each machine
    stators::Vector{SaturatedStator}
    pool::GridPool
end
function table(name, columns, default, help; limits...)
    Setting(name, :table, default;
        help = "$help. Columns: $(join(columns, ", "))", limits...)
end
const LINE = ("from bus", "to bus", "resistance", "reactance", "charging",
    "ratio on the side of the first bus", "phase shift in degrees")
const MACHINE = ("bus", "rating as a multiple of the base", "resistance",
    "reactance of the d axis", "reactance of the q axis")
const STIFF = ("bus", "voltage", "angle in degrees")
const SHUNT = ("bus", "conductance", "susceptance")
const LOAD = ("bus", "active power", "reactive power", "voltage at which it takes them",
    "share with constant current", "share with constant power")
const BUS_FAULT = ("bus", "begin", "end", "resistance", "reactance")
const LINE_FAULT = ("line", "place as a part of its length", "begin", "end", "resistance",
    "reactance")
const OUTAGE = ("number", "begin", "end")
const ZERO_LINE = ("resistance", "reactance", "charging")
const SEQUENCE_MACHINE = ("resistance and", "reactance of the negative sequence",
    "resistance and", "reactance of the zero sequence")
const SATURATED = ("number", "leakage reactance", "saturation at the flux 1.0", "at 1.2",
    "how much the current adds to the flux", "part of the saturation in the q axis")
const CURVES = ["quadratic", "scaled quadratic", "power"]
const KINDS = ["three phases", "one phase to ground", "two phases", "two phases to ground"]
const CONNECTIONS = ["line", "YNyn", "YNd", "dYN", "none"]
function settings(::Type{<:GridNetwork})
    [
        Setting(
            "buses", :whole, 2; smallest = 1.0, largest = 2000.0, help = "Number of buses"),
        table("lines", LINE, [1.0 2.0 0.0 0.4 0.0 1.0 0.0],
            "Lines and transformers, all in per unit on the base of the network"),
        table("machines", MACHINE, [1.0 1.0 0.0 0.25 0.25],
            "Machines, with what they show the network on their own rating"),
        table("stiff", STIFF, [2.0 1.0 0.0], "Buses with a voltage that nothing changes"),
        table("shunts", SHUNT, zeros(0, 3), "Coils, capacitors and resistances to ground"),
        table("loads", LOAD, zeros(0, 6),
            "Loads. What has no constant current or power is an impedance"),
        perunit("lowest_voltage", 0.7,
            "Below this voltage, loads with constant current or power act as impedances. A load that asks for more than the lines can carry pulls the voltage down to there";
            smallest = 0.1),
        table("bus_faults", BUS_FAULT, zeros(0, 5),
            "Short circuits at a bus. Without resistance and reactance it is direct"),
        Setting("bus_fault_kinds", :names, String[];
            help = "Kind of each of these faults: $(join(KINDS, ", ")). An empty list means three phases. The resistance and the reactance lie between phase and ground, between the two phases, or from both together to ground"),
        table("line_faults", LINE_FAULT, zeros(0, 6), "Short circuits along a line"),
        Setting("line_fault_kinds", :names, String[];
            help = "Kind of each of these faults, as for a bus"),
        table("open_lines", OUTAGE, zeros(0, 3), "Lines that are open for a time"),
        table("lost_loads", OUTAGE, zeros(0, 3), "Loads that are off for a time"),
        table("lost_machines", OUTAGE, zeros(0, 3), "Machines that are off for a time"),
        Setting("connections", :names, String[];
            help = "How the zero sequence passes each line or transformer, for faults to ground: line, YNyn for a transformer with both stars grounded, YNd or dYN for a grounded star on the first or the second side and a delta on the other, none for all others. An empty list means lines"),
        table("zero_lines", ZERO_LINE, zeros(0, 3),
            "Values of the zero sequence for each line or transformer, for faults to ground. They contain three times the impedance of a neutral";
            NONNEGATIVE...),
        table("sequence_machines", SEQUENCE_MACHINE, zeros(0, 4),
            "Impedances of each machine on its own rating, for faults of one or two phases. Without a reactance of the zero sequence its neutral is not grounded";
            NONNEGATIVE...),
        Setting("grounded_loads", :flag, false;
            help = "Loads and shunts are stars with a grounded neutral. Otherwise they carry no zero sequence"),
        table("saturated_machines", SATURATED, zeros(0, 6),
            "Machines whose reactances saturate, on their own rating"),
        Setting("saturation_curves", :names, String[];
            help = "Curve of each of these machines: $(join(CURVES, ", ")). An empty list means scaled quadratic"),
        Setting("line_currents", :flag, false;
            help = "Outputs for the current into both ends of each line and transformer")]
end
function about(::Type{<:GridNetwork})
    About("Network in phasors"; group = "Networks",
        help = "Lines, transformers with taps, shunts and loads, and all machines with their stators. It finds the voltages of all buses at each instant. Faults of one, two or three phases and outages begin and end at given times. The frequency counts as rated in all reactances.",
        source = "$DYNAMICS, network model; for faults of one and two phases J. L. Kirtley Jr., Introduction to Power Systems, class notes chapter 4, MIT OpenCourseWare 6.061, 2011",
        symbol = "network")
end

function columns(T, name, m, n)
    size(m, 2) == n ||
        refuse(T, "the table \"$name\" needs $n columns, but it has $(size(m, 2)).")
end
function numbered(T, name, values, largest, what)
    for v in values
        isinteger(v) && 1 <= v <= largest ||
            refuse(T, "\"$name\" names $what $v, but there are $largest.")
    end
end
function make(T::Type{<:GridNetwork}, given...)
    p = named(T, given)
    n, m, l, d = p.buses, size(p.machines, 1), size(p.lines, 1), size(p.loads, 1)
    for (name, names) in (("lines", LINE), ("machines", MACHINE), ("stiff", STIFF),
        ("shunts", SHUNT), ("loads", LOAD), ("bus_faults", BUS_FAULT),
        ("line_faults", LINE_FAULT), ("open_lines", OUTAGE), ("lost_loads", OUTAGE),
        ("lost_machines", OUTAGE), ("zero_lines", ZERO_LINE),
        ("sequence_machines", SEQUENCE_MACHINE), ("saturated_machines", SATURATED))
        columns(T, name, p[Symbol(name)], length(names))
    end
    for (name, values, largest, what) in (("lines", p.lines[:, 1:2], n, "bus"),
        ("machines", p.machines[:, 1], n, "bus"), ("stiff", p.stiff[:, 1], n, "bus"),
        ("shunts", p.shunts[:, 1], n, "bus"), ("loads", p.loads[:, 1], n, "bus"),
        ("bus_faults", p.bus_faults[:, 1], n, "bus"),
        ("line_faults", p.line_faults[:, 1], l, "line"),
        ("open_lines", p.open_lines[:, 1], l, "line"),
        ("lost_loads", p.lost_loads[:, 1], d, "load"),
        ("lost_machines", p.lost_machines[:, 1], m, "machine"),
        ("saturated_machines", p.saturated_machines[:, 1], m, "machine"))
        numbered(T, name, values, largest, what)
    end
    m + size(p.stiff, 1) > 0 || refuse(T, "it needs a machine or a stiff bus.")
    allunique(p.stiff[:, 1]) || refuse(T, "a bus is stiff twice.")
    branches_right(T, p.lines)
    all(q -> 0 < q < 1, p.line_faults[:, 2]) ||
        refuse(T, "a fault along a line needs a place between 0 and 1.",
            "For its ends, use a fault at the bus.")
    all(p.machines[:, 2] .> 0) || refuse(T, "a machine needs a rating above zero.")
    all(r -> min(r[4], r[5]) > 0, eachrow(p.machines)) ||
        refuse(T, "a machine needs reactances above zero.")
    all(r -> r[4] > 0 && r[5] >= 0 && r[6] >= 0 && r[5] + r[6] <= 1 + 1e-12, eachrow(p.loads)) ||
        refuse(T, "a load needs a voltage above zero, and shares from 0 to 1 that are at most 1 together.")
    spans = [p.bus_faults[:, 2:3]; p.line_faults[:, 3:4]; p.open_lines[:, 2:3];
             p.lost_loads[:, 2:3]; p.lost_machines[:, 2:3]]
    all(r -> r[1] < r[2], eachrow(spans)) ||
        refuse(T, "a fault or an outage ends before it begins.")
    for r in eachrow(p.bus_faults)
        r[4] == r[5] == 0 && r[1] in p.stiff[:, 1] &&
            refuse(T, "a short circuit without resistance cannot be at the stiff bus $(Int(r[1])).")
    end
    sequences_right(T, p)
    saturates, stators = saturated_right(T, p)
    fixed, turning = ComplexF64[], ComplexF64[]
    for (_, rating, r, xd, xq) in eachrow(p.machines)
        det = r^2 + xd * xq
        push!(fixed, rating * complex(r, -(xd + xq) / 2) / det)
        push!(turning, rating * complex(0.0, (xd - xq) / 2) / det)
    end
    times = sort!(unique(vec(spans)))
    stages = [Stage(p, fixed, turning, saturates, t) for t in [-Inf; times]]
    s = complex.(p.loads[:, 2], -p.loads[:, 3])
    return T(given..., times, stages, fixed, turning, Int.(p.machines[:, 1]),
        Int.(p.loads[:, 1]), s .* p.loads[:, 5] ./ p.loads[:, 4], s .* p.loads[:, 6],
        saturates, stators, GridPool(nothing))
end
"Which machines have a stator that saturates, and what is needed of it."
function saturated_right(T, p)
    m, list = size(p.machines, 1), p.saturated_machines
    names = isempty(p.saturation_curves) ? fill("scaled quadratic", size(list, 1)) :
            p.saturation_curves
    length(names) == size(list, 1) ||
        refuse(T,
            "\"saturation_curves\" needs one entry for each of the $(size(list, 1)) saturated machines, or none at all.")
    allunique(list[:, 1]) || refuse(T, "a machine saturates twice.")
    saturates = fill(false, m)
    stators = [SaturatedStator(0.0, 0.0, 0.0, 0.0, Saturation(0, 0.0, 0.0), 0.0, 0.0)
               for _ in 1:m]
    for ((number_, leakage, one, two, by_current, share_), curve) in zip(eachrow(list), names)
        curve in CURVES ||
            refuse(T, "\"$curve\" is no curve of saturation.", "There are $(join(CURVES, ", ")).")
        k = Int(number_)
        _, _, r, xd, xq = p.machines[k, :]
        0 < leakage < min(xd, xq) ||
            refuse(T, "the leakage reactance of machine $k has to lie between zero and its other reactances.")
        min(one, two, by_current, share_) >= 0 ||
            refuse(T, "a saturation cannot be negative.")
        saturates[k] = true
        stators[k] = SaturatedStator(r, leakage, xd - leakage, xq - leakage,
            iron(T, (; saturation = curve, factor_10 = one, factor_12 = two)), by_current, share_)
    end
    return saturates, stators
end
function branches_right(T, lines)
    for (k, r) in enumerate(eachrow(lines))
        r[1] != r[2] || refuse(T, "line $k leads from a bus to itself.")
        r[3] == r[4] == 0 && refuse(T, "line $k has neither resistance nor reactance.",
            "Two buses that are joined directly are one bus.")
        r[6] > 0 ||
            refuse(T, "the ratio of line $k is not above zero.", "For a line, it is one.")
    end
end

"What faults of one and two phases need."
function sequences_right(T, p)
    l, m = size(p.lines, 1), size(p.machines, 1)
    for (name, faults) in (("bus_fault_kinds", p.bus_faults), (
        "line_fault_kinds", p.line_faults))
        kinds = p[Symbol(name)]
        isempty(kinds) || length(kinds) == size(faults, 1) ||
            refuse(T, "\"$name\" needs one kind for each of the $(size(faults, 1)) faults, or none at all.")
        for q in kinds
            q in KINDS ||
                refuse(T, "\"$q\" is no kind of fault.", "There are $(join(KINDS, ", ")).")
        end
    end
    isempty(p.connections) || length(p.connections) == l ||
        refuse(T, "\"connections\" needs one entry for each of the $l lines, or none at all.")
    for q in p.connections
        q in CONNECTIONS ||
            refuse(T, "\"$q\" is no connection.", "There are $(join(CONNECTIONS, ", ")).")
    end
    kinds = [p.bus_fault_kinds; p.line_fault_kinds]
    all(==(KINDS[1]), kinds) && return
    size(p.sequence_machines, 1) == m && all(>(0), p.sequence_machines[:, 2]) ||
        refuse(
            T, "a fault of one or two phases needs the negative sequence of each machine.",
            "Give \"sequence_machines\" a row for each of the $m machines, with a reactance above zero.")
    any(endswith("ground"), kinds) || return
    size(p.zero_lines, 1) == l ||
        refuse(
            T, "a fault to ground needs the zero sequence of each line and transformer.",
            "Give \"zero_lines\" a row for each of the $l lines.")
    for (k, r) in enumerate(eachrow(p.zero_lines))
        r[1] == r[2] == 0 && connection(p, k) != "none" &&
            refuse(T, "line $k has neither resistance nor reactance in the zero sequence.",
                "Where the zero sequence does not pass, the connection is \"none\".")
    end
    for (r, kind) in zip(eachrow(p.line_faults), p.line_fault_kinds)
        endswith(kind, "ground") && !(connection(p, Int(r[1])) in ("line", "YNyn")) &&
            refuse(T, "line $(Int(r[1])) is a transformer. A fault to ground cannot lie along it.")
    end
end
connection(p, k) = isempty(p.connections) ? "line" : p.connections[k]
kind(list, k) = isempty(list) ? KINDS[1] : list[k]

"Admittances of a branch: into the first bus from both voltages, into the second from both."
function branch(r, x, charging, ratio, shift)
    y, a = 1 / complex(r, x), ratio * cis(deg2rad(shift))
    half = y + im * charging / 2
    return half / abs2(a), -y / conj(a), -y / a, half
end
function join!(y, from, to, values)
    y[from, from] += values[1]
    y[from, to] += values[2]
    y[to, from] += values[3]
    y[to, to] += values[4]
    return nothing
end
"Which rows of a table of events hold in the stage that begins at `t`?"
holds(row, begins, t) = row[begins] <= t < row[begins + 1]
"A matrix of which only the numbers that are not zero are kept."
struct Entries
    values::Dict{Tuple{Int, Int}, ComplexF64}
end
Entries() = Entries(Dict{Tuple{Int, Int}, ComplexF64}())
Base.getindex(e::Entries, i, j) = get(e.values, (i, j), 0.0im)
Base.setindex!(e::Entries, v, i, j) = (e.values[(i, j)] = v)
function whole(e::Entries, n)
    m = zeros(ComplexF64, n, n)
    foreach(((k, v),) -> m[k...] = v, e.values)
    return m
end
function Stage(p, fixed, turning, saturates, t)
    off(m, k) = any(r -> r[1] == k && holds(r, 2, t), eachrow(m))
    faults = [k for k in axes(p.line_faults, 1) if holds(p.line_faults[k, :], 3, t)]
    n, inner = p.buses, p.buses
    total = n + length(faults)
    # positive, negative and zero sequence
    y, y2, y0 = Entries(), Entries(), Entries()
    ties, ports = Tuple{Int, Int}[], Tuple{Int, String, ComplexF64}[]
    # voltages that are given: stiff buses, and direct short circuits of all phases
    given = Dict{Int, ComplexF64}(Int(r[1]) => r[2] * cis(deg2rad(r[3]))
    for r in eachrow(p.stiff))
    function strike!(bus, kind, r, x)
        kind == KINDS[1] || return push!(ports, (bus, kind, complex(r, x)))
        r == x == 0 && return given[bus] = 0.0
        foreach(q -> q[bus, bus] += 1 / complex(r, x), (y, y2, y0))
    end
    ends = [(LineEnd(from, to, 0.0, 0.0), LineEnd(to, from, 0.0, 0.0))
            for (from, to) in eachrow(p.lines)]
    for (k, (from, to, r, x, charging, ratio, shift)) in enumerate(eachrow(p.lines))
        off(p.open_lines, k) && continue
        r0, x0, charging0 = isempty(p.zero_lines) ? (0.0, 0.0, 0.0) : p.zero_lines[k, :]
        passes = r0 == x0 == 0 ? "none" : connection(p, k)
        # a line with short circuits is made of the pieces between them
        at, last, scale = Int(from), 0.0, (ratio, shift)
        function piece!(to, part)
            z = part .* (r, x, charging)
            values = branch(z..., scale...)
            join!(y, at, to, values)
            at == from && (ends[k] = (LineEnd(at, to, values[1], values[2]), ends[k][2]))
            ends[k] = (ends[k][1], LineEnd(to, at, values[4], values[3]))
            # the phase shift of a transformer has the opposite sign in the negative sequence
            join!(y2, at, to, branch(z..., scale[1], -scale[2]))
            z = part .* (r0, x0, charging0)
            if passes in ("line", "YNyn")
                join!(y0, at, to, branch(z..., scale[1], 0.0))
            elseif passes == "YNd"
                y0[at, at] += 1 / complex(z[1], z[2]) / scale[1]^2
            elseif passes == "dYN"
                y0[to, to] += 1 / complex(z[1], z[2])
            end
            push!(ties, (at, to))
        end
        for f in sort!([f for f in faults if p.line_faults[f, 1] == k]; by = f -> p.line_faults[f, 2])
            inner += 1
            place = p.line_faults[f, 2]
            place > last || refuse(
                GridNetwork, "line $k has two short circuits at the same place.")
            piece!(inner, place - last)
            strike!(inner, kind(p.line_fault_kinds, f), p.line_faults[f, 5], p.line_faults[f, 6])
            at, last, scale = inner, place, (1.0, 0.0)
        end
        piece!(Int(to), 1 - last)
    end
    earth = p.grounded_loads ? (y, y2, y0) : (y, y2)
    for (bus, g, b) in eachrow(p.shunts)
        foreach(q -> q[Int(bus), Int(bus)] += complex(g, b), earth)
    end
    for (k, r) in enumerate(eachrow(p.bus_faults))
        holds(r, 2, t) && strike!(Int(r[1]), kind(p.bus_fault_kinds, k), r[4], r[5])
    end
    machines = [!off(p.lost_machines, k) for k in axes(p.machines, 1)]
    loads = [!off(p.lost_loads, k) for k in axes(p.loads, 1)]
    active, fed = Set{Int}(), Set{Int}(keys(given))
    replaced = Dict{Int, ComplexF64}()         # loads that are no impedances, as if they were
    for k in findall(machines)
        bus = Int(p.machines[k, 1])
        y[bus, bus] += fixed[k]
        push!(fed, bus)
        turning[k] == 0 && !saturates[k] || push!(active, bus)
        isempty(p.sequence_machines) && continue
        r2, x2, r0, x0 = p.sequence_machines[k, :]
        x2 > 0 && (y2[bus, bus] += p.machines[k, 2] / complex(r2, x2))
        x0 > 0 && (y0[bus, bus] += p.machines[k, 2] / complex(r0, x0))
    end
    for k in findall(loads)
        bus, a, r, v, current, power = p.loads[k, :]
        whole_ = complex(a, -r) / v^2
        y[Int(bus), Int(bus)] += whole_ * (1 - current - power)
        # in the other sequences every load is an impedance
        foreach(q -> q[Int(bus), Int(bus)] += whole_, earth[2:end])
        current + power > 0 || continue
        push!(active, Int(bus))
        replaced[Int(bus)] = get(replaced, Int(bus), 0.0im) + whole_ * (current + power)
    end
    # parts of the network without a machine have no voltage
    while true
        more = [q for (a, b) in ties
                for q in ((a, b), (b, a)) if q[1] in fed && !(q[2] in fed)]
        isempty(more) && break
        union!(fed, last.(more))
    end
    foreach(k -> get!(given, k, 0.0), filter(k -> !(k in fed), 1:total))
    places = first.(ports)
    draws, negative, zero_ = isempty(ports) ? (zeros(ComplexF64, k, 0) for k in (0, n, n)) :
                             unbalanced(whole(y2, total), whole(y0, total), ports, sort!(collect(keys(given))))
    for (k, i) in enumerate(places), (l, j) in enumerate(places)

        y[i, j] += draws[k, l]
    end
    # the equations of all nodes that are free, and those that are held
    order = Elimination(total, keys(y.values))
    nothing_ = (0.0, 0.0, 0.0, 0.0)
    matrix, right = fill(nothing_, length(order)), zeros(ComplexF64, total)
    held = [haskey(given, k) for k in 1:total]
    rows = sort!([k for (k, v) in y.values if v != 0 && !held[k[1]]])
    for (i, j) in rows
        matrix[between(order, i, j)] = as_pair(y[i, j])
    end
    for (k, v) in given
        matrix[between(order, k, k)], right[k] = as_pair(1.0 + 0im), v
    end
    ready = copy(matrix)
    for (k, v) in replaced
        held[k] || (ready[order.step[k]] = less(ready[order.step[k]], as_pair(-v)))
    end
    eliminate!(ready, order)
    # with one unit of current everywhere, no voltage may be out of all proportion
    try_ = substitute!(ones(ComplexF64, total), zeros(ComplexF64, total), ready, order)
    all(isfinite, try_) && maximum(abs, try_) * maximum(abs, values(y.values)) < 1e13 ||
        refuse(GridNetwork, "its admittances cancel each other, so its voltages have no solution.")
    return Stage(
        order, matrix, ready, [searchsortedfirst(rows, (i, 0)) for i in 1:(total + 1)],
        last.(rows), [y[k...] for k in rows], right, held, islands(total, rows, held), machines, loads,
        sort!([k for k in active if !held[k]]), places, negative[1:n, :], zero_[1:n, :], ends)
end
"The parts of a network that are held apart by nodes with a given voltage, numbered from 1."
function islands(n, rows, held)
    near = [Int[] for _ in 1:n]
    foreach(((i, j),) -> held[j] || push!(near[i], j), rows)
    island, count_ = zeros(Int, n), 0
    for k in 1:n
        (held[k] || island[k] > 0) && continue
        count_ += 1
        todo = [k]
        while !isempty(todo)
            i = pop!(todo)
            island[i] == 0 || continue
            island[i] = count_
            append!(todo, near[i])
        end
    end
    return island
end

"""
What faults of one and two phases do, for a voltage of positive sequence of one at each of their
places: the currents of positive sequence that they draw, and the voltages of negative and zero
sequence at all buses. One column belongs to each fault.

`set` are the buses where both of these voltages are zero. The faulted phase is a, or the two
phases are b and c. With the currents from the network into the fault, its conditions are

- one phase: I₁ = I₂ = I₀, V₁ + V₂ + V₀ = 3 Z I₁;
- two phases: I₀ = 0, I₁ + I₂ = 0, V₁ - V₂ = Z I₁;
- two phases to ground: I₁ + I₂ + I₀ = 0, V₁ = V₂, V₀ - V₁ = 3 Z I₀.
"""
function unbalanced(y2, y0, ports, set)
    n, m = size(y2, 1), length(ports)
    m == 0 &&
        return zeros(ComplexF64, 0, 0), zeros(ComplexF64, n, 0), zeros(ComplexF64, n, 0)
    # unknown: both voltages of all buses, and three currents of each fault
    a, right = zeros(ComplexF64, 2n + 3m, 2n + 3m), zeros(ComplexF64, 2n + 3m, m)
    a[1:n, 1:n], a[(n + 1):2n, (n + 1):2n] = y2, y0
    for (k, (bus, kind, z)) in enumerate(ports)
        v2, v0 = bus, n + bus
        i1, i2, i0 = (2n + 3k - 2):(2n + 3k)
        a[v2, i2], a[v0, i0] = 1, 1
        if kind == KINDS[2]
            a[i1, [i1, i2]] = [1, -1]
            a[i2, [i1, i0]] = [1, -1]
            a[i0, [v2, v0, i1]], right[i0, k] = [1, 1, -3z], -1
        elseif kind == KINDS[3]
            a[i1, i0] = 1
            a[i2, [i1, i2]] = [1, 1]
            a[i0, [v2, i1]], right[i0, k] = [-1, -z], -1
        else
            a[i1, [i1, i2, i0]] = [1, 1, 1]
            a[i2, v2], right[i2, k] = 1, 1
            a[i0, [v0, i0]], right[i0, k] = [1, -3z], 1
        end
    end
    for k in [set; n .+ set]
        a[k, :] .= 0
        a[k, k] = 1
    end
    factors = lu(a; check = false)
    x = issuccess(factors) ? factors \ right : fill(Inf + 0im, size(right))
    # A part of the zero sequence that is grounded nowhere has no voltage of its own, unless a
    # fault gives it one. The smallest solution leaves it at zero.
    all(isfinite, x) && maximum(abs, x) < 1e10 || (x = qr(a, ColumnNorm()) \ right)
    maximum(abs, a * x - right) < 1e-6 ||
        refuse(GridNetwork, "a short circuit of one or two phases has no solution. It may lie at a stiff bus.")
    return x[(2n + 1):3:end, :], x[1:n, :], x[(n + 1):2n, :]
end

# ---------------------------------------------------------------- the block

function inports(b::GridNetwork)
    [Port("machine_$k"; size = (6,), unit = "pu",
         help = "Rotor of machine $k") for k in eachindex(b.bus)]
end
function outports(b::GridNetwork)
    [[Port("stator_$k"; size = (5,), unit = "pu",
          help = "Voltage and current of machine $k on its own rating, and its saturation")
      for k in eachindex(b.bus)];
     Port("voltage"; size = (b.buses,), unit = "pu", help = "Size of the voltage of each bus");
     Port("real_voltage"; size = (b.buses,), unit = "pu", help = "Real part of these voltages");
     Port("imaginary_voltage"; size = (b.buses,), unit = "pu",
         help = "Imaginary part of these voltages");
     Port("negative_voltage"; size = (b.buses,), unit = "pu",
         help = "Size of the negative sequence voltage of each bus, during faults of one or two phases");
     Port("zero_voltage"; size = (b.buses,), unit = "pu",
         help = "Size of the zero sequence voltage of each bus");
     b.line_currents ? line_ports(size(b.lines, 1)) : Port[]]
end
function line_ports(n)
    return [Port("$(part)_$(end_)_current"; size = (n,), unit = "pu",
                help = "$(part == "real" ? "Real" : "Imaginary") part of the current into each line at its $(end_ == "from" ? "first" : "second") bus, positive sequence")
            for end_ in ("from", "to") for part in ("real", "imaginary")]
end
"""
A machine feels another one only if both belong to the same part of the network in some stage.
Stiff buses separate such parts.
"""
function dependence(b::GridNetwork)
    m = length(b.bus)
    table = trues(length(outports(b)), m)
    for k in 1:m, i in 1:m

        table[k, i] = i == k || any(b.stages) do s
            s.island[b.bus[k]] == s.island[b.bus[i]] > 0
        end
    end
    return Matrix{Bool}(table)
end
# State: how many of the times have passed. A run may begin between them.
initial_continuous(::GridNetwork) = [0.0]
initial_discrete(::GridNetwork) = [0.0]
function start!(x, z, b::GridNetwork, u, t)
    x[1], z[1] = count(<=(t), b.times), t
    return nothing
end
passed(b::GridNetwork, x) = clamp(tally(x[1]), 0, length(b.times))
function following(b::GridNetwork, x)
    k = passed(b, x)
    return k < length(b.times) ? b.times[k + 1] : Inf
end
condition_count(::GridNetwork) = 1
function conditions!(on, b::GridNetwork, x, z, u, t)
    (on[1] = t >= following(b, x) && t > z[1]; nothing)
end
next_edge(b::GridNetwork, x, z, u, t) = max(following(b, x), nextfloat(z[1]))
function event!(x, b::GridNetwork, k, on, z, u, t)
    while t >= following(b, x) && t > z[1]
        x[1] = passed(b, x) + 1
    end
    return nothing
end

"Zero as a number of the kind that the machines give. There may be none."
nought(::Tuple{}) = 0.0
nought(u::Tuple) = zero(eltype(u[1]))
"The voltage behind the stator of machine `k`, and the factor that turns with its rotor."
inner(u, k) = complex(u[k][1], u[k][2])
twist(b, u, k) = b.turning[k] * cis(2 * u[k][3])
"The currents that depend on the voltages, and their slopes for them and for their conjugates."
function bent!(w::GridWork, b::GridNetwork, s::Stage, u)
    for j in s.active
        w.current[j] = w.own[j] = w.other[j] = 0
    end
    for k in eachindex(b.load_bus)
        j = b.load_bus[k]
        s.loads[k] && !s.held[j] && (b.current[k] != 0 || b.power[k] != 0) || continue
        v = w.v[j]
        square = abs2(v)
        if square > b.lowest_voltage^2
            size = sqrt(square)
            w.current[j] -= (b.current[k] / size + b.power[k] / square) * v
            w.own[j] -= b.current[k] / 2size
            w.other[j] += (b.current[k] / 2size + b.power[k] / square) * v^2 / square
        else
            y = lowest_admittance(b, k)
            w.current[j] -= y * v
            w.own[j] -= y
        end
    end
    for k in eachindex(b.bus)
        j = b.bus[k]
        s.machines[k] && !s.held[j] || continue
        v = w.v[j]
        if b.saturates[k]
            _, current, own, other = saturated(b, u, k, v)
            w.current[j] += current - b.fixed[k] * (inner(u, k) - v)
            w.own[j] += own + b.fixed[k]
            w.other[j] += other
        elseif b.turning[k] != 0
            q = twist(b, u, k)
            w.current[j] += q * conj(inner(u, k) - v)
            w.other[j] -= q
        end
    end
    return nothing
end
"""
Saturation of machine `k` at the voltage `v`, its current on the base of the network, and the slopes
of this current for `v` and `conj(v)`.
"""
function saturated(b::GridNetwork, u, k, v)
    e, angle_, rating = inner(u, k), u[k][3], b.machines[k, 2]
    s, id, iq, (d1, d2, q1, q2) = saturate(
        b.stators[k], rotoraxes(real(e), imag(e), angle_)...,
        rotoraxes(real(v), imag(v), angle_)...)
    # in the axes of the rotor a phasor is q - j d
    own = complex(q2 + d1, q1 - d2) / 2
    other = complex(q2 - d1, -d2 - q1) / 2 * cis(2angle_)
    return s, rating * complex(gridaxes(id, iq, angle_)...), rating * own, rating * other
end
const ROUNDS = 40
"""
All voltages of the network, in `w.v`. The first try begins with all loads as impedances at their
usual voltage. If a load asks for more than the lines can carry, that leads nowhere: its voltage falls
until it acts as an impedance. The second try begins there. Without a solution the voltages are no
numbers. The solver then sees that the step cannot be, and tries a shorter one.
"""
function solve!(w::GridWork, b::GridNetwork, s::Stage, u)
    for i in 1:nodes(s)
        w.source[i] = s.right[i]
    end
    for k in eachindex(b.bus)
        j = b.bus[k]
        s.machines[k] && !s.held[j] && (w.source[j] += b.fixed[k] * inner(u, k))
    end
    begin_with!(w, s, s.ready)
    isempty(s.active) && return nothing
    descend!(w, b, s, u) && return nothing
    for j in s.active
        w.own[j] = w.other[j] = 0
    end
    for k in eachindex(b.load_bus)
        j = b.load_bus[k]
        s.loads[k] && !s.held[j] && (w.own[j] -= lowest_admittance(b, k))
    end
    begin_with!(w, s, factors!(w, s))
    descend!(w, b, s, u) || fill!(w.v, NaN)
    return nothing
end
"What a load is as an impedance below the lowest voltage."
function lowest_admittance(b::GridNetwork, k)
    return b.current[k] / b.lowest_voltage + b.power[k] / b.lowest_voltage^2
end
function begin_with!(w::GridWork, s::Stage, factors)
    for i in 1:nodes(s)
        w.v[i] = w.source[i]
    end
    return substitute!(w.v, w.spare, factors, s.order)
end
"The factors for the slopes in `w`."
function factors!(w::GridWork, s::Stage)
    copyto!(w.factors, s.matrix)
    for j in s.active
        k = s.order.step[j]
        w.factors[k] = less(w.factors[k], as_pair(w.own[j], w.other[j]))
    end
    return eliminate!(w.factors, s.order)
end
"Newton's method from the voltages in `w.v`. Does it find a solution?"
function descend!(w::GridWork, b::GridNetwork, s::Stage, u)
    before = Inf
    for round_ in 1:ROUNDS
        bent!(w, b, s, u)
        for i in 1:nodes(s)
            w.gap[i] = 0
            s.held[i] && continue
            into = w.source[i]
            for p in s.first[i]:(s.first[i + 1] - 1)
                into -= s.value[p] * w.v[s.column[p]]
            end
            w.gap[i] = into
        end
        for j in s.active
            w.gap[j] += w.current[j]
        end
        # near the solution the last factors are good enough
        before > 1e-6 && factors!(w, s)
        substitute!(w.gap, w.spare, w.factors, s.order)
        change = 0.0
        for i in 1:nodes(s)
            change = max(change, abs2(w.gap[i]))
        end
        isfinite(change) || return false
        # Far away a step may lead too far, and where a load becomes an impedance it may go back
        # and forth.
        part = change > 0.25 ? 0.5 / sqrt(change) : round_ > 15 ? 0.5 : 1.0
        for i in 1:nodes(s)
            w.v[i] += part * w.gap[i]
        end
        (change <= 1e-28 || change <= 1e-20 && change >= before / 4) && return true
        before = change
    end
    return false
end
"The memory for one solution: the one that is kept, or a new one."
function borrow_work(b::GridNetwork, u)
    T = typeof(nought(u))
    T === Float64 || return GridWork{T}(b)
    w = @atomicswap b.pool.plain = nothing
    return w === nothing ? GridWork{Float64}(b) : w
end
function GridWork{T}(b::GridNetwork) where {T}
    return GridWork{T}(maximum(nodes, b.stages), maximum(s -> length(s.order), b.stages))
end
return_work!(b::GridNetwork, w::GridWork{Float64}) = (@atomic b.pool.plain = w; nothing)
return_work!(::GridNetwork, ::GridWork) = nothing
function outputs!(y, b::GridNetwork, x, z, u, t)
    s, w = b.stages[passed(b, x) + 1], borrow_work(b, u)
    solve!(w, b, s, u)
    show_voltages!(y, b, s, w.v)
    b.line_currents && show_lines!(y, b, s, w.v)
    for k in eachindex(b.bus)
        rating, e = b.machines[k, 2], inner(u, k)
        # a machine that is off carries no current and shows its inner voltage
        v = s.machines[k] ? w.v[b.bus[k]] : e
        i = s.machines[k] ?
            (b.fixed[k] * (e - v) + twist(b, u, k) * conj(e - v)) / rating : zero(v)
        y[k][5] = 0
        if s.machines[k] && b.saturates[k]
            y[k][5], current = saturated(b, u, k, v)
            i = current / rating
        end
        y[k][1], y[k][2], y[k][3], y[k][4] = real(v), imag(v), real(i), imag(i)
    end
    return return_work!(b, w)
end
function show_voltages!(y, b, s, v)
    m = length(b.bus)
    for i in 1:(b.buses)
        y[m + 1][i], y[m + 2][i], y[m + 3][i] = abs(v[i]), real(v[i]), imag(v[i])
        for (k, sequence) in enumerate((s.negative, s.zero))
            there = zero(v[i])
            for (p, place) in enumerate(s.places)
                there += sequence[i, p] * v[place]
            end
            y[m + 3 + k][i] = abs(there)
        end
    end
    return nothing
end
function show_lines!(y, b, s, v)
    m = length(b.bus)
    for (l, pair) in enumerate(s.ends), (k, q) in enumerate(pair)

        i = q.own * v[q.bus] + q.far * v[q.next]
        y[m + 4 + 2k][l], y[m + 5 + 2k][l] = real(i), imag(i)
    end
    return nothing
end
derivatives!(dx, ::GridNetwork, x, z, u, t) = (dx[1] = 0; nothing)
