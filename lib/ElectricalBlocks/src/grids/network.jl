# A network of lines, transformers and loads in phasors, with the machines behind their stators.
#
# All voltages follow at once from the voltages behind the stators of the machines. Everything
# that is linear and does not turn is put into one matrix and solved when the block is made. What
# is left are currents at a few buses that depend on the voltage there:
#
# - loads with constant current or constant power;
# - the part of a machine that differs between its axes. With the admittances a and b, the stator
#   gives I = a D + b exp(2jδ) conj(D), where D is the voltage across it. The first part stands in
#   the matrix. The second one is zero if both axes have the same reactance.
#
# These currents and voltages are found bus by bus. At each bus the equation with its own voltage
# is solved by Newton's method, with the currents of all others as they are; that is repeated until
# nothing changes. The voltages in the outputs are the only memory this needs.
#
# Faults and outages have times that are known in advance. Between them the network does not
# change, so there is one solved matrix for each stage.

"The network in one stage: the voltage of bus i is base[i] plus the sum of z[i, j] times the current into bus j."
struct Stage
    z::Matrix{ComplexF64}
    base::Vector{ComplexF64}
    machines::Vector{Bool}
    loads::Vector{Bool}
    active::Vector{Int}                # buses whose currents depend on their voltage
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
    line_faults::Matrix{Float64}
    open_lines::Matrix{Float64}
    lost_loads::Matrix{Float64}
    lost_machines::Matrix{Float64}
    times::Vector{Float64}             # the stage k + 1 begins at times[k]
    stages::Vector{Stage}
    fixed::Vector{ComplexF64}          # admittances of the machines on the base of the network
    turning::Vector{ComplexF64}
    bus::Vector{Int}                   # of each machine
    load_bus::Vector{Int}
    current::Vector{ComplexF64}        # loads: current at the voltage one, and power, conjugated
    power::Vector{ComplexF64}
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
            "Short circuits of all three phases at a bus. Without resistance and reactance the voltage is zero"),
        table("line_faults", LINE_FAULT, zeros(0, 6),
            "Short circuits of all three phases along a line"),
        table("open_lines", OUTAGE, zeros(0, 3), "Lines that are open for a time"),
        table("lost_loads", OUTAGE, zeros(0, 3), "Loads that are off for a time"),
        table("lost_machines", OUTAGE, zeros(0, 3), "Machines that are off for a time")]
