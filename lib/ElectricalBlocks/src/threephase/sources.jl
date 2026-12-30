# Sources whose waveforms are inputs, and the meter.

"""
Three voltages behind an impedance, joined in a star.
"""
struct ThreePhaseVoltageSource <: TerminalBlock
    resistance::Float64
    inductance::Float64
end
function settings(::Type{<:ThreePhaseVoltageSource})
    [
        Setting("resistance", :number, 0.1; unit = "Ω",
            help = "Resistance in each phase, may be 0", NONNEGATIVE...),
        Setting("inductance", :number, 1e-3; unit = "H",
            help = "Inductance in each phase, may be 0", NONNEGATIVE...)]
end
function about(::Type{<:ThreePhaseVoltageSource})
    About("Three-phase voltage source"; group = "Sources",
        help = "Three voltages against the neutral n, each behind a resistance and an inductance. Any waveform can be given, also an unbalanced one. For a grid with other values for a fault to earth, set both to 0 and put a three-phase impedance in front.",
        source = "$GRAINGER: a voltage behind an impedance", symbol = "three_phase_voltage")
end
terminals(::ThreePhaseVoltageSource) = ["a", "b", "c", "n"]
function inports(::ThreePhaseVoltageSource)
    [Port("voltage"; size = (3,), unit = "V",
        help = "Voltages of the phases a, b, c against n, before the impedance")]
end
function parts(b::ThreePhaseVoltageSource)
    q = Assembly(b)
    voltmeters!(q, "voltage", 1:3, 4)
    for (k, m) in enumerate(ammeters!(q, "current", 1:3))
        x = impedance!(q, "inside_$(PHASES[k])", m, b.resistance, b.inductance)
        add!(q, Circuits.source("source_$(PHASES[k])", x, 4; input = k))
    end
    return q.list
end
function measures(::ThreePhaseVoltageSource)
    ["voltage" => ([1, 2, 3], :v, TO_NEUTRAL), "current" => ([4, 5, 6], :i, INTO)]
end

"""
Three currents, joined in a star.
"""
struct ThreePhaseCurrentSource <: TerminalBlock
    resistance::Float64
end
function settings(::Type{<:ThreePhaseCurrentSource})
    [Setting("resistance", :number, 0.0; unit = "Ω",
        help = "Resistor from each phase to n beside the source, 0 for none. It gives the current another path where a coil or a valve could block it",
        NONNEGATIVE...)]
end
function about(::Type{<:ThreePhaseCurrentSource})
    About("Three-phase current source"; group = "Sources",
        help = "Three currents that flow into the terminals a, b, c and out of n, whatever the voltages. The currents of a machine or a load that is a signal block fit without a change of sign. For currents that feed the network, give them a minus.",
        source = "Kirchhoff's current law", symbol = "three_phase_current")
end
terminals(::ThreePhaseCurrentSource) = ["a", "b", "c", "n"]
function inports(::ThreePhaseCurrentSource)
    [Port("current"; size = (3,), unit = "A",
        help = "Currents into the terminals a, b, c, through the source to n")]
end
function parts(b::ThreePhaseCurrentSource)
    q = Assembly(b)
    voltmeters!(q, "voltage", 1:3, 4)
    for (k, m) in enumerate(ammeters!(q, "current", 1:3))
        add!(q, Circuits.currentsource("source_$(PHASES[k])", m, 4; input = k))
        b.resistance > 0 &&
            add!(q, Circuits.resistor("beside_$(PHASES[k])", m, 4, b.resistance))
    end
    return q.list
end
function measures(::ThreePhaseCurrentSource)
    ["voltage" => ([1, 2, 3], :v, TO_NEUTRAL),
        "current" => ([4, 5, 6], :i, "$INTO, with those of the resistors")]
end

"""
Measures currents and voltages where it is put into the three wires.
"""
struct ThreePhaseMeter <: TerminalBlock
    neutral::Bool
end
function settings(::Type{<:ThreePhaseMeter})
    [Setting("neutral", :flag, true;
        help = "Gives the meter a terminal n, against which it measures the voltages of the phases. Without it, only the voltages between the phases are measured")]
end
function about(::Type{<:ThreePhaseMeter})
    About("Three-phase meter"; group = "Measurements",
        help = "Put into the wires, it measures the currents from side 1 to side 2, the voltages against n and those between the phases. It takes no power and changes nothing. With the block \"Power over a period\" or \"Power of the instant\" it becomes a power meter; the power from side 1 to side 2 is positive.",
        source = "Definition: a current meter without voltage and voltage meters without current",
        symbol = "three_phase_meter")
end
terminals(b::ThreePhaseMeter) = b.neutral ? [SIDES; "n"] : SIDES
function parts(b::ThreePhaseMeter)
    q = Assembly(b)
    for k in 1:3
        add!(q, Circuits.transformer("current_$(PHASES[k])", k, k + 3, k, k, 1.0))
    end
    voltmeters!(q, "line_voltage", (1, 2, 3), (2, 3, 1))
    b.neutral && voltmeters!(q, "voltage", 1:3, 7)
    return q.list
end
function measures(b::ThreePhaseMeter)
    list = ["current" => ([1, 2, 3], :i, THROUGH),
        "line_voltage" => (
            [4, 5, 6], :v, "Voltages between the phases: a to b, b to c, c to a")]
    b.neutral && push!(list, "voltage" =>
        ([7, 8, 9], :v, "Voltages of the phases a, b, c against n"))
    return list
end
