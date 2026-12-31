# The functions a simulator calls. They change nothing but the vectors named first.
#
# The memory z of a circuit: the position of the valves, then the largest voltage and the largest
# current of each piece so far. One number holds the position of 16 valves: the first counts 1 if it conducts, the
# second 2, the third 4. A simulator that keeps numbers only in states can hold z as states that do not
# change between events.

nstates(c::Network) = length(c.stores)
ninputs(c::Network) = c.inputs
ngates(c::Network) = c.gates
nvalves(c::Network) = length(c.valves)
nmemory(c::Network) = words(length(c.valves)) + 2count(p -> p.slot > 0, c.pieces)
initialstates(c::Network) = Float64[c.parts[k].x0 for k in c.stores]
"""
    initialmemory(circuit; conducting)

The memory before the first call of [`commutate!`](@ref). `conducting` names thyristors that
conduct already, for a start in the middle of an operation.
"""
function initialmemory(c::Network; conducting = String[])
    for name in conducting
        any(k -> c.parts[k].name == name, c.valves) ||
            throw(Refusal(:value, "There is no valve called $name.", "", Int[]))
    end
    z = zeros(nmemory(c))
    closed = packed([c.parts[k].name in conducting for k in c.valves])
    z[eachindex(closed)] = closed
    return z
end
"Does valve `j` conduct in the memory `z`?"
isclosed(::Network, j::Int, z) = bit(z, j)

"""
The equations for the position in the memory `z`. They can stand for `z` in [`derivatives!`](@ref),
[`branch`](@ref) and [`branches!`](@ref), but not where the largest values in `z` are needed.
"""
position(c::Network, z) = fetch!(Position, c.positions, c, z)
position(c::Network, closed::AbstractVector{Bool}) = position(c, packed(closed))
position(::Network, q::Position) = q

"""
`f(all_)` for the inputs with the answers of all laws behind them, as the matrices of position `q`
need them. What is complete already stays as it is. (Two calls of `f`, because the inputs may come
in any kind of list, and so each call has one kind only.)
"""
@inline function complete(f::F, c::Network, q::Position, x, u) where {F}
    (isempty(c.laws) || length(u) == c.inputs + length(c.laws)) && return f(u)
    return f(filled(c, q, x, u))
end
function filled(c, q, x, u)
    T = promote_type(Float64, eltype(x), eltype(u))
    all_ = zeros(T, c.inputs + length(c.laws))
    copyto!(all_, 1, u, 1, c.inputs)
    answers!(all_, c, q.joint, x, Desk{T}(c))
    return all_
end

# row i of X x + U [u; 1]
@inline function rowtimes(X, U, i, x, u)
    n = size(U, 2) - 1
    v = U[i, n + 1] + zero(eltype(x)) + zero(eltype(u))
    @inbounds for j in 1:size(X, 2)
        v += X[i, j] * x[j]
    end
    @inbounds for j in 1:n
        v += U[i, j] * u[j]
    end
    return v
end

"""
    derivatives!(dx, circuit, x, z, u)

The change of the states in the present position.
"""
function derivatives!(dx, c::Network, x, z, u)
    q = position(c, z)
    return complete(c, q, x, u) do u
        for i in 1:length(c.stores)
            dx[i] = rowtimes(q.A, q.B, i, x, u)
        end
        return dx
    end
end

"""
    branch(circuit, k, x, z, u)

Voltage and current of part `k`.
"""
function branch(c::Network, k::Int, x, z, u)
    q = position(c, z)
    return complete(c, q, x, u) do u
        return rowtimes(q.C, q.D, 2k - 1, x, u), rowtimes(q.C, q.D, 2k, x, u)
    end
end

"""
    branches!(y, circuit, x, z, u)

Voltage and current of every part: `y[2k-1]` and `y[2k]` for part `k`.
"""
function branches!(y, c::Network, x, z, u)
    q = position(c, z)
    return complete(c, q, x, u) do u
        for i in 1:(2length(c.parts))
            y[i] = rowtimes(q.C, q.D, i, x, u)
        end
        return y
    end
end

