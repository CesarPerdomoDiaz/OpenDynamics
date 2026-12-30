# What is measured on machines, from the signals at their ports.

"""
Electrical and mechanical power of a machine with three phases, and its voltages and currents in
axes that turn with the rotor.
"""
struct MachineMeasurement <: SignalBlock
    pole_pairs::Int
end
settings(::Type{<:MachineMeasurement}) = [pole_pairs(2)]
function about(::Type{<:MachineMeasurement})
    About("Machine measurement"; group = "Machine measurements",
        help = "Power at the terminals and on the shaft, and voltages and currents in the axes d and q of the rotor. All values are those of the instant. For windings in delta, d and q belong to the terminals, not to the windings.",
        source = "$KRAUSE, chapter on reference-frame theory. Reactive power of the instant: H. Akagi, Y. Kanazawa, A. Nabae, Instantaneous Reactive Power Compensators Comprising Switching Devices without Energy Storage Components, IEEE Transactions on Industry Applications IA-20 (1984), pages 625-630",
        symbol = "machinemeasurement")
end
function inports(::MachineMeasurement)
    [TERMINAL_VOLTAGE, TERMINAL_CURRENT, ROTOR_TORQUE, SHAFT_ANGLE, SHAFT_SPEED]
end
function outports(::MachineMeasurement)
    [
        Port("voltage_dq0"; size = (3,), unit = "V", help = "Voltages d, q and zero"),
        Port("current_dq0"; size = (3,), unit = "A", help = "Currents d, q and zero"),
        Port("current_amplitude"; unit = "A",
            help = "Length of the current vector: the peak value of balanced currents"),
        Port("electrical_power"; unit = "W", help = "Power into the terminals"),
        Port("reactive_power"; unit = "var",
            help = "Reactive power into the terminals, positive if the current lags"),
        Port("mechanical_power"; unit = "W", help = "Power given to the shaft")]
end
function outputs!(y, b::MachineMeasurement, x, z, u, t)
    v, i, w = u[1], u[2], b.pole_pairs * u[4][]
    va, vb, v0 = clarke(v[1], v[2], v[3])
    ia, ib, i0 = clarke(i[1], i[2], i[3])
    y[1] .= (park(va, vb, w)..., v0)
    y[2] .= (park(ia, ib, w)..., i0)
    y[3][] = hypot(ia, ib)
    y[4][] = terminal_power(v, i)
    y[5][] = 1.5 * (vb * ia - va * ib)
    y[6][] = u[3][] * u[5][]
    return nothing
end

"""
Slip and flux of an induction machine whose rotor is a cage, or a winding that is joined
directly or through resistors.
"""
struct SlipMeasurement <: SignalBlock
    rotor_resistance::Float64
    pole_pairs::Int
end
function settings(::Type{<:SlipMeasurement})
    [
        Setting("rotor_resistance", :number, 0.8; unit = "Ohm", NONNEGATIVE...,
            help = "Resistance of one phase of the rotor with everything in series, referred to the stator"),
        pole_pairs(2)]
end
function about(::Type{<:SlipMeasurement})
    About("Slip measurement"; group = "Machine measurements",
        help = "Slip of an induction machine from the speed at which its rotor flux turns, also while voltage and speed change. Not for a rotor that is fed by a source of its own.",
        source = "D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapter on field orientation: slip speed = rotor resistance * torque / (3/2 pole pairs * rotor flux squared)",
        symbol = "slip")
end
function inports(::SlipMeasurement)
    [ROTOR_TORQUE,
        Port("rotor_flux"; size = (2,), unit = "V*s",
            help = "Flux linkage of the rotor, referred to the stator"),
        SHAFT_SPEED]
end
function outports(::SlipMeasurement)
    [Port("slip"; help = "Slip: 0 in step with the flux, 1 at rest"),
        Port("field_speed"; unit = "rad/s", help = "Electrical speed of the rotor flux"),
        Port("flux"; unit = "V*s", help = "Length of the rotor flux")]
end
function outputs!(y, b::SlipMeasurement, x, z, u, t)
    square = u[2][1]^2 + u[2][2]^2
    slip_speed = square > 0 ? b.rotor_resistance * u[1][] / (1.5b.pole_pairs * square) : 0.0
    field_speed = b.pole_pairs * u[3][] + slip_speed
    y[1][] = field_speed == 0 ? 0.0 : slip_speed / field_speed
    y[2][] = field_speed
    y[3][] = sqrt(square)
    return nothing
end
