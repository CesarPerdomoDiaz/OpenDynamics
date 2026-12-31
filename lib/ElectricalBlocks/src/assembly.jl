"""
Help for blocks that are made of several parts: lists of parts that grow, meters, valves with their
diodes, and contacts that open when their current passes zero. A library that needs it says
`using ..Assemblies`.
"""
module Assemblies

using LinearAlgebra: Symmetric, eigen, eigvals, issymmetric
using ..ElectricalBlocks: Circuits, TerminalBlock, Port, Setting, POSITIVE, NONNEGATIVE,
                          refuse,
                          terminals, parts

export Assembly, node!, add!, at, voltmeter!, ammeter!, ammeter_to!, impedance!, valve!,
       diode!,
       until_zero!, conductors!, conductor_sections!, check_conductors, check_valve, gates,
       GATE, VALVE_SOURCE, VALVE_SETTINGS, DIODE_SETTINGS,
       SNUBBER_SETTINGS, BRIDGE_SETTINGS

"The parts of a block while they are listed, how many nodes they use, and which coils are coupled."
mutable struct Assembly
    const list::Vector{Circuits.Part}
    nodes::Int
    const coupled::Vector{Pair{Tuple{Int, Int}, Float64}}
end
Assembly(b::TerminalBlock) = Assembly(Circuits.Part[], length(terminals(b)), [])
node!(q::Assembly) = q.nodes += 1
"Add a part and return its number."
add!(q::Assembly, p) = (push!(q.list, p); length(q.list))
"The number of the part with this name, for `measures`."
at(b::TerminalBlock, name) = findfirst(p -> p.name == name, parts(b))::Int

# Voltages over several parts and sums of currents belong to no single part. Two uses of the ideal
# transformer measure them exactly: with an open second winding it carries no current, and with a
# shorted one it has no voltage.

"A part whose voltage is the one from a to b. It carries no current."
function voltmeter!(q, name, a, b)
    add!(q, Circuits.transformer(name, a, b, node!(q), b, 1.0))
end
"A part whose current is the one that leaves node a for a new node, which is returned."
function ammeter!(q, name, a)
    m = node!(q)
    add!(q, Circuits.transformer(name, a, m, a, a, 1.0))
    return m
end
"The same for a current that arrives at the terminal `b` from inside."
function ammeter_to!(q, name, b)
    m = node!(q)
    add!(q, Circuits.transformer(name, m, b, b, b, 1.0))
    return m
end

"""
A resistor and a coil in series, from node a to node `to`, or else to a new node, which is
returned. One with the value 0 is left out; with `to` there has to be a coil.
"""
function impedance!(q, name, a, R, L; to = 0, start_current = 0.0)
    if R > 0
        m = node!(q)
        add!(q, Circuits.resistor(name * "_resistance", a, m, R))
        a = m
    end
    if L > 0
        m = to > 0 ? to : node!(q)
        add!(q, Circuits.inductor(name, a, m, L; x0 = start_current))
        a = m
    end
    return a
end

# ---------------------------------------------------------------- conductors that act on each other
#
# v = R i + L di/dt along the conductors, with a matrix for each. Off the diagonal of L are mutual
# inductances. Off the diagonal of R is what a common return does: its voltage appears in every
# conductor. A matrix R that only loses power is a sum
#
#     R = r I + r1 u1 u1' + r2 u2 u2' + ...
#
# with r and all rk from zero on. The first term is a resistor in each conductor. Every other term
# is one resistor rk that carries the sum of the currents, weighted with uk, through an ideal
# transformer in each conductor. With equal conductors and one return, a single such term is left.

"What is this small beside the largest value is rounding."
const NOTHING = 1e-12