# A diode counts as wrong when its current or voltage is beyond WRONG times the largest current
# or voltage of its piece so far, never of one instant: at a start or a zero crossing everything
# may be zero. The search looks 100 times closer, so what is found wrong is always put right.
const WRONG = 1e-9

"The scales of a piece from its own memory, states and sources."
function known(p::Piece, x, z, u)
    volts, amps = max(p.forward, floatmin()), floatmin()
    @inbounds begin
        if p.slot > 0
            volts, amps = max(volts, z[p.slot]), max(amps, z[p.slot + 1])
        end
        for j in p.capacitors
            volts = max(volts, abs(x[j]))
        end
        for j in p.coils
            amps = max(amps, abs(x[j]))
        end
        for j in p.voltages
            volts = max(volts, abs(u[j]))
        end
        for j in p.currents
            amps = max(amps, abs(u[j]))
        end
    end
    return volts, max(amps, volts * p.conductance)
end

# A voltage that comes in through a transformer is known no better than its rounding error. So the
# scale behind it is at least this part of what the largest voltage on the other side would make.
# The largest current there says nothing: it may flow somewhere else.
const THROUGH = 1e-5

"""
The largest voltage and current of piece `p`: those in the memory `z`, and what is known at this
instant for free. That includes what other pieces send in through transformers, for which `q` has
the equations.
"""
function largest(c::Network, p::Piece, q::Position, x, z, u)
    volts, amps = known(p, x, z, u)
    for ((k, second), other) in p.links
        part = c.parts[k]
        v, i = rowtimes(q.C, q.D, 2k - 1, x, u), rowtimes(q.C, q.D, 2k, x, u)
        second && ((v, i) = across(part, v, i))
        volts, amps = max(volts, abs(v)), max(amps, abs(i))
        part.kind in (:T, :G) || continue
        V, g = THROUGH * known(c.pieces[other], x, z, u)[1], abs(part.val)
        part.kind === :G ? (amps = max(amps, V / g)) :
        (volts = max(volts, second ? V / g : V * g))
    end
    return volts, max(amps, volts * p.conductance)
end
"The same for all pieces."
function largest(c::Network, x, z, u)
    q = position(c, z)
    return complete(c, q, x, u) do u
        return [Float64.(largest(c, p, q, x, z, u)) for p in c.pieces]
    end
end
"The scale of valve `j` or of state `j`, from those of all pieces."
ofvalve(c, sizes, j) = sizes[c.valvepiece[j]]
ofstate(c, sizes, j) = sizes[c.statepiece[j]]

"""
    observe!(z, circuit, x, u)

Keep the largest voltage and current of each piece so far, against which zero is judged. A
simulator may call it after every step; [`commutate!`](@ref) does it at events.
"""
function observe!(z, c::Network, x, u)
    q = position(c, z)
    return complete(c, q, x, u) do u
        sizes = largest(c, x, z, u)
        for (p, (volts, amps)) in zip(c.pieces, sizes)
            p.slot > 0 || continue
            for (k, second) in p.sides
                v, i = branch(c, k, x, q, u)
                second && ((v, i) = across(c.parts[k], v, i))
                volts, amps = max(volts, abs(v)), max(amps, abs(i))
            end
            z[p.slot], z[p.slot + 1] = volts, max(amps, volts * p.conductance)
        end
        return z
    end
end

# Is the gate of valve j on? Switches and thyristors have one; a diode is always ready.
function ready(c, j, gates)
    p = c.parts[c.valves[j]]
    return p.kind === :D || ison(gates[p.k])
end

# The current of a conducting diode, or the voltage a blocking one still has to its forward
# voltage, and which of the two `sizes` of its piece it is compared with. A thyristor without a gate pulse has
# no forward voltage at which it would close. It opens when its current has ended, even if that
# never turns negative but fades away: 2 WRONG are taken off, so it has to be above zero.
function margin(c::Network, q::Position, j, x, u, on, sizes)
    k = c.valves[j]
    p = c.parts[k]
    if q.closed[j]
        i = rowtimes(q.C, q.D, 2k, x, u)
        return latched(c, q, j, on) ? i - 2WRONG * sizes[2] : i, 2
    end
    v = p.vf - rowtimes(q.C, q.D, 2k - 1, x, u)
    return on ? v : oftype(v, Inf), 1
