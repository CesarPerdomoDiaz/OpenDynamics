# The equations of one position of the valves, by modified nodal analysis.
#
# The two types below are mutable with constant fields only so that looking one up copies nothing.

"""
The circuit with its valves in given positions, `closed`. States and inputs give everything. Behind
the inputs, `u` also holds the answers of the laws, which `joint` ties together:
`x' = A x + B [u; 1]`, and the voltage of part k is row 2k−1 and its current row 2k of
`C x + D [u; 1]`. The last column holds what forward voltages add.

`P x + Q [u; 1]` puts the states on the constraints of the position (a coil without a path
carries no current, capacitors in parallel share a voltage) without changing charge or flux.
`free` = P E⁻¹ is the change of the states per charge or flux that keeps to them. `conflict`
lists the parts whose sources contradict each other, and `moving` those that fix a stored value
to a source that is not steady.
"""
mutable struct Position
    const closed::Vector{Bool}
    const A::Matrix{Float64}
    const B::Matrix{Float64}
    const C::Matrix{Float64}
    const D::Matrix{Float64}
    const P::Matrix{Float64}
    const Q::Matrix{Float64}
    const free::Matrix{Float64}
    const conflict::Vector{Int}
    const moving::Vector{Int}
    const joint::Joint
end

"""
What the diodes would see an instant `h` later in this position, times [x; u; 1]: a row for each
valve with its current if it conducts, else its distance to the forward voltage. A value can be
infinite in a position, such as the voltage over a current without a path. `infinite` has its
sign, which counts first.
"""
mutable struct Outlook
    const soon::Matrix{Float64}
    const infinite::Matrix{Float64}
    const joint::Joint
    const noise::Matrix{Float64}      # largest coefficient behind `soon`: a row for the voltages of each piece and one for its currents
end

# How far ahead the search looks. A circuit may settle faster than the first instant; then the
# next one decides.
const INSTANTS = (1e-9, 1e-11, 1e-13, 1e-15, 1e-17)

"""
    Network(parts; coupled, steady)

`coupled` lists pairs of coils with their mutual inductance, `("L1", "L2") => M`. `steady` lists
the inputs that are constant between two events. Only those may fix a capacitor voltage or a
coil current directly; any other source needs a resistance or a coil there.

A circuit does not change when it is used, so several runs can share one, also in parallel
threads. It only collects the equations of the positions that occurred.
"""
struct Network
    parts::Vector{Part}
    nodes::Int
    stores::Vector{Int}           # parts with a state, in the order of the states
    valves::Vector{Int}           # switches, diodes and thyristors
    inputs::Int
    gates::Int
    steady::Vector{Bool}
    coupled::Vector{Pair{Tuple{String, String}, Float64}}
    E::Matrix{Float64}            # E x' = (capacitor currents, coil voltages)
    Einv::Matrix{Float64}
    pieces::Vector{Piece}
    valvepiece::Vector{Int}       # the piece of each valve
    statepiece::Vector{Int}       # and of each state
    active::Bool                  # are there sources that follow a voltage or current?
    laws::Vector{Int}             # parts with a law of their own
    rules::Vector{Any}            # these laws, sorted by type
    asked::Int                    # how many quantities they read
    positions::Store{Position}
    outlooks::Vector{Store{Outlook}}      # one for each of the INSTANTS
end
function Network(parts::Vector{Part}; coupled = [], steady = Int[])
    c = unchecked(parts; coupled, steady)
    # With a resistor for every valve only those contradictions are left that no position ends.
    fixed = [isvalve(p) ? resistor(p.name, p.a, p.b, 1.0) : p for p in parts]
    q = Position(any(isvalve, parts) ? unchecked(fixed; coupled, steady) : c, Bool[])
    isempty(q.conflict) || throw(conflict(c, q; always = true))
    isempty(q.moving) || throw(moving(c, q; always = true))
    return c
end
function unchecked(parts; coupled = [], steady = Int[])
    checkvalues(parts)
    n = maximum(max(p.a, p.b, p.c, p.d) for p in parts)
    checkreference(parts, n)
    stores = findall(p -> p.kind in (:C, :L), parts)
    E = storage(parts, stores, coupled)
    signals = [k for p in parts if haslaw(p) for k in p.law.signals]
    inputs = maximum([[p.k for p in parts if p.kind in (:V, :I)]; signals]; init = 0)
    valves = findall(isvalve, parts)
    return Network(parts, n, stores, valves, inputs,
        maximum((p.k for p in parts if p.kind in (:S, :H)); init = 0),
        [k in steady for k in 1:inputs],
        Pair{Tuple{String, String}, Float64}[q for q in coupled], E, inverse(E),
        pieces(parts, n, stores, valves, words(length(valves)))..., any(controlled, parts), rules(parts)...,
        Store{Position}(),
        [Store{Outlook}() for _ in INSTANTS])
