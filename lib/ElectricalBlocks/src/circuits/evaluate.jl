# The functions a simulator calls. They change nothing but the vectors named first.
#
# The memory z of a circuit: the position of the valves, then the largest voltage and the largest
# current so far. One number holds the position of 16 valves: the first counts 1 if it conducts, the
# second 2, the third 4. A simulator that keeps numbers only in states can hold z as states that do not
# change between events.

nstates(c::Network) = length(c.stores)
ninputs(c::Network) = c.inputs
ngates(c::Network) = c.gates
nvalves(c::Network) = length(c.valves)
nmemory(c::Network) = words(length(c.valves)) + 2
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
    return [packed([c.parts[k].name in conducting for k in c.valves]); 0.0; 0.0]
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
    for i in 1:length(c.stores)
        dx[i] = rowtimes(q.A, q.B, i, x, u)
    end
    return dx
end

"""
    branch(circuit, k, x, z, u)

Voltage and current of part `k`.
"""
function branch(c::Network, k::Int, x, z, u)
    q = position(c, z)
    return rowtimes(q.C, q.D, 2k - 1, x, u), rowtimes(q.C, q.D, 2k, x, u)
end

"""
    branches!(y, circuit, x, z, u)

Voltage and current of every part: `y[2k-1]` and `y[2k]` for part `k`.
"""
function branches!(y, c::Network, x, z, u)
    q = position(c, z)
    for i in 1:(2length(c.parts))
        y[i] = rowtimes(q.C, q.D, i, x, u)
    end
    return y
end

# A diode counts as wrong when its current or voltage is beyond WRONG times the largest current
# or voltage of the run so far, never of one instant: at a start or a zero crossing everything
# may be zero. The search looks 100 times closer, so what is found wrong is always put right.
const WRONG = 1e-9

"Largest voltage and current: those in the memory, and what is known at this instant for free."
function largest(c::Network, x, z, u)
    n = words(length(c.valves))
    volts, amps = max(z[n + 1], c.forward, floatmin()), max(z[n + 2], floatmin())
    for (j, k) in enumerate(c.stores)
        c.parts[k].kind === :C ? (volts = max(volts, abs(x[j]))) :
        (amps = max(amps, abs(x[j])))
    end
    for p in c.parts
        p.kind === :V && (volts = max(volts, abs(u[p.k])))
        p.kind === :I && (amps = max(amps, abs(u[p.k])))
    end
    return volts, max(amps, volts * c.conductance)
end

"""
    observe!(z, circuit, x, u)

Keep the largest voltage and current so far, against which zero is judged. A simulator may call
it after every step; [`commutate!`](@ref) does it at events.
"""
function observe!(z, c::Network, x, u)
    n, q = words(length(c.valves)), position(c, z)
    volts, amps = largest(c, x, z, u)
    for k in eachindex(c.parts)
        v, i = branch(c, k, x, q, u)
        volts, amps = max(volts, abs(v)), max(amps, abs(i))
    end
    z[n + 1], z[n + 2] = volts, max(amps, volts * c.conductance)
    return z
end

# Is the gate of valve j on? Switches and thyristors have one; a diode is always ready.
function ready(c, j, gates)
    p = c.parts[c.valves[j]]
    return p.kind === :D || ison(gates[p.k])
end

# The current of a conducting diode, or the voltage a blocking one still has to its forward
# voltage, and which of the two sizes it is compared with. A thyristor without a gate pulse has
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
    q, sizes = position(c, z), largest(c, x, z, u)
    for (j, k) in enumerate(c.valves)
        p = c.parts[k]
        if p.kind === :S
            g[j] = q.closed[j] == ison(gates[p.k]) ? 1 : -1
        else
            v, i = margin(c, q, j, x, u, ready(c, j, gates), sizes)
            g[j] = isfinite(v) ? v + WRONG * sizes[i] : one(v)
        end
    end
    return g
end

"""
    conducts(circuit, j, x, z, u, gates)

Should valve `j` conduct now? If the answer differs from [`isclosed`](@ref), [`commutate!`](@ref)
is due. It may change other valves too.
"""
function conducts(c::Network, j::Int, x, z, u, gates)
    return conducts(c, position(c, z), largest(c, x, z, u), j, x, u, gates)
end
function conducts(c::Network, q::Position, sizes, j::Int, x, u, gates)
    p = c.parts[c.valves[j]]
    p.kind === :S && return ison(gates[p.k])
    v, i = margin(c, q, j, x, u, ready(c, j, gates), sizes)
    return q.closed[j] ⊻ (v < -WRONG * sizes[i])
end
"The answers for all valves, in the first places of `on`."
function conducts!(on, c::Network, x, z, u, gates)
    q, sizes = position(c, z), largest(c, x, z, u)
    for j in eachindex(c.valves)
        on[j] = conducts(c, q, sizes, j, x, u, gates)
    end
    return on
end
