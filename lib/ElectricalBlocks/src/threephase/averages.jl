# Converters without pulses: what their voltages and currents are on average over a pulse.
#
# Their behaviours have no states. They still say so in `derivatives!` and are written into the
# circuit that calls them (`@inline`), because Julia 1.10 needs memory for such a call otherwise.

"""
What a bridge does on average: voltages of its legs from the references, and the current that it
takes from its supply.
"""
struct AveragedLegs <: SignalBlock end
function about(::Type{AveragedLegs})
    About("Averaged legs"; group = "Converters",
        help = "The voltages of three legs and their current from the supply, without pulses.",
        source = "$MOHAN: average model of a leg", symbol = "averaged_converter")
end
function inports(::AveragedLegs)
    [
        Port("reference"; size = (3,),
            help = "Voltage of each phase to the middle of the supply, 1 for half the supply. Beyond -1 and 1 a leg stays at its rail"),
        Port("supply_voltage"; unit = "V", help = "Voltage from p to n"),
        Port("inner_current"; size = (3,), unit = "A", help = "Currents into the legs")]
end
function outports(::AveragedLegs)
    [
        Port("leg_voltage"; size = (3,), unit = "V",
            help = "Voltages of the legs against n, before coils and resistances"),
        Port("leg_supply_current"; unit = "A",
            help = "Current that the legs take from p to n, without the capacitor")]
end
"The part of a period in which a leg is at the upper rail."
share(r) = (1 + clamp(r, -one(r), one(r))) / 2
derivatives!(dx, ::AveragedLegs, x, z, u, t) = nothing
@inline function outputs!(y, ::AveragedLegs, x, z, u, t)
    total = zero(eltype(u[3]))
    for k in 1:3
        y[1][k] = share(u[1][k]) * u[2][]
        total -= share(u[1][k]) * u[3][k]
    end
    y[2][] = total
    return nothing
end
# The solver stops where a leg reaches its rail, because there the curve has a corner.
condition_count(::AveragedLegs) = 3
@inline function conditions!(on, ::AveragedLegs, x, z, u, t)
    for k in 1:3
        on[k] = abs(u[1][k]) > 1
    end
    return nothing
end

"""
A bridge described by averages, with the coils of its phases and the capacitor of its supply.
"""
struct AveragedConverter <: TerminalBlock
    inductance::Float64
    resistance::Float64
    capacitance::Float64
    start_voltage::Float64
end
function settings(::Type{<:AveragedConverter})
    [
        Setting("inductance", :number, 1e-3; unit = "H",
            help = "Coil in each phase. 0 leaves it out; then the circuit needs a coil there, so that the current cannot jump",
            NONNEGATIVE...),
        Setting("resistance", :number, 0.01; unit = "Ω",
            help = "Resistance in each phase: of the coil and of the valve that conducts, may be 0",
            NONNEGATIVE...),
        Setting("capacitance", :number, 1e-3; unit = "F",
            help = "Capacitor from p to n. 0 leaves it out; then the circuit needs a capacitor or a voltage source there",
            NONNEGATIVE...),
        Setting("start_voltage", :number, 0.0; unit = "V",
            help = "Voltage of that capacitor at the start")]
end
function about(::Type{<:AveragedConverter})
    About("Averaged three-phase converter"; group = "Converters",
        help = "A bridge without its pulses: each leg gives the voltage that its pulses have on average. Power flows in both directions, and what goes in on one side comes out on the other, less the heat in the resistances. It is good for changes much slower than the pulses. It does not show the diodes of a bridge whose gates are all off.",
        source = "$MOHAN: average model of a leg", symbol = "averaged_converter")
