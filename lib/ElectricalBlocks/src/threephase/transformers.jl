# Transformers for three phases with their connections.
#
# There are three limbs. Every winding is a coil on one of them, and the voltages of all coils on
# a limb are to each other as their turns. A side of the transformer joins its coils in star, delta
# or zigzag, and that alone makes the shift between the sides.

const WINDINGS = ["star", "star with neutral", "delta", "zigzag", "zigzag with neutral"]
const VECTOR_GROUP = "article \"Vector group\" of Wikipedia (CC BY-SA 4.0, version of 30 November 2025) for the clock number"
const WINDING_SOURCE = "A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery: transformers"

"A coil without impedance on a limb. Its voltage from p to n is that of the limb times its turns."
struct Coil
    name::String
    limb::Int
    p::Int
    n::Int
    turns::Float64
end

shape(connection) = String(first(split(connection)))
"""
Hours by which a star lags behind the terminals of a first side with this connection, if both have
the voltages of the limbs: ab in delta is 30° ahead of a, and the two halves of a zigzag, one on limb
a and one turned round on limb b, are together 30° ahead of limb a.
"""
hours_behind(connection) = (star = 0, delta = -1, zigzag = 1)[Symbol(shape(connection))]
"""
How the second side has to be turned to get the clock number: by how many limbs, and whether its
coils are turned round. One limb is 4 hours, a turned coil 6. Nothing if there is no way.
"""
function turning(clock, connection1, connection2)
    rest = mod(clock - hours_behind(connection1) + hours_behind(connection2), 12)
    isodd(rest) && return nothing
    limbs = findfirst(k -> mod(4k - rest, 6) == 0, 0:2) - 1
    return limbs, mod(4limbs - rest, 12) == 6
end

"""
The windings of one side between the nodes `from` and a neutral. Terminal t belongs to limb t +
`limbs`. `V` is the voltage between the phases that goes with one volt per turn at each limb.
Resistance and leakage are those of one phase.
"""
function side!(
        q, coils, name, from, neutral, connection, V, R, L; limbs = 0, turned = false)
    function coil!(what, t, p, n, turns)
        turned && ((p, n) = (n, p))
        push!(coils, Coil("$(name)_$what", mod1(t + limbs, 3), p, n, turns))
    end
    kind = shape(connection)
    for (t, p) in enumerate(PHASES)
        if kind == "star"
            coil!(p, t, impedance!(q, "$(name)_leakage_$p", from[t], R, L),
                neutral, V / ROOT3)
        elseif kind == "delta"
            coil!(p, t, impedance!(q, "$(name)_leakage_$p", from[t], R, L),
                from[mod1(t + 1, 3)], V)
        else
            # half a phase on one limb, the other half turned round on the next
            m = node!(q)
            coil!("$(p)_first", t,
                impedance!(q, "$(name)_leakage_$(p)_first", from[t], R / 2, L / 2),
                m, V / 3)
            coil!("$(p)_second", t + 1, neutral,
                impedance!(q, "$(name)_leakage_$(p)_second", m, R / 2, L / 2), V / 3)
        end
    end
end

"""
Puts the coils on their limbs. Beside the first coil of each limb stand the magnetising inductance
and the resistance for the losses in the core. `L0` counts for a flux that is the same in all limbs.
"""
function limbs!(q, coils, L, L0, R)
    cores = map(1:3) do limb
        all_ = filter(c -> c.limb == limb, coils)
        first_, name = all_[1], PHASES[limb]
        core = add!(q, Circuits.inductor("core_$name", first_.p, first_.n, (L0 + 2L) / 3))
        R > 0 && add!(q, Circuits.resistor("core_resistance_$name", first_.p, first_.n, R))
        for c in all_[2:end]
            add!(q, Circuits.transformer(
                c.name, first_.p, first_.n, c.p, c.n, first_.turns / c.turns))
        end
        return core
    end
    couple!(q, cores, (L0 - L) / 3)
end

