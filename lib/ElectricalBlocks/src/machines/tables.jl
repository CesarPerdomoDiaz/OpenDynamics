# Flux linkages from a table over the currents d and q and, if wanted, over the angle.
#
# A machine cannot have any table: flux linkages and torque all come from one function, the
# coenergy, whose slopes over the currents they are. So this function is made from the table first.
# In each rectangle between four points it is a polynomial of third degree in both currents, whose
# slopes at the corners are exactly the flux linkages of the table. Currents, torque and energy
# then fit together to the last digit, whatever the table is. All values here are for 3/2 = 1.
#
# Over the angle, the points of the table are joined by a sum of sines and cosines, which goes
# through all of them.
#
# Outside the table the machine goes on with a constant inductance, the smallest one of the table.

"The coenergy at the points of a table, with its slopes. The last number of each array is the angle."
struct FluxTable
    d::Vector{Float64}
    q::Vector{Float64}
    w::Array{Float64, 3}             # coenergy
    flux_d::Array{Float64, 3}
    flux_q::Array{Float64, 3}
    cross::Array{Float64, 3}         # slope of one flux linkage over the other current
    periods::Int                     # of the angle in one electrical turn
    mirrored::Bool                   # the table has only currents q >= 0
    end_inductance::Float64
end

"Slope at each point of a line of values, from a parabola through three neighbours."
function slopes_of(x, y)
    n = length(x)
    s = [(y[k + 1] - y[k]) / (x[k + 1] - x[k]) for k in 1:(n - 1)]
    n == 2 && return [s[1], s[1]]
    inner = [((x[k + 1] - x[k]) * s[k - 1] + (x[k] - x[k - 1]) * s[k]) /
             (x[k + 1] - x[k - 1])
             for k in 2:(n - 1)]
    return [2s[1] - inner[1]; inner; 2s[end] - inner[end]]
end
"What the coenergy gains from point to point along a line, from its slope `y`."
function gains(x, y)
    m = slopes_of(x, y)
    return [(x[k + 1] - x[k]) * (y[k] + y[k + 1]) / 2 -
            (x[k + 1] - x[k])^2 * (m[k + 1] - m[k]) / 12 for k in 1:(length(x) - 1)]
end
"""
The coenergy at the points for which its gains along both directions fit best to `along_d` and
`along_q`. This is one equation for each point, solved by the vibrations of two chains of springs.
"""
function best_potential(along_d, along_q)
    n, m = size(along_q, 1), size(along_d, 2)
    right = zeros(n, m)
    for j in 1:m, k in 1:(n - 1)

        right[k, j] -= along_d[k, j]
        right[k + 1, j] += along_d[k, j]
    end
    for j in 1:(m - 1), k in 1:n

        right[k, j] -= along_q[k, j]
        right[k, j + 1] += along_q[k, j]
    end
    shape(size, r) = [cos(pi * r * (k - 0.5) / size) * sqrt((r == 0 ? 1 : 2) / size)
                      for k in 1:size]
    stiffness(size, r) = 4sin(pi * r / 2size)^2
    A, B = reduce(hcat, (shape(n, r) for r in 0:(n - 1))),
    reduce(hcat, (shape(m, r) for r in 0:(m - 1)))
    parts_ = A' * right * B
    for s in 1:m, r in 1:n

        parts_[r, s] = r == s == 1 ? 0.0 :
                       parts_[r, s] / (stiffness(n, r - 1) + stiffness(m, s - 1))
    end
    return A * parts_ * B'
end

