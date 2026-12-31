# Waves along a line, without a delay.
#
# A line obeys L di/dt = -dv/dx - R i and C dv/dt = -di/dx, with a matrix for all conductors. Two
# sets of waves travel on it, one in each direction. Here the waves themselves are the states: in
# each section of the line, each wave is a polynomial of the place, and its coefficients are found
# from the equations by the discontinuous Galerkin method, where a section learns from its
# neighbour only what arrives from there. So there is no memory outside the states, no fixed step
# and nothing that would have to be interpolated.
#
# For a line without losses, one section with polynomials of degree p passes a wave on as the
# Padé approximation [p/p+1] of exp(-s T). With p = 5 the error of a section that is as long as
# half a wave is 4 in a million. A wave that is far too short for the sections dies away, and
# energy is never created.
#
# With v = T u and i = T⁻ᵀ j the equations of a line without losses fall apart into one for each
# mode, s du/dt = -dj/dx and s dj/dt = -du/dx, where s is the time that the mode needs for a
# metre. Then u and j are both in √W, their product is the power, and the characteristic
# impedance is one. The waves are f = u + j, which goes forward, and g = u - j, which comes back.
# What arrives at the end of a line is known from the states. So at its terminals a line is a
# resistance of one in each mode, and a voltage behind it.
#
# Where the impedance depends on the frequency, it is written as
#
#     Z(s) = R + s L + Σ K s / (s + a),
#
# with matrices K that have no negative eigenvalue. Each term is a resistance K beside an
# inductance K / a, whose current is one more state at each place. Such a line is passive, whatever
# the numbers are.

const DEGREE = 5
const COURSE = "Discontinuous Galerkin method with upwind flux: N. Chalmers and L. Krivodonova, Spatial and modal superconvergence of the discontinuous Galerkin method for linear equations, arXiv:1501.02851"

"A matrix with few numbers, row by row."
struct Rows
    first::Vector{Int}
    column::Vector{Int}
    value::Vector{Float64}
end
function Rows(list::Dict{Tuple{Int, Int}, Float64}, n)
    places = sort!([k for (k, v) in list if v != 0])
    return Rows([searchsortedfirst(places, (i, 0)) for i in 1:(n + 1)], last.(places),
        [list[k] for k in places])
end
"The product of row `i` with a list of numbers."
Base.@propagate_inbounds function rowtimes(a::Rows, i, x, sum)
    for k in a.first[i]:(a.first[i + 1] - 1)
        sum += a.value[k] * x[a.column[k]]
    end
    return sum
end

"""
The waves on a line of `n` conductors in equal sections, as dx/dt = A x + B w and g = C x. `w` are
the waves that enter at both ends and `g` those that arrive there, one after the other for the
modes of the first and of the second end.
"""
struct Waves
    n::Int
    sections::Int
    branches::Int
    modes::Matrix{Float64}             # T: v = T u
    slowness::Vector{Float64}          # s, in seconds per metre
    piece::Float64                     # length of a section
    resistance::Matrix{Float64}        # R and all K, in modes
    more::Vector{Matrix{Float64}}
    rates::Vector{Float64}             # a
    A::Rows
    B::Rows
    C::Rows
end
"Number of the state for the coefficient `j` (from 0) of a wave of mode `m` in section `e`."
function place(n, sections, j, m, e, back)
    1 + j + (DEGREE + 1) * (m - 1 + n * (e - 1 + sections * back))
end
"The same for the current in the branch `k`."
function place_branch(n, sections, j, m, e, k)
    return 2 * (DEGREE + 1) * n * sections + place(n, sections, j, m, e, k - 1)
end
states(w::Waves) = (DEGREE + 1) * w.n * w.sections * (2 + w.branches)

