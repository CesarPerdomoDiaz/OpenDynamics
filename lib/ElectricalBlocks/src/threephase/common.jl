# What the blocks of this library share: three meters at a time, three branches in star or delta,
# and coils and resistors that act between the phases.

const PHASES = ("a", "b", "c")
const SIDES = ["a1", "b1", "c1", "a2", "b2", "c2"]
const CONNECTIONS = ["star", "star with neutral", "delta"]
const GRAINGER = "J. J. Grainger, W. D. Stevenson, Power System Analysis"

has_neutral(connection) = endswith(connection, "with neutral")

# ---------------------------------------------------------------- one value for each phase

each(v) = length(v) == 1 ? fill(v[1], 3) : v
"Refuse lists that are neither for all phases nor for each of them."
function check_each(T, lists...)
    for (name, v) in lists
        length(v) in (1, 3) ||
            refuse(T, "\"$name\" has to list one number for all phases or three, not $(length(v)).")
    end
end

# ---------------------------------------------------------------- meters

"Voltages from three nodes to one common node, or each to its own."
function voltmeters!(q, name, from, to)
    foreach((p, a, b) -> voltmeter!(q, "$(name)_$p", a, b), PHASES, from,
        to isa Integer ? (to, to, to) : to)
end
"Currents that leave three nodes for new ones, which are returned."
ammeters!(q, name, from) = [ammeter!(q, "$(name)_$p", a) for (p, a) in zip(PHASES, from)]
"The numbers of the parts called name_a, name_b and name_c, for `measures`."
function three(list, name, ending = "")
    return [findfirst(p -> p.name == "$(name)_$f$ending", list)::Int for f in PHASES]
end

const INTO = "Current into the terminals a, b, c"
const TO_NEUTRAL = "Voltages of the terminals a, b, c against n"
const THROUGH = "Current from a1 to a2, b1 to b2, c1 to c2"
const ACROSS = "Voltage from a1 to a2, b1 to b2, c1 to c2"

# ---------------------------------------------------------------- branches

const ARRANGEMENT = Setting("arrangement", :choice, "in series";
    options = ["in series", "side by side"],
    help = "How resistor, coil and capacitor of a phase are joined")
function rlc_settings(R, L, C)
    each_ = "One number for all phases, or three. 0 leaves it out"
    return [
        Setting("resistance", :numbers, [R]; unit = "Ω",
            help = "Resistance of a phase. $each_", NONNEGATIVE...),
        Setting("inductance", :numbers, [L]; unit = "H",
            help = "Inductance of a phase. $each_", NONNEGATIVE...),
        Setting("capacitance", :numbers, [C]; unit = "F",
            help = "Capacitance of a phase. $each_", NONNEGATIVE...)]
end
function check_rlc(T, R, L, C)
    check_each(T, "resistance" => R, "inductance" => L, "capacitance" => C)
    all(iszero, [R; L; C]) && refuse(T, "at least one value has to be above 0.")
end

"""
A resistor, a coil and a capacitor from node a to node b, in series or side by side. One with the
value 0 is left out; without any, the branch is open.
"""
function branch!(q, name, a, b, arrangement, R, L, C)
    used = filter(k -> k[1] > 0,
        [(R, "resistor", Circuits.resistor),
            (L, "coil", Circuits.inductor), (C, "capacitor", Circuits.capacitor)])
    for (k, (value, what, part)) in enumerate(used)
        m = arrangement == "side by side" || k == length(used) ? b : node!(q)
        add!(q, part("$(name)_$what", a, m, value))
        arrangement == "in series" && (a = m)
    end
end

# ---------------------------------------------------------------- mutual impedance

# Three equal phases that act on each other equally, as on a transposed line, have
#
#     Z1 = Zself - Zmutual   for a balanced set,   Z0 = Zself + 2 Zmutual   for equal currents.
#
# So Zself = (Z0 + 2 Z1)/3 and Zmutual = (Z0 - Z1)/3. For coils this is a mutual inductance. For
# resistors, v_a = R1 i_a + Rm (i_a + i_b + i_c): beside its own resistance R1 every phase feels
# the voltage that the sum of the currents causes in the return, Rm = (R0 - R1)/3. Three ideal
# transformers with their second windings side by side across one resistor do just that.

function sequence_settings(R1, L1, R0, L0; per = "", what = "")
    unit(u) = u * per
    return [
        Setting("resistance", :number, R1; unit = unit("Ω"),
            help = "Resistance$what for balanced currents (positive sequence), may be 0",
            NONNEGATIVE...),
        Setting("inductance", :number, L1; unit = unit("H"),
            help = "Inductance$what for balanced currents (positive sequence)", POSITIVE...),
        Setting("zero_resistance", :number, R0; unit = unit("Ω"),
            help = "Resistance$what for a current that is the same in all phases (zero sequence). It holds the resistance of the return three times, so it is at least \"resistance\"",
            NONNEGATIVE...),
        Setting("zero_inductance", :number, L0; unit = unit("H"),
            help = "Inductance$what for a current that is the same in all phases (zero sequence)",
            POSITIVE...)]
end
function check_sequences(T, R1, R0)
    R0 >= R1 || refuse(T, "\"zero_resistance\" has to be at least \"resistance\".",
        "The difference is three times the resistance of the common return.")
end
const MUTUAL = "The mutual resistance is that of the common return, a third of the difference between zero and positive sequence. It is the same at all frequencies."

"Three phases with sequence values from the nodes `from` to the nodes `to`."
function phases!(q, name, from, to, R1, L1, R0, L0)
    side = R0 > R1 ? node!(q) : 0
    reference = from[1]              # no current flows here, it only gives the circuit beside a potential
    coils = map(PHASES, from, to) do p, a, b
        if R1 > 0
            m = node!(q)
            add!(q, Circuits.resistor("$(name)_resistance_$p", a, m, R1))
            a = m
        end
        if side > 0
            m = node!(q)
            add!(q, Circuits.transformer("$(name)_return_$p", a, m, side, reference, 1.0))
            a = m
        end
        return add!(q, Circuits.inductor("$(name)_coil_$p", a, b, (L0 + 2L1) / 3))
    end
    side > 0 &&
        add!(q, Circuits.resistor("$(name)_return", side, reference, (R0 - R1) / 3))
    couple!(q, coils, (L0 - L1) / 3)
end
"The same mutual inductance between any two of three coils."
function couple!(q, coils, M)
    M == 0 || append!(q.coupled, [(coils[i], coils[j]) => M
                        for (i, j) in ((1, 2), (1, 3), (2, 3))])
    return nothing
end
