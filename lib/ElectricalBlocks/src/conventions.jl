# What all libraries have in common, so that their blocks fit together.
#
# - SI units and radians. A setting may ask for a frequency in hertz; it says so.
# - Three phases are one port with [a, b, c], in this order of time.
# - The transforms keep amplitudes: a balanced set with the amplitude A gives a vector of length
#   A. Power is therefore 3/2 (v_d i_d + v_q i_q) + 3 v_0 i_0.
# - The d axis lies on phase a when the angle is zero, and q is a quarter turn ahead of d.
# - Current and power count into a block, torque and speed in the same direction for a motor.
# - The gates of a bridge are one port: upper valve before lower valve, phase by phase. On is 1,
#   off is 0, and a gate counts as on above one half.

const ROOT3 = sqrt(3.0)

"Three phases as `(alpha, beta, zero)`."
clarke(a, b, c) = ((2a - b - c) / 3, (b - c) / ROOT3, (a + b + c) / 3)
"Three phases `(a, b, c)` from alpha, beta and zero."
function unclarke(alpha, beta, zero = 0.0)
    return (alpha + zero, -alpha / 2 + ROOT3 / 2 * beta + zero,
        -alpha / 2 - ROOT3 / 2 * beta + zero)
end
"`(d, q)` of a vector, seen from axes that stand at `angle`."
function park(alpha, beta, angle)
    s, c = sincos(angle)
    return (c * alpha + s * beta, c * beta - s * alpha)
end
"`(alpha, beta)` of a vector given in axes that stand at `angle`."
function unpark(d, q, angle)
    s, c = sincos(angle)
    return (c * d - s * q, s * d + c * q)
end
"""
A state that counts something, as a whole number. A step of an implicit solver that goes wrong can
leave states that are no numbers. They count as zero then: the solver sees from the rates that the
step cannot be, and tries a shorter one, but it must not meet an error here.
"""
tally(v) = isfinite(v) ? round(Int, v) : 0
"The same angle from −π up to, but not including, π."
wrap(angle) = angle - 2pi * floor((angle + pi) / 2pi)
