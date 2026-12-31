# Amplifiers from controlled sources and ideal diodes.
#
# The output cannot go beyond the rails, because diodes lead the current of the gain stage there.
# And nothing comes from nowhere: a current that leaves the output comes from the rail p, one that
# enters it goes to the rail n. What lies between output and rail is the heat of the output stage.

const SUPPLY = [
    Setting("supply", :choice, "terminals"; options = ["terminals", "fixed"],
        help = "Terminals: the rails p and n are terminals, and the output current comes from " *
               "them. Fixed: the output stays between two voltages from the reference, and " *
               "nobody sees where its current comes from"),
    Setting("highest_output", :number, 12.0; unit = "V", NONNEGATIVE...,
        help = "Upper limit of the output, only for a fixed supply"),
    Setting("lowest_output", :number, -12.0; unit = "V", largest = 0.0,
        help = "Lower limit of the output, only for a fixed supply")]
const INPUT_RESISTANCE = Setting("input_resistance", :number, 1e7; unit = "Ω",
    help = "Resistance between the inputs", POSITIVE...)

"A diode from node a to the upper limit and one from the lower limit to it. p and n are the rails, 0 without."
function limit!(q, b, name, a, p, n)
    if b.supply == "terminals"
        add!(q, Circuits.diode(name * "_high", a, p))
        add!(q, Circuits.diode(name * "_low", n, a))
    else
        add!(q, Circuits.diode(name * "_high", a, 0; vf = b.highest_output))
        add!(q, Circuits.diode(name * "_low", 0, a; vf = -b.lowest_output))
    end
end
"""
An output source, already placed between the rail n and node s, takes its current from n. This puts
right where it comes from. The current from s to x is copied into a small loop with a diode and a
resistor side by side. What leaves the output runs through the ideal diode alone, because there is no
voltage over it. What enters the output runs through the resistor. The part in the diode is then
taken from p and given to n. The loop stands on the reference, so that its diode is judged by its
own current and not by the voltages of the rails.
"""
function from_rails!(q, name, s, x, p, n)
    z, w = node!(q), node!(q)
    add!(q, Circuits.current_to_current(name * "_copy", 0, z, s, x, 1.0))
    add!(q, Circuits.diode(name * "_out", z, w))
    add!(q, Circuits.resistor(name * "_in", 0, z, 1.0))
    add!(q, Circuits.current_to_current(name * "_supply", p, n, w, 0, 1.0))
end

# The gain stage turns the input voltage into a current with this conductance. Resistor and capacitor
# follow from gain and bandwidth. The stage sees copies of the rails, not the rails themselves. Its
# currents are millions of times smaller than that of the output, and a diode is judged against the
# largest current of all that hangs together. So its few microamperes do not appear at the rails.
const STAGE = 1e-3
"A node with the same voltage from the reference as `node`, from which it takes no current."
function copied!(q, name, node)
    m = node!(q)
    add!(q, Circuits.voltage_to_voltage(name, m, 0, node, 0, 1.0))
    return m
end

"""
From the gain stage at node y to the terminal `out`: the limits, a source that copies y, and its
resistance. p and n are the rails, `high` and `low` their copies, all 0 without terminals for them.
"""
function output_stage!(q, b, name, out, y, p, n, high, low)
    own = b.supply == "terminals"
    limit!(q, b, "limit" * name, y, high, low)
    o = ammeter_to!(q, "current" * name, out)
    x = b.output_resistance > 0 ? node!(q) : o
    s = own ? node!(q) : x
    add!(q, Circuits.voltage_to_voltage("output" * name, s, n, y, low, 1.0))
    own && from_rails!(q, "output" * name, s, x, p, n)
    b.output_resistance > 0 &&
        add!(q, Circuits.resistor("behind" * name, x, o, b.output_resistance))
end

"""
An operational amplifier with finite gain and bandwidth, with one output or two opposite ones.
"""
struct OperationalAmplifier <: TerminalBlock
    gain::Float64
    bandwidth::Float64
    input_resistance::Float64
    output_resistance::Float64
    outputs::String
    supply::String
    highest_output::Float64
    lowest_output::Float64
