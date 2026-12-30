# The brushless DC machine: magnets on the rotor, concentrated windings, and an induced voltage
# with flat tops instead of a sine. The inductances do not depend on the position.
#
# The states are the currents of the windings in alpha, beta and zero. The induced voltages also
# have a part that is the same in all phases. In a star without neutral it drives no current; in
# delta it drives one that goes round and makes heat and torque.

"""
A machine with magnets whose induced voltage is a trapezoid. With a constant current in two
phases at a time its torque is constant.
"""
struct BrushlessMachine <: SignalBlock
    resistance::Float64
    inductance::Float64
    zero_inductance::Float64
    voltage_constant::Float64
    flat_part::Float64
    pole_pairs::Int
    connection::String
end
function settings(::Type{<:BrushlessMachine})
    [resistance(0.2),
        Setting("inductance", :number, 0.5e-3; unit = "H", POSITIVE...,
            help = "Inductance of one phase less the mutual inductance to another one, or half of what is measured between two terminals of a star"),
        zero_inductance(0.3e-3),
        Setting("voltage_constant", :number, 0.05; unit = "V*s/rad", NONNEGATIVE...,
            help = "Flat top of the voltage induced in one phase, per speed of the shaft"),
        Setting("flat_part", :number, 2 / 3; smallest = 0.0, largest = 0.95,
            help = "How much of each half wave is flat. 2/3 is 120 degrees, 0 gives a triangle"),
        pole_pairs(4), CONNECTION]
end
function about(::Type{<:BrushlessMachine})
    About("Brushless DC machine"; group = "Machines",
        help = "A machine with magnets whose induced voltage is a trapezoid, fed in six steps. Saturation and iron loss are left out.",
        source = "P. Pillay, R. Krishnan, Modeling, Simulation, and Analysis of Permanent-Magnet Motor Drives, Part II: The Brushless DC Motor Drive, IEEE Transactions on Industry Applications 25 (1989), pages 274-279",
        symbol = "brushless")
end

# ---------------------------------------------------------------- physics

"A wave between -1 and 1 that rises through zero at the angle zero, like a sine with flat tops."
function trapezoid(angle, flat_part)
    x = wrap(angle) / pi
    height = min(1.0, min(abs(x), 1 - abs(x)) * 2 / (1 - flat_part))
    return x < 0 ? -height : height
end
"""
Induced voltage per speed of the shaft, as `(alpha, beta, zero)`. It is also the torque per
current. The magnets face phase a at the angle zero, so its voltage passes zero there, falling.
"""
function voltage_per_speed(b::BrushlessMachine, angle)
    w, k = b.pole_pairs * angle, b.voltage_constant
    return clarke(-k * trapezoid(w, b.flat_part), -k * trapezoid(w - 2pi / 3, b.flat_part),
        -k * trapezoid(w + 2pi / 3, b.flat_part))
end
airgap_torque(::BrushlessMachine, k, i) = 1.5 * (k[1] * i[1] + k[2] * i[2]) + 3k[3] * i[3]
function current_rates(b::BrushlessMachine, k, i, v, speed)
    return ((v[1] - b.resistance * i[1] - k[1] * speed) / b.inductance,
        (v[2] - b.resistance * i[2] - k[2] * speed) / b.inductance,
        carries_zero(b.connection) ?
        (v[3] - b.resistance * i[3] - k[3] * speed) / b.zero_inductance : 0.0)
end
squares(i) = 1.5 * (i[1]^2 + i[2]^2) + 3i[3]^2

# ---------------------------------------------------------------- the block

inports(::BrushlessMachine) = [TERMINAL_VOLTAGE, SHAFT_ANGLE, SHAFT_SPEED]
outports(::BrushlessMachine) = [TERMINAL_CURRENT, ROTOR_TORQUE]
feedthrough(::BrushlessMachine) = [false, true, false]
initial_continuous(::BrushlessMachine) = zeros(3)
function outputs!(y, b::BrushlessMachine, x, z, u, t)
    y[1] .= terminal_currents(b.connection, x[1], x[2], x[3])
    y[2][] = airgap_torque(b, voltage_per_speed(b, u[2][]), x)
    return nothing
end
function derivatives!(dx, b::BrushlessMachine, x, z, u, t)
    v = winding_voltages(b.connection, u[1])
    dx .= current_rates(b, voltage_per_speed(b, u[2][]), x, v, u[3][])
    return nothing
end
function balance(b::BrushlessMachine, x, z, u, t)
    i = terminal_currents(b.connection, x[1], x[2], x[3])
    torque = airgap_torque(b, voltage_per_speed(b, u[2][]), x)
    return (; supplied = terminal_power(u[1], i) - torque * u[3][],
        lost = b.resistance * squares(x),
        stored = 0.75b.inductance * (x[1]^2 + x[2]^2) + 1.5b.zero_inductance * x[3]^2)
end
