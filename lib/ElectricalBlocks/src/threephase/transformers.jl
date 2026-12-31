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

const CORE = [
    Setting("magnetising_inductance", :number, 1000.0; unit = "H",
        help = "Inductance that one phase of side 1 shows for balanced voltages without load: in delta between two terminals, else from a terminal to the neutral",
        POSITIVE...),
    Setting("zero_magnetising_inductance", :number, 0.0; unit = "H",
        help = "The same for a flux that is equal in all three limbs. In a core with three limbs it returns through the air, and the value is much smaller. 0 stands for the same value, as with three separate cores",
        NONNEGATIVE...),
    Setting("core_resistance", :number, 1e6; unit = "Ω",
        help = "Resistance beside the magnetising inductance for the losses in the core, 0 leaves them out",
        NONNEGATIVE...)]
const NOTHING_BETWEEN = "Without it, the current that goes round in them has no definite value."
"Refuse a clock number that the connections cannot have."
function check_clock(T, c1, c2, clock)
    turning(clock, c1, c2) === nothing &&
        refuse(T, "$c1 and $c2 cannot have the clock number $clock.",
            "It has to be $(iseven(clock) ? "odd" : "even").")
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
        check_clock(T, c1, c2, clock)
        c1 == c2 == "delta" && R1 == L1 == R2 == L2 == 0 &&
            refuse(T, "two windings in delta need a resistance or a leakage inductance.",
                NOTHING_BETWEEN)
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
        CORE...]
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
"What a side needs for `sides!`: number, connection, clock number, voltage, resistance and leakage."
const Side = NamedTuple{(:k, :connection, :clock, :V, :R, :L)}
"""
All sides of a transformer on one core. The first one has the clock number 0, and the magnetising
inductance is seen from it. The terminals of the sides follow each other.
"""
function sides!(q, b, sides)
    coils, before, one = Coil[], 0, sides[1].connection
    for s in sides
        ends = length(side_terminals(s.k, s.connection))
        neutral = has_neutral(s.connection) ? before + 4 :
                  shape(s.connection) == "delta" ? 0 : node!(q)
        limbs, turned = s.k == 1 ? (0, false) : turning(s.clock, one, s.connection)
        side!(q, coils, "winding$(s.k)", ammeters!(q, "current$(s.k)", before .+ (1:3)),
            neutral, s.connection, s.V, s.R, s.L; limbs, turned)
        before += ends
    end
    core!(q, b, coils, one)
    return q
end
"The core with the settings of the block, seen from a first side with this connection."
function core!(q, b, coils, connection)
    # A phase in zigzag has a third of the turns on each of two limbs that are 120° apart. That
    # makes the inductance at its terminals three times that of one half.
    part = shape(connection) == "zigzag" ? 1 / 3 : 1.0
    L, L0 = b.magnetising_inductance, b.zero_magnetising_inductance
    limbs!(q, coils, part * L, part * (L0 > 0 ? L0 : L), part * b.core_resistance)
end
function assembly(b::ThreePhaseTransformer)
    sides!(Assembly(b), b,
        [Side((1, b.connection1, 0, b.voltage1, b.resistance1, b.leakage1)),
            Side((2, b.connection2, b.clock, b.voltage2, b.resistance2, b.leakage2))])
