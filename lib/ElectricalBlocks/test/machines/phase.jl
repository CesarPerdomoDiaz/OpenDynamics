# The machines once more, written in another way: every winding by itself, with inductances that
# depend on the position of the rotor, and no turning axes anywhere.
#
# A model says which flux linkages belong to the currents of all windings, and how large the
# magnetic coenergy is. Everything else follows from that: the torque is the change of the
# coenergy with the position while the currents stay, and Faraday's law gives the rates.
#
# How the windings are connected stands in two matrices. `loops` gives the winding currents from
# those that can flow independently, so a star without neutral has two of them, and the voltage
# of its star point drops out by itself. `taps` gives the winding voltages from the terminals.

using LinearAlgebra

"The windings a, b, c of a stator lie at these electrical angles, and the coils of a rotor too."
const PLACES = (0.0, 2pi / 3, -2pi / 3)

"Inductances and flux linkages of the magnets, as functions of the angle of the shaft."
struct LinearModel{L, M}
    inductances::L
    magnets::M
end
flux_of(m::LinearModel, i, angle) = m.inductances(angle) * i + m.magnets(angle)
function coenergy(m::LinearModel, i, angle)
    transpose(i) * m.inductances(angle) * i / 2 + transpose(i) * m.magnets(angle)
end

"""
An induction machine with a main flux that saturates. All six windings act on one air gap. The
magnetising current is a vector, 2/3 of the sum of all currents, each in the direction of its
winding.
"""
struct SaturatedModel
    leakage::Vector{Float64}          # of each winding
    turns::Vector{Float64}            # of each winding, relative to the stator
    pole_pairs::Int
    current::Vector{Float64}          # the curve, with the point zero
    flux::Vector{Float64}
end
place(m, k, angle) = k <= 3 ? PLACES[k] + 0angle : PLACES[k - 3] + m.pole_pairs * angle
function gap(m, i, angle)
    x = 2 / 3 * sum(m.turns[k] * i[k] * cos(place(m, k, angle)) for k in 1:6)
    y = 2 / 3 * sum(m.turns[k] * i[k] * sin(place(m, k, angle)) for k in 1:6)
    return x, y, sqrt(x^2 + y^2)
end
"Slope of the curve, its value and its integral over the current."
function curve(m, size)
    k = clamp(searchsortedlast(m.current, real(size)), 1, length(m.current) - 1)
    slope = (m.flux[k + 1] - m.flux[k]) / (m.current[k + 1] - m.current[k])
    area = sum(
        (m.flux[j] + m.flux[j + 1]) / 2 * (m.current[j + 1] - m.current[j])
        for j in 1:(k - 1);
        init = 0.0)
    d = size - m.current[k]
    return slope, m.flux[k] + slope * d, area + m.flux[k] * d + slope * d^2 / 2
end
function flux_of(m::SaturatedModel, i, angle)
    x, y, size = gap(m, i, angle)
    q = size == 0 ? 0.0 : curve(m, size)[2] / size
    return [m.leakage[k] * i[k] +
            m.turns[k] * q * (x * cos(place(m, k, angle)) + y * sin(place(m, k, angle)))
            for k in 1:6]
end
function slope_of(m::SaturatedModel, i, angle)
    x, y, size = gap(m, i, angle)
    along, value, _ = curve(m, size)
    across, towards = size == 0 ? along : value / size, atan(y, x)
    c = [m.turns[k] * cos(place(m, k, angle) - towards) for k in 1:6]
    s = [m.turns[k] * sin(place(m, k, angle) - towards) for k in 1:6]
    return Diagonal(m.leakage) + 2 / 3 * (along * c * c' + across * s * s')
end
function coenergy(m::SaturatedModel, i, angle)
    return sum(m.leakage .* i .^ 2) / 2 + 1.5 * curve(m, gap(m, i, angle)[3])[3]
end

"The change of the coenergy with the angle, by a step so small, and imaginary, that it is exact."
torque_of(m, i, angle) = imag(coenergy(m, i, angle + 1e-30im)) / 1e-30

"""
Any machine at all, from its coenergy as a function of the currents of all windings and the angle.
The flux linkages are its slopes, by imaginary steps again.
"""
struct CoenergyModel{F}
    coenergy::F
    windings::Int
