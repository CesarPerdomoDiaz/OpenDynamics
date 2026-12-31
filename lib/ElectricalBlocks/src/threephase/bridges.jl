# Bridges with a leg for each phase, valve by valve.
#
# The rails are p and n, the middle of the supply is m. The gates go phase by phase and from the
# upper to the lower valve, as the bridge modulator gives them.

const MOHAN = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics"
const BRIDGE_MEASURES = "The currents count into a, b, c, so an inverter that feeds a load shows them with a minus."

"The meters that all bridges have: voltages of the phases, their currents, and the current from p."
function bridge_meters!(q, phases, p, against)
    voltmeters!(q, "voltage", phases, against)
    return ammeters!(q, "current", phases), ammeter!(q, "supply_current", p)
end
function bridge_measures(against)
    ["voltage" => ([1, 2, 3], :v, "Voltages of the terminals a, b, c against $against"),
        "current" => ([4, 5, 6], :i, INTO),
        "supply_current" => (7, :i, "Current into the terminal p")]
end

"""
Six valves, two in each leg.
"""
struct ThreePhaseBridge <: TerminalBlock
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function ThreePhaseBridge(valve, r, v, more...)
        (check_valve(ThreePhaseBridge, valve, v); new(valve, r, v, more...))
    end
end
settings(::Type{<:ThreePhaseBridge}) = BRIDGE_SETTINGS
function about(::Type{<:ThreePhaseBridge})
    About("Three-phase bridge"; group = "Converters",
        help = "Six valves between the rails p and n: an inverter, or a rectifier that can also give energy back. $BRIDGE_MEASURES If both gates of a leg are on, the supply is shorted.",
        source = "$MOHAN: inverters for three phases", symbol = "three_phase_bridge")
end
terminals(::ThreePhaseBridge) = ["p", "n", "a", "b", "c"]
function inports(::ThreePhaseBridge)
    [gates(6, "Phase by phase, upper valve before lower valve. On above one half")]
end
function parts(b::ThreePhaseBridge)
    q = Assembly(b)
    legs, p = bridge_meters!(q, 3:5, 1, 2)
    for (k, a) in enumerate(legs)
        valve!(q, b, "upper_$(PHASES[k])", p, a, 2k - 1)
        valve!(q, b, "lower_$(PHASES[k])", a, 2, 2k)
    end
    return q.list
end
measures(::ThreePhaseBridge) = bridge_measures("n")

"""
Three legs that can also join their phase to the middle of the supply.
"""
struct ThreeLevelBridge <: TerminalBlock
    kind::String
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function ThreeLevelBridge(kind, valve, r, v, more...)
        check_valve(ThreeLevelBridge, valve, v)
        kind == "valves to the middle" && valve == "GTO" &&
            refuse(ThreeLevelBridge,
                "the valves to the middle need diodes beside them, and a GTO has none.")
        return new(kind, valve, r, v, more...)
    end
end
function settings(::Type{<:ThreeLevelBridge})
    [Setting("kind", :choice, "diodes to the middle";
         options = ["diodes to the middle", "valves to the middle"],
         help = "Diodes: four valves in a row between the rails, each for half the voltage, and two diodes to the middle. Valves: two valves between the rails for the whole voltage, and two others back to back lead to the middle. The gates are the same");
     BRIDGE_SETTINGS]
end
function about(::Type{<:ThreeLevelBridge})
    About("Three-phase bridge with three levels"; group = "Converters",
        help = "Joins each phase to the upper rail p, the middle m or the lower rail n. For p the first two gates of a phase are on, for m the two in the middle, for n the last two. $BRIDGE_MEASURES",
        source = "A. Nabae, I. Takahashi, H. Akagi, A New Neutral-Point-Clamped PWM Inverter, IEEE Transactions on Industry Applications IA-17 (1981) 5: the kind with diodes. With valves: Kirchhoff's laws for the same three levels",
        symbol = "three_level_bridge")
end
terminals(::ThreeLevelBridge) = ["p", "m", "n", "a", "b", "c"]
function inports(::ThreeLevelBridge)
    [gates(12, "Phase by phase, four each, from the upper to the lower rail. On above one half")]
end
function parts(b::ThreeLevelBridge)
    q = Assembly(b)
    legs, p = bridge_meters!(q, 4:6, 1, 2)
    for (k, a) in enumerate(legs)
        name(j) = "valve$(j)_$(PHASES[k])"
        g = 4(k - 1)
        x = node!(q)
        if b.kind == "diodes to the middle"
            y = node!(q)
            valve!(q, b, name(1), p, x, g + 1)
            valve!(q, b, name(2), x, a, g + 2)
            valve!(q, b, name(3), a, y, g + 3)
            valve!(q, b, name(4), y, 3, g + 4)
            diode!(q, b, "upper_clamp_$(PHASES[k])", 2, x)
            diode!(q, b, "lower_clamp_$(PHASES[k])", y, 2)
        else
            valve!(q, b, name(1), p, a, g + 1)
            valve!(q, b, name(4), a, 3, g + 4)
            # from the middle through valve 2 and the diode of valve 3, and the other way round
            valve!(q, b, name(2), 2, x, g + 2)
            valve!(q, b, name(3), a, x, g + 3)
        end
    end
    return q.list
end
measures(::ThreeLevelBridge) = bridge_measures("m")

