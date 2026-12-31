# Parts with a law of their own: a varistor, an exponential diode, a resistor that a signal sets, or
# a source whose value is a function of voltages and currents elsewhere.
#
# A law of two terminals is seen through waves. With a resistance r > 0, let a = v + r i and
# b = v - r i. If the current rises with the voltage, b follows from a with a slope between -1 and
# 1, however steep or flat the law is, and it does not matter which of the two it gives. For the
# network the law is a source b behind the resistance r, so the matrices of a position stay
# constant. They give a = S b + c, and what remains is a = S f(a) + c for all laws together. A
# passive network makes S no longer than one, measured with the weights 1/r (that is what passive
# means for waves), so the problem rises everywhere and has one solution.
#
# r changes nothing in the solution. If it is what the network shows to the law, then a does not
# depend on b of the same law, and one law alone is solved in a single step. So each position has
# resistances of its own.
#
# A source that is a function of other quantities y takes part in the same way: y = S m + c and
# m = f(y). Nothing says that such a problem has a solution, or only one.

# A network holds these lists without naming their types. Only the functions that take one list are
# compiled for a new law, and not the whole solver for each mixture of laws.
"The laws of one type, with what the solver needs of each."
struct Rules{F}
    f::Vector{F}
    number::Vector{Int}          # among the laws of the network
    wave::Bool                   # a law of two terminals, or else a source that is a function
    current::Vector{Bool}        # does it give the voltage over the current?
    signals::Vector{Vector{Int}}
    asks::Vector{UnitRange{Int}} # places of what it reads
end
"The signals of a law, as it sees them."
struct Heard{T, U} <: AbstractVector{T}
    u::U
    places::Vector{Int}
end
Heard(u, places) = Heard{eltype(u), typeof(u)}(u, places)
Base.size(s::Heard) = size(s.places)
Base.@propagate_inbounds Base.getindex(s::Heard, i::Int) = s.u[s.places[i]]

"The laws of a list of parts, sorted by type, and how many quantities they read."
function rules(parts)
    list, n = [k for (k, p) in enumerate(parts) if haslaw(p)], 0
    groups = Dict{Any, Vector{Tuple{Int, UnitRange{Int}}}}()
    order = Any[]
    for (j, k) in enumerate(list)
        p = parts[k]
        m = p.kind === :N ? 1 : length(p.law.reads)
        key = (typeof(p.law.f), p.kind === :N, m)
        haskey(groups, key) || push!(order, key)
        push!(get!(groups, key, []), (j, (n + 1):(n + m)))
        n += m
    end
    made = map(order) do key
        own = groups[key]
        laws = [parts[list[j]].law for (j, _) in own]
        return Rules{key[1]}([q.f for q in laws], first.(own), key[2],
            [q.over === :current for q in laws], [q.signals for q in laws], last.(own))
    end
    return list, collect(Any, made), n
end

"How the laws are joined in one position: y = S m + K [x; u; 0; 1], with waves of the resistances `r`."
mutable struct Joint
    const S::Matrix{Float64}
    const K::Matrix{Float64}
    const r::Vector{Float64}     # for each law, 0 for a source that is a function
    const w::Vector{Float64}           # weight of each quantity y, 0 where the first guess decides
end

# ---------------------------------------------------------------- matched resistances

# So much may a matched resistance differ from the usual one. A law across a source sees none at all,
# but with a tiny one the current would be lost in the rounding of the waves.
const FAR = 1e3