end
function about(::Type{<:GridNetwork})
    About("Network in phasors"; group = "Networks",
        help = "Lines, transformers with taps, shunts and loads, and all machines with their stators. It finds the voltages of all buses at each instant. Faults and outages begin and end at given times. The frequency counts as rated in all reactances.",
        source = "$DYNAMICS, network model; F. Milano, Power System Modelling and Scripting",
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
        ("lost_machines", OUTAGE))
        columns(T, name, p[Symbol(name)], length(names))
    end
    for (name, values, largest, what) in (("lines", p.lines[:, 1:2], n, "bus"),
        ("machines", p.machines[:, 1], n, "bus"), ("stiff", p.stiff[:, 1], n, "bus"),
        ("shunts", p.shunts[:, 1], n, "bus"), ("loads", p.loads[:, 1], n, "bus"),
        ("bus_faults", p.bus_faults[:, 1], n, "bus"),
        ("line_faults", p.line_faults[:, 1], l, "line"),
        ("open_lines", p.open_lines[:, 1], l, "line"),
        ("lost_loads", p.lost_loads[:, 1], d, "load"),
        ("lost_machines", p.lost_machines[:, 1], m, "machine"))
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
    fixed, turning = ComplexF64[], ComplexF64[]
    for (_, rating, r, xd, xq) in eachrow(p.machines)
        det = r^2 + xd * xq
        push!(fixed, rating * complex(r, -(xd + xq) / 2) / det)
        push!(turning, rating * complex(0.0, (xd - xq) / 2) / det)
    end
    times = sort!(unique(vec(spans)))
    stages = [Stage(p, fixed, turning, t) for t in [-Inf; times]]
    s = complex.(p.loads[:, 2], -p.loads[:, 3])
    return T(given..., times, stages, fixed, turning, Int.(p.machines[:, 1]),
        Int.(p.loads[:, 1]), s .* p.loads[:, 5] ./ p.loads[:, 4], s .* p.loads[:, 6])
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
function Stage(p, fixed, turning, t)
    off(m, k) = any(r -> r[1] == k && holds(r, 2, t), eachrow(m))
    faults = [r for r in eachrow(p.line_faults) if holds(r, 3, t)]
    n, inner = p.buses, p.buses
    total = n + length(faults)
    y, ties = zeros(ComplexF64, total, total), Tuple{Int, Int}[]
    # voltages that are given: stiff buses, and short circuits without resistance
    given = Dict{Int, ComplexF64}(Int(r[1]) => r[2] * cis(deg2rad(r[3]))
    for r in eachrow(p.stiff))
    ground!(bus, r, x) = r == x == 0 ? (given[bus] = 0.0) :
                         (y[bus, bus] += 1 / complex(r, x))
    for (k, (from, to, r, x, charging, ratio, shift)) in enumerate(eachrow(p.lines))
        off(p.open_lines, k) && continue
        # a line with short circuits is made of the pieces between them
        at, last, scale = Int(from), 0.0, (ratio, shift)
        for f in sort!([f for f in faults if f[1] == k]; by = f -> f[2])
            inner += 1
            part = f[2] - last
            part > 0 ||
                refuse(GridNetwork, "line $k has two short circuits at the same place.")
            join!(y, at, inner, branch(part * r, part * x, part * charging, scale...))
            push!(ties, (at, inner))
            ground!(inner, f[5], f[6])
            at, last, scale = inner, f[2], (1.0, 0.0)
        end
        part = 1 - last
        join!(y, at, Int(to), branch(part * r, part * x, part * charging, scale...))
        push!(ties, (at, Int(to)))
    end
    for (bus, g, b) in eachrow(p.shunts)
        y[Int(bus), Int(bus)] += complex(g, b)
    end
    for r in eachrow(p.bus_faults)
        holds(r, 2, t) && ground!(Int(r[1]), r[4], r[5])
    end
    machines = [!off(p.lost_machines, k) for k in axes(p.machines, 1)]
    loads = [!off(p.lost_loads, k) for k in axes(p.loads, 1)]
    active, fed = Set{Int}(), Set{Int}(keys(given))
    for k in findall(machines)
        bus = Int(p.machines[k, 1])
        y[bus, bus] += fixed[k]
        push!(fed, bus)
        turning[k] == 0 || push!(active, bus)
    end
    for k in findall(loads)
        bus, a, r, v, current, power = p.loads[k, :]
        y[Int(bus), Int(bus)] += complex(a, -r) / v^2 * (1 - current - power)
        current + power > 0 && push!(active, Int(bus))
    end
    # parts of the network without a machine have no voltage
    while true
        more = [q for (a, b) in ties
                for q in ((a, b), (b, a)) if q[1] in fed && !(q[2] in fed)]
        isempty(more) && break
        union!(fed, last.(more))
    end
    foreach(k -> get!(given, k, 0.0), filter(k -> !(k in fed), 1:total))
    free, set = setdiff(1:total, keys(given)), sort!(collect(keys(given)))
    z, base = zeros(ComplexF64, total, total), zeros(ComplexF64, total)
    base[set] = [given[k] for k in set]
    if !isempty(free)
        factors = lu(y[free, free]; check = false)
        inverse = issuccess(factors) ? inv(factors) : fill(Inf + 0im, 1, 1)
        maximum(abs, inverse) * maximum(abs, y[free, free]) < 1e13 ||
            refuse(GridNetwork, "its admittances cancel each other, so its voltages have no solution.")
        z[free, free] = inverse
        base[free] = -(factors \ (y[free, set] * base[set]))
    end
    return Stage(z[1:n, 1:n], base[1:n], machines, loads,
        sort!([k for k in active if !haskey(given, k)]))
end

# ---------------------------------------------------------------- the block

function inports(b::GridNetwork)
    [Port("machine_$k"; size = (5,), unit = "pu",
         help = "Rotor of machine $k") for k in eachindex(b.bus)]
end
function outports(b::GridNetwork)
    [[Port("stator_$k"; size = (4,), unit = "pu",
          help = "Voltage and current of machine $k on its own rating")
      for k in eachindex(b.bus)];
     Port("voltage"; size = (b.buses,), unit = "pu", help = "Size of the voltage of each bus");
     Port("real_voltage"; size = (b.buses,), unit = "pu", help = "Real part of these voltages");
     Port("imaginary_voltage"; size = (b.buses,), unit = "pu",
         help = "Imaginary part of these voltages")]
end
# State: how many of the times have passed. A run may begin between them.
initial_continuous(::GridNetwork) = [0.0]
initial_discrete(::GridNetwork) = [0.0]
function start!(x, z, b::GridNetwork, u, t)
    x[1], z[1] = count(<=(t), b.times), t
    return nothing
