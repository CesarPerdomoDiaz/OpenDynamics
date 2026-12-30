# Lines and cables from equal sections. Each section has the resistance and inductance of its
# length in series and its capacitance across.

const LINE_ENDS = Setting("ends", :choice, "capacitors"; options = ["capacitors", "coils"],
    help = "What stands at both ends. Capacitors: a switch may open there, but a voltage " *
           "source needs a resistance or a coil in between. Coils: a voltage source may be " *
           "joined directly, but a switch there cannot interrupt the current")
function line_settings(resistance, inductance, capacitance)
    return [
        Setting("length", :number, 1000.0; unit = "m", help = "Length", POSITIVE...),
        Setting("sections", :whole, 5;
            help = "Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing",
            smallest = 1, largest = 200),
        LINE_ENDS,
        Setting("resistance", :number, resistance; unit = "Ω/m",
            help = "Resistance per metre, may be 0", NONNEGATIVE...),
        Setting("inductance", :number, inductance; unit = "H/m",
            help = "Inductance per metre", POSITIVE...),
        Setting("capacitance", :number, capacitance; unit = "F/m",
            help = "Capacitance per metre to the terminal n", POSITIVE...)]
end

"""
Sections of one or two equal conductors from the nodes `from` to the nodes `to`, with the return
at node `n`. `M` and `Cm` act between the conductors, all values are for the whole length.
"""
function sections!(q, b, from, to, n; R, L, C, G = 0.0, M = 0.0, Cm = 0.0)
    count, coils = b.sections, b.ends == "coils"
    # Stations are the places with a capacitor. With coils at the ends the first and the last
    # piece between them are half as long, else the first and the last capacitor are half as big.
    function across!(nodes, k, part)
        for (i, a) in enumerate(nodes)
            add!(q, Circuits.capacitor("capacitor$(i)_$k", a, n, part * C))
            G > 0 && add!(q, Circuits.resistor("leakage$(i)_$k", a, n, 1 / (part * G)))
        end
        Cm > 0 && add!(q, Circuits.capacitor("between_$k", nodes..., part * Cm))
    end
    function along!(nodes, ends, k, part)
        own = Int[]
        reached = map(enumerate(nodes)) do (i, a)
            m = impedance!(q, "coil$(i)_$k", a, part * R, part * L; to = ends[i])
            push!(own, length(q.list))
            return m
        end
        M > 0 && push!(q.coupled, (own[1], own[2]) => part * M)
        return reached
    end
    inside = zeros(Int, length(from))
    here = from
    for k in 1:(coils ? count + 1 : count)
        last_ = k == (coils ? count + 1 : count)
        coils || across!(here, k, (k == 1 ? 0.5 : 1.0) / count)
        here = along!(
            here, last_ ? to : inside, k, (coils && (k == 1 || last_) ? 0.5 : 1.0) / count)
        coils && !last_ && across!(here, k, 1 / count)
    end
    coils || across!(to, count + 1, 0.5 / count)
    return nothing
end

"""
A line or cable for one phase, or for direct current, from equal sections.
"""
struct SectionedLine <: TerminalBlock
    length::Float64
    sections::Int
    ends::String
    resistance::Float64
    inductance::Float64
    capacitance::Float64
    conductance::Float64
end
function settings(::Type{<:SectionedLine})
    [line_settings(1e-4, 5e-7, 1e-10);
     Setting("conductance", :number, 0.0; unit = "S/m",
         help = "Leakage per metre to the terminal n, may be 0", NONNEGATIVE...)]
end
function about(::Type{<:SectionedLine})
    About("Line or cable"; group = "Lines",
        help = "A line for one phase, or a cable for direct current, from a to b with the return n. Resistance and inductance are those of both conductors together. It is made of sections and good for frequencies at which a section is much shorter than a wave.",
        source = "J. J. Grainger, W. D. Stevenson, Power System Analysis: equivalent circuit of a transmission line",
        symbol = "line")
end
terminals(::SectionedLine) = ["a", "b", "n"]
function assembly(b::SectionedLine)
    q, l = Assembly(b), b.length
    voltmeter!(q, "voltage_a", 1, 3)
    voltmeter!(q, "voltage_b", 2, 3)
    from, to = ammeter!(q, "current_a", 1), ammeter_to!(q, "current_b", 2)
    sections!(q, b, [from], [to], 3; R = l * b.resistance, L = l * b.inductance,
        C = l * b.capacitance, G = l * b.conductance)
    return q
end
parts(b::SectionedLine) = assembly(b).list
function measures(::SectionedLine)
    ["voltage_a" => (1, :v, "Voltage from a to n"),
        "voltage_b" => (2, :v, "Voltage from b to n"),
        "current_a" => (3, :i, "Current into the line at a"),
        "current_b" => (4, :i, "Current out of the line at b")]
end

"""
Two equal lines beside each other that act on each other through their fields.
"""
struct CoupledLinePair <: TerminalBlock
    length::Float64
    sections::Int
    ends::String
    resistance::Float64
    inductance::Float64
    capacitance::Float64
    mutual_inductance::Float64
    mutual_capacitance::Float64
    function CoupledLinePair(length, sections, ends, R, L, C, M, Cm)
        M < L ||
            refuse(CoupledLinePair, "\"mutual_inductance\" has to be below \"inductance\".")
        return new(length, sections, ends, R, L, C, M, Cm)
    end
end
function settings(::Type{<:CoupledLinePair})
    [line_settings(1e-4, 1e-6, 1e-11);
     Setting("mutual_inductance", :number, 4e-7; unit = "H/m",
         help = "Mutual inductance of the two conductors per metre", NONNEGATIVE...);
     Setting("mutual_capacitance", :number, 2e-12; unit = "F/m",
         help = "Capacitance between the two conductors per metre", NONNEGATIVE...)]
end
function about(::Type{<:CoupledLinePair})
    About("Pair of coupled lines"; group = "Lines",
        help = "Two equal conductors with a common return n. The first leads from a1 to b1, the second from a2 to b2. A current or voltage of one acts on the other. It is made of sections and good for frequencies at which a section is much shorter than a wave.",
        source = "C. R. Paul, Analysis of Multiconductor Transmission Lines",
        symbol = "coupled_lines")
end
terminals(::CoupledLinePair) = ["a1", "b1", "a2", "b2", "n"]
function assembly(b::CoupledLinePair)
    q, l = Assembly(b), b.length
    for (k, name) in enumerate(("a1", "b1", "a2", "b2"))
        voltmeter!(q, "voltage_" * name, k, 5)
    end
    from1, to1 = ammeter!(q, "current_a1", 1), ammeter_to!(q, "current_b1", 2)
    from2, to2 = ammeter!(q, "current_a2", 3), ammeter_to!(q, "current_b2", 4)
    sections!(q, b, [from1, from2], [to1, to2], 5; R = l * b.resistance,
        L = l * b.inductance, C = l * b.capacitance, M = l * b.mutual_inductance,
        Cm = l * b.mutual_capacitance)
    return q
end
parts(b::CoupledLinePair) = assembly(b).list
couplings(b::CoupledLinePair) = assembly(b).coupled
function measures(::CoupledLinePair)
    [["voltage_" * q => (k, :v, "Voltage from $q to n")
      for (k, q) in enumerate(("a1", "b1", "a2", "b2"))];
     ["current_" * q => (k + 4, :i,
          "Current $(q[1] == 'a' ? "into" : "out of") the line at $q")
      for (k, q) in enumerate(("a1", "b1", "a2", "b2"))]]
end