"""
A transformer with two windings for each phase, in any connection.
"""
struct ThreePhaseTransformer <: TerminalBlock
    connection1::String
    connection2::String
    clock::Int
    voltage1::Float64
    voltage2::Float64
    resistance1::Float64
    leakage1::Float64
    resistance2::Float64
    leakage2::Float64
    magnetising_inductance::Float64
    zero_magnetising_inductance::Float64
    core_resistance::Float64
    function ThreePhaseTransformer(c1, c2, clock, V1, V2, R1, L1, R2, L2, more...)
        T = ThreePhaseTransformer
        turning(clock, c1, c2) === nothing &&
            refuse(T, "$c1 and $c2 cannot have the clock number $clock.",
                "It has to be $(iseven(clock) ? "odd" : "even").")
        c1 == c2 == "delta" && R1 == L1 == R2 == L2 == 0 &&
            refuse(T, "two windings in delta need a resistance or a leakage inductance.",
                "Without it, the current that goes round in them has no definite value.")
        return new(c1, c2, clock, V1, V2, R1, L1, R2, L2, more...)
    end
end
function settings(::Type{<:ThreePhaseTransformer})
    of(k) = "of one phase of side $k: in delta between two terminals, in zigzag both halves together. May be 0"
    return [
        Setting("connection1", :choice, "delta"; options = WINDINGS,
            help = "Connection of side 1. With neutral it has a terminal n1"),
        Setting("connection2", :choice, "star with neutral"; options = WINDINGS,
            help = "Connection of side 2. With neutral it has a terminal n2"),
        Setting("clock", :whole, 11; smallest = 0, largest = 11,
            help = "Clock number: side 2 lags side 1 by this number times 30°. Even for star and star, delta and delta, or delta and zigzag, odd for the others"),
        Setting("voltage1", :number, 20e3; unit = "V",
            help = "Rated voltage between two phases of side 1", POSITIVE...),
        Setting("voltage2", :number, 400.0; unit = "V",
            help = "Voltage between two phases of side 2 without load. Only the ratio of both counts",
            POSITIVE...),
        Setting("resistance1", :number, 15.0; unit = "Ω",
            help = "Resistance $(of(1))", NONNEGATIVE...),
        Setting("leakage1", :number, 0.2; unit = "H",
            help = "Leakage inductance $(of(1))", NONNEGATIVE...),
        Setting("resistance2", :number, 2e-3; unit = "Ω",
            help = "Resistance $(of(2))", NONNEGATIVE...),
        Setting("leakage2", :number, 2.5e-5; unit = "H",
            help = "Leakage inductance $(of(2))", NONNEGATIVE...),
        Setting("magnetising_inductance", :number, 1000.0; unit = "H",
            help = "Inductance that one phase of side 1 shows for balanced voltages without load: in delta between two terminals, else from a terminal to the neutral",
            POSITIVE...),
        Setting("zero_magnetising_inductance", :number, 0.0; unit = "H",
            help = "The same for a flux that is equal in all three limbs. In a core with three limbs it returns through the air, and the value is much smaller. 0 stands for the same value, as with three separate cores",
            NONNEGATIVE...),
        Setting("core_resistance", :number, 1e6; unit = "Ω",
            help = "Resistance beside the magnetising inductance for the losses in the core, 0 leaves them out",
            NONNEGATIVE...)]
end
function about(::Type{<:ThreePhaseTransformer})
    About("Three-phase transformer"; group = "Transformers",
        help = "Two windings for each phase, in star, delta or zigzag. The clock number of a vector group such as Dyn11 is a setting: if side 1 has the higher voltage, 11 is the number in that name. The shift comes from the way the windings are joined, so it is also right for unbalanced voltages and for harmonics. The core does not saturate.",
        source = "$WINDING_SOURCE; $VECTOR_GROUP", symbol = "three_phase_transformer")
end
function side_terminals(k, connection)
    [["$p$k" for p in PHASES]; has_neutral(connection) ? ["n$k"] : String[]]
end
function terminals(b::ThreePhaseTransformer)
    [side_terminals(1, b.connection1); side_terminals(2, b.connection2)]