"""
The joint of the laws from the rows of a position, and the matrix that turns [x; u; m; 1] with
matched waves into the one with the waves of the usual resistances.
"""
function joint(c, W, before, nz)
    J = before .+ eachindex(c.laws)
    usual = [c.parts[k].kind === :N ? c.parts[k].val : 0.0 for k in c.laws]
    Y = zeros(c.asked, nz)
    n = 0
    for (j, k) in enumerate(c.laws)
        p = c.parts[k]
        if p.kind === :N
            Y[n += 1, :] = W[2k - 1, :] + usual[j] * W[2k, :]
        else
            for (m, quantity) in p.law.reads
                Y[n += 1, :] = W[quantity === :i ? 2m : 2m - 1, :]
            end
        end
    end
    of = [j for (j, k) in enumerate(c.laws) for _ in 1:asks(c.parts[k])]     # the law of each row of Y
    M, r = Matrix(1.0I, nz, nz), copy(usual)
    for _ in 1:2, (i, j) in enumerate(of)

        r[j] > 0 || continue
        s = Y[i, J[j]]
        abs(s) < 1e-3 && continue
        new = r[j] * (1 + clamp(s, -1, 1 - 1e-15)) / (1 - clamp(s, -1 + 1e-15, 1 - 1e-15))
        new = clamp(new, usual[j] / FAR, usual[j] * FAR)
        # b = (1 - r/new)/2 a' + (1 + r/new)/2 b' and a = (1 + r/new)/2 a' + (1 - r/new)/2 b'
        P, Q = (1 + r[j] / new) / 2, (1 - r[j] / new) / 2
        row = Y[i, :]
        row[J[j]] = s * P - Q
        row ./= P - s * Q                     # a' from [x; u; m'; 1]
        step = Q * row                        # and b
        step[J[j]] += P
        column = Y[:, J[j]]
        Y[:, J[j]] .= 0
        Y .+= column * step'
        Y[i, :] = row
        column = M[:, J[j]]
        M[:, J[j]] .= 0
        M .+= column * step'
        r[j] = new
    end
    w = [r[j] > 0 ? 1 / sqrt(r[j]) : 0.0 for j in of]
    S = Y[:, J]
    Y[:, J] .= 0
    return Joint(S, Y, r, w), M
end

# ---------------------------------------------------------------- one law

"""
The answer b of a law to the wave a, and its slope db/da. `start` is a guess for the voltage, or
for the current if the law is given over that. The third value is the guess for the next time.
"""
function respond(f, current, r, a, s, start)
    # g(q) = v + r i - a rises with a slope of at least one (or r), so the zero is no farther away
    # than the value says.
    scale = current ? r : one(r)
    q = start
    val, g = f(q, s)
    e = current ? val + r * q - a : q + r * val - a
    isfinite(e) || (q = zero(start); (val, g) = f(q, s);
        e = current ? val + r * q - a : q + r * val - a)
    lo, hi = e > 0 ? (q - e / scale, q) : (q, q - e / scale)
    old = oftype(abs(e), Inf)
    for n in 1:300
        finite = isfinite(e) && isfinite(g)
        finite && g < 0 && return oftype(q, NaN), oftype(q, NaN), q       # it falls: not a law for this
        slope = current ? g + r : 1 + r * g
        size_ = current ? abs(val) + abs(r * q) : abs(q) + abs(r * val)
        finite && abs(e) <= 4eps(Float64) * (size_ + abs(a)) && break
        e > 0 ? (hi = q) : (lo = q)
        # An exponential far beyond its knee lets Newton's method advance by some millivolts
        # only. So the bracket is halved whenever a step has brought too little.
        next = finite ? q - e / slope : (lo + hi) / 2
        lo < next < hi && abs(e) < 0.3old || (next = lo + (hi - lo) / 2)
        (next == lo || next == hi) && break
        old = abs(e)
        q = next
        val, g = f(q, s)
        e = current ? val + r * q - a : q + r * val - a
    end
    if isfinite(e) && isfinite(g)
        # a last step, small for the value, which numbers with a derivative need
        d = -e / (current ? g + r : 1 + r * g)
        q, val = q + d, val + g * d
    end
    if current
        return g > r ? (a - 2r * q) : (2val - a), (g - r) / (g + r), q
    end
    isfinite(g) || return 2q - a, -one(q), q
    # of voltage and current one is known better
    return r * g > 1 ? 2q - a : a - 2r * val, (1 - r * g) / (1 + r * g), q