"""
    FluxTable(T, d, q, flux_d, flux_q, angles, periods, allowed)

Checks a table and makes the coenergy from it. The tables have a row for each current d and a
column for each current q, one block of rows for each angle.
"""
function FluxTable(T, d, q, flux_d, flux_q, angles, periods, allowed; names = ("d", "q"),
        fluxes = names)
    n, m = length(d), length(q)
    rises(v) = all(k -> v[k + 1] > v[k], 1:(length(v) - 1))
    n >= 2 && m >= 2 && rises(d) && rises(q) ||
        refuse(T, "the currents of the table have to rise, with at least two values each.")
    isodd(angles) || refuse(T, "the number of angles has to be odd, not $angles.")
    for (name, v) in (("table_flux_d", flux_d), ("table_flux_q", flux_q))
        size(v) == (n * angles, m) ||
            refuse(T,
                "\"$name\" has $(size(v, 1)) rows and $(size(v, 2)) columns, but $n currents d, $angles angles and $m currents q need $(n * angles) rows and $m columns.")
    end
    0 in d && 0 in q || refuse(T, "the currents of the table have to include zero.")
    mirrored = q[1] == 0
    split_(v) = permutedims(reshape(permutedims(v), m, n, angles), (2, 1, 3))
    fd, fq = split_(flux_d), split_(flux_q)
    if mirrored && angles == 1 && any(!=(0), fq[:, 1, 1])
        k = findfirst(!=(0), fq[:, 1, 1])
        refuse(T,
            "without a current q the flux linkage q has to be zero, but it is $(fq[k, 1, 1]) V*s at d = $(d[k]) A.",
            "A table with negative currents q can have such values.")
    end
    if mirrored && angles > 1
        # mirrored means the opposite angle, so without a current q both angles have to agree
        size_ = max(maximum(abs, fd), maximum(abs, fq))
        for a in 2:angles, k in 1:n

            o = angles + 2 - a
            abs(fd[k, 1, a] - fd[k, 1, o]) + abs(fq[k, 1, a] + fq[k, 1, o]) <= 1e-9size_ ||
                refuse(T,
                    "at d = $(d[k]) A and q = 0 the angles number $a and $o are not mirror images of each other.",
                    "Give the table with negative currents q as well.")
        end
    end
    w, cross = zeros(n, m, angles), zeros(n, m, angles)
    for a in 1:angles
        along_d = reduce(hcat, (gains(d, fd[:, j, a]) for j in 1:m))
        along_q = permutedims(reduce(hcat, (gains(q, fq[k, :, a]) for k in 1:n)))
        round_trips(T, d, q, fd, fq, along_d, along_q, a, allowed, names, fluxes)
        w[:, :, a] = best_potential(along_d, along_q)
        zero_ = findfirst(==(0), d), findfirst(==(0), q)
        w[:, :, a] .-= w[zero_..., a]
        over_q = permutedims(reduce(hcat, (slopes_of(q, fd[k, :, a]) for k in 1:n)))
        over_d = reduce(hcat, (slopes_of(d, fq[:, j, a]) for j in 1:m))
        cross[:, :, a] = (over_q + over_d) / 2
        # by symmetry, no flux linkage d changes with q where q is zero
        mirrored && angles == 1 && (cross[:, 1, a] .= 0)
    end
    if mirrored && angles > 1
        opposite = [1; angles:-1:2]
        cross[:, 1, :] = (cross[:, 1, :] - cross[:, 1, opposite]) / 2
    end
    table = FluxTable(d, q, w, fd, fq, cross, periods, mirrored, 1.0)
    least = smallest_inductance(T, table, names)
    return FluxTable(d, q, w, fd, fq, cross, periods, mirrored, least)
