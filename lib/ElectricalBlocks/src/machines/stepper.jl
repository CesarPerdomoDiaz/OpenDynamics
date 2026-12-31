# Stepper motors and their drivers.
#
# The rotor has many small teeth and a magnet, so it is a machine with two phases and many pairs of
# poles: 50 for 200 steps in a turn. A step is a quarter of an electrical turn. Teeth and
# magnet also pull without any current; this detent torque has four periods in an electrical turn.

"The rotor of a stepper motor: induced voltages, torque and detent torque."
struct ToothedRotor <: SignalBlock
    windings::String
    steps::Int
    torque_constant::Float64
    detent_torque::Float64
    initial_angle::Float64
end
const STEPPER_WINDINGS = Setting("windings", :choice, "two"; options = ["two", "four"],
    help = "Two windings, whose current has to change its direction, or four halves with a tap in the middle of each pair, whose currents have one direction")
const STEPS = Setting("steps", :whole, 200; smallest = 4.0,
    help = "Full steps in a turn, a multiple of 4")
const DETENT = Setting("detent_torque", :number, 0.02; unit = "N*m", NONNEGATIVE...,
    help = "Largest torque without current, which holds the rotor at its full steps")
const TORQUE_CONSTANT = Setting(
    "torque_constant", :number, 0.3; unit = "V*s/rad", NONNEGATIVE...,
    help = "Largest torque of one winding per ampere, which is also its induced voltage per speed. For four windings, that of one half")
function settings(::Type{ToothedRotor})
    [STEPPER_WINDINGS, STEPS, TORQUE_CONSTANT, DETENT, ROTOR_SETTINGS[4]]
end
const STEPPER_SOURCE = "The equations of a permanent-magnet machine with two phases and many pairs of poles: $KRAUSE, cited from memory. The detent torque is taken as a sine with four periods in an electrical turn, a common simplification"
function about(::Type{ToothedRotor})
    About("Rotor of a stepper motor"; group = "Machines",
        help = "Induced voltages and torque.",
        source = STEPPER_SOURCE, symbol = "stepper")
end
halves(b) = b.windings == "four" ? 2 : 1
function inports(b::ToothedRotor)
    [SHAFT_SPEED,
        Port("winding_current"; size = (2halves(b),), unit = "A",
            help = "Currents of the windings")]
end
function outports(b::ToothedRotor)
    [
        Port("induced_voltage"; size = (2halves(b),), unit = "V",
            help = "Voltages that the rotor induces in the windings"),
        ROTOR_TORQUE, ROTOR_ANGLE]
end
initial_continuous(b::ToothedRotor) = [b.initial_angle]
"Torque per current of winding k. The windings of a, one or two halves, come before those of b."
function tooth_pull(b::ToothedRotor, angle, k)
    s, c = sincos(b.steps / 4 * angle)
    return b.torque_constant * (k <= halves(b) ? -s : c)
end
detent(b::ToothedRotor, angle) = -b.detent_torque * sin(b.steps * angle)
function outputs!(y, b::ToothedRotor, x, z, u, t)
    torque = detent(b, x[1])
    for k in 1:(2halves(b))
        p = tooth_pull(b, x[1], k)
        y[1][k] = p * u[1][]
        torque += p * u[2][k]
    end
    y[2][], y[3][] = torque, x[1]
    return nothing
end
derivatives!(dx, ::ToothedRotor, x, z, u, t) = (dx[1] = u[1][]; nothing)
"The detent torque takes and gives back energy, like a spring."
function balance(b::ToothedRotor, x, z, u, t)
    (; supplied = -detent(b, x[1]) * u[1][], lost = zero(x[1]),
        stored = b.detent_torque * (1 - cos(b.steps * x[1])) / b.steps)
end

