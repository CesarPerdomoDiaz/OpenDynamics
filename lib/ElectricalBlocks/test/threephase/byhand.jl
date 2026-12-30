# What the test files share: circuits in one call, the answer of a circuit to sines, symmetrical
# components, and networks with switches worked out with matrix exponentials.

"Blocks by name, joints as texts `\"a.p b.n\"`, and what is at the reference."
function circuit(blocks, joints, ground)
    c = Circuit()
    for (name, b) in blocks
        place!(c, name, b)
    end
    foreach(q -> join!(c, split(q)...), joints)
    ground!(c, split(ground)...)
    return c
end

"The results of `f` for all cases, worked out side by side."
together(f, cases) = fetch.([Threads.@spawn f(q...) for q in cases])

"The largest difference of two lists, of the largest value."
off(found, wanted) = maximum(abs, found .- wanted) / maximum(abs, wanted)

const TURN = cispi(2 / 3)
"Phases from positive, negative and zero sequence."
const FROM_SEQUENCES = [1 1 1; TURN^2 TURN 1; TURN TURN^2 1]
phases(positive, negative, zero_) = FROM_SEQUENCES * [positive, negative, zero_]
sequences(abc) = FROM_SEQUENCES \ abc
"The matrix between phases that belongs to one value for each sequence."
between_phases(z1, z2, z0) = FROM_SEQUENCES * Diagonal([z1, z2, z0]) / FROM_SEQUENCES
"Three voltages without any symmetry."
const UNEVEN = [100.0 + 0im, 80cis(-2.3), 115cis(1.8)]

"""
How a circuit answers sines of the angular frequency w, given as complex amplitudes for some of its
inputs, `name => amplitudes`. The other inputs are gates; those in `on` are on. Returns a dictionary
of complex amplitudes for all outputs.
"""
function answer(b::CircuitBlock, w, given...; on = String[])
    given = Dict(given)
    n, z = EB.Circuits.nstates(b.network), [0.0]
    gates = Tuple(fill(p.name in on ? 1.0 : 0.0, p.size) for p in inports(b))
    x0 = EB.initial_continuous(b)
    EB.event!(x0, b, 1, true, z, gates, 1.0)
    function both(x, u)
        dx, y = zero(x0), Tuple(zeros(p.size) for p in outports(b))
        EB.derivatives!(dx, b, x, z, u, 1.0)
        EB.outputs!(y, b, x, z, u, 1.0)
        return [dx[1:n]; reduce(vcat, vec.(y))]
    end
    state(k) = [j == k ? 1.0 : j > n ? x0[j] : 0.0 for j in eachindex(x0)]
    m = sum(p -> prod(p.size), outports(b))
    X = reduce(hcat, [both(state(k), gates) for k in 1:n]; init = zeros(n + m, 0))
    U = zeros(ComplexF64, n + m)
    for (i, p) in enumerate(inports(b)), e in 1:(haskey(given, p.name) ? prod(p.size) : 0)

        u = deepcopy(gates)
        u[i][e] = 1.0
        U += both(state(0), u) * given[p.name][e]
    end
    x = (im * w * I - X[1:n, :]) \ U[1:n]
    y, k = X[(n + 1):end, :] * x + U[(n + 1):end], 0
    return Dict(map(outports(b)) do p
        l = prod(p.size)
        k += l
        p.name => (l == 1 ? y[k] : y[(k - l + 1):k])
    end)
end

"R, L and C with a value 0 left out."
function impedance(arrangement, R, L, C, w)
    arrangement == "in series" && return R + im * w * L + (C > 0 ? 1 / (im * w * C) : 0)
    return 1 / ((R > 0 ? 1 / R : 0) + (L > 0 ? 1 / (im * w * L) : 0) + im * w * C)
end

"Real values in time of complex amplitudes: Re(A exp(jwt))."
waves(A, w) = t -> real.(A .* cis(w * t))