end

"A thyristor that conducts without a gate pulse."
latched(c, q, j, on) = !on && q.closed[j] && c.parts[c.valves[j]].kind === :H

"""
    margins!(g, circuit, x, z, u, gates)

One value for each valve. All are positive while the position holds, and [`commutate!`](@ref) is
due when one falls below zero: at once for a switch whose gate has changed, and for a diode or
thyristor when its current ends or its voltage reaches the forward voltage.
"""
function margins!(g, c::Network, x, z, u, gates)
    q = position(c, z)
    return complete(c, q, x, u) do u
        for piece in c.pieces
            isempty(piece.valves) && continue
            sizes = largest(c, piece, q, x, z, u)
            for j in piece.valves
                p = c.parts[c.valves[j]]
                if p.kind === :S
                    g[j] = q.closed[j] == ison(gates[p.k]) ? 1 : -1
                else
                    v, i = margin(c, q, j, x, u, ready(c, j, gates), sizes)
                    g[j] = isfinite(v) ? v + WRONG * sizes[i] : one(v)
                end
            end
        end
        return g
    end
end

"""
    conducts(circuit, j, x, z, u, gates)

Should valve `j` conduct now? If the answer differs from [`isclosed`](@ref), [`commutate!`](@ref)
is due. It may change other valves too.
"""
function conducts(c::Network, j::Int, x, z, u, gates)
    q = position(c, z)
    return complete(c, q, x, u) do u
        return conducts(
            c, q, largest(c, c.pieces[c.valvepiece[j]], q, x, z, u), j, x, u, gates)
    end
end
function conducts(c::Network, q::Position, sizes, j::Int, x, u, gates)
    p = c.parts[c.valves[j]]
    p.kind === :S && return ison(gates[p.k])
    v, i = margin(c, q, j, x, u, ready(c, j, gates), sizes)
    return q.closed[j] ⊻ (v < -WRONG * sizes[i])
end
"The answers for all valves, in the first places of `on`."
function conducts!(on, c::Network, x, z, u, gates)
    q = position(c, z)
    return complete(c, q, x, u) do u
        for piece in c.pieces
            isempty(piece.valves) && continue
            sizes = largest(c, piece, q, x, z, u)
            for j in piece.valves
                on[j] = conducts(c, q, sizes, j, x, u, gates)
            end
        end
        return on
    end
end

# A scale may be this much too small and still lie far above rounding. A circuit that begins with
# nothing at all gets its first scale at a billionth of a billionth.
const GROWTH, LEAST = 1e4, 1e-18
"Are the states and sources of a piece very much larger than all that its memory knows?"
function grown(p::Piece, x, z, u)
    p.slot > 0 || return false
    volts, amps = known(p, x, z, u)
    return volts > max(LEAST, GROWTH * z[p.slot]) ||
           amps > max(LEAST, GROWTH * z[p.slot + 1])
end

"""
    needs(circuit, x, z, u, gates)

Is a call of [`commutate!`](@ref) due? That is so at the start and whenever a valve conducts that
should not, or the other way round. It is also due when voltages or currents have become much
larger than any that the memory knows, so that a circuit which starts from rest gets its scale, and
when the laws of its parts have no answer in this position.
"""
function needs(c::Network, x, z, u, gates)
    scales = view(z, (words(length(c.valves)) + 1):length(z))
    !isempty(scales) && all(iszero, scales) && return true
    q = position(c, z)
    return complete(c, q, x, u) do u
        # Perhaps the laws have an answer in another position. If not, the event says why.
        isempty(c.laws) || isfinite(u[c.inputs + 1]) || !all(isfinite, x) || return true
        for piece in c.pieces
            isempty(piece.valves) && continue
            grown(piece, x, z, u) && return true
            sizes = largest(c, piece, q, x, z, u)
            for j in piece.valves
                conducts(c, q, sizes, j, x, u, gates) == q.closed[j] || return true
            end
        end
        return false
    end
end
