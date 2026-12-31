# Lines and cables for three phases, from the values of the positive and the zero sequence.

"""
Resistance and inductance of three wires that act on each other, without capacitance.
"""
struct ThreePhaseImpedance <: TerminalBlock
    resistance::Float64
    inductance::Float64
    zero_resistance::Float64
    zero_inductance::Float64
    function ThreePhaseImpedance(R1, L1, R0, L0)
        check_sequences(ThreePhaseImpedance, R1, R0)
        return new(R1, L1, R0, L0)
    end
end
function settings(::Type{<:ThreePhaseImpedance})
    sequence_settings(0.1, 1e-3, 0.3, 3e-3; what = " of a phase")
end
function about(::Type{<:ThreePhaseImpedance})
    About("Three-phase impedance"; group = "Lines",
        help = "Resistance and inductance of three equal phases, given for balanced currents and for a current to earth. It stands for a short line or for the inside of a grid. $MUTUAL",
        source = "$GRAINGER: series impedance of a transposed line in symmetrical components",
        symbol = "three_phase_impedance")
end
terminals(::ThreePhaseImpedance) = SIDES
function assembly(b::ThreePhaseImpedance)
    q = Assembly(b)
    voltmeters!(q, "voltage", 1:3, 4:6)
    conductors!(q, "wire", PHASES, ammeters!(q, "current", 1:3), 4:6,
        transposed(b.resistance, b.zero_resistance), transposed(b.inductance, b.zero_inductance))
    return q
end
parts(b::ThreePhaseImpedance) = assembly(b).list
couplings(b::ThreePhaseImpedance) = assembly(b).coupled
function measures(::ThreePhaseImpedance)
    ["voltage" => ([1, 2, 3], :v, ACROSS), "current" => ([4, 5, 6], :i, THROUGH)]
end

const LINE_SETTINGS = [Setting("length", :number, 10e3; unit = "m",
                           help = "Length", POSITIVE...);
                       Setting("sections", :whole, 3;
                           help = "Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing",
                           smallest = 1, largest = 100);
                       Setting(
                           "ends", :choice, "capacitors"; options = ["capacitors", "coils"],
                           help = "What stands at both ends. Capacitors: a switch may open there, but a voltage source needs a resistance or a coil in between. Coils: a voltage source may be joined directly, but a switch there cannot interrupt the current")]

"""
A line or cable for three phases from equal sections.
"""
struct ThreePhaseLine <: TerminalBlock
    length::Float64
    sections::Int
    ends::String
    resistance::Float64
    inductance::Float64
    zero_resistance::Float64
    zero_inductance::Float64
    capacitance::Float64
    zero_capacitance::Float64
    function ThreePhaseLine(length, sections, ends, R1, L1, R0, L0, C1, C0)
        check_sequences(ThreePhaseLine, R1, R0)
        C1 >= C0 ||
            refuse(ThreePhaseLine, "\"zero_capacitance\" cannot be above \"capacitance\".",
                "The difference is three times the capacitance between two phases.")
        return new(length, sections, ends, R1, L1, R0, L0, C1, C0)
    end
end
function settings(::Type{<:ThreePhaseLine})
    [LINE_SETTINGS;
     sequence_settings(1e-4, 1e-6, 3e-4, 3e-6; per = "/m", what = " per metre");
     Setting("capacitance", :number, 1e-11; unit = "F/m",
         help = "Capacitance per metre for balanced voltages (positive sequence)", POSITIVE...);
     Setting("zero_capacitance", :number, 6e-12; unit = "F/m",
         help = "Capacitance per metre for a voltage that is the same in all phases (zero sequence), that is from one phase to earth",
         POSITIVE...)]
end
function about(::Type{<:ThreePhaseLine})
    About("Three-phase line or cable"; group = "Lines",
        help = "A transposed line from side 1 to side 2, with earth or the screens at the terminal n. It is made of sections and good for frequencies at which a section is much shorter than a wave. $MUTUAL",
        source = "$GRAINGER: series impedance and capacitance of a transposed line in symmetrical components, and the equivalent circuit of a line",
        symbol = "three_phase_line")
end
terminals(::ThreePhaseLine) = [SIDES; "n"]
function assembly(b::ThreePhaseLine)
    q, l = Assembly(b), b.length
    voltmeters!(q, "voltage1", 1:3, 7)
    voltmeters!(q, "voltage2", 4:6, 7)
    from, to = ammeters!(q, "current1", 1:3), ammeters!(q, "current2", 4:6)
    conductor_sections!(q, PHASES, from, to, 7, b.sections, b.ends == "coils";
        R = l * transposed(b.resistance, b.zero_resistance),
        L = l * transposed(b.inductance, b.zero_inductance),
        C = l * transposed(b.capacitance, b.zero_capacitance))
    return q
