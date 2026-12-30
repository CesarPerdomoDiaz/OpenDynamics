# Transforms between phases, vectors and turning axes, forward and back.
#
# The formulas for three phases are in conventions.jl. What is added here is the choice of the
# scale, the way back as a setting, and more than three phases.

const INVERSE = Setting("inverse", :flag, false; help = "The way back")
const SCALE = Setting("scale", :choice, "amplitude"; options = ["amplitude", "power"],
    help = "What stays the same. Amplitude: a balanced set gives a vector as long as its amplitude. Power: the product of voltage and current, without the factor 3/2")
"Factors for the vector and for the zero component of n phases."
scales(b, n) = b.scale == "power" ? (sqrt(n / 2), sqrt(Float64(n))) : (1.0, 1.0)
const ANGLE = Port("angle"; unit = "rad", help = "Angle of the turning axes against phase a")
phases_port(n) = Port("phases"; size = (n,), help = "The phases in their order")
standing_port() = Port("vector"; size = (3,), help = "alpha, beta, zero")
turning_port() = Port("vector"; size = (3,), help = "d, q, zero")

"Three phases as a vector in standing axes, or back."
struct ClarkeTransform <: SignalBlock
    inverse::Bool
    scale::String
end
settings(::Type{<:ClarkeTransform}) = [INVERSE, SCALE]
function about(::Type{<:ClarkeTransform})
    About("Clarke transform"; group = "Transforms",
        help = "Three phases as a vector in standing axes and a zero component, or back. The axis alpha lies on phase a.",
        source = "P. C. Krause, O. Wasynczuk, S. D. Sudhoff, Analysis of Electric Machinery and Drive Systems, chapter 3",
        symbol = "transform")
end
inports(b::ClarkeTransform) = [b.inverse ? standing_port() : phases_port(3)]
outports(b::ClarkeTransform) = [b.inverse ? phases_port(3) : standing_port()]
function outputs!(y, b::ClarkeTransform, x, z, u, t)
    (p, q, r), (f, g) = u[1], scales(b, 3)
    y[1] .= b.inverse ? unclarke(p / f, q / f, r / g) : clarke(p, q, r) .* (f, f, g)
    return nothing
end

"Three phases as a vector in turning axes, or back."
struct ParkTransform <: SignalBlock
    inverse::Bool
    scale::String
end
settings(::Type{<:ParkTransform}) = [INVERSE, SCALE]
function about(::Type{<:ParkTransform})
    About("Park transform"; group = "Transforms",
        help = "Three phases as a vector in turning axes and a zero component, or back. The d axis lies on phase a when the angle is zero, and q is a quarter turn ahead.",
        source = about(ClarkeTransform).source, symbol = "transform")
end
inports(b::ParkTransform) = [b.inverse ? turning_port() : phases_port(3), ANGLE]
outports(b::ParkTransform) = [b.inverse ? phases_port(3) : turning_port()]
function outputs!(y, b::ParkTransform, x, z, u, t)
    (p, q, r), angle, (f, g) = u[1], u[2][], scales(b, 3)
    if b.inverse
        y[1] .= unclarke(unpark(p / f, q / f, angle)..., r / g)
    else
        alpha, beta, zero_ = clarke(p, q, r)
        d, q = park(alpha, beta, angle)
        y[1] .= (f * d, f * q, g * zero_)
    end
    return nothing
end

"A vector in standing axes seen from turning ones, or back."
struct AxesRotation <: SignalBlock
    inverse::Bool
end
settings(::Type{<:AxesRotation}) = [INVERSE]
function about(::Type{<:AxesRotation})
    About("Rotation of axes"; group = "Transforms",
        help = "A vector in standing axes seen from turning ones, or back. The zero component stays as it is.",
        source = about(ClarkeTransform).source, symbol = "transform")
end
inports(b::AxesRotation) = [b.inverse ? turning_port() : standing_port(), ANGLE]
outports(b::AxesRotation) = [b.inverse ? standing_port() : turning_port()]
function outputs!(y, b::AxesRotation, x, z, u, t)
    (p, q, r), angle = u[1], u[2][]
    y[1] .= ((b.inverse ? unpark(p, q, angle) : park(p, q, angle))..., r)
    return nothing
end

"Phasors of three phases as positive, negative and zero sequence, or back."
struct SymmetricalComponents <: SignalBlock
    inverse::Bool
end
settings(::Type{<:SymmetricalComponents}) = [INVERSE]
function about(::Type{<:SymmetricalComponents})
    About("Symmetrical components"; group = "Transforms",
        help = "Phasors of three phases as positive, negative and zero sequence, all referred to phase a, or back. Phasors are given by their real and imaginary parts.",
        source = "C. L. Fortescue, Method of symmetrical co-ordinates applied to the solution of polyphase networks, Transactions of the AIEE 37 (1918)",
        symbol = "transform")
end
function phasors(components)
    what = components ? "of positive, negative and zero sequence" : "of the phases a, b, c"
    return [Port("real"; size = (3,), help = "Real parts " * what),
        Port("imaginary"; size = (3,), help = "Imaginary parts " * what)]