end

# ---------------------------------------------------------------- all laws together

"What the solver needs to remember within one evaluation. Nothing in it outlives the evaluation."
mutable struct Desk{T}
    const y::Vector{T}
    const best::Vector{T}
    const next::Vector{T}
    const m::Vector{T}                 # answers of the laws
    const slopes::Vector{T}            # of m over each y that the law reads
    const e::Vector{T}                 # y - S m - c
    const e1::Vector{T}
    const c::Vector{T}
    const d::Vector{T}
    const A::Matrix{T}
    const start::Vector{T}
    const w::Vector{Float64}
    const dust::Base.RefValue{Float64}   # what counts as nothing, a small part of the states and inputs
end
function Desk{T}(c) where {T}
    n, l = c.asked, length(c.laws)
    v(k) = zeros(T, k)
    return Desk{T}(v(n), v(n), v(n), v(l), v(n), v(n), v(n), v(n), v(n), zeros(T, n, n),
        v(n), zeros(n), Ref(0.0))
end

answer!(list::Vector{Any}, p, desk, y, u) = (for rule in list
    answer!(rule, p, desk, y, u)
end)
function answer!(rule::Rules, p, desk, y, u)
    for k in eachindex(rule.f)
        j, at, s = rule.number[k], rule.asks[k], Heard(u, rule.signals[k])
        if rule.wave
            i = first(at)
            desk.m[j], desk.slopes[i], desk.start[i] = respond(
                rule.f[k], rule.current[k], p.r[j], y[i], s, desk.start[i])
        else
            valued!(desk, rule.f[k], j, at, y, s)
        end
    end
    return nothing
end
function valued!(desk, f, j, at, y, s)
    i = first(at)
    if length(at) == 1
        value, slope = f((y[i],), s)
        desk.m[j], desk.slopes[i] = value, slope[1]
    else
        value, slope = f((y[i], y[i + 1]), s)
        desk.m[j], desk.slopes[i], desk.slopes[i + 1] = value, slope[1], slope[2]
    end
    return nothing
end

# The rest e = y - q (S f(y) + c) and its relative size, weighted.
function rest!(e, c, p, desk, y, u, q)
    answer!(c.rules, p, desk, y, u)
    miss = total = zero(eltype(e))
    for i in eachindex(e)
        v, size_ = desk.c[i], abs(desk.c[i]) + desk.dust[]
        for j in axes(p.S, 2)
            t = p.S[i, j] * desk.m[j]
            v += t
            size_ += abs(t)
        end
        e[i] = y[i] - q * v
        # a sum of such terms is known no better than its largest one
        miss = max(miss, abs(e[i]) / (abs(y[i]) + size_ + floatmin()))
        total += (desk.w[i] * e[i])^2
    end
    return miss, total
end
"The step d of Newton's method for the slopes at hand. Returns whether there is one."
function step!(c, p, desk, q)
    n, A, d = length(desk.e), desk.A, desk.d
    k = 0
    for (j, part) in enumerate(c.laws), _ in 1:asks(c.parts[part])

        k += 1
        for i in 1:n
            A[i, k] = (i == k) - q * p.S[i, j] * desk.slopes[k]
        end
    end
    for i in 1:n
        d[i] = -desk.e[i]
        # rows and columns in the units of the waves
        for k in 1:n
            A[i, k] *= desk.w[i] / desk.w[k]
        end
        d[i] *= desk.w[i]
    end
    eliminate!(A, d) || return false
    for i in 1:n
        d[i] /= desk.w[i]
    end
    return all(isfinite, d)
