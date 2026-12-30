# A position of the valves as numbers, and the store for what has been worked out for it.

ison(gate::Bool) = gate
ison(gate) = gate > 0.5

# One bit for each valve, 16 of them in a number. A Float64 could hold 53, but a stiff solver may
# vary every state by some millionths of its value to find slopes, and rounding has to absorb that.
const BITS = 16
words(valves) = cld(valves, BITS)
word(z) = unsafe_trunc(UInt64, clamp(Float64(round(z)), 0.0, 2.0^BITS - 1))
function packed(closed)
    z = zeros(words(length(closed)))
    for j in eachindex(closed)
        closed[j] && (z[cld(j, BITS)] += 2.0^mod(j - 1, BITS))
    end
    return z
end
bit(z, j) = isodd(word(z[cld(j, BITS)]) >> mod(j - 1, BITS))
unpacked(z, valves) = Bool[bit(z, j) for j in 1:valves]

"""
Values that belong to positions of the valves. Reading takes no lock: a new value goes into a
copy of the table, which then replaces the old one. That is cheap, because a circuit meets few
positions and each of them once.
"""
mutable struct Store{V}
    @atomic table::Dict{UInt64, Vector{Pair{Vector{UInt64}, V}}}
    const lock::ReentrantLock
end
function Store{V}() where {V}
    Store{V}(Dict{UInt64, Vector{Pair{Vector{UInt64}, V}}}(), ReentrantLock())
end

# With up to 64 valves the key is the position itself.
function key(z, n)
    k = zero(UInt64)
    @inbounds for i in 1:n
        k = ((k << BITS) | (k >> (64 - BITS))) ⊻ word(z[i])
    end
    return k
end
function same(bits, z)
    @inbounds for i in eachindex(bits)
        bits[i] == word(z[i]) || return false
    end
    return true
end
function lookup(table, k, z)
    row = get(table, k, nothing)
    row === nothing && return nothing
    for q in row
        same(q.first, z) && return q.second
    end
    return nothing
end

"""
The value for the position in the first numbers of `z`. A new one is `make(circuit, closed)`.
"""
@inline function fetch!(make, s::Store, circuit, z)
    n = words(length(circuit.valves))
    k = key(z, n)
    found = lookup((@atomic s.table), k, z)
    return found === nothing ? learn!(make, s, circuit, k, z, n) : found
end
@noinline function learn!(make, s::Store{V}, circuit, k, z, n)::V where {V}
    value = make(circuit, unpacked(z, length(circuit.valves)))
    return lock(s.lock) do
        found = lookup((@atomic s.table), k, z)      # another thread may have been faster
        found === nothing || return found
        table, bits = copy(@atomic s.table), UInt64[word(z[i]) for i in 1:n]
        table[k] = push!(copy(get(table, k, Pair{Vector{UInt64}, V}[])), bits => value)
        @atomic s.table = table
        return value
    end
end
kept(s::Store) = [q.second for row in values(@atomic s.table) for q in row]
