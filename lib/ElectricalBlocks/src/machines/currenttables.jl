# Flux linkages from tables over three currents: d, q and the field winding.
#
# As in tables.jl, one function is made from the tables first, the coenergy, and everything follows
# from its slopes. In each box between eight points it is a polynomial of fifth degree in every
# current. At the corners its slopes are exactly the flux linkages of the tables. Its second slopes, the
# inductances, go on from box to box without a jump.
#
# Everything counts per 3/2, so a flux linkage of the field winding is divided by 3/2 here.

# ---------------------------------------------------------------- the lowest point of a bowl

"`H \\ g` for a symmetric H as a tuple of rows. A place that is `held` gets zero."
function solve(H::NTuple{2}, g, held)
    a, b, c = held[1] ? one(g[1]) : H[1][1], held[1] || held[2] ? zero(g[1]) : H[1][2],
    held[2] ? one(g[1]) : H[2][2]
    x, y = held[1] ? zero(g[1]) : g[1], held[2] ? zero(g[1]) : g[2]
    D = a * c - b * b
    return ((c * x - b * y) / D, (a * y - b * x) / D)
end
function solve(H::NTuple{3}, g, held)
    # without the third one first, then back
    none = zero(g[1])
    at(j, k) = held[j] || held[k] ? (j == k ? one(none) : none) : H[j][k]
    G = ntuple(k -> held[k] ? none : g[k], Val(3))
    c, u, v = at(3, 3), at(1, 3), at(2, 3)
    x, y = solve(
        ((at(1, 1) - u * u / c, at(1, 2) - u * v / c),
            (at(1, 2) - u * v / c, at(2, 2) - v * v / c)),
        (G[1] - u * G[3] / c, G[2] - v * G[3] / c),
        (false, false))
    return (x, y, (G[3] - u * x - v * y) / c)
end
"""
Where a function that curves upward in every direction is lowest, between `low` and `high`. `f(x)`
gives value, slopes and second slopes. Newton's steps are used, shortened until the value falls
enough. If even that fails, the way straight downhill is taken, so it always goes on.
"""
function lowest_point(f::F, x, low, high, size_) where {F}
    for _ in 1:200
        x, done = step_down(f, x, low, high, size_)
        done && break
    end
    return x
end
function step_down(f::F, x::NTuple{N}, low, high, size_) where {F, N}
    value, g, H = f(x)
    isnan(value) && return map(q -> q + value, x), true
    held = at_border(x, g, low, high)
    step = solve(H, g, held)
    moved(part, way) = ntuple(k -> clamp(x[k] - part * way[k], low[k], high[k]), Val(N))
    whole = moved(1.0, step)
    far = maximum(ntuple(k -> abs(whole[k] - x[k]) / size_[k], Val(N)))
    # This close, the error of Newton's step is far below the last digit.
    far <= 1e-10 && return whole, true
    # Close by, the value is too flat to compare, and there the whole step is right.
    far <= 1e-5 && return whole, false
    falls(y) = f(y)[1] <= value - 1e-4 * sum(ntuple(k -> g[k] * (x[k] - y[k]), Val(N)))
    next, part = whole, 1.0
    while part > 1e-3 && !falls(next)
        part /= 2
        next = moved(part, step)
    end
    part > 1e-3 && return next, false
    width = 1 / sum(ntuple(k -> H[k][k], Val(N)))
    next = moved(width, g)
    while width > 1e-30 && !falls(next)
        width /= 2
        next = moved(width, g)
    end
    return next, false
end
"The places that stay at a border, because the lowest point lies beyond it."
function at_border(x::NTuple{N}, g, low, high) where {N}
    ntuple(k -> x[k] <= low[k] && g[k] > 0 || x[k] >= high[k] && g[k] < 0, Val(N))
end

# ---------------------------------------------------------------- the table