end
"""
Solve A d = b in place, with b in d. What the equations leave free, such as the voltage between two
laws that both do not conduct, stays as it is.
"""
function eliminate!(A, d)
    n = length(d)
    for k in 1:n
        p = k
        for i in (k + 1):n
            abs(A[i, k]) > abs(A[p, k]) && (p = i)
        end
        if !(abs(A[p, k]) > 1e-13)
            for l in k:n
                A[k, l] = l == k
            end
            for i in (k + 1):n
                A[i, k] = 0
            end
            d[k] = 0
            continue
        end
        if p != k
            for l in k:n
                A[p, l], A[k, l] = A[k, l], A[p, l]
            end
            d[p], d[k] = d[k], d[p]
        end
        for i in (k + 1):n
            f = A[i, k] / A[k, k]
            iszero(f) && continue
            for l in (k + 1):n
                A[i, l] -= f * A[k, l]
            end
            d[i] -= f * d[k]
        end
    end
    for k in n:-1:1
        for l in (k + 1):n
            d[k] -= A[k, l] * d[l]
        end
        d[k] /= A[k, k]
    end
    return true
end
function along(desk, e)
    s = zero(eltype(e))
    for i in eachindex(e)
        s += desk.w[i]^2 * e[i] * desk.d[i]
    end
    return s
end
move!(to, y, t, d) = (for i in eachindex(y)
        to[i] = y[i] + t * d[i]
    end; nothing)

const DONE = 2e-14
"Newton's method as it is, from the point in `desk.y`. The best point is left there."
function plain!(c, p, desk, u, q, most)
    miss, _ = rest!(desk.e, c, p, desk, desk.y, u, q)
    least = miss
    copyto!(desk.best, desk.y)
    for _ in 1:most
        least < DONE && break
        step!(c, p, desk, q) || break
        move!(desk.y, desk.y, 1, desk.d)
        miss, _ = rest!(desk.e, c, p, desk, desk.y, u, q)
        miss < least && ((least = miss); copyto!(desk.best, desk.y))
        isfinite(miss) || break
    end
    copyto!(desk.y, desk.best)
    return least
end
"""
Newton's method with a search along each step. For laws that rise the product of rest and step
grows along the step, so its zero is found by halving, and beyond it the step leads away again.
"""
function careful!(c, p, desk, u, q, most)
    miss, now = rest!(desk.e, c, p, desk, desk.y, u, q)
    least = miss
    copyto!(desk.best, desk.y)
    for _ in 1:most
        least < DONE && break
        step!(c, p, desk, q) || break
        p0 = along(desk, desk.e)
        move!(desk.next, desk.y, 1, desk.d)
        miss, then = rest!(desk.e1, c, p, desk, desk.next, u, q)
        p1 = along(desk, desk.e1)
        if !(p1 <= 0.3abs(p0) || then < now / 4)
            lo, hi, plo, phi = 0.0, 1.0, Float64(p0), Float64(p1)
            for m in 1:40
                t = isfinite(phi) && isodd(m) ?
                    clamp(lo - plo * (hi - lo) / (phi - plo), lo + 0.05(hi - lo), hi -
                                                                                  0.05(hi -
                                                                                       lo)) :
                    (lo + hi) / 2
                move!(desk.next, desk.y, t, desk.d)
                miss, then = rest!(desk.e1, c, p, desk, desk.next, u, q)
                pt = Float64(along(desk, desk.e1))
                abs(pt) <= 0.3abs(p0) && break
                pt > 0 ? ((hi, phi) = (t, pt)) : ((lo, plo) = (t, pt))
            end
        end
        copyto!(desk.y, desk.next)
        copyto!(desk.e, desk.e1)
        now = then
        miss < least && ((least = miss); copyto!(desk.best, desk.y))
        isfinite(miss) || break
    end
    copyto!(desk.y, desk.best)
    return least
end