end
function settings(::Type{<:OperationalAmplifier})
    [Setting("gain", :number, 1e5;
         help = "Open-loop gain for slow signals", POSITIVE...);
     Setting("bandwidth", :number, 1e6; unit = "Hz",
         help = "Gain times bandwidth: the frequency at which the open-loop gain has fallen to 1. 0: the gain is the same for all frequencies",
         NONNEGATIVE...);
     INPUT_RESISTANCE;
     Setting("output_resistance", :number, 50.0; unit = "Ω",
         help = "Resistance in series with each output, may be 0", NONNEGATIVE...);
     Setting("outputs", :choice, "one"; options = ["one", "two"],
         help = "One output, or two that move in opposite directions around the voltage of the terminal common");
     SUPPLY]
end
function about(::Type{<:OperationalAmplifier})
    About("Operational amplifier"; group = "Amplifiers",
        help = "Amplifies the voltage between its inputs. Gain and bandwidth are finite, and the output stays between the rails, which it can reach. Offset, slew rate and a limit of the output current are left out. If the supply is an ideal source, mark it as steady.",
        source = "B. Baker, Operational Amplifier Macromodels: A Comparison, Burr-Brown AB-046 (1993): gain stage with resistor, capacitor and clamping diodes, output current from the supplies. Texas Instruments SLYT383: gain-bandwidth product. J. Miller, SLVA417, equation 1: two outputs",
        symbol = "operational_amplifier")
end
function terminals(b::OperationalAmplifier)
    ends = b.outputs == "one" ? ["in_p", "in_n", "out"] :
           ["in_p", "in_n", "out_p", "out_n", "common"]
    return b.supply == "terminals" ? [ends; "p"; "n"] : ends
end
function parts(b::OperationalAmplifier)
    q, two, own = Assembly(b), b.outputs == "two", b.supply == "terminals"
    first_ = two ? 6 : 4                      # the rails come last
    p, n = own ? (first_, first_ + 1) : (0, 0)
    add!(q, Circuits.resistor("input", 1, 2, b.input_resistance))
    high, low = own ? (copied!(q, "copy_p", p), copied!(q, "copy_n", n)) : (0, 0)
    back = two ? copied!(q, "copy_common", 5) : low        # where the stage returns to
    R = b.gain / STAGE
    for (out, name, sign_) in (two ? ((3, "p", 0.5), (4, "n", -0.5)) : ((3, "", 1.0),))
        y = node!(q)
        add!(q, Circuits.voltage_to_current("stage" * name, back, y, 1, 2, sign_ * STAGE))
        if two || !own
            add!(q, Circuits.resistor("gain" * name, y, back, R))
        else                                  # no voltage at the input: midway between the rails
            add!(q, Circuits.resistor("gain_up", y, high, 2R))
            add!(q, Circuits.resistor("gain_down", y, low, 2R))
        end
        b.bandwidth > 0 && add!(q, Circuits.capacitor(
            "pole" * name, y, back, STAGE / (2pi * b.bandwidth)))
        output_stage!(q, b, name, out, y, p, n, high, low)
    end
    return q.list
end
function measures(b::OperationalAmplifier)
    input = "input_voltage" => (1, :v, "Voltage from in_p to in_n")
    b.outputs == "one" &&
        return [
            input, "current" => (at(b, "current"), :i, "Current out of the terminal out")]
    return [input,
        "current_p" => (at(b, "currentp"), :i, "Current out of the terminal out_p"),
        "current_n" => (at(b, "currentn"), :i, "Current out of the terminal out_n")]
end

"""
An amplifier whose output is a current in proportion to the voltage between its inputs.
"""
struct TransconductanceAmplifier <: TerminalBlock
    transconductance::Float64
    input_resistance::Float64
    output_resistance::Float64
    supply::String
    highest_output::Float64
    lowest_output::Float64