"""
A rectifier with one switch in each phase, to the middle of its output.
"""
struct ViennaRectifier <: TerminalBlock
    resistance::Float64
    diode_voltage::Float64
    diode_resistance::Float64
end
function settings(::Type{<:ViennaRectifier})
    [Setting("resistance", :number, 0.0; unit = "Ω",
         help = "Resistance of a switch while it conducts, may be 0", NONNEGATIVE...);
     DIODE_SETTINGS]
end
function about(::Type{<:ViennaRectifier})
    About("Vienna rectifier"; group = "Converters",
        help = "Six diodes and one switch in each phase. While the switch is on, the phase is joined to the middle m and the current of its coil grows. When it is off, the coil drives its current through a diode into p or out of n. Power flows only into the output.",
        source = "J. W. Kolar, F. C. Zach, A Novel Three-Phase Utility Interface Minimizing Line Current Harmonics of High-Power Telecommunications Rectifier Modules, INTELEC 1994",
        symbol = "vienna_rectifier")
end
terminals(::ViennaRectifier) = ["p", "m", "n", "a", "b", "c"]
inports(::ViennaRectifier) = [gates(3, "One for each phase. On above one half")]
function parts(b::ViennaRectifier)
    q = Assembly(b)
    legs, p = bridge_meters!(q, 4:6, 1, 2)
    for (k, a) in enumerate(legs)
        add!(q, Circuits.switch("switch_$(PHASES[k])", a, 2; gate = k, r = b.resistance))
        diode!(q, b, "upper_$(PHASES[k])", a, p)
        diode!(q, b, "lower_$(PHASES[k])", 3, a)
    end
    return q.list
end
measures(::ViennaRectifier) = bridge_measures("m")

# ---------------------------------------------------------------- rectifiers

"The resistor and capacitor beside a valve, if it has them."
function snubber!(q, b, name, p, n)
    b.snubber_capacitance > 0 || return
    s = node!(q)
    add!(q, Circuits.resistor(name * "_snubber", p, s, b.snubber_resistance))
    add!(q, Circuits.capacitor(name * "_capacitor", s, n, b.snubber_capacitance))
end
function rectifier_measures()
    ["voltage" => (1, :v, "Voltage from p to n"), "current" => ([2, 3, 4], :i, INTO),
        "output_current" => (5, :i, "Current out of the terminal p")]
end
"Meters, and then `valve!(name, anode, cathode, number of the gate)` for all six."
function rectifier!(valve!, q)
    voltmeter!(q, "voltage", 4, 5)
    legs, p = ammeters!(q, "current", 1:3), ammeter_to!(q, "output_current", 4)
    for (k, a) in enumerate(legs)
        valve!("upper_$(PHASES[k])", a, p, 2k - 1)
        valve!("lower_$(PHASES[k])", 5, a, 2k)
    end
    return q.list
end

"""
Six diodes that turn three phases into a direct voltage.
"""
struct DiodeRectifier <: TerminalBlock
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
end
settings(::Type{<:DiodeRectifier}) = [DIODE_SETTINGS; SNUBBER_SETTINGS]
function about(::Type{<:DiodeRectifier})
    About("Three-phase diode rectifier"; group = "Converters",
        help = "Six diodes from the phases a, b, c to the output p and n. The voltage has six pulses in each period. At voltage sources without any resistance or coil, give the diodes a small resistance.",
        source = "$MOHAN: diode rectifiers for three phases", symbol = "diode_rectifier")
end
terminals(::DiodeRectifier) = ["a", "b", "c", "p", "n"]
function parts(b::DiodeRectifier)
    q = Assembly(b)
    return rectifier!(q) do name, anode, cathode, _
        diode!(q, b, name, anode, cathode)
        snubber!(q, b, name, anode, cathode)
    end
end
measures(::DiodeRectifier) = rectifier_measures()

"""
Six thyristors whose firing angle sets the direct voltage.
"""
struct ThyristorBridge <: TerminalBlock
    resistance::Float64
    forward_voltage::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
end
function settings(::Type{<:ThyristorBridge})
    [Setting("resistance", :number, 0.0; unit = "Ω",
         help = "Resistance of a thyristor while it conducts, may be 0", NONNEGATIVE...);
     Setting("forward_voltage", :number, 0.0; unit = "V",
         help = "Voltage from which a thyristor conducts", NONNEGATIVE...);
     SNUBBER_SETTINGS]
end
function about(::Type{<:ThyristorBridge})
    About("Three-phase thyristor bridge"; group = "Converters",
        help = "Six thyristors from the phases a, b, c to the output p and n. The current flows out of p only. With a firing angle above a quarter turn the voltage is negative, and power goes back into the grid.",
        source = "$MOHAN: thyristor converters for three phases", symbol = "thyristor_bridge")
end
terminals(::ThyristorBridge) = ["a", "b", "c", "p", "n"]
function inports(::ThyristorBridge)
    [gates(6, "Phase by phase, the thyristor at p before the one at n. On above one half")]
end
function parts(b::ThyristorBridge)
    q = Assembly(b)
    return rectifier!(q) do name, anode, cathode, gate
        add!(q, Circuits.thyristor(
            name, anode, cathode; gate, r = b.resistance, vf = b.forward_voltage))
        snubber!(q, b, name, anode, cathode)
    end
end
measures(::ThyristorBridge) = rectifier_measures()