"""
The modes of a line: T with T⁻¹ L T⁻ᵀ = Tᵀ C T = diag(s). The characteristic impedance is T Tᵀ.
"""
function line_modes(L, C)
    U = cholesky(Symmetric(C)).U
    s2, Q = eigen(Symmetric(U * L * U'))
    # a sign that does not depend on the program that finds the modes
    T = U \ (Q * diagm(s2 .^ 0.25))
    for m in axes(T, 2)
        T[:, m] .*= sign(T[argmax(abs.(T[:, m]) .> (1 - 1e-6) * maximum(abs, T[:, m])), m])
    end
    return T, sqrt.(s2)
end

function Waves(R, L, C, length_, sections, more = Matrix{Float64}[], rates = Float64[])
    T, s = line_modes(L, C)
    n, h, branches = length(s), length_ / sections, length(rates)
    S = inv(T)
    inside(m) = Matrix(Symmetric(S * m * S'))
    R, more = inside(R), inside.(more)
    a, b, c = (Dict{Tuple{Int, Int}, Float64}() for _ in 1:3)
    add!(m, i, j, v) = (m[(i, j)] = get(m, (i, j), 0.0) + v; nothing)
    at(j, m, e, back) = place(n, sections, j, m, e, back)
    branch(j, m, e, k) = place_branch(n, sections, j, m, e, k)
    all_ = 0:DEGREE
    for e in 1:sections, m in 1:n, back in 0:1
        from, port = back == 0 ? (e - 1, m) : (e + 1, n + m)
        for j in all_
            row, factor = at(j, m, e, back), (2j + 1) / (s[m] * h)
            for k in all_
                # along the section, and out at its end
                isodd(j - k) && k < j && add!(a, row, at(k, m, e, back), 2factor)
                add!(a, row, at(k, m, e, back), -factor)
                1 <= from <= sections &&
                    add!(a, row, at(k, m, from, back), (-1)^j * factor)
            end
            1 <= from <= sections || add!(b, row, port, (-1)^j * factor)
            # The voltage that the losses take. A wave that comes back counts its place from the
            # other end, so its odd polynomials have the opposite sign.
            sign_ = back == 0 ? 1.0 : -(-1.0)^j
            for l in 1:n
                whole = R[m, l] + sum(q -> q[m, l], more; init = 0.0)
                push_ = -sign_ / s[m]
                add!(a, row, at(j, l, e, 0), push_ * whole / 2)
                add!(a, row, at(j, l, e, 1), -(-1)^j * push_ * whole / 2)
                for k in 1:branches
                    add!(a, row, branch(j, l, e, k), -push_ * more[k][m, l])
                end
            end
        end
    end
    for k in 1:branches, e in 1:sections, m in 1:n, j in all_
        row = branch(j, m, e, k)
        add!(a, row, at(j, m, e, 0), rates[k] / 2)
        add!(a, row, at(j, m, e, 1), -(-1)^j * rates[k] / 2)
        add!(a, row, row, -rates[k])
    end
    for m in 1:n, j in all_

        add!(c, m, at(j, m, 1, 1), 1.0)
        add!(c, n + m, at(j, m, sections, 0), 1.0)
    end
    total = (DEGREE + 1) * n * sections * (2 + branches)
    return Waves(
        n, sections, branches, T, s, h, R, more, rates, Rows(a, total), Rows(b, total),
        Rows(c, 2n))
end

"Energy in the fields along the line, and the power that the losses take, for the waves `w` that enter."
function energy(q::Waves, x, w)
    n, zero_ = q.n, zero(eltype(x)) + zero(eltype(w))
    stored, lost = zero_, zero_
    at(j, m, e, back) = x[place(n, q.sections, j, m, e, back)]
    current(j, m, e) = (at(j, m, e, 0) - (-1)^j * at(j, m, e, 1)) / 2
    for e in 1:(q.sections), m in 1:n

        for back in 0:1
            from = back == 0 ? e - 1 : e + 1
            enters = 1 <= from <= q.sections ? sum(j -> at(j, m, from, back), 0:DEGREE) :
                     w[back * n + m]
            begins = sum(j -> (-1)^j * at(j, m, e, back), 0:DEGREE)
            # what is too short for the polynomials is lost where two sections meet
            lost += (enters - begins)^2 / 4
        end
        for j in 0:DEGREE
            size_ = q.piece / (2j + 1)
            stored += q.slowness[m] * size_ * (at(j, m, e, 0)^2 + at(j, m, e, 1)^2) / 4
            for l in 1:n
                lost += size_ * q.resistance[m, l] * current(j, m, e) * current(j, l, e)
                for k in 1:(q.branches)
                    a = x[place_branch(n, q.sections, j, m, e, k)]
                    b = x[place_branch(n, q.sections, j, l, e, k)]
                    g = size_ * q.more[k][m, l]
                    stored += g * a * b / q.rates[k] / 2
                    lost += g * (current(j, m, e) - a) * (current(j, l, e) - b)
                end
            end
        end
    end
    return stored, lost
end