end
passed(b::GridNetwork, x) = clamp(round(Int, x[1]), 0, length(b.times))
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

"The voltage behind the stator of machine `k`, and the factor that turns with its rotor."
inner(u, k) = complex(u[k][1], u[k][2])
twist(b, u, k) = b.turning[k] * cis(2 * u[k][3])
"""
The current into bus `j` that depends on its voltage `v`, and its slopes for `v` and `conj(v)`.
"""
function bent(b::GridNetwork, s::Stage, u, j, v)
    i = zero(v) + zero(eltype(eltype(u)))
    by, by_conjugate = zero(i), zero(i)
    for k in eachindex(b.load_bus)
        b.load_bus[k] == j && s.loads[k] || continue
        square = abs2(v)
        if square > b.lowest_voltage^2
            size = sqrt(square)
            i -= (b.current[k] / size + b.power[k] / square) * v
            by -= b.current[k] / 2size
            by_conjugate += (b.current[k] / 2size + b.power[k] / square) * v^2 / square
        else
            y = b.current[k] / b.lowest_voltage + b.power[k] / b.lowest_voltage^2
            i -= y * v
            by -= y
        end
    end
    for k in eachindex(b.bus)
        b.bus[k] == j && s.machines[k] && b.turning[k] != 0 || continue
        q = twist(b, u, k)
        i += q * conj(inner(u, k) - v)
        by_conjugate -= q
    end
    return i, by, by_conjugate
end
"The voltage of bus `i` from all that is linear."
function straight(b::GridNetwork, s::Stage, u, i)
    v = s.base[i] + zero(eltype(eltype(u)))
    for k in eachindex(b.bus)
        s.machines[k] && (v += s.z[i, b.bus[k]] * (b.fixed[k] * inner(u, k)))
    end
    return v
end
const SWEEPS = 500
function solve!(re, im_, b::GridNetwork, s::Stage, u)
    at(i) = complex(re[i], im_[i])
    put!(i, v) = (re[i] = real(v); im_[i] = imag(v); nothing)
    for i in eachindex(re)
        put!(i, straight(b, s, u, i))
    end
    isempty(s.active) && return nothing
    for sweep in 1:SWEEPS
        change = 0.0
        for j in s.active
            others = straight(b, s, u, j)
            for k in s.active
                k == j || (others += s.z[j, k] * bent(b, s, u, k, at(k))[1])
            end
            v, z = at(j), s.z[j, j]
            for _ in 1:30
                i, by, by_conjugate = bent(b, s, u, j, v)
                f = v - others - z * i
                p, q = 1 - z * by, -z * by_conjugate
                step = (conj(p) * f - q * conj(f)) / (abs2(p) - abs2(q))
                v -= step
                abs2(step) <= 1e-28 * (1 + abs2(v)) && break
            end
            change = max(change, abs2(v - at(j)))
            put!(j, v)
        end
        change <= 1e-28 && break
        # A solution always exists, since loads become impedances at a low voltage. Should this
        # way not find it, the solver sees that the step cannot be and tries a shorter one.
        (sweep == SWEEPS || !isfinite(change)) &&
            (fill!(re, NaN); fill!(im_, NaN); return nothing)
    end
    for i in eachindex(re)
        i in s.active && continue
        v = at(i)
        for k in s.active
            v += s.z[i, k] * bent(b, s, u, k, at(k))[1]
        end
        put!(i, v)
    end
    return nothing
end
function outputs!(y, b::GridNetwork, x, z, u, t)
    s, m = b.stages[passed(b, x) + 1], length(b.bus)
    re, im_ = y[m + 2], y[m + 3]
    solve!(re, im_, b, s, u)
    for i in eachindex(re)
        y[m + 1][i] = hypot(re[i], im_[i])
    end
    for k in 1:m
        rating, e = b.machines[k, 2], inner(u, k)
        # a machine that is off carries no current and shows its inner voltage
        v = s.machines[k] ? complex(re[b.bus[k]], im_[b.bus[k]]) : e
        i = s.machines[k] ?
            (b.fixed[k] * (e - v) + twist(b, u, k) * conj(e - v)) / rating : zero(v)
        y[k][1], y[k][2], y[k][3], y[k][4] = real(v), imag(v), real(i), imag(i)
    end
    return nothing
end
derivatives!(dx, ::GridNetwork, x, z, u, t) = (dx[1] = 0; nothing)
