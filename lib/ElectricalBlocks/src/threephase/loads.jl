# Resistors, coils and capacitors in three phases: in the wires, or as loads and filters in star
# or delta.

"""
A resistor, a coil and a capacitor in each of three wires.
"""
struct ThreePhaseRLC <: TerminalBlock
    arrangement::String
    resistance::Vector{Float64}
    inductance::Vector{Float64}
    capacitance::Vector{Float64}
    function ThreePhaseRLC(arrangement, R, L, C)
        check_rlc(ThreePhaseRLC, R, L, C)
        return new(arrangement, R, L, C)
    end
end
settings(::Type{<:ThreePhaseRLC}) = [ARRANGEMENT; rlc_settings(0.1, 1e-3, 0.0)]
function about(::Type{<:ThreePhaseRLC})
    About("Three-phase RLC"; group = "Loads and impedances",
        help = "Resistor, coil and capacitor of each phase between side 1 and side 2, in series or side by side. The phases do not act on each other and may differ. A phase in which all three are 0 is left open.",
        source = "Ohm's law, v = L·di/dt and i = C·dv/dt", symbol = "three_phase_rlc")
end
terminals(::ThreePhaseRLC) = SIDES
function parts(b::ThreePhaseRLC)
    q = Assembly(b)
    voltmeters!(q, "voltage", 1:3, 4:6)
    for (k, m) in enumerate(ammeters!(q, "current", 1:3))
        branch!(q, PHASES[k], m, k + 3, b.arrangement, each(b.resistance)[k],
            each(b.inductance)[k], each(b.capacitance)[k])
    end
    return q.list
end
function measures(::ThreePhaseRLC)
    ["voltage" => ([1, 2, 3], :v, ACROSS), "current" => ([4, 5, 6], :i, THROUGH)]
end

# ---------------------------------------------------------------- star and delta

"""
Three branches in star or delta. A type has the setting "connection" and says what is in a branch:
`fill_branch!(q, b, k, from, to)`.
"""
abstract type StarOrDelta <: TerminalBlock end
function fill_branch! end

const CONNECTION = Setting("connection", :choice, "star"; options = CONNECTIONS,
    help = "Star with the common point inside, star with it at the terminal n, or delta: branches from a to b, b to c and c to a")
function terminals(b::StarOrDelta)
    has_neutral(b.connection) ? ["a", "b", "c", "n"] : ["a", "b", "c"]
end
function parts(b::StarOrDelta)
    q, delta = Assembly(b), b.connection == "delta"
    from = delta ? ammeters!(q, "current", 1:3) : 1:3
    to = delta ? from[[2, 3, 1]] : fill(has_neutral(b.connection) ? 4 : node!(q), 3)
    voltmeters!(q, "branch_voltage", from, to)
    for (k, m) in enumerate(ammeters!(q, "branch_current", from))
        fill_branch!(q, b, k, m, to[k])
    end
    return q.list
end
function measures(b::StarOrDelta)
    list, delta = parts(b), b.connection == "delta"
    where_ = delta ? "from a to b, b to c and c to a" :
             "from a, b and c to the common point"
    return ["current" => (three(list, delta ? "current" : "branch_current"), :i, INTO),
        "branch_voltage" =>
            (three(list, "branch_voltage"), :v, "Voltages of the branches $where_"),
        "branch_current" =>
            (three(list, "branch_current"), :i, "Currents of the branches $where_")]
end

"""
A load of resistors, coils and capacitors with given values.
"""
struct ThreePhaseLoad <: StarOrDelta
    connection::String
    arrangement::String
    resistance::Vector{Float64}
    inductance::Vector{Float64}
    capacitance::Vector{Float64}
    function ThreePhaseLoad(connection, arrangement, R, L, C)
        check_rlc(ThreePhaseLoad, R, L, C)
        return new(connection, arrangement, R, L, C)
    end
end
function settings(::Type{<:ThreePhaseLoad})
    [CONNECTION; ARRANGEMENT; rlc_settings(10.0, 0.01, 0.0)]