end
"""
Refuses a table with which a round trip of the currents would give energy from nothing. It names the
place where the table is most wrong, because a single bad value also disturbs its neighbours.
"""
function round_trips(T, d, q, fd, fq, along_d, along_q, a, allowed, names, fluxes)
    place(k, j) = "between $(names[1]) = $(d[k]) and $(d[k + 1]) A, $(names[2]) = $(q[j]) and $(q[j + 1]) A" *
                  (size(fd, 3) > 1 ? ", angle number $a" : "")
    worst, where_, energy = 0.0, (1, 1), 0.0
    # Large currents first: if one half is a mirror image, the place lies in the half that was given.
    pieces = [(k, j) for j in (length(q) - 1):-1:1 for k in (length(d) - 1):-1:1]
    own_slopes(k, j) = (
        (fd[k + 1, j, a] - fd[k, j, a] + fd[k + 1, j + 1, a] - fd[k, j + 1, a]) /
        2(d[k + 1] - d[k]),
        (fq[k, j + 1, a] - fq[k, j, a] + fq[k + 1, j + 1, a] - fq[k + 1, j, a]) /
        2(q[j + 1] - q[j]))
    for (k, j) in pieces
        own_d, own_q = own_slopes(k, j)
        own_d > 0 && own_q > 0 ||
            refuse(T,
                "$(place(k, j)) the flux linkage $(fluxes[own_d > 0 ? 2 : 1]) does not rise with its own current, which no machine can do.")
    end
    for (k, j) in pieces
        gain = abs(along_d[k, j] + along_q[k + 1, j] - along_d[k, j + 1] - along_q[k, j])
        part = gain / (sqrt(prod(own_slopes(k, j))) * (d[k + 1] - d[k]) * (q[j + 1] - q[j]))
        part > (1 + 1e-9) * worst && ((worst, where_, energy) = (part, (k, j), 1.5gain))
    end
    worst <= allowed ||
        refuse(T,
            "$(place(where_...)) a round trip of both currents would give $(round(energy; sigdigits = 2)) J from nothing.",
            "The change of the flux linkage $(fluxes[1]) with the $(names[2] == "q" ? "current q" : names[2]) has to equal that of the flux linkage $(fluxes[2]) with the $(names[1] == "d" ? "current d" : names[1]). Check these points, or allow a larger mismatch.")
end
"The smallest inductance of the table in any direction. Refuses one that is not above zero."
function smallest_inductance(T, b::FluxTable, names)
    least = Inf
    n = size(b.w, 3)
    for turn in (n == 1 ? (0.0,) : range(0, 2pi / b.periods; length = 4n + 1)),
        k in 1:(length(b.d) - 1), j in 1:(length(b.q) - 1), r in 0:4, s in 0:4
        d = b.d[k] + r / 4 * (b.d[k + 1] - b.d[k])
        q = b.q[j] + s / 4 * (b.q[j + 1] - b.q[j])
        c = coenergy(b, d, q, turn)
        half, off = (c.dd + c.qq) / 2, hypot((c.dd - c.qq) / 2, c.dq)
        half - off > 0 ||
            refuse(T,
                "near $(names[1]) = $(round(d; sigdigits = 4)) A and $(names[2]) = $(round(q; sigdigits = 4)) A the inductance is not above zero in every direction, so the flux linkages would not say which currents flow.",
                "Points closer together or smoother values help.")
        least = min(least, half - off)
    end
    return least
end

"Values, first and second slopes of the four polynomials for a piece with the length h."
function shapes(r, h)
    return ((1 - 3r^2 + 2r^3, h * (r - 2r^2 + r^3), 3r^2 - 2r^3, h * (r^3 - r^2)),
        (6 * (r^2 - r) / h, 1 - 4r + 3r^2, 6 * (r - r^2) / h, 3r^2 - 2r),
        ((12r - 6) / h^2, (6r - 4) / h, (6 - 12r) / h^2, (6r - 2) / h))
end
function piece_of(x, v)
    k = 1
    while k < length(x) - 1 && v > x[k + 1]
        k += 1
    end
    return k
end
"The weight of angle number j at the electrical angle, and the slope of the weight."
function angle_weight(b::FluxTable, turn, j)
    n = size(b.w, 3)
    n == 1 && return one(turn), zero(turn)
    q = b.periods * turn - 2pi * (j - 1) / n
    value, slope = one(turn), zero(turn)
    for m in 1:((n - 1) ÷ 2)
        s, c = sincos(m * q)
        value += 2c
        slope -= 2m * b.periods * s
    end
    return value / n, slope / n
