# Linear equations of a network, where each bus knows only its neighbours.
#
# Every unknown is a pair of numbers, such as a voltage with its real and imaginary part, so every
# coefficient is a small matrix of two rows and two columns. The buses are eliminated in an order
# that is found once: next always comes the bus with the fewest neighbours left. Each elimination
# joins these neighbours with each other, so it is known beforehand which numbers will ever be
# needed, and where each stands. Afterwards the equations are solved for new coefficients with the
# same places, without looking for anything and without new memory.
#
# There is no search for the largest pivot. In a network the coefficient of a bus itself is as
# large as those to its neighbours together, or almost, so this is usual there.

"A matrix [a b; c d] as (a, b, c, d)."
const Pair_{T} = NTuple{4, T}
@inline times(p, q) = (p[1] * q[1] + p[2] * q[3], p[1] * q[2] + p[2] * q[4],
    p[3] * q[1] + p[4] * q[3], p[3] * q[2] + p[4] * q[4])
@inline times(p, v::Complex) = complex(p[1] * real(v) + p[2] * imag(v), p[3] * real(v) +
                                                                        p[4] * imag(v))
@inline less(p, q) = (p[1] - q[1], p[2] - q[2], p[3] - q[3], p[4] - q[4])
@inline function inverse(p)
    d = p[1] * p[4] - p[2] * p[3]
    return (p[4] / d, -p[2] / d, -p[3] / d, p[1] / d)
end
"Multiplication by the complex number y, and by q after taking the conjugate."
@inline as_pair(y) = (real(y), -imag(y), imag(y), real(y))
@inline as_pair(y, q) = (
    real(y) + real(q), -imag(y) + imag(q), imag(y) + imag(q), real(y) - real(q))

"""
The order in which buses are eliminated. Step `k` eliminates the bus `bus[k]`. Its neighbours that are
left then are the steps `later[first[k]:(first[k + 1] - 1)]`. In the list of coefficients come first
those of each bus with itself, then for each entry of `later` that from the row of `k` to the column of
the other, then all in the other direction. `plan` says where each product of an elimination belongs.
"""
struct Elimination
    bus::Vector{Int}
    step::Vector{Int}
    first::Vector{Int}
    later::Vector{Int}
    plan::Vector{Int}
end
Base.length(e::Elimination) = length(e.bus) + 2 * length(e.later)
function Elimination(n, ties)
    near = [Set{Int}() for _ in 1:n]
    for (a, b) in ties
        a == b || (push!(near[a], b); push!(near[b], a))
    end
    # buses by the number of their neighbours; an entry that has become old is passed over
    waiting = [Int[] for _ in 0:n]
    foreach(k -> push!(waiting[length(near[k]) + 1], k), n:-1:1)
    bus, step, lists = Int[], zeros(Int, n), Vector{Int}[]
    low = 1
    while length(bus) < n
        while isempty(waiting[low])
            low += 1
        end
        k = pop!(waiting[low])
        step[k] == 0 && length(near[k]) == low - 1 || continue
        push!(bus, k)
        step[k] = length(bus)
        push!(lists, collect(near[k]))
        for a in near[k]
            union!(near[a], near[k])
            delete!(near[a], a)
            delete!(near[a], k)
            push!(waiting[length(near[a]) + 1], a)
            low = min(low, length(near[a]) + 1)
        end
    end
    lists = [sort!([step[a] for a in q]) for q in lists]
    first_ = cumsum([1; length.(lists)])
    e = Elimination(bus, step, first_, reduce(vcat, lists; init = Int[]), Int[])
    for q in lists, a in q, b in q
        push!(e.plan, place_of(e, a, b))
    end
    return e
end
"Where the coefficient from the row of step `a` to the column of step `b` stands."
function place_of(e::Elimination, a, b)
    a == b && return a
    k, other = minmax(a, b)
    range = e.first[k]:(e.first[k + 1] - 1)
    i = searchsortedfirst(view(e.later, range), other)
    i <= length(range) && e.later[range[i]] == other || error("these buses never meet")
    return length(e.bus) + range[i] + (a < b ? 0 : length(e.later))
end
"The same for two buses."
between(e::Elimination, i, j) = place_of(e, e.step[i], e.step[j])

"Eliminate all buses. The coefficients `m` are replaced by the factors."
function eliminate!(m, e::Elimination)
    n, l, p = length(e.bus), length(e.later), 0
    @inbounds for k in 1:n
        m[k] = inverse(m[k])
        range = e.first[k]:(e.first[k + 1] - 1)
        for i in range
            factor_ = times(m[n + l + i], m[k])
            m[n + l + i] = factor_
            for j in range
                p += 1
                q = e.plan[p]
                m[q] = less(m[q], times(factor_, m[n + j]))
            end
        end
    end
    return m
end
"Solve for the right side `r`, given bus by bus. The solution takes its place. `s` is memory of the same length."
function substitute!(r, s, m, e::Elimination)
    n, l = length(e.bus), length(e.later)
    @inbounds for k in 1:n
        s[k] = r[e.bus[k]]
    end
    @inbounds for k in 1:n, i in e.first[k]:(e.first[k + 1] - 1)

        s[e.later[i]] -= times(m[n + l + i], s[k])
    end
    @inbounds for k in n:-1:1
        v = s[k]
        for i in e.first[k]:(e.first[k + 1] - 1)
            v -= times(m[n + i], s[e.later[i]])
        end
        s[k] = times(m[k], v)
        r[e.bus[k]] = s[k]
    end
    return r
end
