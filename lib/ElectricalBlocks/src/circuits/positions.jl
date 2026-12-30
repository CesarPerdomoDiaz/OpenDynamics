# The equations of one position of the valves, by modified nodal analysis.
#
# The two types below are mutable with constant fields only so that looking one up copies nothing.

"""
The circuit with its valves in given positions, `closed`. States and inputs give everything:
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
    const noise::Matrix{Float64}      # largest coefficient behind `soon`, voltages (1) and currents (2)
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
    conductance::Float64          # the largest of any resistor: turns voltages into currents
    forward::Float64              # the largest forward voltage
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
    inputs = maximum((p.k for p in parts if p.kind in (:V, :I)); init = 0)
    return Network(parts, n, stores, findall(isvalve, parts), inputs,
        maximum((p.k for p in parts if p.kind in (:S, :H)); init = 0),
        [k in steady for k in 1:inputs],
        Pair{Tuple{String, String}, Float64}[q for q in coupled], E, inverse(E),
        maximum((1 / p.val for p in parts if p.kind === :R); init = 0.0),
        maximum(p.vf for p in parts), Store{Position}(),
        [Store{Outlook}() for _ in INSTANTS])
end
function Base.show(io::IO, c::Network)
    print(io, "Network(", length(c.parts), " parts, ", c.nodes,
        " nodes, ", length(c.stores), " states, ", length(c.valves), " valves)")
end

inverse(A) = isempty(A) ? Matrix{Float64}(A) : Matrix{Float64}(inv(A))      # Julia 1.10 cannot invert an empty matrix

const STRUCTURE = 1e-9            # zero for numbers made of ones and turns ratios only
fixesvoltage(p, closed) = p.kind in (:C, :V, :T) || (isvalve(p) && closed)
function drop(p, n)
    w = zeros(1, n)
    p.a > 0 && (w[p.a] += 1)
    p.b > 0 && (w[p.b] -= 1)
    return w
end
add!(Z, i, j, v) = (i > 0 && j > 0 && (Z[i, j] += v); nothing)
pair!(Z, i, j, v) = (add!(Z, i, j, v); add!(Z, j, i, v))
"The current through `p` is `g` times the voltage over `q`."
function conductor!(Z, p, q, g)
    add!(Z, p.a, q.a, g)
    add!(Z, p.b, q.b, g)
    add!(Z, p.a, q.b, -g)
    add!(Z, p.b, q.a, -g)
end

# M y = R [x; u; 1] with y = node potentials, then the currents of the parts that fix a voltage.
# `U` is M with unit values: what a circuit leaves undetermined depends on its structure and not
# on its values, so it is read from U. With h > 0 every capacitor and coil is replaced by one
# step of the implicit Euler method of that length.
function equations(c::Network, closed, h = 0.0)
    ps, nn, nx = c.parts, c.nodes, length(c.stores)
    isclosed = Dict(k => closed[j] for (j, k) in enumerate(c.valves))
    fixed = [k for (k, p) in enumerate(ps) if fixesvoltage(p, get(isclosed, k, false))]
    n = nn + length(fixed)
    row = Dict(k => nn + j for (j, k) in enumerate(fixed))
    col = Dict(k => j for (j, k) in enumerate(c.stores))
    M, U, R = zeros(n, n), zeros(n, n), zeros(n, nx + c.inputs + 1)
    for (k, p) in enumerate(ps)
        if p.kind === :R
            conductor!(M, p, p, 1 / p.val)
            conductor!(U, p, p, 1.0)
        elseif haskey(row, k)
            i = row[k]
            for Z in (M, U)
                pair!(Z, p.a, i, 1.0)
                pair!(Z, p.b, i, -1.0)
                p.kind === :T && (pair!(Z, p.c, i, -p.val); pair!(Z, p.d, i, p.val))
            end
            r = p.kind === :C ? h * c.Einv[col[k], col[k]] : isvalve(p) ? p.val : 0.0
            r > 0 && (M[i, i] -= r; U[i, i] -= 1.0)
            p.kind === :C && (R[i, col[k]] = 1.0)
            p.kind === :V && (R[i, nx + p.k] = 1.0)
            oneway(p) && (R[i, end] = p.vf)
        elseif p.kind === :L
            add!(R, p.a, col[k], -1.0)
            add!(R, p.b, col[k], 1.0)
        elseif p.kind === :I
            add!(R, p.a, nx + p.k, -1.0)
            add!(R, p.b, nx + p.k, 1.0)
        end
    end
    if h > 0
        for (i, a) in enumerate(c.stores), (j, b) in enumerate(c.stores)

            ps[a].kind === ps[b].kind === :L || continue
            conductor!(M, ps[a], ps[b], h * c.Einv[i, j])
            i == j && conductor!(U, ps[a], ps[b], 1.0)
        end
    end
    return (; M, U, R, row, col, n, free = nullspace(U; atol = STRUCTURE))
end

# Solve M y = r where M leaves something open. First the extra equations T y = s decide, then the
# limit e → 0 of equal small leakages e in all open valves and equal small resistances e in the
# ideal closed ones. What is still open after that, such as the shares of two ideal transformers
# in parallel, follows from the same limit with much smaller leakages and resistances in all other
# parts. The solution is Y1/e + Y0; Y1 is not zero where a value is infinite.
function solveopen(c, q, T, r, s)
    V, k = q.free, size(q.free, 2)
    k == 0 && return zero(r), q.M \ r
    K = size(T, 1) == 0 ? V :
        V * nullspace(T * V; atol = STRUCTURE * max(1.0, maximum(abs, T)))
    Y1, S = zero(r), T
    if size(K, 2) > 0
        L, others = leakage(c, q)
        decided, rest = divide(K, L)
        for (B, G) in ((divide(rest, others)[1], others), (decided, L))
            size(B, 2) == 0 && continue
            g = B' * r
            g[abs.(g) .< STRUCTURE] .= 0.0
            Y = B * ((B' * G * B) \ g)
            Y1 += Y
            r = r - G * Y
            S = [S; B' * G]
        end
        s = [s; zeros(size(S, 1) - size(s, 1), size(r, 2))]
    end
    scale = Float64[max(maximum(abs, S[i, :]), floatmin()) for i in axes(S, 1)]
    return Y1, ([q.M V; S ./ scale zeros(size(S, 1), k)] \ [r; s ./ scale])[1:(q.n), :]
end
"The directions in K that the leakages G decide, and the others. Those get no equation at all."
function divide(K, G)
    size(K, 2) == 0 && return K, K
    F = eigen(Symmetric(K' * G * K))
    some = abs.(F.values) .> STRUCTURE
    return K * F.vectors[:, some], K * F.vectors[:, .!some]
end
"The leakages and resistances of the valves without resistance, and those of all other parts."
function leakage(c, q)
    L, others = zeros(q.n, q.n), zeros(q.n, q.n)
    for (k, p) in enumerate(c.parts)
        G = isvalve(p) ? L : others
        haskey(q.row, k) && !(isvalve(p) && p.val > 0) && (G[q.row[k], q.row[k]] -= 1.0)
        haskey(q.row, k) && p.kind !== :T && continue
        w = drop(p, q.n)
        G .+= w' * w
    end
    return L, others
end

function outlook(c::Network, closed, h)
    q, nz = equations(c, closed, h), length(c.stores) + c.inputs + 1
    y1, y0 = solveopen(c, q, zeros(0, q.n), q.R, zeros(0, nz))
    soon, infinite = zeros(length(c.valves), nz), zeros(length(c.valves), nz)
    for (j, k) in enumerate(c.valves), (Z, Y) in ((infinite, y1), (soon, y0))

        p = c.parts[k]
        oneway(p) || continue
        Z[j:j, :] = closed[j] ? Y[q.row[k]:q.row[k], :] : -drop(p, q.n) * Y
        closed[j] || Z === infinite || (Z[j, end] += p.vf)
    end
    volts = maximum(abs, y0[1:(c.nodes), :]; dims = 1)
    amps = maximum(abs, y0[(c.nodes + 1):end, :]; dims = 1, init = 0.0)
    return Outlook(soon, infinite, [volts; amps])
end
function outlook(c::Network, closed, i::Int)
    fetch!((c, q) -> outlook(c, q, INSTANTS[i]), c.outlooks[i], c, packed(closed))
end

"""
    Position(circuit, closed)