end
terminals(::AveragedConverter) = ["p", "n", "a", "b", "c"]
inports(::AveragedConverter) = inports(AveragedLegs())[1:1]
behaviour(::AveragedConverter) = AveragedLegs()
function parts(b::AveragedConverter)
    q = Assembly(b)
    # the three references come first, so the outputs of the behaviour are 4 to 7
    legs, p = bridge_meters!(q, 3:5, 1, 2)
    voltmeter!(q, "supply", p, 2)
    add!(q, Circuits.currentsource("legs", p, 2; input = 7))
    b.capacitance > 0 &&
        add!(q, Circuits.capacitor("capacitor", p, 2, b.capacitance; x0 = b.start_voltage))
    for (k, a) in enumerate(legs)
        x = impedance!(q, "coil_$(PHASES[k])", a, b.resistance, b.inductance)
        add!(q, Circuits.source("leg_$(PHASES[k])", x, 2; input = 3 + k))
    end
    return q.list
end
function measures(::AveragedConverter)
    list = bridge_measures("n")
    # what the legs see: the same currents, and the voltage behind the meter at p
    return [list; "inner_current" => ([4, 5, 6], :i, INTO);
            "supply_voltage" => (8, :v, "Voltage from p to n")]
end

"""
What a rectifier with six valves does on average, from its alternating voltages and its direct
current.
"""
struct RectifierAverages <: SignalBlock
    valves::String
    commutation_inductance::Float64
    frequency::Float64
end
const RECTIFIER_VALUES = [
    Setting("valves", :choice, "thyristors"; options = ["thyristors", "diodes"],
        help = "Thyristors have a firing angle as input. Diodes are thyristors with the angle zero"),
    Setting("commutation_inductance", :number, 1e-3; unit = "H",
        help = "Inductance of each phase in front of the valves, may be 0. It delays the change from one valve to the next, which costs voltage. It is part of this block, so do not put it into the circuit again",
        NONNEGATIVE...),
    Setting("frequency", :number, 50.0; unit = "Hz", help = "Frequency of the grid",
        POSITIVE...)]
settings(::Type{<:RectifierAverages}) = RECTIFIER_VALUES
const RECTIFIER_SOURCE = "Article \"HVDC converter\" of Wikipedia (CC BY-SA 4.0) for the mean voltage with overlap. The alternating current is the fundamental of blocks of a third of a period, 2√3/π times the direct current, and lags so far that both sides have the same power"
function about(::Type{<:RectifierAverages})
    About("Averages of a rectifier"; group = "Converters",
        help = "Direct voltage and alternating currents of a bridge with six thyristors or diodes, without ripple and harmonics.",
        source = RECTIFIER_SOURCE, symbol = "averaged_rectifier")
end
function inports(b::RectifierAverages)
    list = [
        Port("line_voltage"; size = (3,), unit = "V",
            help = "Voltages between the phases: a to b, b to c, c to a"),
        Port("output_current"; unit = "A", help = "Direct current, out of p")]
    b.valves == "thyristors" &&
        pushfirst!(list,
            Port("firing"; unit = "rad",
                help = "Firing angle, 0 to π. It counts from the moment at which a diode would take over"))
    return list
end
function outports(::RectifierAverages)
    [Port("inner_voltage"; unit = "V", help = "Mean direct voltage behind the overlap"),
        Port("valve_current"; size = (2,), unit = "A",
            help = "Currents of the phases a and b into the valves. That of c is the rest"),
        Port("power_factor"; help = "Cosine of the angle by which the current lags the voltage")]
end
"Largest direct voltage, cosine of the lag, and the vector of the voltage."
@inline function rectified(b::RectifierAverages, u)
    thyristors = b.valves == "thyristors"
    v, i = u[1 + thyristors], u[2 + thyristors][]
    # phases against their mean value, from the voltages between them
    alpha, beta, _ = clarke((v[1] - v[3]) / 3, (v[2] - v[1]) / 3, (v[3] - v[2]) / 3)
    size_ = hypot(alpha, beta)
    top = 3ROOT3 / pi * size_
    overlap = 6b.frequency * b.commutation_inductance * i
    limit = thyristors ? cos(clamp(u[1][], zero(size_), oftype(size_, pi))) : one(size_)
    # Beyond minus one the current would not leave its valve in time.
    lag = top > 0 ? max(limit - overlap / top, -one(size_)) : zero(size_)
    return top, lag, alpha, beta, size_, i