"The coenergy over three currents at the points of a table, with its slopes."
struct FieldFluxTable
    currents::NTuple{3, Vector{Float64}}   # d, q and field
    nodes::Array{Float64, 4}               # value and slopes, see `all_slopes`, at the three places
    end_inductance::NTuple{3, Float64}
end
"Slopes along one direction of a block of numbers."
slopes_along(x, v, dim) = mapslices(y -> slopes_of(x, y), v; dims = dim)
"""
The coenergy at all points with its slopes up to the second one in every current, 27 numbers for each
point: that of order a, b, c in d, q and field is number 1 + a + 3b + 9c. The first ones are
known. Every further one is the slope of one with a lower order, on average over all ways to it.
"""
function all_slopes(x, w, first_)
    nodes = zeros(27, size(w)...)
    number(o) = 1 + o[1] + 3o[2] + 9o[3]
    orders = vec(collect(Iterators.product(0:2, 0:2, 0:2)))
    for o in sort(orders; by = sum)
        ways = [k for k in 1:3 if o[k] > 0]
        nodes[number(o), :, :, :] = if sum(o) == 0
            w
        elseif sum(o) == 1
            first_[ways[1]]
        else
            lower(k) = nodes[number(ntuple(j -> o[j] - (j == k), 3)), :, :, :]
            sum(slopes_along(x[k], lower(k), k) for k in ways) / length(ways)
        end
    end
    return nodes