The equations with the valves in the positions `closed`, whether the diodes agree or not.
"""
function Position(c::Network, closed)
    ps, nx, nz = c.parts, length(c.stores), length(c.stores) + c.inputs + 1
    q = equations(c, closed)
    Z = zeros(nx, q.n)                                    # Z y = E x'
    for (j, k) in enumerate(c.stores)
        ps[k].kind === :C ? (Z[j, q.row[k]] = 1.0) : (Z[j:j, :] = drop(ps[k], q.n))
    end
    # What is left open puts constraints N x + n u = 0 on the states, and N x' = 0 replaces the
    # missing equations. So an input in n has to be steady.
    left = q.free' * q.R
    F = svd(left[:, 1:nx]; full = true)
    r = count(>(STRUCTURE), F.S)
    known = F.U[:, 1:r]' * left
    N, n = known[:, 1:nx], known[:, (nx + 1):end]
    # the parts behind a demand of the inputs `js`: a loop of parts that carry a current, or
    # parts at the edge of nodes that float together
    function behind(U, js)
        Y = q.free * U * (U' * left[:, nx .+ js])
        size(Y, 2) == 0 && return Int[]
        share(k, p) = haskey(q.row, k) ? maximum(abs, Y[q.row[k], :]) :
                      p.kind in (:I, :L) ? maximum(abs, drop(p, q.n) * Y) : 0.0
        return [k for (k, p) in enumerate(ps) if share(k, p) > 1e-6]
    end
    conflict = behind(F.U[:, (r + 1):end], 1:(c.inputs + 1))
    moving = behind(F.U[:, 1:r], findall(!, c.steady))
    y = solveopen(c, q, N * c.Einv * Z, q.R, zeros(r, nz))[2]
    W = zeros(2length(ps), nz)
    for (k, p) in enumerate(ps)
        W[(2k - 1):(2k - 1), :] = drop(p, q.n) * y
        p.kind === :R && (W[2k, :] = W[2k - 1, :] / p.val)
        haskey(q.row, k) && (W[2k, :] = y[q.row[k], :])
        p.kind === :L && (W[2k, q.col[k]] = 1.0)
        p.kind === :I && (W[2k, nx + p.k] = 1.0)
    end
    AB, G = c.Einv * Z * y, c.Einv * N' * inverse(Symmetric(N * c.Einv * N'))
    P = I - G * N
    return Position(
        closed, AB[:, 1:nx], AB[:, (nx + 1):end], W[:, 1:nx], W[:, (nx + 1):end],
        P, -G * n, P * c.Einv, conflict, moving)
end