end
"""
The coenergy and its slopes over d and q, the second slopes, and the slopes over the electrical
angle: of the coenergy itself and of both flux linkages.
"""
function coenergy(b::FluxTable, d, q, turn)
    # a table for q >= 0 is mirrored: the same coenergy for -q and the opposite angle
    side = b.mirrored && q < 0 ? -1.0 : 1.0
    q, turn = side * q, side * turn
    k, j = piece_of(b.d, d), piece_of(b.q, q)
    h, g = b.d[k + 1] - b.d[k], b.q[j + 1] - b.q[j]
    D, Q = shapes((d - b.d[k]) / h, h), shapes((q - b.q[j]) / g, g)
    none = zero(d) + zero(q) + zero(turn)
    w = wd = wq = dd = dq = qq = t = td = tq = none
    for a in axes(b.w, 3)
        weight, swing = angle_weight(b, turn, a)
        for (s, jj) in ((1, j), (3, j + 1)), (r, kk) in ((1, k), (3, k + 1))

            v, vd, vq, vc = b.w[kk, jj, a], b.flux_d[kk, jj, a], b.flux_q[kk, jj, a],
            b.cross[kk, jj, a]
            # the polynomial for order m in d and order n in q
            part(m, n) = Q[n][s] * (D[m][r] * v + D[m][r + 1] * vd) +
                         Q[n][s + 1] * (D[m][r] * vq + D[m][r + 1] * vc)
            p, pd, pq = part(1, 1), part(2, 1), part(1, 2)
            w += weight * p
            wd += weight * pd
            wq += weight * pq
            dd += weight * part(3, 1)
            dq += weight * part(2, 2)
            qq += weight * part(1, 3)
            t += swing * p
            td += swing * pd
            tq += swing * pq
        end
    end
    return (; w, d = wd, q = side * wq, dd, dq = side * dq, qq, turn = side * t,
        turn_d = side * td, turn_q = tq)
end

"The lowest and the highest current q of the table."
range_q(b::FluxTable) = (b.mirrored ? -b.q[end] : b.q[1], b.q[end])
"The current q that belongs to a flux linkage q at a given d, and whether it lies within the table."
function best_q(b::FluxTable, d, flux_q, turn)
    low, high = range_q(b)
    coenergy(b, d, high, turn).q <= flux_q && return high + zero(flux_q), false
    coenergy(b, d, low, turn).q >= flux_q && return low + zero(flux_q), false
    found = rising_zero((low + high) / 2 + zero(flux_q + d), low, high) do q
        c = coenergy(b, d, q, turn)
        return c.q - flux_q, c.qq
    end
    return found, true
end
"What the flux linkage d has too much at a given d, with the best q, and its slope."
function excess_d(b::FluxTable, d, flux_d, flux_q, turn)
    q, free = best_q(b, d, flux_q, turn)
    c = coenergy(b, d, q, turn)
    return c.d - flux_d, free ? c.dd - c.dq^2 / c.qq : c.dd
end
"The current d that belongs to both flux linkages, and whether it lies within the table."
function best_d(b::FluxTable, flux_d, flux_q, turn)
    low, high = b.d[1], b.d[end]
    none = zero(flux_d + flux_q)
    excess_d(b, high + none, flux_d, flux_q, turn)[1] <= 0 && return high + none, false
    excess_d(b, low + none, flux_d, flux_q, turn)[1] >= 0 && return low + none, false
    return rising_zero(d -> excess_d(b, d, flux_d, flux_q, turn), (low + high) / 2 + none, low, high),
    true