"""
Conductors from the nodes `from` to the nodes `to` with the matrices `R` and `L`. `labels` name them.
"""
function conductors!(q, name, labels, from, to, R, L)
    n = length(from)
    values, vectors = eigen(Symmetric(Matrix{Float64}(R)))
    limit = NOTHING * maximum(abs, values)
    own = values[1] > limit ? values[1] : 0.0
    terms = map(filter(k -> values[k] - own > limit, 1:n)) do k
        u, side = vectors[:, k], node!(q)
        top = maximum(abs, u)
        # no current flows to from[1], it only gives the resistor a potential
        add!(q, Circuits.resistor("$(name)_return$k", side, from[1], (values[k] - own) *
                                                                     top^2))
        return (; k, side, u = u / top)
    end
    coils = map(1:n) do i
        a = from[i]
        if own > 0
            m = node!(q)
            add!(q, Circuits.resistor("$(name)_resistance_$(labels[i])", a, m, own))
            a = m
        end
        for (k, side, u) in terms
            abs(u[i]) > NOTHING || continue
            m = node!(q)
            add!(q, Circuits.transformer(
                "$(name)_return$(k)_$(labels[i])", a, m, side, from[1], u[i]))
            a = m
        end
        return add!(q, Circuits.inductor("$(name)_coil_$(labels[i])", a, to[i], L[i, i]))
    end
    for i in 1:n, j in (i + 1):n

        L[i, j] == 0 || push!(q.coupled, (coils[i], coils[j]) => L[i, j])
    end
    return nothing
end

"""
A line of `count` equal sections from the nodes `from` to the nodes `to`, with the reference of the
capacitors at node `n`. The matrices are for the whole length; `C` gives the charges that belong to the
voltages, so what stands off its diagonal is not positive. With `coils`, half a coil stands at both ends,
else half a capacitor.
"""
function conductor_sections!(q, labels, from, to, n, count, coils; R, L, C)
    top = maximum(abs, C)
    function across!(k, nodes, part)
        for i in eachindex(nodes)
            earth = sum(C[i, :])
            earth > NOTHING * top && add!(q, Circuits.capacitor(
                "earth_$(k)_$(labels[i])", nodes[i], n, part * earth))
            for j in (i + 1):length(nodes)
                -C[i, j] > NOTHING * top && add!(q,
                    Circuits.capacitor(
                        "between_$(k)_$(labels[i])$(labels[j])", nodes[i], nodes[j], -part *
                                                                                     C[i, j]))
            end
        end
    end
    top == 0 && return conductors!(q, "section1", labels, from, to, R, L)
    pieces, here = coils ? count + 1 : count, from
    coils || across!(1, here, 0.5 / count)
    for k in 1:pieces
        next = k == pieces ? to : [node!(q) for _ in from]
        part = (coils && k in (1, pieces) ? 0.5 : 1.0) / count
        conductors!(q, "section$k", labels, here, next, part * R, part * L)
        here = next
        coils ? k < pieces && across!(k, here, 1 / count) :
        across!(k + 1, here, (k == pieces ? 0.5 : 1.0) / count)
    end
    return nothing
end

"Refuse matrices of conductors that no conductors have."
function check_conductors(T, n; R = nothing, L = nothing, C = nothing)
    for (name, M) in (("resistance", R), ("inductance", L), ("capacitance", C))
        M === nothing && continue
        size(M) == (n, n) ||
            refuse(T, "\"$name\" has to have $n rows and $n columns, not $(join(size(M), " and ")).")
        issymmetric(M) || refuse(T,
            "\"$name\" has to be symmetric: what one conductor does to another comes back equally.")
    end
    least(M) = minimum(eigvals(Symmetric(M)))
    R === nothing || least(R) >= -NOTHING * maximum(abs, R) ||
        refuse(T,
            "with this \"resistance\" some currents would gain power.",
            "A value off the diagonal has to be small enough beside those on it.")
    L === nothing || least(L) > NOTHING * maximum(abs, L) ||
        refuse(T,
            "\"inductance\" is coupled too closely.",
            "A mutual inductance has to stay below the root of the product of both inductances.")
    C === nothing ||
        all(sum(C[i, :]) >= -NOTHING * maximum(abs, C) &&
                all(C[i, j] <= 0 for j in 1:n if j != i) for i in 1:n) ||
        refuse(T,
            "\"capacitance\" does not belong to conductors above a reference.",
            "On the diagonal stands the sum of all capacitances of a conductor, elsewhere the capacitance between two of them with a minus.")
