# A run loop for testing the circuit core alone. In one position the circuit is linear, and the
# sources are sines and constants, so the solution from one event to the next is a matrix
# exponential: nothing is integrated, and no solver takes part.

"`offset + amplitude · sin(w t + phase)` for each input."
struct Waves
    offset::Vector{Float64}
    amplitude::Vector{Float64}
    w::Vector{Float64}
    phase::Vector{Float64}
end
constant(v...) = (z = zeros(length(v)); Waves(collect(Float64, v), z, z, z))
inputs(s::Waves, t) = s.offset .+ s.amplitude .* sin.(s.w .* t .+ s.phase)
slopes(s::Waves, t) = s.w .* s.amplitude .* cos.(s.w .* t .+ s.phase)

"The largest value so far of the kind that state `j` has, in its piece of the circuit."
function scaleof(c, z, j)
    slot = c.pieces[c.statepiece[j]].slot
    return z[c.parts[c.stores[j]].kind === :C ? slot : slot + 1]
end

# exact propagation in one position; w = [x; sine and cosine of each source; 1]
struct Trip
    G::Matrix{Float64}
    swings::Vector{ComplexF64}      # eigenvalues that oscillate: a step may cover a twelfth of a turn while they last
    fastest::Float64                # the same for the sources
    size::Float64
    kept::Dict{Int, Matrix{Float64}}      # exponentials less one, which keep their digits when doubled
end
const SPAN, LAST = 2.0^-10, 58      # about 1 ms, and 2^-68 s, the finest location of an event
function Trip(q::Position, s::Waves)
    nx, ns = size(q.A, 1), length(s.w)
    U = [Diagonal(s.amplitude) zeros(ns, ns) s.offset; zeros(1, 2ns) 1.0]
    G = [q.A q.B*U; zeros(2ns + 1, nx + 2ns + 1)]
    for k in 1:ns
        G[nx + k, nx + ns + k] = s.w[k]
        G[nx + ns + k, nx + k] = -s.w[k]
    end
    modes = nx == 0 ? ComplexF64[] : complex(eigvals(q.A))
    return Trip(G, filter(v -> imag(v) > 0, modes),
        maximum(s.w; init = 0.0), opnorm(G, 1), Dict{Int, Matrix{Float64}}())
end
"Steps may be as long as SPAN / 2^this, at `age` seconds after the last event."
function longest(q::Trip, age)
    fast = maximum(v -> -real(v) * age < 40 ? imag(v) : 0.0, q.swings; init = q.fastest)
    return max(0, ceil(Int, log2(SPAN * 2 * fast + 1e-9)))
end
"""
exp(M) - 1. The common routine for exp(M) squares the exponential itself, and in a circuit with
time constants from nanoseconds to seconds that costs half of the digits of the slow ones.
"""
function growth(M, size_)
    n = max(0, ceil(Int, log2(size_ * 1e3 + 1e-300)))
    M = M / 2.0^n
    E = M * (I + M / 2 * (I + M / 3 * (I + M / 4)))      # the next term is below 1e-17
    for _ in 1:n
        E = 2E + E^2
    end
    return E
end
function leap(q::Trip, k)
    return get!(() -> growth(q.G * (SPAN / 2.0^k), q.size * SPAN / 2.0^k), q.kept, k)
end

