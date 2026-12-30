"""
The simulator of host.jl, always with arguments of the same types. Otherwise it would be compiled
again for every new set of functions, which takes longer than all the runs.
"""
function play(@nospecialize(blocks), @nospecialize(wires), stop; inputs = [], stops = [],
        reltol = 1e-9, abstol = 1e-12)
    return simulate(Pair{String, Any}[first(q) => last(q) for q in blocks],
        Pair{String, String}[first(q) => last(q) for q in wires], Float64(stop);
        inputs = Pair{String, Function}[first(q) => last(q) for q in inputs],
        stops = Float64[t for t in stops], reltol = Float64(reltol), abstol = Float64(abstol))
end

# The exact answer of a linear diagram. Each piece is (n0 + n1 s) / (d0 + d1 s), and wires join
# them. The states are others than in the library: here the numerator takes the state apart, and
# all loops are closed at once by a matrix. Steps are solved with the matrix exponential.

# pieces by their names, as ((n0, n1), (d0, d1))
lagged(gain, time) = ((gain, 0.0), (1.0, time))
washed(gain, time) = ((0.0, gain), (1.0, time))
leading(lead, time) = ((1.0, lead), (1.0, time))
summed(gain) = ((gain, 0.0), (0.0, 1.0))               # an integral
plain(gain) = ((gain, 0.0), (1.0, 0.0))
const STRAIGHT = (; factor_1 = 0.0, factor_2 = 0.0)     # no saturation

struct Exact
    A::Matrix{Float64}
    B::Matrix{Float64}
    C::Matrix{Float64}
    D::Matrix{Float64}
end
"""
`pieces` are ((n0, n1), (d0, d1)), and `wires` are (to, from, weight), where a negative number
means an input. `outputs` is a list of such sums: [(from, weight), ...].
"""
function Exact(pieces, wires, outputs, inputs)
    n, moving = length(pieces), [k for (k, q) in enumerate(pieces) if q[2][2] != 0]
    C, D, a = zeros(n, length(moving)), zeros(n, n), zeros(length(moving))
    E = zeros(length(moving), n)                  # which piece drives which state
    for (k, ((n0, n1), (d0, d1))) in enumerate(pieces)
        if d1 == 0
            D[k, k] = n0 / d0
        else
            j = findfirst(==(k), moving)
            a[j], E[j, k] = -d0 / d1, 1
            D[k, k], C[k, j] = n1 / d1, (n0 - n1 * d0 / d1) / d1
        end
    end
    M, N = zeros(n, n), zeros(n, inputs)
    for (to, from, weight) in wires
        from > 0 ? (M[to, from] += weight) : (N[to, -from] += weight)
    end
    into = inv(I - M * D)                         # what enters the pieces, with all loops closed
    P, Q = zeros(length(outputs), n), zeros(length(outputs), inputs)
    for (k, terms) in enumerate(outputs), (from, weight) in terms

        from > 0 ? (P[k, from] += weight) : (Q[k, -from] += weight)
    end
    V, W = into * M * C, into * N
    return Exact(diagm(a) + E * V, E * W, P * (C + D * V), P * D * W + Q)
end
"The outputs at the times `ts` for inputs that jump to the columns of `levels` at `jumps`."
function answers(m::Exact, jumps, levels, ts)
    x, found, k = zeros(size(m.A, 1)), Vector{Float64}[], 1
    n, r = size(m.B)
    move(x, u, d) = (exp([m.A m.B; zeros(r, n + r)] * d) * [x; u])[1:n]
    for t in ts
        while k < length(jumps) && t >= jumps[k + 1]
            x = move(x, levels[:, k], jumps[k + 1] - jumps[k])
            k += 1
        end
        push!(found, m.C * move(x, levels[:, k], t - jumps[k]) + m.D * levels[:, k])
    end
    return found
end

"The largest difference between a block and its exact model after steps of all its inputs."
function against(
        @nospecialize(b), model, sizes; rest = zeros(length(sizes)), base, stop = 6.0)
    names, outs = [p.name for p in EB.inports(b)], [p.name for p in EB.outports(b)]
    n = length(sizes)
    # one step after the other, and then all back at once
    jumps = [0.0; [k * stop / (n + 2) for k in 1:(n + 1)]]
    levels = zeros(n, n + 2)
    for k in 1:n
        levels[k, (k + 1):(n + 1)] .= sizes[k]
    end
    at(t) = something(findlast(<=(t), jumps), 1)
    r = play(["b" => b], [], stop;
        inputs = ["b.$(names[k])" => (t -> rest[k] + levels[k, at(t)]) for k in 1:n],
        stops = jumps[2:end], reltol = 1e-11, abstol = 1e-13)
    keep = [k
            for k in unique(round.(Int, range(2, length(r.t); length = 250)))
            if !(r.t[k] in jumps)]
    wanted = answers(model, jumps, levels, r.t[keep])
    return maximum(abs(r["b.$(outs[j])"][k] - base[j] - w[j])
    for (k, w) in zip(keep, wanted) for j in eachindex(outs))
end

"Runge and Kutta with a fixed step, for equations that a test writes in another form."
function march(f, x, stop, n; from = 0.0)
    d = (stop - from) / n
    for k in 0:(n - 1)
        t = from + k * d
        a = f(x, t)
        b = f(x + d / 2 * a, t + d / 2)
        c = f(x + d / 2 * b, t + d / 2)
        x += d / 6 * (a + 2b + 2c + f(x + d * c, t + d))
    end
    return x
end
