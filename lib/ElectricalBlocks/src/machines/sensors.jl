# Sensors for the angle of a shaft, and what turns their signals back into angle and speed.
#
# Encoder and Hall sensors have outputs that jump. Each jump is an event at the exact angle, and
# what the outputs show is a state. The decoders look at levels, as a counter in a controller does:
# they count what they see, note the time, and know nothing of the shaft. As in switching.jl, each
# position has a condition of its own, so that a second change at the same instant is seen.

const LONGEST_STEP = Setting("largest_step", :number, 0.0; unit = "s", NONNEGATIVE...,
    help = "Longest step of the solver, 0 for no limit. A shaft that turns back within one step can cross an edge twice, which a long step does not see")
limit_of(b) = b.largest_step > 0 ? b.largest_step : Inf
const TURNS_ON = Port("angle"; unit = "rad", help = "Angle of the shaft")

# ---------------------------------------------------------------- encoder

"Two pulse trains a quarter of a line apart, and one pulse in each turn."
struct IncrementalEncoder <: DueBlock
    lines::Int
    offset::Float64
    largest_step::Float64
end
function settings(::Type{<:IncrementalEncoder})
    [
        Setting("lines", :whole, 1024; smallest = 1.0, largest = 1e6,
            help = "Pulses of each channel in one turn. Counting all edges gives four times as many steps"),
        Setting("offset", :number, 0.0; unit = "rad",
            help = "Angle of the shaft at which the index pulse begins"),
        LONGEST_STEP]
end
const QUAD_TIMER = "Freescale Semiconductor, Encoder Position and Speed Sensing Utilizing the Quad Timer on the MC56F827xx DSCs, application note AN4813, 2013"
function about(::Type{<:IncrementalEncoder})
    About("Incremental encoder"; group = "Machine measurements",
        help = "Two channels, a and b, with a number of pulses in each turn. When the shaft turns forward, a leads b by a quarter of a pulse. The index is on for one quarter of a pulse in each turn.",
        source = "Signals of both channels: $QUAD_TIMER", symbol = "encoder")
end
inports(::IncrementalEncoder) = [TURNS_ON]
function outports(::IncrementalEncoder)
    [Port("a"; help = "Channel a, 1 or 0"), Port("b"; help = "Channel b, 1 or 0"),
        Port("index"; help = "1 for one quarter of a pulse in each turn")]
end
# The first state is the number of the present quarter of a line, counted over all turns.
quarter(b::IncrementalEncoder, u) = floor((u[1][] - b.offset) * 2b.lines / pi)
initial_continuous(::IncrementalEncoder) = [0.0, 1.0]
start!(x, z, b::IncrementalEncoder, u, t) = (x[1] = quarter(b, u); nothing)
function outputs!(y, b::IncrementalEncoder, x, z, u, t)
    n = tally(x[1])
    y[1][] = mod(n, 4) in (0, 1)
    y[2][] = mod(n, 4) in (1, 2)
    y[3][] = mod(n, 4b.lines) == 0
    return nothing
end
is_due(b::IncrementalEncoder, x, z, u, t) = quarter(b, u) != tally(x[1])
handle!(x, b::IncrementalEncoder, z, u, t) = (x[1] = quarter(b, u); nothing)
largest_step(b::IncrementalEncoder) = limit_of(b)

"""
Counts the edges of an encoder and gives angle and speed. The count changes at once, the speed is
calculated at regular samples.
"""
struct QuadratureDecoder <: SignalBlock
    lines::Int
    offset::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:QuadratureDecoder})
    [
        Setting("lines", :whole, 1024; smallest = 1.0, largest = 1e6,
            help = "Pulses of each channel in one turn"),
        Setting(
            "offset", :number, 0.0; unit = "rad", help = "Angle at which the index begins"),
        Setting("sampling_frequency", :number, 10e3; unit = "Hz", smallest = 1e-3,
            largest = 1e9, help = "How often per second the speed is calculated")]