end
parts(b::ThreePhaseLine) = assembly(b).list
couplings(b::ThreePhaseLine) = assembly(b).coupled
function measures(::ThreePhaseLine)
    ["voltage1" => ([1, 2, 3], :v, "Voltages of a1, b1, c1 against n"),
        "voltage2" => ([4, 5, 6], :v, "Voltages of a2, b2, c2 against n"),
        "current1" => ([7, 8, 9], :i, "Current into the terminals a1, b1, c1"),
        "current2" => ([10, 11, 12], :i, "Current into the terminals a2, b2, c2")]
end

"""
A line of any number of conductors that all act on each other.
"""
struct MulticonductorLine <: TerminalBlock
    length::Float64
    sections::Int
    ends::String
    resistance::Matrix{Float64}
    inductance::Matrix{Float64}
    capacitance::Matrix{Float64}
    function MulticonductorLine(length, sections, ends, R, L, C)
        T = MulticonductorLine
        n = size(R, 1)
        1 <= n <= 12 || refuse(T, "it can have 1 to 12 conductors, not $n.")
        check_conductors(T, n; R, L, C)
        return new(length, sections, ends, R, L, C)
    end
end
"A table with one value on the diagonal and one elsewhere."
alike(n, own, mutual) = [i == j ? own : mutual for i in 1:n, j in 1:n]
function settings(::Type{<:MulticonductorLine})
    table = "One row and one column for each conductor"
    return [LINE_SETTINGS;
            Setting("resistance", :table, alike(4, 3e-4, 1e-4); unit = "Ω/m",
                help = "Resistance per metre. $table. On the diagonal that of a conductor and of the return together, elsewhere that of the common return",
                NONNEGATIVE...);
            Setting("inductance", :table, alike(4, 1.6e-6, 0.6e-6); unit = "H/m",
                help = "Inductance per metre. $table. On the diagonal that of a conductor with the return, elsewhere the mutual inductance of two");
            Setting("capacitance", :table, alike(4, 1e-11, -2e-12); unit = "F/m",
                help = "Capacitance per metre. $table. On the diagonal the sum of all capacitances of a conductor, elsewhere the capacitance between two of them with a minus. All values 0 leave it out, and the line then needs no sections")]
end
function about(::Type{<:MulticonductorLine})
    About("Line with several conductors"; group = "Lines",
        help = "One to twelve conductors with a common return at n, such as phases with a neutral or two circuits on one tower. The conductors are called a, b, c, d and so on, and lead from a1 to a2, b1 to b2. They may all be different. It is made of sections and good for frequencies at which a section is much shorter than a wave.",
        source = "C. R. Paul, Analysis of Multiconductor Transmission Lines: matrices per unit length",
        symbol = "multiconductor_line")
end
conductor_names(n) = [string('a' + k - 1) for k in 1:n]
function terminals(b::MulticonductorLine)
    names = conductor_names(size(b.resistance, 1))
    return [names .* "1"; names .* "2"; "n"]
end
function assembly(b::MulticonductorLine)
    q, l, n = Assembly(b), b.length, size(b.resistance, 1)
    names, earth = conductor_names(n), 2n + 1
    for (side, first_) in ((1, 1), (2, n + 1)), k in 1:n

        voltmeter!(q, "voltage$(side)_$(names[k])", first_ + k - 1, earth)
    end
    from = [ammeter!(q, "current1_$(names[k])", k) for k in 1:n]
    to = [ammeter!(q, "current2_$(names[k])", n + k) for k in 1:n]
    conductor_sections!(q, names, from, to, earth, b.sections, b.ends == "coils";
        R = l * b.resistance, L = l * b.inductance, C = l * b.capacitance)
    return q
end
parts(b::MulticonductorLine) = assembly(b).list
couplings(b::MulticonductorLine) = assembly(b).coupled
function measures(b::MulticonductorLine)
    n = size(b.resistance, 1)
    place(k) = collect((k * n + 1):((k + 1) * n))
    return ["voltage1" => (place(0), :v, "Voltages of side 1 against n"),
        "voltage2" => (place(1), :v, "Voltages of side 2 against n"),
        "current1" => (place(2), :i, "Currents into the terminals of side 1"),
        "current2" => (place(3), :i, "Currents into the terminals of side 2")]
end