"A stepper motor with terminals and a shaft, with two windings or with four halves."
struct StepperMotor <: Motor
    windings::String
    steps::Int
    resistance::Float64
    inductance::Float64
    coupling::Float64
    torque_constant::Float64
    detent_torque::Float64
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:StepperMotor})
    [STEPPER_WINDINGS, STEPS,
        Setting("resistance", :number, 1.5; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of a winding, or of one half"),
        Setting("inductance", :number, 3e-3; unit = "H", POSITIVE...,
            help = "Inductance of a winding, or of one half alone"),
        Setting("coupling", :number, 0.95; smallest = 0.0, largest = 1 - 1e-9,
            help = "With four windings: share of the flux that both halves of a pair have in common, below 1"),
        TORQUE_CONSTANT, DETENT,
        Setting("inertia", :number, 5e-5; unit = "kg*m^2", POSITIVE...,
            help = "Inertia of the rotor. That of a load comes from what is joined to the shaft"),
        ROTOR_SETTINGS[2:4]...]
end
function make(T::Type{<:StepperMotor}, given...)
    b = T(given...)
    b.steps % 4 == 0 ||
        refuse(T, "the number of steps in a turn has to be a multiple of 4.")
    return b
end
function about(::Type{<:StepperMotor})
    About("Stepper motor"; group = "Motors",
        help = "A motor whose rotor goes from step to step. With a constant current in both windings it holds its position. Two windings need a full bridge each, four halves only one valve each. When such a valve opens, the current goes over to the other half, but the energy of the leakage flux needs a path of its own, such as a diode to a higher voltage. Saturation and iron loss are left out.",
        source = STEPPER_SOURCE, symbol = "stepper")
end
function terminals(b::StepperMotor)
    halves(b) == 2 ? ["a1", "a2", "a_tap", "b1", "b2", "b_tap", "shaft"] :
    ["a1", "a2", "b1", "b2", "shaft"]
end
function assembly(b::StepperMotor)
    q, coils = Assembly(b), Int[]
    # each half leads from its first end to the tap or from the tap to its second end
    ends = halves(b) == 2 ? ((1, 3), (3, 2), (4, 6), (6, 5)) : ((1, 2), (3, 4))
    for (k, (from, to)) in enumerate(ends)
        winding!(q, "winding$k", from, to, b.resistance, b.inductance, k)
        push!(coils, findfirst(p -> p.name == "winding$k", q.list))
    end
    if halves(b) == 2 && b.coupling > 0
        M = b.coupling * b.inductance
        append!(q.coupled, [(coils[1], coils[2]) => M, (coils[3], coils[4]) => M])
    end
    return rotor!(q, b, length(ends) + 1)
end
function measures(b::StepperMotor)
    names = halves(b) == 2 ?
            "Currents of the halves: from a1 to the tap, from the tap to a2, and the same for b" :
            "Currents of the windings, from a1 to a2 and from b1 to b2"
    return ["winding_current" => ([at(b, "winding$k") for k in 1:(2halves(b))], :i, names),
        speed_of(b)]
end
function behaviour(b::StepperMotor)
    ToothedRotor(b.windings, b.steps, b.torque_constant, b.detent_torque, b.initial_angle)
end

# ---------------------------------------------------------------- the driver

"""
Turns step pulses into the gates for a stepper motor, and limits the current of its windings.
"""
struct StepperDriver <: DueBlock
    windings::String
    stepping::String
    microsteps::Int
    peak_current::Float64
    band::Float64
end
function settings(::Type{<:StepperDriver})
    [STEPPER_WINDINGS,
        Setting(
            "stepping", :choice, "full"; options = ["full", "one winding", "half", "micro"],
            help = "Full: both windings carry current, a quarter of an electrical turn for each pulse. One winding: the same with one winding at a time. Half: both in turns, steps of half the size. Micro: currents that follow a sine and a cosine"),
        Setting("microsteps", :whole, 8; smallest = 1.0, largest = 256.0,
            help = "Micro steps in a full step"),
        Setting("peak_current", :number, 1.0; unit = "A", POSITIVE...,
            help = "Largest current of a winding"),
        Setting("band", :number, 0.05; unit = "A", POSITIVE...,
            help = "The valves switch when a current is this far from its reference")]
end
function about(::Type{<:StepperDriver})
    About("Stepper driver logic"; group = "Control",
        help = "Counts step pulses up or down and switches the valves so that the currents of a stepper motor turn its field by one step for each pulse. Two windings: a full bridge for each. Four windings: one valve from each outer end to the lower rail, with the taps at the upper one. The stepper motor driver has the valves inside.",
        source = "The sequences follow from the currents that hold the rotor at an angle: sine and cosine of it, or only their signs. Derived here",
        symbol = "stepper_driver")
end
function inports(b::StepperDriver)
    [
        Port("step"; help = "The motor goes on by one step each time this rises above one half"),
        Port("direction"; help = "Above one half forward, else backward"),
        Port("enable"; help = "0 opens all valves"),
        Port("current"; size = (2halves(b),), unit = "A",
            help = "Currents of the windings, as the stepper motor counts them")]
end
function outports(b::StepperDriver)
    gates = halves(b) == 2 ?
            Port("gates"; size = (4,), help = "Valves at the ends a1, a2, b1 and b2") :
            Port("gates"; size = (8,),
        help = "Full bridge of winding a, then of b: upper and lower valve of its first, upper and lower valve of its second end")
    return [gates,
        Port("current_reference"; size = (2,), unit = "A",
            help = "Wanted currents of a and b"),
        Port("position"; help = "Pulses counted so far, forward less backward")]
end
feedthrough(::StepperDriver) = [false, false, true, false]
# States: position, level of the pulse input, positions of both choppers as digits, sign.
initial_continuous(::StepperDriver) = [0.0, 0.0, 3.0, 1.0]
initial_discrete(::StepperDriver) = [0.0]
start!(x, z, ::StepperDriver, u, t) = (z[1] = t; nothing)
"The wanted currents of both windings after `n` pulses."
function pattern(b::StepperDriver, n)
    I = b.peak_current
    if b.stepping == "micro"
        s, c = sincospi(n / 2b.microsteps)
        return I * c, I * s
    elseif b.stepping == "half"
        return I * round(cospi(n / 4)), I * round(sinpi(n / 4))
    elseif b.stepping == "one winding"
        return I * round(cospi(n / 2)), I * round(sinpi(n / 2))
    end
    return I * sign(cospi(n / 2 + 1 / 4)), I * sign(sinpi(n / 2 + 1 / 4))
end
"The current of winding k, 1 or 2, positive in the direction from its first to its second end."
function winding_current(b::StepperDriver, i, k)
    return halves(b) == 1 ? i[k] : i[2k - 1] + i[2k]
end
"Which choppers should push their current up."
function pushing(b::StepperDriver, x, n, u)
    wanted, m = pattern(b, n), 0
    for k in 1:2
        # with four windings only the size of the current can be raised
        w, i = wanted[k], winding_current(b, u[4], k)
        halves(b) == 2 && w < 0 && ((w, i) = (-w, -i))
        e = w - i
        up = e > b.band || !(e < -b.band) && digit(x[3], k)
        up && (m += 1 << (k - 1))
    end
    return m
end
function outputs!(y, b::StepperDriver, x, z, u, t)
    n, on = tally(x[1]), u[3][] > 0.5
    wanted = pattern(b, n)
    for k in 1:2
        up = digit(x[3], k)
        if halves(b) == 1
            y[1][4k - 3], y[1][4k - 2] = on && up, on && !up
            y[1][4k - 1], y[1][4k] = on && !up, on && up
        else
            # a current from the tap to the second end is positive
            y[1][2k - 1] = on && up && wanted[k] < 0
            y[1][2k] = on && up && wanted[k] > 0
        end
    end
    y[2] .= wanted
    y[3][] = n
    return nothing
end
"Position, level and choppers as they should be now."
function driver_state(b::StepperDriver, x, u)
    n, level = tally(x[1]), u[1][] > 0.5
    level && tally(x[2]) == 0 && (n += u[2][] > 0.5 ? 1 : -1)
    return n, level, pushing(b, x, n, u)
end
function is_due(b::StepperDriver, x, z, u, t)
    t > z[1] || return false
    n, level, m = driver_state(b, x, u)
    return n != tally(x[1]) || level != (tally(x[2]) == 1) || m != tally(x[3])
end
function handle!(x, b::StepperDriver, z, u, t)
    x[1], x[2], x[3] = driver_state(b, x, u)
    return nothing
end

# ---------------------------------------------------------------- the driver with its valves

"""
A stepper driver with its valves, from the supply to the terminals of the motor. The signal block above
is its behaviour: it counts the pulses, looks at the currents and gives the gates.
"""
struct StepperMotorDriver <: TerminalBlock
    windings::String
    stepping::String
    microsteps::Int
    peak_current::Float64
    band::Float64
    clamp_voltage::Float64
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
end
function settings(::Type{<:StepperMotorDriver})
    [settings(StepperDriver);
     Setting("clamp_voltage", :number, 60.0; unit = "V", POSITIVE...,
         help = "With four windings: how far an outer end can rise above the supply before a clamp takes its current. The clamp turns the energy of the leakage flux into heat. It has to be larger than the supply voltage, because the halves act on each other like a transformer");
     BRIDGE_SETTINGS]
end
function make(T::Type{<:StepperMotorDriver}, given...)
    b = T(given...)
    check_valve(T, b.valve, b.forward_voltage)
    return b
end
function about(::Type{<:StepperMotorDriver})
    About("Stepper motor driver"; group = "Bridges",
        help = "Moves a stepper motor on by one step for each pulse, and limits its currents by switching. Two windings: a full bridge for each. Four windings: one valve from each outer end to n, with a clamp for the leakage flux; the taps of the motor are joined to the supply.",
        source = about(StepperDriver).source, symbol = "stepper_driver")
end
terminals(::StepperMotorDriver) = ["p", "n", "a1", "a2", "b1", "b2"]
function behaviour(b::StepperMotorDriver)
    StepperDriver(b.windings, b.stepping, b.microsteps, b.peak_current, b.band)
end
function assembly(b::StepperMotorDriver)
    q, gate = Assembly(b), 4                      # after step, direction and enable
    if halves(b) == 1
        for (name, one, other) in (("a", 3, 4), ("b", 5, 6))
            from = ammeter_to!(q, name * "1_current", one)
            for (end_, place) in ((1, from), (2, other))
                valve!(q, b, "$name$(end_)_upper", 1, place, gate)
                valve!(q, b, "$name$(end_)_lower", place, 2, gate + 1)
                gate += 2
            end
        end
        return q
    end
    for (k, name) in enumerate(("a1", "a2", "b1", "b2"))
        # the motor counts from the first end to the tap, and from the tap to the second end
        place = isodd(k) ? ammeter_to!(q, name * "_current", k + 2) :
                ammeter!(q, name * "_current", k + 2)
        valve!(q, b, name * "_lower", place, 2, gate)
        add!(q, Circuits.diode(name * "_clamp", place, 1; vf = b.clamp_voltage))
        gate += 1
    end
    return q
end
parts(b::StepperMotorDriver) = assembly(b).list
function measures(b::StepperMotorDriver)
    names = halves(b) == 1 ? ("a1", "b1") : ("a1", "a2", "b1", "b2")
    text = halves(b) == 1 ? "Currents of the windings, out of a1 and out of b1" :
           "Currents of the halves: out of a1, into a2, out of b1, into b2"
    return ["current" => ([at(b, name * "_current") for name in names], :i, text)]
end