"""
    answers!(u, circuit, joint, x, desk)

Solve all laws and write their answers behind the inputs in `u`. Returns whether it was possible;
if not, the answers are no numbers. The result depends on x and u only.
"""
function answers!(u, c, p, x, desk)
    isempty(c.laws) && return true
    before = c.inputs
    for j in eachindex(c.laws)
        u[before + j] = 0
    end
    big = zero(eltype(desk.c))
    outside = 0.0
    for v in x
        outside = max(outside, Float64(abs(v)))
    end
    for j in 1:before
        isfinite(u[j]) && (outside = max(outside, Float64(abs(u[j]))))
    end
    desk.dust[] = 1e-6 * outside
    for i in eachindex(desk.c)
        v = p.K[i, end] + zero(eltype(desk.c))
        for j in eachindex(x)
            v += p.K[i, j] * x[j]
        end
        for j in 1:before
            v += p.K[i, length(x) + j] * u[j]
        end
        desk.c[i] = v
        big = max(big, abs(p.w[i] * v))
    end
    # A quantity that a function reads has no resistance and so no weight of its own.
    for i in eachindex(desk.w)
        desk.w[i] = p.w[i] > 0 ? p.w[i] :
                    1 / max(1e-6, Float64(abs(desk.c[i]))) * max(1.0, Float64(big))
    end
    ok = all(isfinite, desk.c) && search!(c, p, desk, u) && sensible(c, p, desk, u)
    if ok
        if eltype(desk.y) !== Float64
            # numbers that carry a derivative get it from a last step
            rest!(desk.e, c, p, desk, desk.y, u, 1)
            step!(c, p, desk, 1) && move!(desk.y, desk.y, 1, desk.d)
        end
        answer!(c.rules, p, desk, desk.y, u)
        ok = all(isfinite, desk.m)
    end
    for j in eachindex(c.laws)
        u[before + j] = ok ? desk.m[j] : oftype(desk.m[j], NaN)
    end
    return ok
end
# A voltage source across an exponential diode has no answer. Waves then grow until the voltage is
# lost in their rounding, and that looks like a solution. So if they have grown far beyond what
# comes from outside, the rest is compared with that.
function sensible(c, p, desk, u)
    size_(v) = maximum(i -> Float64(desk.w[i] * abs(v[i])), eachindex(v))
    size_(desk.y) <= 1e6size_(desk.c) && return true
    rest!(desk.e, c, p, desk, desk.y, u, 1)
    found = size_(desk.e)
    fill!(desk.d, 0)
    fill!(desk.start, 0)
    rest!(desk.e1, c, p, desk, desk.d, u, 1)               # what the laws give without any waves
    fine = found <= 1e-6 * max(size_(desk.e1), size_(desk.c))
    # A refusal looks at the answers of the laws, so they have to be those of the waves found.
    fine || rest!(desk.e, c, p, desk, desk.y, u, 1)
    return fine
end
function search!(c, p, desk, u)
    fill!(desk.start, 0)
    copyto!(desk.y, desk.c)
    plain!(c, p, desk, u, 1, 10) < 10DONE && return true
    careful!(c, p, desk, u, 1, 40) < 1e-12 && return true
    # The way out: S made shorter by a factor below one has exactly one solution that is easy to
    # find. From there the factor goes to one.
    fill!(desk.y, 0)
    gap, cut = 1.0, 0.1
    from = copy(desk.y)
    for _ in 1:60
        now = gap * cut < 1e-9 ? 0.0 : gap * cut
        copyto!(desk.y, from)
        found = plain!(c, p, desk, u, 1 - now, 8)
        found < 1e-11 || (found = careful!(c, p, desk, u, 1 - now, 25))
        if found < 1e-10
            now == 0 && return true
            copyto!(from, desk.y)
            gap, cut = now, max(cut^1.5, 1e-3)
        else
            cut = cut^0.4
            cut > 0.995 && break
        end
    end
    copyto!(desk.y, from)
    return careful!(c, p, desk, u, 1, 60) < 1e-10
end
