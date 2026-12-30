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
    phases!(q, "wire", ammeters!(q, "current", 1:3), 4:6, b.resistance, b.inductance,
        b.zero_resistance, b.zero_inductance)
    return q
end
parts(b::ThreePhaseImpedance) = assembly(b).list
couplings(b::ThreePhaseImpedance) = assembly(b).coupled
function measures(::ThreePhaseImpedance)
    ["voltage" => ([1, 2, 3], :v, ACROSS), "current" => ([4, 5, 6], :i, THROUGH)]
end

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
    [Setting("length", :number, 10e3; unit = "m", help = "Length", POSITIVE...);
     Setting("sections", :whole, 3;
         help = "Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing",
         smallest = 1, largest = 100);
     Setting("ends", :choice, "capacitors"; options = ["capacitors", "coils"],
         help = "What stands at both ends. Capacitors: a switch may open there, but a voltage source needs a resistance or a coil in between. Coils: a voltage source may be joined directly, but a switch there cannot interrupt the current");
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
    q, coils, count = Assembly(b), b.ends == "coils", b.sections
    voltmeters!(q, "voltage1", 1:3, 7)
    voltmeters!(q, "voltage2", 4:6, 7)
    here, last_ = ammeters!(q, "current1", 1:3), ammeters!(q, "current2", 4:6)
    # A phase has C0 to earth and (C1 - C0)/3 to each of the others.
    function across!(k, nodes, part)
        C = part * b.length
        for (p, a) in zip(PHASES, nodes)
            add!(q, Circuits.capacitor("earth_$(k)_$p", a, 7, C * b.zero_capacitance))
        end
        b.capacitance > b.zero_capacitance || return
        for (p, i, j) in (("ab", 1, 2), ("bc", 2, 3), ("ca", 3, 1))
            add!(q,
                Circuits.capacitor("between_$(k)_$p", nodes[i], nodes[j],
                    C * (b.capacitance - b.zero_capacitance) / 3))
        end
    end
    # With coils at the ends the first and the last coil are half as long, else the first and the
    # last capacitor are half as big.
    pieces = coils ? count + 1 : count
    coils || across!(1, here, 0.5 / count)
    for k in 1:pieces
        next = k == pieces ? last_ : [node!(q) for _ in 1:3]
        l = b.length * (coils && k in (1, pieces) ? 0.5 : 1.0) / count
        phases!(q, "section$k", here, next, l * b.resistance, l * b.inductance,
            l * b.zero_resistance, l * b.zero_inductance)
        here = next
        coils ? k < pieces && across!(k, here, 1 / count) :
        across!(k + 1, here, (k == pieces ? 0.5 : 1.0) / count)
    end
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