end

const VALVE_SOURCE = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics: idealized valves, and chapter 27 on snubbers"
const VALVE_SETTINGS = [
    Setting("valve", :choice, "MOSFET"; options = ["MOSFET", "IGBT", "GTO"],
        help = "What a gate that is on allows. MOSFET: current in both directions, with a " *
               "diode beside it. IGBT: current forwards only, with a diode beside it. GTO: " *
               "current forwards only, without a diode"),
    Setting("resistance", :number, 0.0; unit = "Ω",
        help = "Resistance of a valve while it conducts, may be 0", NONNEGATIVE...),
    Setting("forward_voltage", :number, 0.0; unit = "V",
        help = "Voltage from which an IGBT or a GTO conducts. A MOSFET has none",
        NONNEGATIVE...)]
const DIODE_SETTINGS = [
    Setting("diode_voltage", :number, 0.0; unit = "V",
        help = "Voltage from which a diode conducts", NONNEGATIVE...),
    Setting("diode_resistance", :number, 0.0; unit = "Ω",
        help = "Resistance of a diode while it conducts, may be 0", NONNEGATIVE...)]
const SNUBBER_SETTINGS = [
    Setting("snubber_capacitance", :number, 0.0; unit = "F",
        help = "Capacitor beside each valve, in series with a resistor, 0 for none",
        NONNEGATIVE...),
    Setting("snubber_resistance", :number, 10.0; unit = "Ω",
        help = "Resistor in series with the capacitor beside a valve", POSITIVE...)]
const BRIDGE_SETTINGS = [VALVE_SETTINGS; DIODE_SETTINGS; SNUBBER_SETTINGS]

function check_valve(T, valve, forward_voltage)
    valve == "MOSFET" && forward_voltage > 0 &&
        refuse(T, "a MOSFET has no forward voltage, so \"forward_voltage\" has to be 0.",
            "Choose an IGBT, or give the MOSFET a resistance.")
end

"""
A valve from p to n with what stands beside it. `b` is a block with the settings
`BRIDGE_SETTINGS`.
"""
function valve!(q, b, name, p, n, gate)
    one_way = b.valve != "MOSFET"
    m = one_way ? node!(q) : n
    add!(q, Circuits.switch(name, p, m; gate, r = b.resistance))
    one_way && add!(q, Circuits.diode(name * "_forward", m, n; vf = b.forward_voltage))
    b.valve == "GTO" || diode!(q, b, name * "_diode", n, p)
    if b.snubber_capacitance > 0
        s = node!(q)
        add!(q, Circuits.resistor(name * "_snubber", p, s, b.snubber_resistance))
        add!(q, Circuits.capacitor(name * "_capacitor", s, n, b.snubber_capacitance))
    end
    return nothing
end
function diode!(q, b, name, anode, cathode)
    add!(q, Circuits.diode(
        name, anode, cathode; r = b.diode_resistance, vf = b.diode_voltage))
end

const GATE = Port("gate"; help = "On above one half")
gates(n, help) = Port("gates"; size = (n,), help)

"""
Contacts from a to b, made of two thyristors back to back whose gates are on while the contacts are
closed. When the gates go off, the one that carries the current goes on until the current ends.
"""
function until_zero!(q, a, b, r; gate = 1, name = "")
    add!(q, Circuits.thyristor(name * "forward", a, b; gate, r))
    add!(q, Circuits.thyristor(name * "back", b, a; gate, r))
end

end