end
function settings(::Type{<:TransconductanceAmplifier})
    [Setting("transconductance", :number, 1e-3; unit = "S",
         help = "Current out of the output per voltage from in_p to in_n", POSITIVE...);
     INPUT_RESISTANCE;
     Setting("output_resistance", :number, 1e6; unit = "Ω",
         help = "Resistance from the output to the reference, 0 for none", NONNEGATIVE...);
     SUPPLY]
end
function about(::Type{<:TransconductanceAmplifier})
    About("Transconductance amplifier"; group = "Amplifiers",
        help = "Turns the voltage between its inputs into a current out of its output. The voltage of the output stays between the rails. The current itself has no limit. If the supply is an ideal source, mark it as steady.",
        source = "Texas Instruments, LM13700 Dual Operational Transconductance Amplifiers, data sheet, equation 3: small input voltages",
        symbol = "transconductance_amplifier")
end
function terminals(b::TransconductanceAmplifier)
    return b.supply == "terminals" ? ["in_p", "in_n", "out", "p", "n"] :
           ["in_p", "in_n", "out"]
end
function parts(b::TransconductanceAmplifier)
    q = Assembly(b)
    p, n = b.supply == "terminals" ? (4, 5) : (0, 0)
    add!(q, Circuits.resistor("input", 1, 2, b.input_resistance))
    y = ammeter_to!(q, "current", 3)
    own = b.supply == "terminals"
    s = own ? node!(q) : y
    add!(q, Circuits.voltage_to_current("output", n, s, 1, 2, b.transconductance))
    own && from_rails!(q, "output", s, y, p, n)
    b.output_resistance > 0 &&
        add!(q, Circuits.resistor("beside", y, 0, b.output_resistance))
    limit!(q, b, "limit", y, p, n)
    return q.list
end
function measures(b::TransconductanceAmplifier)
    ["input_voltage" => (1, :v, "Voltage from in_p to in_n"),
        "current" => (2, :i, "Current out of the terminal out")]
end

"""
Two opposite transistors as emitter followers.
"""
struct PushPullOutput <: TerminalBlock
    base_voltage::Float64
    current_gain::Float64
    base_resistance::Float64
end
function settings(::Type{<:PushPullOutput})
    [
        Setting("base_voltage", :number, 0.6; unit = "V",
            help = "Voltage between base and emitter from which a transistor conducts",
            NONNEGATIVE...),
        Setting("current_gain", :number, 100.0;
            help = "Collector current per base current", POSITIVE...),
        Setting("base_resistance", :number, 10.0; unit = "Ω",
            help = "Resistance between the input and both bases, may be 0", NONNEGATIVE...)]
end
function about(::Type{<:PushPullOutput})
    About("Push-pull output"; group = "Amplifiers",
        help = "Two transistors that take turns: one draws the output current from the rail p, the other leads it to the rail n. The output follows the input, less the base voltage. For small inputs neither conducts, which is the crossover distortion of such a stage.",
        source = "S. Palermo, ECEN326 Electronic Circuits, lecture 8: Output Stages and Power Amplifiers, Texas A&M University",
        symbol = "push_pull_output")
end
terminals(::PushPullOutput) = ["in", "out", "p", "n"]
function parts(b::PushPullOutput)
    q = Assembly(b)
    out = ammeter_to!(q, "current", 2)
    base = b.base_resistance > 0 ? node!(q) : 1
    b.base_resistance > 0 &&
        add!(q, Circuits.resistor("base", 1, base, b.base_resistance))
    for (name, rail, up) in (("upper", 3, true), ("lower", 4, false))
        # from base to emitter, or the other way round, and the collector current that follows
        x = node!(q)
        turn(a, c) = up ? (a, c) : (c, a)
        add!(q, Circuits.diode(name * "_base", turn(base, x)...; vf = b.base_voltage))
        add!(q,
            Circuits.current_to_current(
                name * "_collector", turn(rail, out)..., turn(x, out)..., b.current_gain))
        # saturation: a base beyond the rail gives its current to it
        add!(q, Circuits.diode(name * "_saturation", turn(base, rail)...; vf = b.base_voltage))
    end
    return q.list
end
measures(::PushPullOutput) = ["current" => (1, :i, "Current out of the terminal out")]