end
"""
From the flux linkages d and q at an electrical angle: both currents, the energy, and the part of
the torque that comes from the change with the angle. All per 3/2, the torque also per pair of poles.

The currents are where flux_d d + flux_q q less the coenergy is largest. The coenergy curves upward
in every direction, so there is exactly one such place, and it lies between known bounds: first for
q at a given d, then for d. If it lies on the border of the table, what is left of the flux
linkages goes into a constant inductance.
"""
function from_flux(b::FluxTable, flux_d, flux_q, turn)
    d, free_d = best_d(b, flux_d, flux_q, turn)
    q, free_q = best_q(b, d, flux_q, turn)
    c = coenergy(b, d, q, turn)
    rest_d, rest_q = free_d ? zero(d) : flux_d - c.d, free_q ? zero(q) : flux_q - c.q
    more_d, more_q = rest_d / b.end_inductance, rest_q / b.end_inductance
    # On a border the other current still follows, which the energy has to know.
    lean_d = !free_d && free_q ? c.dq / c.qq : zero(d)
    lean_q = !free_q && free_d ? c.dq / c.dd : zero(q)
    energy = flux_d * d + flux_q * q - c.w + (rest_d * more_d + rest_q * more_q) / 2
    pull = c.turn + more_d * (c.turn_d - lean_d * c.turn_q) +
           more_q * (c.turn_q - lean_q * c.turn_d)
    return (;
        d = d + more_d - more_q * lean_q, q = q + more_q - more_d * lean_d, energy, pull)
end

# ---------------------------------------------------------------- the machine

"A permanent-magnet or reluctance machine whose flux linkages come from a table."
struct PermanentMagnetTableMachine <: SignalBlock
    resistance::Float64
    current_d::Vector{Float64}
    current_q::Vector{Float64}
    flux_d::Matrix{Float64}
    flux_q::Matrix{Float64}
    angles::Int
    angle_periods::Int
    torque::Matrix{Float64}
    allowed_mismatch::Float64
    zero_inductance::Float64
    pole_pairs::Int
    connection::String
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
    table::FluxTable
    ripple::Array{Float64, 3}        # torque of its own table less the one that fits to the flux
end
# A synthetic machine with saturation and cross-coupling. The flux linkages are the slopes of one
# function, 0.15e-3 (d^2 + q^2)/2 + 19 sqrt(1 + ((d + 100)/120)^2 + (q/110)^2).
const TABLE_D = [-200.0, -150, -100, -50, 0, 50]
const TABLE_Q = [0.0, 40, 80, 120, 160, 200]
table_root(d, q) = sqrt(1 + ((d + 100) / 120)^2 + (q / 110)^2)
const TABLE_FLUX_D = [round(0.15e-3d + 19 * (d + 100) / 120^2 / table_root(d, q); digits = 6)
                      for d in TABLE_D, q in TABLE_Q]
const TABLE_FLUX_Q = [round(0.15e-3q + 19q / 110^2 / table_root(d, q); digits = 6)
                      for d in TABLE_D, q in TABLE_Q]
function settings(::Type{<:PermanentMagnetTableMachine})
    [resistance(0.02),
        Setting("current_d", :numbers, TABLE_D; unit = "A",
            help = "Currents d of the table, rising, with zero among them"),
        Setting("current_q", :numbers, TABLE_Q; unit = "A",
            help = "Currents q of the table, rising. If they begin at zero, the other half is the mirror image"),
        Setting("flux_d", :table, TABLE_FLUX_D; unit = "V*s",
            help = "Flux linkage d: a row for each current d and a column for each current q. With several angles, one block of rows after the other"),
        Setting("flux_q", :table, TABLE_FLUX_Q; unit = "V*s",
            help = "Flux linkage q in the same places"),
        Setting("angles", :whole, 1; smallest = 1.0, largest = 99.0,
            help = "Number of angles in the table, odd and evenly spread over one period of the angle. 1 for a flux that is the same for all angles"),
        Setting("angle_periods", :whole, 6; smallest = 1.0,
            help = "How often the table repeats in one electrical turn"),
        Setting("torque", :table, zeros(0, 0); unit = "N*m",
            help = "Torque in the same places, if it was calculated or measured as well. An empty table means the torque that fits to the flux linkages. On average over the angles both have to agree. Only this table can hold the torque without any current, because the flux linkages do not show it"),
        Setting("allowed_mismatch", :number, 0.1; NONNEGATIVE...,
            help = "How well the tables have to fit together: the largest contradiction between flux d and flux q as a part of the inductance, and between torque and flux as a part of the largest torque"),
        zero_inductance(0.1e-3), pole_pairs(4), CONNECTION, LOSS_SETTINGS...]