end
inports(b::SymmetricalComponents) = phasors(b.inverse)
outports(b::SymmetricalComponents) = phasors(!b.inverse)
"Positive, negative and zero sequence of three phasors."
function sequences(p, q, r)
    a = complex(-0.5, ROOT3 / 2)
    return ((p + a * q + a' * r) / 3, (p + a' * q + a * r) / 3, (p + q + r) / 3)
end
"The three phasors of these sequences."
function unsequences(p, q, r)
    a = complex(-0.5, ROOT3 / 2)
    return (p + q + r, a' * p + a * q + r, a * p + a' * q + r)
end
function outputs!(y, b::SymmetricalComponents, x, z, u, t)
    p, q, r = complex(u[1][1], u[2][1]), complex(u[1][2], u[2][2]),
    complex(u[1][3], u[2][3])
    s = b.inverse ? unsequences(p, q, r) : sequences(p, q, r)
    y[1] .= real.(s)
    y[2] .= imag.(s)
    return nothing
end

"Five or six phases as two vectors and what is left, or back."
struct MultiphaseTransform <: SignalBlock
    system::String
    inverse::Bool
    scale::String
    second_turns::Int
end
const SYSTEMS = ["five phases", "two stars", "six phases"]
function settings(::Type{<:MultiphaseTransform})
    [
        Setting("system", :choice, "five phases"; options = SYSTEMS,
            help = "Two stars: a1, b1, c1, a2, b2, c2, the second one 30° behind the first. Six phases: 60° from each to the next"),
        INVERSE,
        Setting("scale", :choice, "amplitude"; options = ["amplitude", "power"],
            help = "What stays the same. Amplitude: a balanced set gives a vector as long as its amplitude. Power: the product of voltage and current, without a factor"),
        Setting("second_turns", :whole, 0; smallest = -11.0, largest = 11.0,
            help = "How often the axes of the second plane turn while those of the first turn once. 0: they stand still. 3: they follow the third harmonic of a five-phase machine. 5 or -7: the fifth or the seventh harmonic with two stars")]
end
function about(::Type{<:MultiphaseTransform})
    About("Transform for five and six phases"; group = "Transforms",
        help = "Splits the phases into a first plane, which carries the fundamental, a second plane for the harmonics that do not mix with it, and zero components; or back. With the angle zero the axes stand still.",
        source = "Two stars: Y. Zhao, T. A. Lipo, Space vector PWM control of dual three-phase induction machine using vector space decomposition, IEEE Transactions on Industry Applications 31 (1995) 5. Five and six phases: the same decomposition for equal angles",
        symbol = "transform")
end
nphases(b::MultiphaseTransform) = b.system == "five phases" ? 5 : 6
function components_port(b)
    rest = b.system == "five phases" ? "zero" :
           b.system == "two stars" ? "zero of the first and of the second star" :
           "zero, and the part with alternating signs"
    return Port("vector"; size = (nphases(b),),
        help = "d and q of the first plane, d and q of the second, " * rest)
end
function inports(b::MultiphaseTransform)
    [b.inverse ? components_port(b) : phases_port(nphases(b)), ANGLE]
end
function outports(b::MultiphaseTransform)
    [b.inverse ? phases_port(nphases(b)) : components_port(b)]
end
"Angle of phase k as a part of half a turn, and the harmonic that the second plane carries forward."
function direction(b, k)
    b.system == "five phases" && return 2(k - 1) / 5, 3
    b.system == "six phases" && return (k - 1) / 3, 2
    return k <= 3 ? 2(k - 1) / 3 : 2(k - 4) / 3 + 1 / 6, 5
end
"The part of phase k in the fifth and sixth component, which belong to no plane."
function rest_of(b, k)
    b.system == "five phases" && return 1.0, 0.0
    b.system == "six phases" && return 1.0, isodd(k) ? 1.0 : -1.0
    return k <= 3 ? (1.0, 0.0) : (0.0, 1.0)
end
function outputs!(y, b::MultiphaseTransform, x, z, u, t)
    n, v, w, angle = nphases(b), u[1], y[1], u[2][]
    f, _ = scales(b, n)
    size = b.system == "two stars" ? 3 : n            # phases that share a zero component
    g = b.scale == "power" ? sqrt(Float64(size)) : 1.0
    fill!(w, 0)
    for k in 1:n
        turn, order = direction(b, k)
        # the direction of the phase, seen from the axes of each plane
        s1, c1 = sincos(turn * pi - angle)
        s2, c2 = sincos(order * turn * pi - b.second_turns * angle)
        r1, r2 = rest_of(b, k)
        if b.inverse
            w[k] = (c1 * v[1] + s1 * v[2] + c2 * v[3] + s2 * v[4]) / f + r1 * v[5] / g
            n > 5 && (w[k] += r2 * v[6] / g)
        else
            a = 2f / n * v[k]
            w[1] += c1 * a
            w[2] += s1 * a
            w[3] += c2 * a
            w[4] += s2 * a
            w[5] += g / size * r1 * v[k]
            n > 5 && (w[6] += g / size * r2 * v[k])
        end
    end
    return nothing
end
