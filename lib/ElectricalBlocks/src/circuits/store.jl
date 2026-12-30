# What has been worked out for a position is kept. Runs in parallel threads share the store.

"""
Values that belong to positions of the valves. Reading takes no lock: a new value goes into a
copy of the table, which then replaces the old one. That is cheap, because a circuit meets few
positions and each of them once.
"""
mutable struct Store{V}
    @atomic table::Dict{UInt64, Vector{Pair{Vector{Bool}, V}}}
    const lock::ReentrantLock
end
function Store{V}() where {V}
    Store{V}(Dict{UInt64, Vector{Pair{Vector{Bool}, V}}}(), ReentrantLock())
end

ison(gate::Bool) = gate
ison(gate) = gate > 0.5

# The first n entries of `z` are the position. Up to 64 valves the key is the position itself.
function key(z, n)
    k = zero(UInt64)
    @inbounds for j in 1:n
        k = ((k << 1) | (k >> 63)) ⊻ ison(z[j])
    end
    return k
end
function same(closed, z)
    @inbounds for j in eachindex(closed)
        closed[j] == ison(z[j]) || return false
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
The value for the position in the first `n` entries of `z`. A new one is `make(circuit, closed)`.
"""
@inline function fetch!(make, s::Store, circuit, z, n)
    k = key(z, n)
    found = lookup((@atomic s.table), k, z)
    return found === nothing ? learn!(make, s, circuit, k, z, n) : found
end
@noinline function learn!(make, s::Store{V}, circuit, k, z, n)::V where {V}
    closed = Bool[ison(z[j]) for j in 1:n]
    value = make(circuit, closed)
    return lock(s.lock) do
        found = lookup((@atomic s.table), k, closed)      # another thread may have been faster
        found === nothing || return found
        table = copy(@atomic s.table)
        table[k] = push!(copy(get(table, k, Pair{Vector{Bool}, V}[])), closed => value)
        @atomic s.table = table
        return value
    end
end
kept(s::Store) = [q.second for row in values(@atomic s.table) for q in row]
