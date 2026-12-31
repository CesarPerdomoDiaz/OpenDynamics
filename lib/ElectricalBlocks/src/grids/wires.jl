# The impedance and the capacitance of an overhead line from its wires, and its rational form.
#
# Everything is for one metre. The earth is a plane that conducts; its return current is described
# by a mirror at a complex depth.

const WIRES = "T. F. R. D. Martins, A. C. S. Lima, S. Carneiro Jr., Effect of impedance approximate formulae on frequency dependence realization, International Conference on Power Systems Transients, 2005, equations 2, 8 and 9"
const VACUUM = 4e-7pi                  # magnetic constant in H/m, and light in m/s
const LIGHT = 299_792_458.0

"I₀(z) / I₁(z) from the continued fraction of these Bessel functions."
function besselratio(z)
    q = zero(z)
    for k in (30 + ceil(Int, 2abs(z))):-1:1
        q = 1 / (2k / z + q)
    end
    return 1 / q
end

"""
Conductors that are alike: each is a bundle of `count` round wires on a circle, `spacing` apart.
`x` and `height` are the places of the conductors, `resistance` is that of one wire for direct
current.
"""
struct Conductors
    x::Vector{Float64}
    height::Vector{Float64}
    radius::Float64
    resistance::Float64
    count::Int
    spacing::Float64
end
"Impedance of one conductor inside, for the complex frequency s."
function internal(c::Conductors, s)
    iszero(s) && return complex(c.resistance / c.count)
    resistivity = c.resistance * pi * c.radius^2
    depth = sqrt(s * VACUUM / resistivity)
    return depth * resistivity / (2pi * c.radius) * besselratio(depth * c.radius) / c.count
end
"The radius of one wire with the same field far outside: the geometric mean of all distances."
function outer_radius(c::Conductors)
    c.count == 1 && return c.radius
    circle = c.spacing / 2sinpi(1 / c.count)
    return (c.count * c.radius * circle^(c.count - 1))^(1 / c.count)
end

"""
The logarithms of the distances to the images over the distances themselves, with the mirror at
the depth `p` below the ground.
"""
function mirrored(list, p)
    points = [(c.x[k], c.height[k], outer_radius(c)) for c in list for k in eachindex(c.x)]
    return [i == j ? log(2 * (a[2] + p) / a[3]) :
            log((a[1] - b[1])^2 + (a[2] + b[2] + 2p)^2) / 2 -
            log((a[1] - b[1])^2 + (a[2] - b[2])^2) / 2
            for (i, a) in enumerate(points), (j, b) in enumerate(points)]
end
"Only the first `n` conductors carry currents of their own. All others are joined to the ground."
function reduced(m, n)
    a, b = 1:n, (n + 1):size(m, 1)
    return isempty(b) ? m : m[a, a] - m[a, b] * (m[b, b] \ m[b, a])
end
function impedance(list, resistivity, s, n)
    inside = [internal(c, s) for c in list for _ in c.x]
    iszero(s) && return reduced(diagm(inside), n)
    p = 1 / sqrt(s * VACUUM / resistivity)
    return reduced(diagm(inside) + s * VACUUM / 2pi * mirrored(list, p), n)
end
"Inductance with currents on all surfaces, and capacitance."
function outside_matrices(list, n)
    m = reduced(mirrored(list, 0.0), n)
    return VACUUM / 2pi * m, inv(m) * 2pi / (VACUUM * LIGHT^2)
end

"The nearest matrix without a negative eigenvalue."
function positive(m)
    values, vectors = eigen(Symmetric((m + m') / 2))
    values[1] >= 0 && return (m + m') / 2
    return vectors * diagm(max.(values, 0.0)) * vectors'
end

"""
The matrices K of Z(s) ≈ R + s L + Σ K s / (s + a) for given rates `a`, from the values `Z` at the
frequencies `w`. They are the best ones without a negative eigenvalue: for one K after the other the
sum of the squared errors is made as small as it can be, until nothing changes. Resistance and
reactance count alike at each frequency.
"""
function branches(Z, w, R, L, rates)
    n, m = size(R, 1), length(rates)
    G, D = zeros(m, m), [zeros(n, n) for _ in 1:m]
    for (z, q) in zip(Z, w)
        rest = z - R - im * q * L
        for (part, weight) in ((real, 1 / sum(abs2, real(z))), (
            imag, 1 / sum(abs2, imag(z))))
            shape = [part(im * q / (im * q + a)) for a in rates]
            G .+= weight * shape * shape'
            for k in 1:m
                D[k] .+= weight * shape[k] * part.(rest)
            end
        end
    end
    K = [zeros(n, n) for _ in 1:m]
    for _ in 1:3000
        change = 0.0
        for k in 1:m
            next = copy(D[k])
            for l in 1:m
                l == k || (next .-= G[k, l] .* K[l])
            end
            next = positive(next ./ G[k, k])
            change = max(change, maximum(abs, next - K[k]) / (1e-300 + maximum(abs, next)))
            K[k] = next
        end
        change < 1e-6 && break
    end
    return K
end