end
function about(::Type{<:QuadratureDecoder})
    About("Quadrature decoder"; group = "Machine measurements",
        help = "Counts all four edges of each pulse of an incremental encoder, up or down. The angle counts from where the shaft stood at the start until the index comes, and is right from then on. The speed is the way between the last edges of two samples by the exact time between them, so it is good at high and at low speed.",
        source = "Edges by the time between them: $QUAD_TIMER. Counting of all edges: D. Collins, How are encoders used for speed measurement?, motioncontroltips.com",
        symbol = "decoder")
end
function inports(::QuadratureDecoder)
    [Port("a"; help = "Channel a"), Port("b"; help = "Channel b"),
        Port("index"; help = "Index pulse. Always 0 if there is none")]
end
function outports(::QuadratureDecoder)
    [
        Port("angle"; unit = "rad",
            help = "The middle of the present step, so the error is at most half a step"),
        Port("speed"; unit = "rad/s", help = "Speed. Between two samples it stays"),
        Port("found"; help = "1 once the index has been seen"),
        Port("lost"; help = "How often both channels changed at once, so that the direction is unknown")]
end
feedthrough(::QuadratureDecoder) = fill(false, 3)

# States: count, levels of the channels as one number (-1 before the first look), level of the
# index, whether it has been found, edges that could not be read; angle and time of the last edge,
# the same as they were at the last sample, the speed, the number of the next sample, and whether
# there has been an edge.
const COUNT, LEVELS, INDEX, FOUND, LOST, EDGE, WHEN, EDGE_BEFORE, WHEN_BEFORE, RATE, NEXT,
BEGUN = 1:12
initial_continuous(::QuadratureDecoder) = [0.0, -1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
initial_discrete(::QuadratureDecoder) = [0.0]
function start!(x, z, b::QuadratureDecoder, u, t)
    x[WHEN] = x[WHEN_BEFORE] = z[1] = t
    x[NEXT] = floor(t * b.sampling_frequency * (1 + eps())) + 1
    return nothing
end
counted(b::QuadratureDecoder) = pi / 2b.lines            # the angle of one step
"The place of both levels in the order in which they follow when the shaft turns forward."
levels(u) = u[1][] > 0.5 ? (u[2][] > 0.5 ? 1 : 0) : (u[2][] > 0.5 ? 2 : 3)
due(b::QuadratureDecoder, x) = round(x[NEXT]) / b.sampling_frequency
function outputs!(y, b::QuadratureDecoder, x, z, u, t)
    y[1][] = b.offset + (tally(x[COUNT]) + 0.5) * counted(b)
    y[2][] = x[RATE]
    y[3][] = tally(x[FOUND])
    y[4][] = tally(x[LOST])
    return nothing
end
condition_count(::QuadratureDecoder) = 11
function conditions!(on, b::QuadratureDecoder, x, z, u, t)
    place, index = tally(x[LEVELS]), tally(x[INDEX])
    changed = t > z[1] && (levels(u) != place || (u[3][] > 0.5) != (index == 1))
    for k in 1:10
        on[k] = changed && k == 2(place + 1) + index + 1
    end
    on[11] = t >= due(b, x)
    return nothing
end
next_edge(b::QuadratureDecoder, x, z, u, t) = max(due(b, x), t)
function event!(x, b::QuadratureDecoder, k, on, z, u, t)
    look!(x, b, u, t)
    # Edges at the instant of a sample still belong to it.
    while t >= due(b, x)
        way, time = x[EDGE] - x[EDGE_BEFORE], x[WHEN] - x[WHEN_BEFORE]
        if time > 0
            x[RATE] = way / time
            x[EDGE_BEFORE], x[WHEN_BEFORE] = x[EDGE], x[WHEN]
        elseif due(b, x) > x[WHEN]
            # no edge: the shaft cannot be faster than one step since the last one
            most = counted(b) / (due(b, x) - x[WHEN])
            x[RATE] = clamp(x[RATE], -most, most)
        end
        x[NEXT] = round(x[NEXT]) + 1
    end
    return nothing
end
"Read the levels, count, and note angle and time of the edge."
function look!(x, b::QuadratureDecoder, u, t)
    now, before, step = levels(u), tally(x[LEVELS]), counted(b)
    if before < 0
        x[COUNT] = now                                # any count that fits to the levels
    elseif now != before
        way = mod(now - before + 1, 4) - 1            # 1 forward, -1 backward, 2 unknown
        if way == 2
            x[LOST] = round(x[LOST]) + 1
        else
            # the edge lies between the old and the new step
            x[EDGE] = (round(x[COUNT]) + (1 + way) / 2) * step
            x[WHEN] = t
            x[COUNT] = round(x[COUNT]) + way
            if tally(x[BEGUN]) == 0
                # where the shaft stood before is not known, so one edge gives no speed yet
                x[EDGE_BEFORE], x[WHEN_BEFORE], x[BEGUN] = x[EDGE], t, 1
            end
        end
    end
    x[LEVELS] = now
    index = u[3][] > 0.5
    if index && tally(x[INDEX]) == 0
        # The index stands at a whole number of turns. The nearest one is taken.
        change = 4b.lines * round(x[COUNT] / 4b.lines) - round(x[COUNT])
        x[COUNT] += change
        x[EDGE] += change * step
        x[EDGE_BEFORE] += change * step
        x[FOUND] = 1
    end
    x[INDEX] = index
    return nothing
end

# ---------------------------------------------------------------- Hall sensors

"""
Three switches that see the magnets of the rotor, one at the axis of each phase. Their signals
change at the angles at which the six steps of a brushless machine do.
"""
struct HallSensors <: SignalBlock
    pole_pairs::Int
    misplacement::Vector{Float64}
    largest_step::Float64
end
function settings(::Type{<:HallSensors})
    [pole_pairs(4),
        Setting("misplacement", :numbers, [0.0, 0.0, 0.0]; unit = "rad", smallest = -0.5,
            largest = 0.5,
            help = "By which electrical angle each of the three sensors sits too far forward"),
        LONGEST_STEP]
end
function make(T::Type{<:HallSensors}, given...)
    b = T(given...)
    length(b.misplacement) == 3 ||
        refuse(T, "the misplacement has $(length(b.misplacement)) values, but there are 3 sensors.")
    return b
end
const HALL_NOTE = "Freescale Semiconductor, BLDC Motor Control with Hall Effect Sensors Using the 9S08MP, application note AN4058, 2010"
function about(::Type{<:HallSensors})
    About("Hall sensors"; group = "Machine measurements",
        help = "Three switches that are on while a north pole of the rotor is nearer than a quarter of an electrical turn. Together they tell in which sixth of an electrical turn the rotor stands.",
        source = "$HALL_NOTE. Here each sensor sits at the axis of its phase, so that no table is needed",
        symbol = "hall_sensors")
end
inports(::HallSensors) = [TURNS_ON]
function outports(::HallSensors)
    [Port("hall"; size = (3,), help = "The three sensors a, b, c, 1 or 0")]
end
function sees(b::HallSensors, k, u)
    cos(b.pole_pairs * u[1][] - (k - 1) * 2pi / 3 - b.misplacement[k]) > 0
end
initial_continuous(::HallSensors) = zeros(3)
start!(x, z, b::HallSensors, u, t) = (foreach(k -> x[k] = sees(b, k, u), 1:3); nothing)
outputs!(y, ::HallSensors, x, z, u, t) = (foreach(k -> y[1][k] = tally(x[k]), 1:3); nothing)
# Two conditions for each sensor: it has to go on, and it has to go off.
condition_count(::HallSensors) = 6
function conditions!(on, b::HallSensors, x, z, u, t)
    for k in 1:3
        north, shown = sees(b, k, u), tally(x[k]) == 1
        on[k], on[3 + k] = north && !shown, shown && !north
    end
    return nothing
end
function event!(x, b::HallSensors, k, on, z, u, t)
    (x[mod1(k, 3)] = sees(b, mod1(k, 3), u); nothing)
end
largest_step(b::HallSensors) = limit_of(b)

"""
Angle and speed from three Hall sensors. Between two edges the angle goes on with the speed that
the last sixth of a turn had.
"""
struct HallDecoder <: SignalBlock
    pole_pairs::Int
end
settings(::Type{<:HallDecoder}) = [pole_pairs(4)]
function about(::Type{<:HallDecoder})
    About("Hall decoder"; group = "Machine measurements",
        help = "Angle and speed of a shaft from three Hall sensors. The speed is a sixth of an electrical turn by the time that it took. Until two edges in the same direction have been seen, the angle is the middle of the present sixth. The angle is right within one pair of poles, but which pair it is stays unknown.",
        source = "Speed from the length of a pulse: $HALL_NOTE", symbol = "decoder")
end
function inports(::HallDecoder)
    [Port("hall"; size = (3,), help = "The three sensors a, b, c")]
end
function outports(::HallDecoder)
    [Port("angle"; unit = "rad", help = "Angle of the shaft"),
        Port("speed"; unit = "rad/s", help = "Speed. It falls when the next edge is overdue"),
        Port("valid"; help = "0 while all three sensors are equal, which is not possible for a rotor")]
end
feedthrough(::HallDecoder) = [false]

# States: number of the present sixth, counted over all turns; the direction of the last edge, 0 if
# unknown; its time; the time that the last sixth took, 0 if unknown; whether the levels are
# possible, -1 before the first look; and whether the next edge is overdue.
initial_continuous(::HallDecoder) = [0.0, 0, 0, 0, -1, 0]
initial_discrete(::HallDecoder) = [0.0]
start!(x, z, ::HallDecoder, u, t) = (x[3] =  z[1] = t ; nothing)
"The sixth in which the rotor stands: n reaches from 30 + 60 n to 90 + 60 n degrees. -1 if impossible."
function sixth(u)
    a, b, c = u[1][1] > 0.5, u[1][2] > 0.5, u[1][3] > 0.5
    a == b == c && return -1
    return a ? (b ? 0 : c ? 4 : 5) : b ? (c ? 2 : 1) : 3
end
"The part of the present sixth that has passed, and its rate."
function passed(x, t)
    (tally(x[2]) == 0 || !(x[4] > 0)) && return (0.5, 0.0)
    gone = (t - x[3]) / x[4]
    return gone < 1 ? (gone, 1 / x[4]) : (1.0, 1 / (t - x[3]))
end
function outputs!(y, b::HallDecoder, x, z, u, t)
    part, rate = passed(x, t)
    way = tally(x[2])
    # turning forward the sixth begins at its lower end, backward at its upper one
    # and it never leaves it, not even by a rounding error
    place = clamp(way < 0 ? 1 - part : part, 1e-9, 1 - 1e-9)
    y[1][] = (tally(x[1]) + 0.5 + place) * pi / 3b.pole_pairs
    y[2][] = way * rate * pi / 3b.pole_pairs
    y[3][] = tally(x[5]) == 1
    return nothing
end
condition_count(::HallDecoder) = 9
function conditions!(on, ::HallDecoder, x, z, u, t)
    n = sixth(u)
    # which position the decoder believes in: -1 before the first look, 0 none, or the sixth
    known, now = tally(x[5]), mod(tally(x[1]), 6)
    changed = t > z[1] && (n < 0 ? known != 0 : known != 1 || n != now)
    for k in 1:8
        on[k] = changed && k == (known == 1 ? now + 3 : known + 2)
    end
    # a bend: from here on the edge is overdue
    on[9] = tally(x[6]) == 0 && tally(x[2]) != 0 && x[4] > 0 && t - x[3] >= x[4]
    return nothing
end
function next_edge(::HallDecoder, x, z, u, t)
    tally(x[6]) == 0 && tally(x[2]) != 0 && x[4] > 0 ? max(x[3] + x[4], t) : Inf
end
function event!(x, ::HallDecoder, k, on, z, u, t)
    n, known = sixth(u), tally(x[5]) == 1
    if n < 0
        x[5], x[2], x[4] = 0, 0, 0
    elseif !known
        # the first look, or the first one after levels that are not possible
        x[1] += mod(n - round(x[1]) + 3, 6) - 3
        x[5], x[2], x[4], x[6] = 1, 0, 0, 0
        x[3] = t
    elseif n != mod(tally(x[1]), 6)
        way = mod(n - round(x[1]) + 3, 6) - 3
        # the time of a whole sixth, if the rotor came in at one end and left at the other
        x[4] = abs(way) == 1 && way == tally(x[2]) ? t - x[3] : 0
        x[1] = round(x[1]) + way
        x[2] = abs(way) == 1 ? way : 0
        x[3], x[6] = t, 0
    end
    tally(x[2]) != 0 && x[4] > 0 && t - x[3] >= x[4] && (x[6] = 1)
    return nothing
end

# ---------------------------------------------------------------- sine and cosine

const SENSOR_PERIODS = Setting("periods", :whole, 1; smallest = 1.0, largest = 100.0,
    help = "Periods of sine and cosine in one turn of the shaft")
function sine_ports(what)
    [Port("sine"; unit = "V", help = "$what the sine of the angle"),
        Port("cosine"; unit = "V", help = "$what the cosine of the angle")]
end

"""
A coil that is fed with a high frequency, a metal target on the shaft, and two coils in which the
target induces voltages. The electronics of the sensor give their amplitudes, sine and cosine.
"""
struct InductivePositionSensor <: SignalBlock
    periods::Int
    amplitude::Float64
    mismatch::Float64
    sine_offset::Float64
    cosine_offset::Float64
    phase_error::Float64
    filter_time::Float64
end
function settings(::Type{<:InductivePositionSensor})
    [
        Setting("periods", :whole, 4; smallest = 1.0, largest = 100.0,
            help = "Periods of sine and cosine in one turn of the shaft: the number of lobes of the target. Often the same as the pairs of poles"),
        Setting("amplitude", :number, 1.0; unit = "V", POSITIVE...,
            help = "Amplitude of both signals"),
        Setting("mismatch", :number, 0.0; smallest = -0.5, largest = 0.5,
            help = "By which part the sine is larger than the cosine"),
        Setting("sine_offset", :number, 0.0; unit = "V",
            help = "Constant part of the sine signal"),
        Setting("cosine_offset", :number, 0.0; unit = "V",
            help = "Constant part of the cosine signal"),
        Setting("phase_error", :number, 0.0; unit = "rad", smallest = -0.5, largest = 0.5,
            help = "By which electrical angle the two coils are further apart than a quarter period"),
        Setting("filter_time", :number, 0.0; unit = "s", NONNEGATIVE...,
            help = "Time constant with which the electronics smooth the signals, 0 for none")]
end
function about(::Type{<:InductivePositionSensor})
    About("Inductive position sensor"; group = "Machine measurements",
        help = "Sine and cosine of the angle of a shaft, without the high frequency that carries them inside the sensor. Unequal amplitudes, offsets and a wrong distance of the coils can be set. The resolver converter turns the signals into an angle.",
        source = "Y. Liu, Inductive Sensing Design for Position Sensing in Traction Inverter, Texas Instruments, application brief SNOAAB1, 2024. Offsets and phase error: H. Qin, Z. Wu, Angle Tracking Observer with Improved Accuracy for Resolver-to-Digital Conversion, Symmetry 11 (2019) 1347",
        symbol = "position_sensor")
end
inports(::InductivePositionSensor) = [TURNS_ON]
outports(::InductivePositionSensor) = sine_ports("Follows")
feedthrough(b::InductivePositionSensor) = [b.filter_time == 0]
function envelopes(b::InductivePositionSensor, u)
    w = b.periods * u[1][]
    return b.amplitude * (1 + b.mismatch) * sin(w) + b.sine_offset,
    b.amplitude * cos(w + b.phase_error) + b.cosine_offset
end
function initial_continuous(b::InductivePositionSensor)
    b.filter_time > 0 ? [b.sine_offset, b.cosine_offset] : Float64[]
end
function outputs!(y, b::InductivePositionSensor, x, z, u, t)
    y[1][], y[2][] = b.filter_time > 0 ? (x[1], x[2]) : envelopes(b, u)
    return nothing
end
function derivatives!(dx, b::InductivePositionSensor, x, z, u, t)
    b.filter_time > 0 || return nothing
    s, c = envelopes(b, u)
    dx[1], dx[2] = (s - x[1]) / b.filter_time, (c - x[2]) / b.filter_time
    return nothing
end

"""
A small transformer whose secondary windings lie in the directions of sine and cosine, seen from
the rotor. The converter at its terminals takes no current.
"""
struct Resolver <: SignalBlock
    periods::Int
    ratio::Float64
    resistance::Float64
    inductance::Float64
end
function settings(::Type{<:Resolver})
    [SENSOR_PERIODS,
        Setting("ratio", :number, 0.5; POSITIVE...,
            help = "Largest voltage of a secondary winding by the voltage that the inductance of the primary one sees"),
        Setting("resistance", :number, 50.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the primary winding. With the inductance it shifts the signals in time"),
        Setting("inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Inductance of the primary winding")]
end
function about(::Type{<:Resolver})
    About("Resolver"; group = "Machine measurements",
        help = "A turning transformer. Its primary winding is fed with a high frequency, and the voltages of the two secondary windings follow the sine and the cosine of the angle. A turning shaft adds a small voltage a quarter period later.",
        source = "Signals: H. Qin, Z. Wu, Angle Tracking Observer with Improved Accuracy for Resolver-to-Digital Conversion, Symmetry 11 (2019) 1347. Resistance and the voltage from the speed follow from Faraday's law, derived here",
        symbol = "resolver")
end
function inports(::Resolver)
    [
        Port("excitation"; unit = "V", help = "Voltage of the primary winding"), TURNS_ON, SHAFT_SPEED]
end
function outports(::Resolver)
    [sine_ports("Voltage that follows");
     Port("current"; unit = "A",
         help = "Current of the primary winding")]
end
# Which output needs which input at once: the current none.
dependence(::Resolver) = Bool[1 1 1; 1 1 1; 0 0 0]
initial_continuous(::Resolver) = [0.0]
primary_rate(b::Resolver, x, u) = (u[1][] - b.resistance * x[1]) / b.inductance
function outputs!(y, b::Resolver, x, z, u, t)
    # flux linkages of the secondary windings: ratio * inductance * current * sine or cosine
    s, c = sincos(b.periods * u[2][])
    held, w = b.ratio * b.inductance * x[1], b.periods * u[3][]
    grows = b.ratio * b.inductance * primary_rate(b, x, u)
    y[1][] = grows * s + held * w * c
    y[2][] = grows * c - held * w * s
    y[3][] = x[1]
    return nothing
end
derivatives!(dx, b::Resolver, x, z, u, t) = (dx[1] = primary_rate(b, x, u); nothing)
function balance(b::Resolver, x, z, u, t)
    (; supplied = u[1][] * x[1], lost = b.resistance * x[1]^2,
        stored = b.inductance * x[1]^2 / 2)
end

"""
Angle and speed from sine and cosine, by a loop that turns its own angle until it fits. For a
resolver it also delivers the high frequency.
"""
struct ResolverConverter <: SignalBlock
    signals::String
    periods::Int
    signal_amplitude::Float64
    excitation_amplitude::Float64
    excitation_frequency::Float64
    delay_angle::Float64
    natural_frequency::Float64
    damping::Float64
    initial_angle::Float64
end
function settings(::Type{<:ResolverConverter})
    [
        Setting("signals", :choice, "modulated"; options = ["modulated", "demodulated"],
            help = "Modulated: a resolver, fed with the high frequency from here. Demodulated: a sensor that gives sine and cosine themselves"),
        SENSOR_PERIODS,
        Setting("signal_amplitude", :number, 2.0; unit = "V", POSITIVE...,
            help = "Largest voltage of the sine and cosine signals. A wrong value makes the loop faster or slower, but not wrong"),
        Setting("excitation_amplitude", :number, 4.0; unit = "V", POSITIVE...,
            help = "Amplitude of the voltage for the primary winding"),
        Setting("excitation_frequency", :number, 10e3; unit = "Hz", POSITIVE...,
            help = "Its frequency"),
        Setting("delay_angle", :number, 0.0; unit = "rad", smallest = -pi / 2,
            largest = pi / 2,
            help = "By which phase angle of the high frequency the signals come early. The angle whose tangent is resistance by reactance of the primary winding"),
        Setting("natural_frequency", :number, 2000.0; unit = "rad/s", POSITIVE...,
            help = "How fast the loop is. While the shaft gets faster, the electrical angle lags by periods * acceleration / natural_frequency^2, and the speed by 2 * damping / natural_frequency. It has to stay well below the high frequency"),
        Setting("damping", :number, 0.7; POSITIVE...,
            help = "Damping of the loop, 1 for no oscillation"),
        Setting("initial_angle", :number, 0.0; unit = "rad",
            help = "Angle of the shaft with which the loop begins")]
end
function about(::Type{<:ResolverConverter})
    About("Resolver converter"; group = "Machine measurements",
        help = "Angle and speed of a shaft from the sine and cosine signals of a resolver or another sensor. At a constant speed there is no lag; with a resolver, the high frequency leaves an error of about damping * natural_frequency * speed / (2 (2π excitation_frequency)^2), mostly some millionths of a turn. With more than one period in a turn, it does not know which period it is in and takes the one nearest to its first angle.",
        source = "Error signal and loop of the second type: H. Qin, Z. Wu, Angle Tracking Observer with Improved Accuracy for Resolver-to-Digital Conversion, Symmetry 11 (2019) 1347. The high frequency is removed by a product with itself, derived here",
        symbol = "resolver_converter")
end
modulated(b::ResolverConverter) = b.signals == "modulated"
inports(::ResolverConverter) = sine_ports("Follows")
function outports(b::ResolverConverter)
    ports = [Port("angle"; unit = "rad", help = "Angle of the shaft, over many turns"),
        Port("speed"; unit = "rad/s", help = "Speed of the shaft")]
    modulated(b) && push!(ports,
        Port("excitation"; unit = "V", help = "Voltage for the primary winding of the resolver"))
    return ports
end
feedthrough(::ResolverConverter) = [false, false]
initial_continuous(b::ResolverConverter) = [b.periods * b.initial_angle, 0.0]
function outputs!(y, b::ResolverConverter, x, z, u, t)
    y[1][] = x[1] / b.periods
    y[2][] = x[2] / b.periods
    modulated(b) &&
        (y[3][] = b.excitation_amplitude * sin(2pi * b.excitation_frequency * t))
    return nothing
end
function derivatives!(dx, b::ResolverConverter, x, z, u, t)
    s, c = sincos(x[1])
    # sin(angle - estimate), times the amplitude and, for a resolver, the high frequency
    off = (u[1][] * c - u[2][] * s) / b.signal_amplitude
    # The product with the high frequency has the mean 1/2. What is left of it, at twice the
    # frequency, is multiplied by the error too and vanishes with it.
    modulated(b) &&
        (off *= 2sin(2pi * b.excitation_frequency * t + b.delay_angle))
    dx[1] = x[2] + 2b.damping * b.natural_frequency * off
    dx[2] = b.natural_frequency^2 * off
    return nothing
end
largest_step(b::ResolverConverter) = modulated(b) ? 0.1 / b.excitation_frequency : Inf

# ---------------------------------------------------------------- the pulses of a servo

"""
The wanted angle of a servo from the length of its pulses.
"""
struct ServoPulseDecoder <: DueBlock
    shortest_pulse::Float64
    longest_pulse::Float64
    lowest_angle::Float64
    highest_angle::Float64
    timeout::Float64
end
function settings(::Type{<:ServoPulseDecoder})
    [
        Setting("shortest_pulse", :number, 1e-3; unit = "s", POSITIVE...,
            help = "Length of a pulse that asks for the lowest angle"),
        Setting("longest_pulse", :number, 2e-3; unit = "s", POSITIVE...,
            help = "Length of a pulse that asks for the highest angle"),
        Setting("lowest_angle", :number, -pi / 4; unit = "rad", help = "Lowest angle"),
        Setting("highest_angle", :number, pi / 4; unit = "rad", help = "Highest angle"),
        Setting("timeout", :number, 0.1; unit = "s", POSITIVE...,
            help = "Without a pulse for this long, the output `valid` goes to 0")]
end
function make(T::Type{<:ServoPulseDecoder}, given...)
    b = T(given...)
    b.shortest_pulse < b.longest_pulse < b.timeout ||
        refuse(T,
            "the shortest pulse has to be shorter than the longest one, and that shorter than the timeout.")
    return b
end
function about(::Type{<:ServoPulseDecoder})
    About("Servo pulse decoder"; group = "Machine measurements",
        help = "Turns the length of each pulse into the wanted angle of a servo. The angle changes when a pulse ends and stays until the next one ends. With a DC motor, a gear, a sensor and a controller this makes a complete servo.",
        source = "A straight line from pulse length to angle, with the usual range of 1 to 2 milliseconds",
        symbol = "decoder")
end
inports(::ServoPulseDecoder) = [Port("pulse"; help = "The pulses, on above one half")]
function outports(::ServoPulseDecoder)
    [
        Port("angle_reference"; unit = "rad", help = "Wanted angle, the middle one before the first pulse"),
        Port("valid"; help = "1 while pulses come")]
end
feedthrough(::ServoPulseDecoder) = [false]
# States: level of the pulse, when it began (before the start: not seen), wanted angle as a part of
# the range, when the last pulse ended, whether pulses come, and the sign.
initial_continuous(::ServoPulseDecoder) = [0.0, 0.0, 0.5, 0.0, 0.0, 1.0]
initial_discrete(::ServoPulseDecoder) = [0.0]
start!(x, z, ::ServoPulseDecoder, u, t) = (z[1] =  x[2] = x[4] = t ; nothing)
function outputs!(y, b::ServoPulseDecoder, x, z, u, t)
    y[1][] = b.lowest_angle + x[3] * (b.highest_angle - b.lowest_angle)
    y[2][] = tally(x[5]) == 1
    return nothing
end
overdue(b::ServoPulseDecoder, x, t) = tally(x[5]) == 1 && t >= x[4] + b.timeout
function is_due(b::ServoPulseDecoder, x, z, u, t)
    return t > z[1] && ((u[1][] > 0.5) != (tally(x[1]) == 1) || overdue(b, x, t))
end
function next_edge(b::ServoPulseDecoder, x, z, u, t)
    return tally(x[5]) == 1 ? max(x[4] + b.timeout, t) : Inf
end
function handle!(x, b::ServoPulseDecoder, z, u, t)
    overdue(b, x, t) && (x[5] = 0)
    level = u[1][] > 0.5
    if level && tally(x[1]) == 0
        x[2] = t
    elseif !level && tally(x[1]) == 1
        length_ = t - x[2]
        x[3] = clamp((length_ - b.shortest_pulse) / (b.longest_pulse - b.shortest_pulse), 0, 1)
        x[4], x[5] = t, 1
    end
    x[1] = level
    return nothing
end