end
function about(::Type{<:ThreePhaseLoad})
    About("Three-phase load"; group = "Loads and impedances",
        help = "Resistor, coil and capacitor in each branch of a star or a delta, in series or side by side. The branches may differ. A branch in which all three are 0 is left open.",
        source = "Ohm's law, v = L·di/dt and i = C·dv/dt", symbol = "three_phase_load")
end
function fill_branch!(q, b::ThreePhaseLoad, k, from, to)
    branch!(q, PHASES[k], from, to, b.arrangement, each(b.resistance)[k],
        each(b.inductance)[k], each(b.capacitance)[k])
end

"""
A load of resistors, coils and capacitors given by the power it takes at its rated voltage.
"""
struct ThreePhaseRatedLoad <: StarOrDelta
    connection::String
    arrangement::String
    voltage::Float64
    frequency::Float64
    active_power::Vector{Float64}
    inductive_power::Vector{Float64}
    capacitive_power::Vector{Float64}
    function ThreePhaseRatedLoad(connection, arrangement, V, f, P, QL, QC)
        T = ThreePhaseRatedLoad
        check_each(T, "active_power" => P, "inductive_power" => QL, "capacitive_power" =>
            QC)
        all(iszero, [P; QL; QC]) && refuse(T, "at least one power has to be above 0.")
        return new(connection, arrangement, V, f, P, QL, QC)
    end
end
const RATED_VOLTAGE = Setting("voltage", :number, 400.0; unit = "V",
    help = "Rated voltage between two phases, RMS value", POSITIVE...)
const RATED_FREQUENCY = Setting(
    "frequency", :number, 50.0; unit = "Hz", help = "Rated frequency", POSITIVE...)
function settings(::Type{<:ThreePhaseRatedLoad})
    list = "One number for all three branches together, or one for each branch"
    return [CONNECTION; ARRANGEMENT; RATED_VOLTAGE; RATED_FREQUENCY;
            Setting("active_power", :numbers, [10e3]; unit = "W",
                help = "Active power at rated voltage and frequency. $list", NONNEGATIVE...);
            Setting("inductive_power", :numbers, [5e3]; unit = "var",
                help = "Reactive power that the coils take. $list", NONNEGATIVE...);
            Setting("capacitive_power", :numbers, [0.0]; unit = "var",
                help = "Reactive power that the capacitors give. $list", NONNEGATIVE...)]
end
function about(::Type{<:ThreePhaseRatedLoad})
    About("Three-phase load by its power"; group = "Loads and impedances",
        help = "Resistor, coil and capacitor in each branch of a star or a delta. Their values follow from the powers at rated voltage and frequency and then stay, so at another voltage the power changes with its square. A branch without any power is left open.",
        source = "$GRAINGER: complex power, Z = |V|²/(P - jQ)", symbol = "three_phase_load")
end
"The voltage of a branch, from the one between the phases."
branch_voltage(connection, V) = connection == "delta" ? V : V / ROOT3
"R, L and C of branch k."
function branch_values(b::ThreePhaseRatedLoad, k)
    share(p) = length(p) == 1 ? p[1] / 3 : p[k]
    P, QL, QC = share(b.active_power), share(b.inductive_power), share(b.capacitive_power)
    V2, w = branch_voltage(b.connection, b.voltage)^2, 2pi * b.frequency
    P == QL == QC == 0 && return (0.0, 0.0, 0.0)
    if b.arrangement == "side by side"
        return (P > 0 ? V2 / P : 0.0, QL > 0 ? V2 / (w * QL) : 0.0, QC / (w * V2))
    end
    # one current through all three, with |I|² = S²/V²
    I2 = (P^2 + (QL - QC)^2) / V2
    return (P / I2, QL / (w * I2), QC > 0 ? I2 / (w * QC) : 0.0)
end
function fill_branch!(q, b::ThreePhaseRatedLoad, k, from, to)
    branch!(q, PHASES[k], from, to, b.arrangement, branch_values(b, k)...)
end