end
function Base.show(io::IO, c::Network)
    print(io, "Network(", length(c.parts), " parts, ", c.nodes,
        " nodes, ", length(c.stores), " states, ", length(c.valves), " valves",
        isempty(c.laws) ? "" : ", $(length(c.laws)) laws", ")")
end

function fixesvoltage(p, closed)
    p.kind in (:C, :V, :T, :VV, :IV, :N, :FV) || (isvalve(p) && closed)
end
"Is it controlled by a current, which flows through a wire of its own?"
hears(p) = p.kind in (:IV, :II)
function drop(a::Int, b::Int, n)
    w = zeros(1, n)
    a > 0 && (w[a] += 1)
    b > 0 && (w[b] -= 1)
    return w
end
drop(p::Part, n) = drop(p.a, p.b, n)
add!(Z, i, j, v) = (i > 0 && j > 0 && (Z[i, j] += v); nothing)
pair!(Z, i, j, v) = (add!(Z, i, j, v); add!(Z, j, i, v))
"Current i goes from node a to node b, and row i asks for the voltage between them, with a minus."
function wire!(Z, a, b, i, f = 1)
    add!(Z, a, i, f)
    add!(Z, b, i, -f)
    add!(Z, i, a, -f)
    add!(Z, i, b, f)
end
"The current from a to b is `g` times the voltage from c to d."
function conductor!(Z, (a, b), (c, d), g)
    add!(Z, a, c, g)
    add!(Z, b, d, g)
    add!(Z, a, d, -g)
    add!(Z, b, c, -g)
end
ends(p) = (p.a, p.b)
others(p) = (p.c, p.d)

# M y = R [x; u; 1] with y = node potentials, then the currents of the parts that fix a voltage,
# then those that control a source. The first rows are the currents at the nodes, the others
# minus the voltages of those parts. Then M is a positive part and a skew one, unless a source is
# controlled, and what is zero from the right is so from the left.
#
# `U` is M with unit values: what a circuit leaves undetermined depends on its structure and not
# on its values, so it is read from U. With controlled sources it does depend on them, and M itself
# has to answer. With h > 0 every capacitor and coil is replaced by one
# step of the implicit Euler method of that length. `F` is the kind of number.
function equations(c::Network, closed, h = 0.0, F = Float64)
    ps, nn, nx = c.parts, c.nodes, length(c.stores)
    isclosed = Dict(k => closed[j] for (j, k) in enumerate(c.valves))
    fixed = [k for (k, p) in enumerate(ps) if fixesvoltage(p, get(isclosed, k, false))]
    heard = [k for (k, p) in enumerate(ps) if hears(p)]
    n = nn + length(fixed) + length(heard)
    row = Dict(k => nn + j for (j, k) in enumerate(fixed))
    ear = Dict(k => nn + length(fixed) + j for (j, k) in enumerate(heard))
    col = Dict(k => j for (j, k) in enumerate(c.stores))
    M, U, R = zeros(F, n, n), zeros(n, n), zeros(F, n, nx + c.inputs + length(c.laws) + 1)
    answer = Dict(k => nx + c.inputs + j for (j, k) in enumerate(c.laws))      # their columns
    Einv = F === Float64 ? c.Einv : inverse(F.(c.E))
    for (k, p) in enumerate(ps)
        if p.kind === :R
            conductor!(M, ends(p), ends(p), 1 / F(p.val))
            conductor!(U, ends(p), ends(p), 1.0)
        elseif haskey(row, k)
            i = row[k]
            for Z in (M, U)
                wire!(Z, p.a, p.b, i)
                p.kind === :T && wire!(Z, p.c, p.d, i, -p.val)
                p.kind === :VV && (add!(Z, i, p.c, p.val); add!(Z, i, p.d, -p.val))
                p.kind === :IV && (Z[i, ear[k]] += p.val)
            end
            r = p.kind === :C ? h * Einv[col[k], col[k]] :
                isvalve(p) || p.kind === :N ? F(p.val) : zero(F)
            r > 0 && (M[i, i] += r; U[i, i] += 1.0)
            p.kind === :C && (R[i, col[k]] = -1)
            p.kind === :V && (R[i, nx + p.k] = -1)
            haslaw(p) && (R[i, answer[k]] = -1)
            oneway(p) && (R[i, end] = -p.vf)
        elseif p.kind === :L
            add!(R, p.a, col[k], -1)
            add!(R, p.b, col[k], 1)
        elseif p.kind === :I
            add!(R, p.a, nx + p.k, -1)
            add!(R, p.b, nx + p.k, 1)
        elseif p.kind === :FI
            add!(R, p.a, answer[k], -1)
            add!(R, p.b, answer[k], 1)
        elseif p.kind === :G
            for (Z, g) in ((M, 1 / F(p.val)), (U, 1 / p.val))
                conductor!(Z, others(p), ends(p), g)
                conductor!(Z, ends(p), others(p), -g)
            end
        elseif p.kind === :VI
            conductor!(M, ends(p), others(p), p.val)
            conductor!(U, ends(p), others(p), p.val)
        end
        if hears(p)
            for Z in (M, U)
                wire!(Z, p.c, p.d, ear[k])
                p.kind === :II &&
                    (add!(Z, p.a, ear[k], p.val); add!(Z, p.b, ear[k], -p.val))
            end
        end
    end
    if h > 0
        for (i, a) in enumerate(c.stores), (j, b) in enumerate(c.stores)

            ps[a].kind === ps[b].kind === :L || continue
            conductor!(M, ends(ps[a]), ends(ps[b]), h * Einv[i, j])
            i == j && conductor!(U, ends(ps[a]), ends(ps[b]), 1.0)
        end
    end
    clear = true
    if c.active
        # A strong amplifier makes pivots that are small, but not zero. If the usual digits cannot
        # tell, many more have to.
        zero_ = F === Float64 ? STRUCTURE : 1e-13
        free, _, rest = kernel(M; zero_)
        left = kernel(permutedims(M); zero_)[1]
        clear = F !== Float64 || rest < 1e-13
    else
        left = free = F.(kernel(U)[1])
    end
    # `free` is what the circuit leaves open, and `left` finds what it asks of the right sides
    across = [drop(ps[k], n) for k in c.stores]       # the voltage over the part of each state
    return (; M, R, row, ear, col, answer, across, n, Einv, free, left, clear, nodes = nn)