"""
A network worked out by hand, in intervals between two switchings:

    K' E K q' = K' A K q + K' F e(t),   x = K q,   e(t) = Re(amplitudes · exp(jwt))

E holds inductances and capacitances, so that x' E x / 2 is the energy. The columns of K are the
ways in which the currents can flow while some poles are open.
"""
struct ByHand
    E::Matrix{Float64}
    A::Function            # of the phases in which the fault conducts
    F::Matrix{Float64}
    K::Function            # of the poles that are closed
    poles::Function        # currents of the three poles from x
    fault::Function        # currents of the fault from x, for the phases in which it conducts
    amplitudes::Vector{ComplexF64}
    w::Float64
end
function transition(m::ByHand, closed, faulty, h)
    K = m.K(closed)
    n = size(K, 2)
    M = inv(K' * m.E * K)
    e = K' * m.F * [real(m.amplitudes) -imag(m.amplitudes)]
    G = [M * K' * m.A(faulty) * K M*e; zeros(1, n) 0 -m.w; zeros(1, n) m.w 0]
    return [K zeros(size(K, 1), 2); zeros(2, n) I] * exp(G * h) *
           [K \ Matrix(I, size(K, 1), size(K, 1)) zeros(n, 2); zeros(2, size(K, 1)) I]
end
"""
From x = 0 at the time 0. `orders` lists `(time, poles, phases)`: the gates of the poles and of the
fault from then on. A pole and a phase of the fault close at once and open at the next zero of their
current. Returns x at the time of each order, and when each pole and phase opened.
"""
function run_by_hand(m::ByHand, orders, stop; step = 2e-5)
    t, x = 0.0, zeros(size(m.E, 1))
    closed, faulty = fill(false, 3), fill(false, 3)
    seen, opened = Vector{Float64}[], Tuple{Symbol, Int, Float64}[]
    for (k, (from, poles, phases_)) in enumerate(orders)
        push!(seen, x)
        closed, faulty = closed .| poles, faulty .| phases_
        until = k == length(orders) ? stop : orders[k + 1][1]
        kept = Dict{Any, Matrix{Float64}}()
        while t < until
            h = min(step, until - t)
            go(h) = transition(m, closed, faulty, h) * [x; cos(m.w * t); sin(m.w * t)]
            T = get!(() -> transition(m, closed, faulty, h), kept, (
                copy(closed), copy(faulty), h))
            next = (T * [x; cos(m.w * t); sin(m.w * t)])[1:length(x)]
            waiting = [[(:pole, j) for j in 1:3 if closed[j] && !poles[j]];
                       [(:fault, j) for j in 1:3 if faulty[j] && !phases_[j]]]
            value((what, j), x) = (what == :pole ? m.poles(x) : m.fault(x, faulty))[j]
            first_ = nothing
            for q in waiting
                a = value(q, x)
                abs(a) > 1e-9 && a * value(q, next) < 0 || continue
                lo, hi = 0.0, h
                while (mid = (lo + hi) / 2; lo < mid < hi)
                    value(q, go(mid)[1:length(x)]) * a > 0 ? (lo = mid) : (hi = mid)
                end
                (first_ === nothing || hi < first_[2]) && (first_ = (q, hi))
            end
            if first_ === nothing
                t, x = h == until - t ? until : t + h, next
            else
                (what, j), h = first_
                x, t = go(h)[1:length(x)], t + h
                push!(opened, (what, j, t))
                what == :pole ? (closed[j] = false) : (faulty[j] = false)
            end
        end
    end
    push!(seen, x)
    return seen, opened
end
"The time from which phase k of a signal stays at zero, up to the time `until`."
function ending(s, name, k, until)
    v = s[name][k, :]
    last_ = findlast(<(until), s.t)
    return s.t[findlast(j -> abs(v[j]) > 1e-9 * maximum(abs, v), 1:last_) + 1]
end
"The signal at the time t, before anything changes there."
before(s, name, t) = s[name][:, findfirst(==(t), s.t)]