# ---------------------------------------------------------------- filters

"""
A filter for harmonics that also gives reactive power.
"""
struct HarmonicFilter <: StarOrDelta
    kind::String
    connection::String
    voltage::Float64
    frequency::Float64
    reactive_power::Float64
    order::Float64
    quality::Float64
    function HarmonicFilter(kind, connection, V, f, Q, order, quality)
        T = HarmonicFilter
        order > 1 || refuse(T, "\"order\" has to be above 1.")
        kind == "tuned" || quality >= 2 ||
            refuse(T, "\"quality\" has to be at least 2 for this kind.",
                "With a smaller resistor the reactance is not zero at any frequency.")
        return new(kind, connection, V, f, Q, order, quality)
    end
end
function settings(::Type{<:HarmonicFilter})
    [Setting("kind", :choice, "tuned"; options = ["tuned", "high-pass", "C-type"],
         help = "Tuned: capacitor, coil and a small resistor in series. High-pass: a resistor beside the coil, so that higher harmonics pass too. C-type: a second capacitor in series with that coil, which keeps the current of the grid frequency away from the resistor");
     CONNECTION; RATED_VOLTAGE; RATED_FREQUENCY;
     Setting("reactive_power", :number, 10e3; unit = "var",
         help = "Reactive power that all three phases give at rated voltage and frequency",
         POSITIVE...);
     Setting("order", :number, 5.0;
         help = "The harmonic at which the reactance is zero, above 1. It need not be a whole number",
         smallest = 1.0);
     Setting("quality", :number, 30.0;
         help = "Tuned: reactance of the coil at the tuned harmonic per resistance. Else: resistance per reactance of the main capacitor there, at least 2. Large values filter sharply, small ones damp more",
         POSITIVE...)]
end
function about(::Type{<:HarmonicFilter})
    About("Harmonic filter"; group = "Loads and impedances",
        help = "Takes harmonics out of the network and gives reactive power at the grid frequency. Capacitor, coil and resistor follow from the reactive power, the harmonic and the quality.",
        source = "S. H. E. Abdel Aleem, A. F. Zobaa, Optimal C-type Filter for Harmonics Mitigation and Resonance Damping in Industrial Distribution Systems (accepted text in the archive of Brunel University), equations 1 to 4 and 9. The other two kinds follow from the same two demands: the reactive power, and no reactance at the tuned harmonic",
        symbol = "harmonic_filter")
end
"Resistor, coil, main capacitor and second capacitor of one branch."
function filter_values(b::HarmonicFilter)
    h, m, w = b.order, b.quality, 2pi * b.frequency
    # reactances at the grid frequency in units of the main capacitor, whose reactance at the
    # tuned harmonic is 1/h
    if b.kind == "tuned"
        R, XL = 1 / (h * m), 1 / h^2
        z = R + im * (XL - 1)
    else
        # R beside a reactance y has the reactance R² y/(R² + y²), and that has to be 1/h
        R = m / h
        y = 2m / (m + sqrt(m^2 - 4)) / h
        XL = b.kind == "high-pass" ? y / h : y / (h - 1 / h)
        z = -im + (b.kind == "high-pass" ? im * R * XL / (R + im * XL) : 0)
    end
    V = branch_voltage(b.connection, b.voltage)
    X = 3V^2 * imag(1 / z) / b.reactive_power
    return (; R = R * X, L = XL * X / w, C = 1 / (w * X), C2 = 1 / (w * XL * X))
end
function fill_branch!(q, b::HarmonicFilter, k, from, to)
    v, p = filter_values(b), PHASES[k]
    b.kind == "tuned" && return branch!(q, p, from, to, "in series", v.R, v.L, v.C)
    m = node!(q)
    add!(q, Circuits.capacitor("$(p)_main_capacitor", from, m, v.C))
    add!(q, Circuits.resistor("$(p)_resistor", m, to, v.R))
    branch!(q, p, m, to, "in series", 0.0, v.L, b.kind == "C-type" ? v.C2 : 0.0)
end