end
coenergy(m::CoenergyModel, i, angle) = m.coenergy(i, angle)
function flux_of(m::CoenergyModel, i, angle)
    return [imag(m.coenergy([complex(i[j], j == k ? 1e-30 : 0.0) for j in 1:(m.windings)], angle)) /
            1e-30 for k in 1:(m.windings)]
end
function slope_of(m::CoenergyModel, i, angle)
    h = 1e-3
    side(k, s) = flux_of(m, [i[j] + (j == k ? s * h : 0.0) for j in 1:(m.windings)], angle)
    return reduce(hcat, ((side(k, 1) - side(k, -1)) / 2h for k in 1:(m.windings)))
end

"A machine made of such a model, with the ports of the machines of the package."
struct PhaseMachine{M} <: SignalBlock
    model::M
    resistances::Vector{Float64}
    loops::Matrix{Float64}
    taps::Matrix{Float64}
    second::Int                       # terminals at a second port: 3 slip rings, 1 field, 0
    start::Vector{Float64}
end
function PhaseMachine(
        model, resistances, loops, taps, second; initial = zeros(size(loops, 1)))
    PhaseMachine(
        model, resistances, loops, taps, second, loops' * flux_of(model, initial, 0.0))
end
"Terminals of the stator."
ahead(b::PhaseMachine) = size(b.taps, 2) - b.second
function about(::Type{<:PhaseMachine})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
function inports(b::PhaseMachine)
    q = [Port("voltage"; size = (ahead(b),)), Port("angle"), Port("speed")]
    b.second == 3 && push!(q, Port("rotor_voltage"; size = (3,)))
    b.second == 1 && push!(q, Port("field_voltage"))
    return q
end
function outports(b::PhaseMachine)
    q = [Port("current"; size = (ahead(b),)), Port("torque")]
    b.second == 3 && push!(q, Port("rotor_current"; size = (3,)))
    b.second == 1 && push!(q, Port("field_current"))
    return q
end
feedthrough(b::PhaseMachine) = [false; true; fill(false, length(inports(b)) - 2)]
initial_continuous(b::PhaseMachine) = copy(b.start)

"Winding currents that belong to the flux linkages of the loops."
function winding_currents(b::PhaseMachine{<:LinearModel}, linked, angle)
    L = b.loops' * b.model.inductances(angle) * b.loops
    return b.loops * (L \ (linked - b.loops' * b.model.magnets(angle)))
end
function winding_currents(b::PhaseMachine, linked, angle)
    # with saturation by Newton's method
    j = zeros(length(linked))
    for _ in 1:60
        rest = linked - b.loops' * flux_of(b.model, b.loops * j, angle)
        norm(rest) <= 1e-14 * norm(linked) && return b.loops * j
        d = (b.loops' * slope_of(b.model, b.loops * j, angle) * b.loops) \ rest
        j += d
        norm(d) <= 1e-13 * norm(j) && return b.loops * j
    end
    error("no currents found")
end
function outputs!(y, b::PhaseMachine, x, z, u, t)
    i = winding_currents(b, x, u[2][])
    out, n = b.taps' * i, ahead(b)
    y[1] .= out[1:n]
    y[2][] = torque_of(b.model, i, u[2][])
    b.second > 0 && (y[3] .= b.second == 1 ? out[n + 1] : out[(n + 1):end])
    return nothing
end
function derivatives!(dx, b::PhaseMachine, x, z, u, t)
    i = winding_currents(b, x, u[2][])
    v = b.second > 0 ? [u[1]; vec(collect(u[4]))] : u[1]
    dx .= b.loops' * (b.taps * v - b.resistances .* i)
    return nothing
end

# ---------------------------------------------------------------- the machines

const DELTA = [1.0 -1 0; 0 1 -1; -1 0 1]
const TWO = [1.0 0; 0 1; -1 -1]
blocks_of(a, b) = [a zeros(size(a, 1), size(b, 2)); zeros(size(b, 1), size(a, 2)) b]
loops_of(connection) = connection == "star" ? TWO : Matrix(1.0I, 3, 3)
taps_of(connection) = connection == "delta" ? DELTA : Matrix(1.0I, 3, 3)

"Inductances of a stator in a rotor with poles, from those in d, q and zero."
function stator_inductances(d, q, zero, w)
    [(d + q) / 3 * cos(PLACES[j] - PLACES[k]) +
     (d - q) / 3 * cos(2w - PLACES[j] - PLACES[k]) + zero / 3 for j in 1:3, k in 1:3]
end
function phases(b::PermanentMagnetMachine)
    p = b.pole_pairs
    model = LinearModel(
        w -> stator_inductances(b.inductance_d, b.inductance_q, b.zero_inductance, p * w),
        w -> [b.magnet_flux * cos(p * w - q) for q in PLACES])
    return PhaseMachine(
        model, fill(b.resistance, 3), loops_of(b.connection), taps_of(b.connection), 0)
end
function phases(b::SynchronousReluctanceMachine)
    model = LinearModel(
        w -> stator_inductances(
            b.inductance_d, b.inductance_q, b.zero_inductance, b.pole_pairs * w),
        w -> zeros(3))
    return PhaseMachine(
        model, fill(b.resistance, 3), loops_of(b.connection), taps_of(b.connection), 0)
end
function phases(b::HybridExcitationMachine)
    p, one = b.pole_pairs, fill(1.0, 1, 1)
    function inductances(w)
        m = [b.mutual_inductance * cos(p * w - q) for q in PLACES]
        L = stator_inductances(b.inductance_d, b.inductance_q, b.zero_inductance, p * w)
        return [L m; transpose(m) b.field_inductance]
    end
    model = LinearModel(
        inductances, w -> [[b.magnet_flux * cos(p * w - q) for q in PLACES]; 0.0])
    return PhaseMachine(model, [fill(b.resistance, 3); b.field_resistance],
        blocks_of(loops_of(b.connection), one), blocks_of(taps_of(b.connection), one), 1)
end
"Flux linkage of a winding whose induced voltage is a trapezoid, for the constant 1."
function trapezoid_flux(w, flat)
    x = w - 2pi * round(real(w) / 2pi)
    real(x) < 0 && (x = -x)
    r = pi * (1 - flat) / 2                           # width of a ramp
    area = real(x) < r ? x^2 / 2r : real(x) < pi - r ? x - r / 2 : pi - r - (pi - x)^2 / 2r
    return (pi - r) / 2 - area
end
function phases(b::BrushlessMachine)
    p, L, zero = b.pole_pairs, b.inductance, b.zero_inductance
    fixed = [j == k ? (2L + zero) / 3 : (zero - L) / 3 for j in 1:3, k in 1:3]
    model = LinearModel(w -> fixed,
        w -> [b.voltage_constant / p * trapezoid_flux(p * w - q, b.flat_part)
              for q in PLACES])
    return PhaseMachine(
        model, fill(b.resistance, 3), loops_of(b.connection), taps_of(b.connection), 0)
end
function phases(b::InductionMachine)
    p, n = b.pole_pairs, b.turns_ratio
    if isempty(b.saturation_current)
        mutual = 2 / 3 * b.magnetising_inductance
        function inductances(w)
            own = [mutual * cos(PLACES[j] - PLACES[k]) for j in 1:3, k in 1:3]
            across = [mutual / n * cos(PLACES[j] - PLACES[k] - p * w)
                      for j in 1:3, k in 1:3]
            return [own+b.leakage_inductance * I across
                    transpose(across) (own + b.rotor_leakage_inductance * I)/n^2]
        end
        model = LinearModel(inductances, w -> zeros(6))
    else
        model = SaturatedModel(
            [fill(b.leakage_inductance, 3); fill(b.rotor_leakage_inductance / n^2, 3)],
            [ones(3); fill(1 / n, 3)], p, [0.0; b.saturation_current],
            [0.0; b.saturation_flux])
    end
    wound = b.rotor == "wound"
    taps = wound ? blocks_of(taps_of(b.connection), Matrix(1.0I, 3, 3)) :
           [taps_of(b.connection); zeros(3, 3)]
    return PhaseMachine(model, [fill(b.resistance, 3); fill(b.rotor_resistance / n^2, 3)],
        blocks_of(loops_of(b.connection), TWO), taps, wound ? 3 : 0)
end