"""
    travel(circuit, sources, gates, instants, tend; x0, watch)

`gates(t)` gives the state of every gate between the `instants` at which one may change.
`watch(x, z, u, t, gate)` is called at the end of every step. `mean` asks for the mean voltage
of that part from `from` on, `rates = false` hides the slope of the sources from the circuit,
`look` lets it see the end of every step, and `refused(x, z, u, gate)` is called before a refusal
ends the run. In the result, `moved` is the most a state was changed by a change of position, of
full scale.
"""
function travel(c::Network, s::Waves, @nospecialize(gates), instants, tend;
        x0 = initialstates(c), z0 = initialmemory(c), watch = (x, z, u, t, gate) -> nothing,
        refused = (x, z, u, gate) -> nothing, most = 200_000, mean = 0, from = 0.0,
        rates = true, look = false)
    x, z, nx, nv, ns = copy(x0), copy(z0), nstates(c), nvalves(c), length(s.w)
    trips, g, uz = Dict{Vector{Bool}, Trip}(), zeros(nv), zeros(ns)
    steps, changes, integral, moved, q = 0, 0, 0.0, 0.0, Circuits.position(c, z)
    U = [Diagonal(s.amplitude) zeros(ns, ns) s.offset]
    signals(t) = [sin.(s.w .* t .+ s.phase); cos.(s.w .* t .+ s.phase); 1.0]
    split(w) = (view(w, 1:nx), mul!(uz, U, view(w, (nx + 1):length(w))))
    function holds(w, gate)
        y, u = split(w)
        return all(>=(0), margins!(g, c, y, z, u, gate))
    end
    # Could a value have been below zero and back within the step? Not if it stays above the
    # tangents at both ends.
    function dips(w, wn, trip, h, gate)
        holds(w, gate)
        a = copy(g)
        holds(wn, gate)
        gw, gn = trip.G * w, trip.G * wn
        # A slope below its rounding error says nothing. A circuit at rest with a time constant of
        # a picosecond would seem to move, and the steps would become shorter without end.
        noise = 8eps() * (abs.(trip.G) * max.(abs.(w), abs.(wn)))
        for (j, k) in enumerate(c.valves)
            p = c.parts[k]
            p.kind === :S && continue
            q.closed[j] || p.kind === :D || gate[p.k] || continue
            row, f = q.closed[j] ? (2k, 1.0) : (2k - 1, -1.0)
            slope(y) = f * (dot(view(q.C, row, :), view(y, 1:nx)) +
                        dot(view(q.D, row, 1:ns), split(y)[2]))
            sa, sb = slope(gw), slope(gn)
            e = dot(abs.(view(q.C, row, :)), view(noise, 1:nx)) +
                dot(abs.(view(q.D, row, 1:ns)), abs.(U) *
                                                view(noise, (nx + 1):length(noise)))
            sa < -e && e < sb || continue
            at = (g[j] - a[j] - sb * h) / (sa - sb)        # where the tangents meet
            a[j] + sa * at < 0 && return true
        end
        return false
    end
    function change!(gate, t)
        u, before = inputs(s, t), copy(x)
        try
            changes += commutate!(x, z, c, u, gate; rate = rates ? slopes(s, t) : nothing)
        catch
            refused(x, z, u, gate)
            rethrow()
        end
        q = Circuits.position(c, z)
        for j in eachindex(x)
            moved = max(moved, abs(x[j] - before[j]) / scaleof(c, z, j))
        end
    end
    ts = [0.0; filter(t -> 0 < t < tend, instants); tend]
    for i in 1:(length(ts) - 1)
        ts[i + 1] > ts[i] || continue
        gate, left, t = gates((ts[i] + ts[i + 1]) / 2), ts[i + 1] - ts[i], ts[i]
        change!(gate, t)
        k, age = 24, 0.0         # after an event, small steps first: something fast may follow
        while left > 0
            trip = get!(() -> Trip(q, s), trips, q.closed)
            k = max(k - 1, longest(trip, age))
            w = [x; signals(t)]
            whole = SPAN / 2.0^k >= left
            wn = whole ? w + growth(trip.G * left, trip.size * left) * w :
                 w + leap(trip, k) * w
            h, event = whole ? left : SPAN / 2.0^k, false
            while h > SPAN / 2.0^40 && holds(wn, gate) && dips(w, wn, trip, h, gate)
                k += 1
                SPAN / 2.0^k < left || continue
                whole, h, wn = false, SPAN / 2.0^k, w + leap(trip, k) * w
            end
            if !holds(wn, gate)
                event, h = true, 0.0
                for j in k:LAST
                    SPAN / 2.0^j >= left && continue
                    wn = w + leap(trip, j) * w
                    holds(wn, gate) && (w = wn; h += SPAN / 2.0^j)
                end
                wn = w + leap(trip, LAST) * w
                h += SPAN / 2.0^LAST
            end
            if mean > 0 && t + h > from
                w = [x; signals(t)]
                t < from && (w = exp(trip.G * (from - t)) * w)
                row = [q.C[2mean - 1, :]; [U; zeros(1, 2ns) 1.0]' * q.D[2mean - 1, :]]
                E = exp([trip.G zeros(length(w)); row' 0.0] * (t + h - max(t, from)))
                integral += dot(E[end, 1:(end - 1)], w)
            end
            x = wn[1:nx]
            t += h
            left = whole && !event ? 0.0 : left - h
            age += h
            (steps += 1) > most &&
                error("more than $most steps at t = $t after $changes changes")
            u = inputs(s, t)
            look && observe!(z, c, x, u)
            watch(x, z, u, t, gate)
            event && (change!(gate, t); k = 24; age = 0.0)
        end
    end
    return (; x, z, steps, changes, moved, mean = integral / (tend - from),
        positions = length(Circuits.kept(c.positions)))
end