end
function PermanentMagnetTableMachine(
        resistance, d, q, flux_d, flux_q, angles, periods, torque,
        allowed, zero_inductance, pole_pairs, connection, losses::Vararg{Any, 6})
    T = PermanentMagnetTableMachine
    table = FluxTable(T, d, q, flux_d, flux_q, angles, periods, allowed)
    return T(
        resistance, d, q, flux_d, flux_q, angles, periods, torque, allowed, zero_inductance,
        pole_pairs, connection, losses..., table,
        torque_ripple(T, table, torque, pole_pairs, allowed))
end
"The torque of its own table less the one that fits to the flux linkages, at all points."
function torque_ripple(T, b::FluxTable, torque, pole_pairs, allowed)
    n, m, angles = size(b.w)
    isempty(torque) && return zeros(n, m, 0)
    size(torque) == (n * angles, m) ||
        refuse(T,
            "\"torque\" has $(size(torque, 1)) rows and $(size(torque, 2)) columns, but the flux linkages have $(n * angles) and $m.")
    given = permutedims(reshape(permutedims(torque), m, n, angles), (2, 1, 3))
    fits = [begin
                c = coenergy(b, b.d[k], b.q[j], 2pi * (a - 1) / angles / b.periods)
                1.5pole_pairs * (c.d * b.q[j] - c.q * b.d[k] + c.turn)
            end
            for k in 1:n, j in 1:m, a in 1:angles]
    rest, largest = given - fits, maximum(abs, fits)
    for j in 1:m, k in 1:n

        mean_ = sum(rest[k, j, :]) / angles
        abs(mean_) <= allowed * largest ||
            refuse(T,
                "at d = $(b.d[k]) A and q = $(b.q[j]) A the torque is on average $(round(abs(mean_); sigdigits = 3)) N*m $(mean_ > 0 ? "larger" : "smaller") than the flux linkages allow, so a turning machine would make energy from nothing or lose it.",
                "Check whether the number of pole pairs and the factor 3/2 are the same in both tables.")
    end
    return rest
end
function about(::Type{<:PermanentMagnetTableMachine})
    About("Permanent-magnet machine from tables"; group = "Machines",
        help = "A permanent-magnet or reluctance machine whose flux linkages were calculated or measured, with saturation, cross-coupling and, with several angles, the ripple of the torque. A table that no machine can have is refused, with the place. Beyond the table it goes on with the smallest inductance in it. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are.",
        source = "Currents and torque as slopes of one energy function: J. Li, T. Foißner, F. Martin, A. Piippo, M. Hinkkanen, Gradient Networks for Magnetic Modeling of Synchronous Machines, arXiv 2602.14947. The function through the points of a table is derived here. $IRON_SOURCE",
        symbol = "pmsm")
end
"The part of the torque that only its own table knows, in straight lines between the currents."
function own_torque(b::PermanentMagnetTableMachine, d, q, turn)
    isempty(b.ripple) && return zero(d)
    t = b.table
    side = t.mirrored && q < 0 ? -1.0 : 1.0
    d, q, turn = clamp(d, t.d[1], t.d[end]), clamp(side * q, t.q[1], t.q[end]), side * turn
    k, j = piece_of(t.d, d), piece_of(t.q, q)
    r, s = (d - t.d[k]) / (t.d[k + 1] - t.d[k]), (q - t.q[j]) / (t.q[j + 1] - t.q[j])
    sum_ = zero(d) + zero(q)
    for a in axes(b.ripple, 3)
        weight, _ = angle_weight(t, turn, a)
        sum_ += weight *
                ((1 - r) * ((1 - s) * b.ripple[k, j, a] + s * b.ripple[k, j + 1, a]) +
                 r * ((1 - s) * b.ripple[k + 1, j, a] + s * b.ripple[k + 1, j + 1, a]))
    end
    return side * sum_
end
