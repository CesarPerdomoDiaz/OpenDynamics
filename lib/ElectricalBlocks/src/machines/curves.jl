# Curves and tables of magnetic data, and iron loss and temperature as options of the machines.

# ---------------------------------------------------------------- one curve through points

"""
The slopes at both ends of piece k of a smooth curve through zero and the points `(x, y)`, which
both rise. Between two points the curve rises everywhere, and it has no corner. M. Steffen, A Simple
Method for Monotonic Interpolation in One Dimension, 1990, cited from memory.
"""
function piece(x, y, k)
    n = length(x)
    at(v, j) = j == 0 ? 0.0 : v[j]
    step(j) = at(x, j) - at(x, j - 1)
    secant(j) = (at(y, j) - at(y, j - 1)) / step(j)
    function slope(j)
        # beyond the last point the curve goes on straight
        j == n && return secant(n)
        if j == 0
            n == 1 && return secant(1)
            h, g = step(1), step(2)
            return clamp(
                secant(1) * (1 + h / (h + g)) - secant(2) * h / (h + g), 0.5secant(1),
                2secant(1))
        end
        h, g, s, r = step(j), step(j + 1), secant(j), secant(j + 1)
        return min(2s, 2r, (s * g + r * h) / (h + g))
    end
    return at(x, k - 1), at(y, k - 1), step(k), secant(k), slope(k - 1), slope(k)
end
"""
Value, slope and integral from zero of the curve at `s >= 0`.
"""
function along_curve(x, y, s)
    area = 0.0
    for k in eachindex(x)
        x0, y0, h, secant, m0, m1 = piece(x, y, k)
        c, d = (3secant - 2m0 - m1) / h, (m0 + m1 - 2secant) / h^2
        whole(q) = q * (y0 + q * (m0 / 2 + q * (c / 3 + q * d / 4)))
        if s <= x[k]
            q = s - x0
            return y0 + q * (m0 + q * (c + q * d)), m0 + q * (2c + 3d * q), area + whole(q)
        end
        area += whole(h)
        if k == length(x)
            q = s - x[k]
            return y[k] + m1 * q, m1 + zero(q), area + q * (y[k] + m1 * q / 2)
        end
    end
    return zero(s), zero(s), zero(s)
end
"""
The zero of a function that rises, between `low` and `high`. `f(x)` gives value and slope. Newton's
steps are used where they stay between the bounds, halving elsewhere, so it always ends.
"""
function rising_zero(f, x, low, high)
    a, b = low, high
    for _ in 1:100
        value, slope = f(x)
        isnan(value) && return x + value
        next = x - value / slope
        # This close, the error of Newton's step is far below the last digit.
        abs(next - x) <= 1e-12 * abs(high - low) && return next
        value > 0 ? (b = x) : (a = x)
        x = a <= next <= b ? next : (a + b) / 2
    end
    return x
end

"Refuses a saturation curve that does not rise or whose lists differ in length."
function check_curve(T, b)
    length(b.saturation_current) == length(b.saturation_flux) ||
        refuse(T,
            "the saturation curve has $(length(b.saturation_current)) currents, but $(length(b.saturation_flux)) flux linkages.")
    allunique(b.saturation_current) && issorted(b.saturation_current) &&
    allunique(b.saturation_flux) && issorted(b.saturation_flux) ||
        refuse(T, "the values of the saturation curve have to rise from point to point.")
    return nothing
end

# ---------------------------------------------------------------- losses

const LOSS_SETTINGS = [
    Setting("iron_resistance", :number, 0.0; unit = "Ω", NONNEGATIVE...,
        help = "Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss"),
    Setting("iron_frequency", :number, 50.0; unit = "Hz", POSITIVE...,
        help = "Frequency at which the iron resistance has this value"),
    Setting("hysteresis_share", :number, 0.0; FRACTION...,
        help = "Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square"),
    Setting("temperature_input", :flag, false;
        help = "Read the temperature of the copper from an input, and give copper and iron loss as outputs"),
    Setting("temperature_coefficient", :number, 0.0039; unit = "1/K", NONNEGATIVE...,
        help = "How much more resistance the stator winding has for each kelvin, as a part of its value"),
    Setting("reference_temperature", :number, 293.15; unit = "K", POSITIVE...,
        help = "Temperature at which the resistance has the given value")]
const LOSS_NAMES = [s.name for s in LOSS_SETTINGS]
without_losses(list) = filter(s -> !(s.name in LOSS_NAMES), list)
const IRON_SOURCE = "Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature"
const TEMPERATURE = Port("temperature"; unit = "K", help = "Temperature of the stator winding")
const LOSS_OUTPUTS = [Port("copper_loss"; unit = "W", help = "Heat in the windings"),
    Port("iron_loss"; unit = "W", help = "Heat in the iron, for the present flux and speed")]
has_iron(b) = b.iron_resistance > 0
"The conductance beside the induced voltage at an electrical speed."
function iron_conductance(b, speed)
    w0 = 2pi * b.iron_frequency
    # Far below that frequency the hysteresis part ends, so that nothing jumps at standstill.
    return ((1 - b.hysteresis_share) + b.hysteresis_share * w0 / max(abs(speed), 0.01w0)) /
           b.iron_resistance
end
"The factor of the stator resistance at the present temperature, which is the last input."
function warmth(b, u)
    b.temperature_input || return 1.0
    return max(1 + b.temperature_coefficient * (u[end][] - b.reference_temperature), 0.0)
end