end
function assembly(b::ThreePhaseTransformer)
    q, coils, before = Assembly(b), Coil[], length(side_terminals(1, b.connection1))
    neutral(connection, terminal) = has_neutral(connection) ? terminal :
                                    shape(connection) == "delta" ? 0 : node!(q)
    limbs, turned = turning(b.clock, b.connection1, b.connection2)
    side!(q, coils, "winding1", ammeters!(q, "current1", 1:3), neutral(b.connection1, 4),
        b.connection1, b.voltage1, b.resistance1, b.leakage1)
    side!(q, coils, "winding2", ammeters!(q, "current2", before .+ (1:3)),
        neutral(b.connection2, before + 4), b.connection2, b.voltage2, b.resistance2, b.leakage2;
        limbs, turned)
    # A phase in zigzag has a third of the turns on each of two limbs that are 120° apart. That
    # makes the inductance at its terminals three times that of one half.
    part = shape(b.connection1) == "zigzag" ? 1 / 3 : 1.0
    L, L0 = b.magnetising_inductance, b.zero_magnetising_inductance
    limbs!(q, coils, part * L, part * (L0 > 0 ? L0 : L), part * b.core_resistance)
    return q
end
parts(b::ThreePhaseTransformer) = assembly(b).list
couplings(b::ThreePhaseTransformer) = assembly(b).coupled
function measures(b::ThreePhaseTransformer)
    list = parts(b)
    return [
        "current1" =>
            (three(list, "current1"), :i, "Current into the terminals a1, b1, c1"),
        "current2" =>
            (three(list, "current2"), :i, "Current into the terminals a2, b2, c2"),
        "core_voltage" => (three(list, "core"), :v,
            "Voltages that the flux in the limbs causes in the coils of side 1"),
        "magnetising_current" => (three(list, "core"), :i,
            "Magnetising currents of the limbs, in the coils of side 1")]
end

"""
Three phases in zigzag that make a neutral point where there is none.
"""
struct EarthingTransformer <: TerminalBlock
    resistance::Float64
    leakage::Float64
    magnetising_inductance::Float64
    core_resistance::Float64
end
function settings(::Type{<:EarthingTransformer})
    [
        Setting("resistance", :number, 1.0; unit = "Ω",
            help = "Resistance of one phase, both halves together. A current to earth meets only this and the leakage. May be 0",
            NONNEGATIVE...),
        Setting("leakage", :number, 0.01; unit = "H",
            help = "Leakage inductance of one phase, both halves together, may be 0", NONNEGATIVE...),
        Setting("magnetising_inductance", :number, 100.0; unit = "H",
            help = "Inductance from a terminal to n for balanced voltages", POSITIVE...),
        Setting("core_resistance", :number, 0.0; unit = "Ω",
            help = "Resistance from a terminal to n for the losses in the core at balanced voltages, 0 leaves them out",
            NONNEGATIVE...)]
end
function about(::Type{<:EarthingTransformer})
    About("Earthing transformer"; group = "Transformers",
        help = "Gives a network without a neutral a point n that can be earthed. Each phase has two halves on two limbs. Equal currents in all phases cancel each other on every limb, so a current to earth passes easily, while balanced voltages drive only the magnetising current.",
        source = "$WINDING_SOURCE; article \"Zigzag transformer\" of Wikipedia (CC BY-SA 4.0, version of 18 September 2025) for the place of the halves",
        symbol = "earthing_transformer")
end
terminals(::EarthingTransformer) = ["a", "b", "c", "n"]
function assembly(b::EarthingTransformer)
    q, coils = Assembly(b), Coil[]
    from, neutral = ammeters!(q, "current", 1:3), ammeter!(q, "neutral_current", 4)
    side!(q, coils, "winding", from, neutral, "zigzag", 3.0, b.resistance, b.leakage)
    limbs!(q, coils, b.magnetising_inductance / 3,
        b.magnetising_inductance / 3, b.core_resistance / 3)
    return q
end
parts(b::EarthingTransformer) = assembly(b).list
function measures(b::EarthingTransformer)
    return ["current" => ([1, 2, 3], :i, INTO),
        "neutral_current" => (4, :i, "Current into the terminal n"),
        "magnetising_current" => (three(parts(b), "core"), :i,
            "Magnetising currents of the limbs, in one half of a phase")]
end