end
parts(b::ThreePhaseTransformer) = assembly(b).list
couplings(b::ThreePhaseTransformer) = assembly(b).coupled
measures(b::ThreePhaseTransformer) = transformer_measures(b, 2)
function transformer_measures(b, sides)
    list = parts(b)
    return [["current$k" => (three(list, "current$k"), :i,
                 "Current into the terminals a$k, b$k, c$k") for k in 1:sides];
            "core_voltage" => (three(list, "core"), :v,
                "Voltages that the flux in the limbs causes in the coils of side 1");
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

"""
A transformer with three windings for each phase, each in any connection.
"""
struct ThreeWindingTransformer <: TerminalBlock
    connection1::String
    connection2::String
    connection3::String
    clock2::Int
    clock3::Int
    voltage1::Float64
    voltage2::Float64
    voltage3::Float64
    resistance1::Float64
    resistance2::Float64
    resistance3::Float64
    leakage1::Float64
    leakage2::Float64
    leakage3::Float64
    magnetising_inductance::Float64
    zero_magnetising_inductance::Float64
    core_resistance::Float64
    function ThreeWindingTransformer(
            c1, c2, c3, k2, k3, V1, V2, V3, R1, R2, R3, L1, L2, L3, more...)
        T = ThreeWindingTransformer
        check_clock(T, c1, c2, k2)
        check_clock(T, c1, c3, k3)
        count(((c, R, L),) -> c == "delta" && R == L == 0,
            ((c1, R1, L1), (c2, R2, L2), (c3, R3, L3))) > 1 && refuse(T,
            "of several windings in delta, only one can be without resistance and leakage inductance.",
            NOTHING_BETWEEN)
        return new(c1, c2, c3, k2, k3, V1, V2, V3, R1, R2, R3, L1, L2, L3, more...)
    end
end
function settings(::Type{<:ThreeWindingTransformer})
    side(k, c) = Setting("connection$k", :choice, c; options = WINDINGS,
        help = "Connection of side $k. With neutral it has a terminal n$k")
    clock(k, v) = Setting("clock$k", :whole, v; smallest = 0, largest = 11,
        help = "Clock number of side $k: it lags side 1 by this number times 30°. Even for star and star, delta and delta, or delta and zigzag, odd for the others")
    volts(k, v) = Setting("voltage$k", :number, v; unit = "V",
        help = "Voltage between two phases of side $k without load. Only the ratios count", POSITIVE...)
    of(k) = "of one phase of side $k: in delta between two terminals, in zigzag both halves together. May be 0"
    ohm(k, v) = Setting(
        "resistance$k", :number, v; unit = "Ω", help = "Resistance $(of(k))", NONNEGATIVE...)
    henry(k, v) = Setting(
        "leakage$k", :number, v; unit = "H", help = "Leakage inductance $(of(k))", NONNEGATIVE...)
    return [side(1, "star with neutral"), side(2, "star with neutral"), side(3, "delta"),
        clock(2, 0), clock(3, 11), volts(1, 100e3), volts(2, 20e3), volts(3, 10e3),
        ohm(1, 1.0), ohm(2, 0.05), ohm(3, 0.05), henry(1, 0.1), henry(2, 2e-3),
        henry(3, 3e-3), CORE...]
end
function about(::Type{<:ThreeWindingTransformer})
    About("Three-phase transformer with three windings"; group = "Transformers",
        help = "Three windings for each phase on one core, each in star, delta or zigzag and with a clock number of its own. With a star and a delta of the same voltage it feeds two rectifiers whose ripples fill each other's gaps. The leakage inductances are those of the equivalent star, which follows from three short-circuit tests. The core does not saturate.",
        source = "$WINDING_SOURCE; $GRAINGER: equivalent circuit of three windings; $VECTOR_GROUP",
        symbol = "three_winding_transformer")
end
function terminals(b::ThreeWindingTransformer)
    [side_terminals(1, b.connection1); side_terminals(2, b.connection2);
     side_terminals(3, b.connection3)]
end
function assembly(b::ThreeWindingTransformer)
    sides!(Assembly(b), b,
        [Side((1, b.connection1, 0, b.voltage1, b.resistance1, b.leakage1)),
            Side((2, b.connection2, b.clock2, b.voltage2, b.resistance2, b.leakage2)),
            Side((3, b.connection3, b.clock3, b.voltage3, b.resistance3, b.leakage3))])
end
parts(b::ThreeWindingTransformer) = assembly(b).list
couplings(b::ThreeWindingTransformer) = assembly(b).coupled
measures(b::ThreeWindingTransformer) = transformer_measures(b, 3)

"""
A transformer whose second side is ahead of the first by any angle.
"""
struct PhaseShiftingTransformer <: TerminalBlock
    connection1::String
    neutral2::Bool
    shift::Float64
    voltage1::Float64
    voltage2::Float64
    resistance1::Float64
    leakage1::Float64
    resistance2::Float64
    leakage2::Float64
    magnetising_inductance::Float64
    zero_magnetising_inductance::Float64
    core_resistance::Float64
end
function settings(::Type{<:PhaseShiftingTransformer})
    first_ = settings(ThreePhaseTransformer)
    named(name) = first_[findfirst(s -> s.name == name, first_)]
    of2 = "of one phase of side 2, both windings together. May be 0"
    return [named("connection1"),
        Setting("neutral2", :flag, false; help = "Gives side 2 a terminal n2, the common point of its phases"),
        Setting("shift", :number, pi / 12; unit = "rad", smallest = -pi, largest = pi,
            help = "Angle by which side 2 is ahead of side 1. Below zero it lags"),
        Setting("voltage1", :number, 400.0; unit = "V",
            help = "Rated voltage between two phases of side 1", POSITIVE...),
        Setting("voltage2", :number, 400.0; unit = "V",
            help = "Voltage between two phases of side 2 without load. Only the ratio of both counts",
            POSITIVE...),
        Setting("resistance1", :number, 0.02; unit = "Ω",
            help = named("resistance1").help, NONNEGATIVE...),
        Setting("leakage1", :number, 2e-4; unit = "H",
            help = named("leakage1").help, NONNEGATIVE...),
        Setting("resistance2", :number, 0.02; unit = "Ω",
            help = "Resistance $of2", NONNEGATIVE...),
        Setting("leakage2", :number, 2e-4; unit = "H",
            help = "Leakage inductance $of2", NONNEGATIVE...),
        Setting("magnetising_inductance", :number, 2.0; unit = "H",
            help = named("magnetising_inductance").help, POSITIVE...),
        named("zero_magnetising_inductance"),
        Setting("core_resistance", :number, 0.0; unit = "Ω",
            help = named("core_resistance").help,
            NONNEGATIVE...)]
end
function about(::Type{<:PhaseShiftingTransformer})
    About("Phase-shifting transformer"; group = "Transformers",
        help = "Side 2 is ahead of side 1 by any angle. Each of its phases has two windings in series on two limbs, and their numbers of turns make the angle, as in a zigzag with unequal halves. Several of them feed rectifiers with 18, 24 or more pulses, or drive power through one of two parallel lines.",
        source = "$WINDING_SOURCE. The numbers of turns follow from the sine rule for two voltages that are 60° apart",
        symbol = "phase_shifting_transformer")
end
connection2(b::PhaseShiftingTransformer) = b.neutral2 ? "star with neutral" : "star"
function terminals(b::PhaseShiftingTransformer)
    [side_terminals(1, b.connection1); side_terminals(2, connection2(b))]
end
"""
The two windings of a phase that is `angle` ahead of its own limb: `(limbs further, turned round, part
of the voltage)`. The voltages of the limbs and their opposites are 60° apart, so two neighbours of
them add up to any direction.
"""
function two_windings(angle)
    sixths = mod(angle, 2pi) / (pi / 3)
    k = floor(Int, sixths + 1e-9)
    r = max(sixths - k, 0.0) * pi / 3
    parts_ = ((k, sin(pi / 3 - r)), (k + 1, sin(r)))
    return [(mod(j, 3), isodd(j), s / sin(pi / 3)) for (j, s) in parts_ if s > 1e-9]
end
function assembly(b::PhaseShiftingTransformer)
    q, coils, one = Assembly(b), Coil[], side_terminals(1, b.connection1)
    neutral1 = has_neutral(b.connection1) ? 4 :
               shape(b.connection1) == "delta" ? 0 : node!(q)
    side!(q, coils, "winding1", ammeters!(q, "current1", 1:3), neutral1, b.connection1,
        b.voltage1, b.resistance1, b.leakage1)
    neutral2 = b.neutral2 ? length(one) + 4 : node!(q)
    # the limbs are ahead of side 1 by themselves if it is in delta
    windings = two_windings(b.shift + hours_behind(b.connection1) * pi / 6)
    total = sum(last, windings)
    for (t, a) in enumerate(ammeters!(q, "current2", length(one) .+ (1:3)))
        for (j, (further, turned, part)) in enumerate(windings)
            name = "winding2_$(PHASES[t])$j"
            x = impedance!(q, "$(name)_leakage", a, b.resistance2 * part / total,
                b.leakage2 * part / total)
            y = j == length(windings) ? neutral2 : node!(q)
            p, n = turned ? (y, x) : (x, y)
            push!(coils, Coil(name, mod1(t + further, 3), p, n, part * b.voltage2 / ROOT3))
            a = y
        end
    end
    core!(q, b, coils, b.connection1)
    return q
end
parts(b::PhaseShiftingTransformer) = assembly(b).list
couplings(b::PhaseShiftingTransformer) = assembly(b).coupled
measures(b::PhaseShiftingTransformer) = transformer_measures(b, 2)

"""
Any number of windings that all act on each other.
"""
struct CoupledWindings <: TerminalBlock
    inductance::Matrix{Float64}
    resistances::Vector{Float64}
    function CoupledWindings(L, R)
        n = length(R)
        1 <= n <= 12 || refuse(CoupledWindings, "it can have 1 to 12 windings, not $n.")
        check_conductors(CoupledWindings, n; L)
        return new(L, R)
    end
end
function settings(::Type{<:CoupledWindings})
    [
        Setting("inductance", :table,
            [1e-3 8e-4 6e-4; 8e-4 1e-3 6e-4; 6e-4 6e-4 1e-3]; unit = "H",
            help = "One row and one column for each winding. On the diagonal the inductance of a winding alone, elsewhere the mutual inductance of two, below zero if their dots are at opposite ends"),
        Setting("resistances", :numbers, [0.01, 0.01, 0.01]; unit = "Ω",
            help = "Resistance of each winding, may be 0", NONNEGATIVE...)]
end
function about(::Type{<:CoupledWindings})
    About("Coupled windings"; group = "Transformers",
        help = "One to twelve windings with a mutual inductance between any two. Winding k lies between pk and nk, with its dot at pk. The currents count into the p terminals.",
        source = "v = R·i + L·di/dt with a matrix L", symbol = "coupled_windings")
end
function terminals(b::CoupledWindings)
    ["$q$k" for k in eachindex(b.resistances) for q in ("p", "n")]
end
function assembly(b::CoupledWindings)
    q, n = Assembly(b), length(b.resistances)
    for k in 1:n
        voltmeter!(q, "voltage$k", 2k - 1, 2k)
    end
    coils = map(1:n) do k
        impedance!(q, "winding$k", 2k - 1, b.resistances[k], b.inductance[k, k]; to = 2k)
        return length(q.list)
    end
    for i in 1:n, j in (i + 1):n

        b.inductance[i, j] == 0 ||
            push!(q.coupled, (coils[i], coils[j]) => b.inductance[i, j])
    end
    return q
end
parts(b::CoupledWindings) = assembly(b).list
couplings(b::CoupledWindings) = assembly(b).coupled
function measures(b::CoupledWindings)
    list = parts(b)
    return [["voltage$k" => (k, :v, "Voltage from p$k to n$k")
             for k in eachindex(b.resistances)];
            ["current$k" => (findfirst(p -> p.name == "winding$k", list)::Int, :i,
                 "Current into p$k") for k in eachindex(b.resistances)]]
end