end
derivatives!(dx, ::RectifierAverages, x, z, u, t) = nothing
@inline function outputs!(y, b::RectifierAverages, x, z, u, t)
    top, c, alpha, beta, size_, i = rectified(b, u)
    y[1][] = top * c
    y[3][] = c
    amplitude = size_ > 0 ? 2ROOT3 / pi * i / size_ : zero(size_)
    s = sqrt(max(1 - c^2, zero(c)))
    ia, ib, _ = unclarke(
        amplitude * (c * alpha + s * beta), amplitude * (c * beta - s * alpha))
    y[2][1], y[2][2] = ia, ib
    return nothing
end

"""
A rectifier with six valves described by averages.
"""
struct AveragedRectifier <: TerminalBlock
    valves::String
    commutation_inductance::Float64
    frequency::Float64
    resistance::Float64
    forward_voltage::Float64
    output_inductance::Float64
    filter_capacitance::Float64
end
function settings(::Type{<:AveragedRectifier})
    [RECTIFIER_VALUES;
     Setting("resistance", :number, 0.01; unit = "Ω",
         help = "Resistance of a valve while it conducts, may be 0. The direct current passes two of them",
         NONNEGATIVE...);
     Setting("forward_voltage", :number, 0.0; unit = "V",
         help = "Voltage from which a valve conducts", NONNEGATIVE...);
     Setting("output_inductance", :number, 1e-3; unit = "H",
         help = "Coil at the output p. 0 leaves it out; then the circuit needs a coil there, so that the current cannot jump",
         NONNEGATIVE...);
     Setting("filter_capacitance", :number, 1e-5; unit = "F",
         help = "Capacitor between each two phases, which carries what the averages leave out. 0 leaves it out; then the circuit needs capacitors or voltage sources without impedance there",
         NONNEGATIVE...)]
end
function about(::Type{<:AveragedRectifier})
    About("Averaged three-phase rectifier"; group = "Converters",
        help = "A bridge with six thyristors or diodes without ripple and harmonics. The direct voltage is the mean value with overlap, and the alternating currents are sines. It is good for changes much slower than a period, for a current that has no gaps, and for an overlap below a sixth of a period. Both sides are joined only by their power, so the direct side needs a point at the reference of its own.",
        source = RECTIFIER_SOURCE, symbol = "averaged_rectifier")
end
terminals(::AveragedRectifier) = ["a", "b", "c", "p", "n"]
function inports(b::AveragedRectifier)
    return b.valves == "thyristors" ? inports(behaviour(b))[1:1] : Port[]
end
function behaviour(b::AveragedRectifier)
    RectifierAverages(b.valves, b.commutation_inductance, b.frequency)
end
function parts(b::AveragedRectifier)
    q, before = Assembly(b), b.valves == "thyristors" ? 1 : 0
    voltmeter!(q, "voltage", 4, 5)
    legs, p = ammeters!(q, "current", 1:3), ammeter_to!(q, "output_current", 4)
    voltmeters!(q, "line_voltage", legs, legs[[2, 3, 1]])
    for k in 1:2
        add!(q, Circuits.currentsource("valves_$(PHASES[k])", legs[k], legs[3];
            input = before + 1 + k))
    end
    for (name, i, j) in (("ab", 1, 2), ("bc", 2, 3), ("ca", 3, 1))
        b.filter_capacitance > 0 &&
            add!(q, Circuits.capacitor("filter_$name", legs[i], legs[j], b.filter_capacitance))
    end
    x, y = node!(q), node!(q)
    add!(q, Circuits.source("inner_voltage", x, 5; input = before + 1))
    # the current flows out of p only
    add!(q, Circuits.diode("valves", x, y; r = 2b.resistance, vf = 2b.forward_voltage))
    if b.output_inductance > 0
        add!(q, Circuits.inductor("coil", y, p, b.output_inductance))
    else
        add!(q, Circuits.transformer("joint", y, p, y, y, 1.0))
    end
    return q.list
end
function measures(::AveragedRectifier)
    [rectifier_measures();
     "line_voltage" => ([6, 7, 8], :v,
         "Voltages between the phases: a to b, b to c, c to a")]
end