end
"The values of a block times a matrix, along one direction."
turned(M, v, dim) = mapslices(y -> M * y, v; dims = dim)
"The coenergy at the points for which its gains along all three directions fit best."
function best_potential(along::NTuple{3})
    n = ntuple(k -> size(along[k], k) + 1, 3)
    right = zeros(n)
    for k in 1:3, I in CartesianIndices(along[k])

        next = CartesianIndex(ntuple(j -> I[j] + (j == k), 3))
        right[I] -= along[k][I]
        right[next] += along[k][I]
    end
    waves = map(n) do m
        [cos(pi * r * (k - 0.5) / m) * sqrt((r == 0 ? 1 : 2) / m)
         for k in 1:m, r in 0:(m - 1)]
    end
    for k in 1:3
        right = turned(waves[k]', right, k)
    end
    for I in CartesianIndices(right)
        stiffness = sum(4sin(pi * (I[k] - 1) / 2n[k])^2 for k in 1:3)
        right[I] = stiffness == 0 ? 0.0 : right[I] / stiffness
    end
    for k in 1:3
        right = turned(waves[k], right, k)
    end
    return right
end

const FIELD_NAMES = ("d", "q", "field")
"""
    FieldFluxTable(T, d, q, field, flux_d, flux_q, flux_field, allowed)

Checks the tables and makes the coenergy from them. They have a row for each current d and a column for
each current q, one block of rows for each field current.
"""
function FieldFluxTable(T, d, q, field, flux_d, flux_q, flux_field, allowed)
    x = [d, q, field]
    for (name, v) in zip(FIELD_NAMES, x)
        length(v) >= 2 && all(k -> v[k + 1] > v[k], 1:(length(v) - 1)) ||
            refuse(T, "the currents \"$name\" of the table have to rise, with at least two values.")
        0 in v || refuse(T, "the currents \"$name\" of the table have to include zero.")
    end
    n, m, p = length.(x)
    given = map((
        ("flux_d", flux_d), ("flux_q", flux_q), ("flux_field", flux_field))) do (name, v)
        size(v) == (n * p, m) ||
            refuse(T,
                "\"$name\" has $(size(v, 1)) rows and $(size(v, 2)) columns, but $n currents d, $p field currents and $m currents q need $(n * p) rows and $m columns.")
        permutedims(reshape(permutedims(v), m, n, p), (2, 1, 3))
    end
    fd, fq, ff = given[1], given[2], given[3] / 1.5
    near(a, b, all_) = abs(a - b) <= 1e-9maximum(abs, all_)
    if q[1] == 0
        # The other half is the mirror image: with -q only the flux linkage q changes its sign.
        for k in 1:n, r in 1:p

            near(fq[k, 1, r], 0.0, fq) || refuse(T,
                "without a current q the flux linkage q has to be zero, but it is $(fq[k, 1, r]) V*s at d = $(d[k]) A and a field current of $(field[r]) A.",
                "A table with negative currents q can have such values.")
        end
        double(v, sign_) = cat(sign_ * v[:, m:-1:2, :], v; dims = 2)
        fd, fq, ff, x[2] = double(fd, 1), double(fq, -1), double(ff, 1), [-q[m:-1:2]; q]
    end
    if field[1] == 0
        # The poles changed: with -d and -field the flux linkages d and field change their signs.
        d == -reverse(d) || refuse(T,
            "if the field currents begin at zero, the currents d have to be the same in both directions.",
            "Then the table says what a negative field current does. Or give it with negative field currents.")
        for k in 1:n, j in axes(fd, 2),
            (name, v, sign_) in (("d", fd, -1), ("q", fq, 1), ("field", ff, -1))
            near(v[k, j, 1], sign_ * v[n + 1 - k, j, 1], v) || refuse(T,
                "without a field current the flux linkage $name at d = $(d[k]) A and q = $(x[2][j]) A does not belong to that at d = $(-d[k]) A.",
                "Without magnets both have the same size. A machine with magnets needs negative field currents in its table.")
        end
        other(v, sign_) = cat(sign_ * v[n:-1:1, :, p:-1:2], v; dims = 3)
        fd, fq, ff, x[3] = other(fd, -1), other(fq, 1), other(ff, -1),
        [-field[p:-1:2]; field]
    end
    X, slopes = Tuple(x), (fd, fq, ff)
    along = ntuple(k -> mapslices(y -> gains(X[k], y), slopes[k]; dims = k), 3)
    round_trips(T, X, slopes, along, allowed)
    w = best_potential(along)
    w .-= w[ntuple(k -> findfirst(==(0), X[k]), 3)...]
    nodes = all_slopes(X, w, slopes)
    least = smallest_inductance(T, FieldFluxTable(X, nodes, (1.0, 1.0, 1.0)))
    return FieldFluxTable(X, nodes, least)
end
"Refuses tables with which a round trip of two currents would give energy from nothing."
function round_trips(T, x, flux, along, allowed)
    step(I, k) = CartesianIndex(ntuple(j -> I[j] + (j == k), 3))
    place(I, k, j) = "between " *
                     join(
                         ["$(FIELD_NAMES[r]) = $(x[r][I[r]]) and $(x[r][I[r] + 1]) A"
                          for r in (k, j)], ", ") *
                     ", at $(FIELD_NAMES[6 - k - j]) = $(x[6 - k - j][I[6 - k - j]]) A,"
    own(I, k, j) = (flux[k][step(I, k)] - flux[k][I] + flux[k][step(step(I, k), j)] -
                    flux[k][step(I, j)]) / 2(x[k][I[k] + 1] - x[k][I[k]])
    # Large currents first: where one half is a mirror image, the place lies in the half that was given.
    faces(k, j) = Iterators.reverse(CartesianIndices(ntuple(
        r -> 1:(length(x[r]) - (r in (
            k, j))), 3)))
    planes = ((1, 2), (1, 3), (2, 3))
    for (k, j) in planes, I in faces(k, j), (a, b) in ((k, j), (j, k))
        own(I, a, b) > 0 || refuse(T,
            "$(place(I, k, j)) the flux linkage $(FIELD_NAMES[a]) does not rise with its own current, which no machine can do.")
    end
    worst, text, energy = 0.0, "", 0.0
    for (k, j) in planes, I in faces(k, j)

        gain = abs(along[k][I] + along[j][step(I, k)] - along[k][step(I, j)] - along[j][I])
        area = (x[k][I[k] + 1] - x[k][I[k]]) * (x[j][I[j] + 1] - x[j][I[j]])
        part = gain / (sqrt(own(I, k, j) * own(I, j, k)) * area)
        part > (1 + 1e-9) * worst &&
            ((worst, text, energy) = (part, place(I, k, j), 1.5gain))
    end
    worst <= allowed || refuse(T,
        "$text a round trip of both currents would give $(round(energy; sigdigits = 2)) J from nothing.",
        "The change of one flux linkage with the other current has to be equal both ways, with 3/2 between stator and field. Check these points, or allow a larger mismatch.")
    return nothing
end
"The smallest inductance of each winding by itself. Refuses tables that are not above zero in all directions."
function smallest_inductance(T, b::FieldFluxTable)
    least = [Inf, Inf, Inf]
    for I in CartesianIndices(ntuple(k -> length(b.currents[k]) - 1, 3)),
        s in Iterators.product(0:3, 0:3, 0:3)

        i = ntuple(
            k -> b.currents[k][I[k]] +
                 s[k] / 3 * (b.currents[k][I[k] + 1] - b.currents[k][I[k]]), 3)
        _, _, H = coenergy(b, i)
        flat = H[1][1] * H[2][2] - H[1][2]^2
        D = H[1][1] * (H[2][2] * H[3][3] - H[2][3]^2) -
            H[1][2] * (H[1][2] * H[3][3] - H[2][3] * H[1][3]) +
            H[1][3] * (H[1][2] * H[2][3] - H[2][2] * H[1][3])
        H[1][1] > 0 && flat > 0 && D > 0 || refuse(T,
            "near d = $(round(i[1]; sigdigits = 4)) A, q = $(round(i[2]; sigdigits = 4)) A and a field current of $(round(i[3]; sigdigits = 4)) A the inductance is not above zero in every direction, so the flux linkages would not say which currents flow.",
            "Points closer together or smoother values help.")
        least .= min.(least, (H[1][1], H[2][2], H[3][3]))
    end
    return Tuple(least)
end

"""
Values, first and second slopes of the six polynomials for a piece with the length h: for value, slope
and second slope at its lower end, and then at its upper end.
"""
function smooth_shapes(r, h)
    r2, r3, r4, r5 = r^2, r^3, r^4, r^5
    return (
        (1 - 10r3 + 15r4 - 6r5, h * (r - 6r3 + 8r4 - 3r5),
            h^2 / 2 * (r2 - 3r3 + 3r4 - r5),
            10r3 - 15r4 + 6r5, h * (-4r3 + 7r4 - 3r5), h^2 / 2 * (r3 - 2r4 + r5)),
        ((-30r2 + 60r3 - 30r4) / h, 1 - 18r2 + 32r3 - 15r4,
            h / 2 * (2r - 9r2 + 12r3 - 5r4),
            (30r2 - 60r3 + 30r4) / h, -12r2 + 28r3 - 15r4, h / 2 * (3r2 - 8r3 + 5r4)),
        ((-60r + 180r2 - 120r3) / h^2, (-36r + 96r2 - 60r3) / h, 1 - 9r + 18r2 - 10r3,
            (60r - 180r2 + 120r3) / h^2, (-24r + 84r2 - 60r3) / h, 3r - 12r2 + 10r3))
end
"""
The coenergy at three currents, its slopes, which are the flux linkages, and its second slopes, the
inductances for small changes, as three rows.
"""
function coenergy(b::FieldFluxTable, i::NTuple{3})
    x = b.currents
    place = map(piece_of, x, i)
    S = map(x, place, i) do v, k, s
        h = v[k + 1] - v[k]
        return smooth_shapes((s - v[k]) / h, h)
    end
    times(a, v) = a[1] * v[1] + a[2] * v[2] + a[3] * v[3] + a[4] * v[4] + a[5] * v[5] +
                  a[6] * v[6]
    # Numbers 1 to 3 are value and slopes at the lower corner, 4 to 6 those at the upper one.
    function node(m1, m2, m3)
        up(m) = m > 3 ? 1 : 0
        order(m) = m > 3 ? m - 4 : m - 1
        return b.nodes[1 + order(m1) + 3order(m2) + 9order(m3), place[1] + up(m1),
            place[2] + up(m2), place[3] + up(m3)]
    end
    # first along d, for every order of the slope, then along q, then along the field current
    A = ntuple(Val(6)) do m3
        ntuple(Val(6)) do m2
            v = ntuple(m1 -> node(m1, m2, m3), Val(6))
            return ntuple(o -> times(S[1][o], v), Val(3))
        end
    end
    function part(o1, o2, o3)
        v = ntuple(m3 -> times(S[2][o2], ntuple(m2 -> A[m3][m2][o1], Val(6))), Val(6))
        return times(S[3][o3], v)
    end
    dq, df, qf = part(2, 2, 1), part(2, 1, 2), part(1, 2, 2)
    return part(1, 1, 1), (part(2, 1, 1), part(1, 2, 1), part(1, 1, 2)),
    ((part(3, 1, 1), dq, df), (dq, part(1, 3, 1), qf), (df, qf, part(1, 1, 3)))
end

"The coenergy less flux linkages times currents, with slopes and second slopes."
function bowl(b::FieldFluxTable, i, flux)
    w, g, H = coenergy(b, i)
    return w - i[1] * flux[1] - i[2] * flux[2] - i[3] * flux[3], map(-, g, flux), H
end
"""
From the three flux linkages: the currents and the energy, all per 3/2.

Within the table the currents are where the coenergy less the sum of flux linkage times current is
lowest, and there is exactly one such place. If it lies on the border, what is left of the flux
linkages goes into a constant inductance.
"""
function from_flux(b::FieldFluxTable, flux::NTuple{3})
    x = b.currents
    low, high = map(first, x), map(last, x)
    start = map((a, c) -> (a + c) / 2 + zero(flux[1] + flux[2] + flux[3]), low, high)
    i = lowest_point(p -> bowl(b, p, flux), start, low, high, map(-, high, low))
    value, g, H = bowl(b, i, flux)
    held = at_border(i, g, low, high)
    rest = ntuple(k -> held[k] ? -g[k] : zero(value), Val(3))
    more = map(/, rest, b.end_inductance)
    energy = -value + (rest[1] * more[1] + rest[2] * more[2] + rest[3] * more[3]) / 2
    # On a border the free currents still follow, which the energy has to know.
    pull = ntuple(k -> H[k][1] * more[1] + H[k][2] * more[2] + H[k][3] * more[3], Val(3))
    lean = solve(H, pull, held)
    return ntuple(k -> i[k] + more[k] - lean[k], Val(3)), energy
end

# ---------------------------------------------------------------- the machine

"A synchronous machine with a field winding whose flux linkages come from tables."
struct SynchronousTableMachine <: SignalBlock
    resistance::Float64
    current_d::Vector{Float64}
    current_q::Vector{Float64}
    current_field::Vector{Float64}
    flux_d::Matrix{Float64}
    flux_q::Matrix{Float64}
    flux_field::Matrix{Float64}
    allowed_mismatch::Float64
    zero_inductance::Float64
    field_resistance::Float64
    initial_field_current::Float64
    pole_pairs::Int
    connection::String
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
    table::FieldFluxTable
end
# A synthetic machine. The flux linkages are the slopes of one function, with D = d + 12 field:
# 3/2 (0.1e-3 (d^2 + q^2)/2 + 11.5 sqrt(1 + (D/120)^2 + (q/140)^2)) + 0.05 field^2/2.
const FIELD_D = [-120.0, -60, 0, 60, 120]
const FIELD_Q = [0.0, 60, 120]
const FIELD_F = [0.0, 5, 10]
field_root(d, q, f) = sqrt(1 + ((d + 12f) / 120)^2 + (q / 140)^2)
function field_table(f)
    reduce(vcat, ([round(f(d, q, x); digits = 6) for d in FIELD_D, q in FIELD_Q]
    for x in FIELD_F))
end
const FIELD_FLUX_D = field_table((d, q, f) -> 0.1e-3d +
                                              11.5 * (d + 12f) / 120^2 /
                                              field_root(d, q, f))
const FIELD_FLUX_Q = field_table((d, q, f) -> 0.1e-3q + 11.5q / 140^2 / field_root(d, q, f))
const FIELD_FLUX_F = field_table((d, q, f) -> 0.05f +
                                              1.5 * 12 * 11.5 * (d + 12f) / 120^2 /
                                              field_root(d, q, f))
function settings(::Type{<:SynchronousTableMachine})
    [resistance(0.02),
        Setting("current_d", :numbers, FIELD_D; unit = "A",
            help = "Currents d of the table, rising, with zero among them"),
        Setting("current_q", :numbers, FIELD_Q; unit = "A",
            help = "Currents q of the table, rising. If they begin at zero, the other half is the mirror image"),
        Setting("current_field", :numbers, FIELD_F; unit = "A",
            help = "Currents of the field winding in the table, rising. If they begin at zero, the other half follows from changed poles, and the currents d have to go equally far in both directions"),
        Setting("flux_d", :table, FIELD_FLUX_D; unit = "V*s",
            help = "Flux linkage d: a row for each current d and a column for each current q, one block of rows for each field current after the other"),
        Setting("flux_q", :table, FIELD_FLUX_Q; unit = "V*s",
            help = "Flux linkage q in the same places"),
        Setting("flux_field", :table, FIELD_FLUX_F; unit = "V*s",
            help = "Flux linkage of the field winding in the same places, with its own turns, not referred to the stator"),
        Setting("allowed_mismatch", :number, 0.1; NONNEGATIVE...,
            help = "How well the tables have to fit together: the largest contradiction between two flux linkages as a part of the inductance"),
        zero_inductance(0.1e-3),
        Setting("field_resistance", :number, 2.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the field winding"),
        Setting("initial_field_current", :number, 4.0; unit = "A",
            help = "Current in the field winding at the start, within the table, with all other currents zero"),
        pole_pairs(4), CONNECTION, LOSS_SETTINGS...]
end
function SynchronousTableMachine(
        resistance, d, q, field, flux_d, flux_q, flux_field, allowed,
        zero_inductance, field_resistance, initial, more::Vararg{Any, 8})
    T = SynchronousTableMachine
    table = FieldFluxTable(T, d, q, field, flux_d, flux_q, flux_field, allowed)
    table.currents[3][1] <= initial <= table.currents[3][end] ||
        refuse(T, "the field current at the start, $initial A, lies outside the table.")
    return T(resistance, d, q, field, flux_d, flux_q, flux_field, allowed, zero_inductance,
        field_resistance, initial, more..., table)
end
function about(::Type{<:SynchronousTableMachine})
    About("Synchronous machine from tables"; group = "Machines",
        help = "A synchronous machine with a field winding whose flux linkages were calculated or measured over the currents d, q and field, with saturation and cross-coupling of all three. Tables that no machine can have are refused, with the place. Beyond the table it goes on with the smallest inductances in it. The change with the angle and damper windings are left out.",
        source = "Flux linkages over the three currents: Y. Bergheim, F. Jonczyk, R. Scheer, J. Andert, FPGA-Based Real-Time Simulation of Externally Excited Synchronous Machines, Energies 19 (2026) 1661. That they are slopes of one function, and the function through the points, is derived here as in the permanent-magnet machine from tables. $IRON_SOURCE",
        symbol = "synchronous")
end