end

# Solve M y = r where M leaves something open. First the extra equations T y = s decide. They
# leave the directions K, for which the combinations J of the rows are not needed. Then the limit
# e → 0 of equal small leakages e in all open valves and equal small resistances e in the
# ideal closed ones. What is still open after that, such as the shares of two ideal transformers
# in parallel, follows from the same limit with much smaller leakages and resistances in all other
# parts. The solution is Y1/e + Y0; Y1 is not zero where a value is infinite.
#
# Returned are Y1, Y0, the error that rounding may have left, and what nothing decides.
function solveopen(c, q, T, r, s, J = q.left, K = q.free)
    Y1, S, open_ = zero(r), T, zeros(eltype(r), q.n, 0)
    if size(K, 2) > 0
        L, other = leakage(c, q)
        decided, rest = divide(J, K, L)
        second, open_ = divide(rest..., other)
        for ((A, B), G) in ((second, other), (decided, L))
            size(B, 2) == 0 && continue
            g = A' * r
            g[abs.(g) .< STRUCTURE] .= 0
            Y = B * ((A' * G * B) \ g)
            Y1 += Y
            r = r - G * Y
            S = [S; A' * G]
        end
        s = [s; zeros(eltype(s), size(S, 1) - size(s, 1), size(r, 2))]
        open_ = open_[2]
    end
    size(open_, 2) > 0 && return Y1, zero(r), Inf, open_
    k = size(q.free, 2)
    Y, wrong = solved([q.M q.left; S zeros(eltype(S), size(S, 1), k)], [r; s], q.nodes, q.n)
    return Y1, Y[1:(q.n), :], wrong, open_
end
"""
The directions K that the leakages G decide, with the combinations J of rows that do it, and
the others. Those get no equation at all.
"""
function divide(J, K, G)
    size(K, 2) == 0 && return (J, K), (J, K)
    A = product(J', G * K)
    rest, some = kernel(A)
    left, rows = kernel(permutedims(A))
    return (J[:, rows], K[:, some]), (J * left, K * rest)
end
"The leakages and resistances of the valves without resistance, and those of all other parts."
function leakage(c, q)
    F = eltype(q.M)
    L, other = zeros(F, q.n, q.n), zeros(F, q.n, q.n)
    for (k, p) in enumerate(c.parts)
        G = isvalve(p) ? L : other
        if haskey(q.row, k)
            # A controlled source gets none, or a loop with a gain of one would seem decided.
            isvalve(p) && p.val > 0 || controlled(p) || p.kind === :N ||
                (G[q.row[k], q.row[k]] += 1)
        end
        hears(p) && (G[q.ear[k], q.ear[k]] += 1)
        haskey(q.row, k) && p.kind !== :T || conductor!(G, ends(p), ends(p), 1)
        twosided(p) && p.kind !== :T && !hears(p) && conductor!(G, others(p), others(p), 1)
    end
    return L, other
end

# Results may be this wrong before they are calculated again with many more digits.
const DIGITS = 1e-9
"Use `f(Float64)`, or `f(BigFloat)` if the values of the parts are too far apart for the first."
function careful(f, c, limit)
    value, wrong = f(Float64)
    wrong <= limit && return value
    better, wrong = f(BigFloat)
    wrong <= limit && return better
    throw(unsolvable(c))
end
function unsolvable(c)
    ks = findall(p -> p.kind in (:R, :C, :L) || p.val > 0 && isvalve(p), c.parts)
    ks = isempty(ks) ? ks :
         unique([argmin(k -> c.parts[k].val, ks), argmax(k -> c.parts[k].val, ks)])
    return Refusal(:value,
        "The values of this circuit are too far apart to calculate it" *
        (isempty(ks) ? "." : ", among them $(listed(c.parts, ks))."),
        "Leave out what is too small or too large to matter.", ks)
end
"What nothing in the circuit decides, because a controlled source acts back on itself."
function selfish(c, q, open_)
    ks = shares(c, q, open_)
    sources = filter(k -> controlled(c.parts[k]), ks)
    isempty(sources) && (sources = findall(controlled, c.parts))
    if all(iszero, open_[1:(q.nodes), :])
        return Refusal(:conflict,
            "$(listed(c.parts, ks)) set the same voltage, and nothing decides how they share the current.",
            "Keep one of them, or put a small resistor in series with each.", ks)
    end
    return Refusal(:circle,
        "$(listed(c.parts, sources)) $(length(sources) == 1 ? "acts" : "act") back on $(length(sources) == 1 ? "itself" : "themselves") with a gain of exactly one, so nothing decides the voltages and currents there.",
        "Change the gain, or put a resistor, a capacitor or an inductor into the loop.", ks)
end
"The parts with a share in the columns of Y: those that carry a current, or stand at the edge of nodes that float together."
function shares(c, q, Y)
    size(Y, 2) == 0 && return Int[]
    share(k, p) = max(haskey(q.row, k) ? maximum(abs, Y[q.row[k], :]) : 0,
        haskey(q.ear, k) ? maximum(abs, Y[q.ear[k], :]) : 0,
        p.kind in (:I, :L, :VI, :II, :G, :FI) ? maximum(abs, drop(p, q.n) * Y) : 0,
        p.kind in (:VV, :VI, :G) ? maximum(abs, drop(p.c, p.d, q.n) * Y) : 0)
    return [k for (k, p) in enumerate(c.parts) if share(k, p) > 1e-6]
end

const NONE = Joint(zeros(0, 0), zeros(0, 1), Float64[], Float64[])
# Voltage and current of part k from the solution y. In a look ahead by one implicit step, `step`
# is h E⁻¹, and the currents of the coils are those at the end of the step.
function branch_rows!(W, k, p, q, y, step)
    n, v, i = q.n, 2k - 1, 2k
    W[v:v, :] = drop(p, n) * y
    # The voltage of a capacitor is its state, also where a steady source shares it.
    p.kind === :C && step === nothing && (W[v, :] .= 0; W[v, q.col[k]] = 1)
    p.kind === :R && (W[i, :] = W[v, :] / p.val)
    haskey(q.row, k) && (W[i, :] = y[q.row[k], :])
    if p.kind === :L
        W[i, q.col[k]] = 1
        if step !== nothing
            for j in eachindex(q.across)
                f = step[q.col[k], j]
                f == 0 || (W[i:i, :] += f * q.across[j] * y)
            end
        end
    end
    p.kind === :I && (W[i, length(q.col) + p.k] = 1)
    p.kind === :FI && (W[i, q.answer[k]] = 1)
    p.kind === :G && (W[i:i, :] = -(drop(p.c, p.d, n) * y) / p.val)
    p.kind === :VI && (W[i:i, :] = p.val * (drop(p.c, p.d, n) * y))
    p.kind === :II && (W[i, :] = p.val * y[q.ear[k], :])
    return nothing
end

function outlook(c::Network, closed, h)
    nz = length(c.stores) + c.inputs + length(c.laws) + 1
    q = nothing
    y1, y0 = careful(c, 1e-6) do F
        q = equations(c, closed, h, F)
        q.clear || return nothing, Inf
        Y1, Y0, wrong, open_ = solveopen(c, q, zeros(F, 0, q.n), q.R, zeros(F, 0, nz))
        size(open_, 2) > 0 && throw(selfish(c, q, open_))
        return (Float64.(Y1), Float64.(Y0)), wrong
    end
    soon, infinite = zeros(length(c.valves), nz), zeros(length(c.valves), nz)
    for (j, k) in enumerate(c.valves), (Z, Y) in ((infinite, y1), (soon, y0))

        p = c.parts[k]
        oneway(p) || continue
        Z[j:j, :] = closed[j] ? Y[q.row[k]:q.row[k], :] : -drop(p, q.n) * Y
        closed[j] || Z === infinite || (Z[j, end] += p.vf)
    end
    noise = zeros(2length(c.pieces), nz)
    for (i, piece) in enumerate(c.pieces), (k, second) in piece.sides, z in 1:nz
        a, b = nodes(c.parts[k], second)
        for node in (a, b)
            node > 0 && (noise[2i - 1, z] = max(noise[2i - 1, z], abs(y0[node, z])))
        end
        at = get(second ? q.ear : q.row, k, 0)
        at > 0 && (noise[2i, z] = max(noise[2i, z], abs(y0[at, z])))
    end
    isempty(c.laws) && return Outlook(soon, infinite, NONE, noise)
    W = zeros(2length(c.parts), nz)
    for (k, p) in enumerate(c.parts)
        branch_rows!(W, k, p, q, y0, h * c.Einv)
    end
    ties, M = joint(c, W, length(c.stores) + c.inputs, nz)
    return Outlook(soon * M, infinite * M, ties, noise)
end
function outlook(c::Network, closed, i::Int)
    fetch!((c, q) -> outlook(c, q, INSTANTS[i]), c.outlooks[i], c, packed(closed))
end

"""
    Position(circuit, closed)

The equations with the valves in the positions `closed`, whether the diodes agree or not.
"""
Position(c::Network, closed) = careful(F -> Position(c, closed, F), c, DIGITS)
function Position(c::Network, closed, F)
    ps, nx = c.parts, length(c.stores)
    nz = nx + c.inputs + length(c.laws) + 1
    q = equations(c, closed, 0.0, F)
    q.clear || return nothing, Inf
    Z = zeros(F, nx, q.n)                                 # Z y = E x'
    for (j, k) in enumerate(c.stores)
        ps[k].kind === :C ? (Z[j, q.row[k]] = 1) : (Z[j:j, :] = drop(ps[k], q.n))
    end
    # What is left open puts constraints N x + n u = 0 on the states, and N x' = 0 replaces the
    # missing equations. So an input in n has to be steady.
    left = product(q.left', q.R)
    none, some = kernel(permutedims(left[:, 1:nx]))       # combinations without a state, and rows that have one
    N, n = left[some, 1:nx], left[some, (nx + 1):end]
    asks(rows, columns) = [i
                           for i in axes(rows, 1)
                           if any(>(STRUCTURE), abs.(rows[i, columns]))]
    empty = q.left * none
    conflict = shares(c, q, empty[:, asks(product(none', left), nx .+ (1:(nz - nx)))])
    moving = shares(c, q, q.left[:, some[asks(
        n, [findall(!, c.steady);
            c.inputs .+ eachindex(c.laws)])]])
    T = N * q.Einv * Z
    # The directions K that these leave open. Without controlled sources they are known without
    # any calculation, and T decides the others whatever the values are.
    K, B = q.free * none, q.free[:, some]
    if c.active
        rest, decided = kernel(product(T, q.free))
        length(decided) == length(some) || throw(selfish(c, q, q.free * rest))
        K, B = q.free * rest, q.free[:, decided]
    end
    _, y, wrong, open_ = solveopen(c, q, T, q.R, zeros(F, length(some), nz), empty, K)
    size(open_, 2) > 0 && throw(selfish(c, q, open_))
    W = zeros(F, 2length(ps), nz)
    foreach(k -> branch_rows!(W, k, ps[k], q, y, nothing), eachindex(ps))
    AB = q.Einv * Z * y
    G = q.Einv * Z * B * inverse(T * B)
    P = I - G * N
    f(X) = Matrix{Float64}(X)
    W, AB, ties = f(W), f(AB), NONE
    if !isempty(c.laws)
        ties, M = joint(c, W, nx + c.inputs, nz)
        W, AB = W * M, AB * M
    end
    return Position(closed, AB[:, 1:nx], AB[:, (nx + 1):end], W[:, 1:nx],
        W[:, (nx + 1):end], f(P), f(-G * n), f(P * q.Einv), conflict, moving, ties),
    wrong
end
