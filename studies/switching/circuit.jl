# A circuit with ideal switches and diodes, reduced to ordinary differential equations for each position of its switches.
#
# States x: capacitor voltages and inductor currents. Inputs u: source values, and a last one that is always 1 for the forward voltages.
# In one position the circuit is linear: x' = A x + B u, and every branch voltage and current is C x + D u.
# An open switch is truly open and a closed one may have no resistance, so nothing artificial makes the equations stiff.
using LinearAlgebra

struct Part
    kind::Symbol          # :R :C :L, :V :I sources, :S switch, :D diode, :T ideal transformer
    a::Int; b::Int        # voltage v = e_a − e_b, current flows from a to b through the part; node 0 is ground
    val::Float64          # R, C or L; resistance of a closed switch or diode, may be 0; turns ratio
    vf::Float64           # forward voltage of a diode
    k::Int                # number of the input of a source, or of the gate of a switch
    c::Int; d::Int        # second winding of a transformer: v_ab = val · v_cd
end
part(kind, a, b, val=0.0; vf=0.0, k=0, c=0, d=0) = Part(kind, a, b, val, vf, k, c, d)

struct Net
    parts::Vector{Part}
    nodes::Int
    stores::Vector{Int}           # parts with a state
    valves::Vector{Int}           # switches and diodes
    inputs::Int
    E::Matrix{Float64}            # E x' = (capacitor currents, inductor voltages), with mutual inductances
    Einv::Matrix{Float64}
    conductance::Float64          # the largest of any resistor: turns the size of voltages into one for currents
end
function Net(parts; mutual=Tuple{Int,Int,Float64}[])
    stores, valves = findall(p -> p.kind in (:C, :L), parts), findall(p -> p.kind in (:S, :D), parts)
    E = Matrix(Diagonal([parts[k].val for k in stores]))
    for (i, j, M) in mutual
        a, b = findfirst(==(i), stores), findfirst(==(j), stores)
        E[a, b] = E[b, a] = M
    end
    return Net(parts, maximum(max(p.a, p.b, p.c, p.d) for p in parts), stores, valves, maximum((p.k for p in parts if p.kind in (:V, :I)); init=0),
        E, inv(E), maximum((1 / p.val for p in parts if p.kind === :R); init=0.0))
end

"""
One position of the switches. `P x + Q u` puts the states on the constraints of the position (an open inductor carries no current,
parallel capacitors share a voltage) without changing charge or flux. `soon` and `infinite` have a row for each diode that must not
be negative: its current if it conducts, else its distance to the forward voltage, an instant `h` later. A value can be infinite in
a position, such as the voltage over a current without a path; its sign counts first.
"""
struct Position
    A::Matrix{Float64}; B::Matrix{Float64}; C::Matrix{Float64}; D::Matrix{Float64}
    P::Matrix{Float64}; Q::Matrix{Float64}
    soon::Matrix{Float64}; infinite::Matrix{Float64}      # times [x; u]
    noise::Matrix{Float64}                                # largest coefficient behind `soon`, voltages (1) and currents (2)
    problem::String
end
const UNCONNECTED = "part of the circuit is connected to nothing that fixes its potential"
const NOPATH = "a source is short-circuited, or its current has no path"

fixesvoltage(p, closed) = p.kind in (:C, :V, :T) || (p.kind in (:S, :D) && closed)
drop(p, n) = (w = zeros(1, n); p.a > 0 && (w[p.a] += 1); p.b > 0 && (w[p.b] -= 1); w)

# M y = R [x; u] with y = node potentials, then the currents of branches that fix a voltage (modified nodal analysis).
# `U` is M with unit values: what a circuit leaves undetermined depends on its structure, not on its values, so it is read from U.
# With h > 0 every capacitor and inductor is replaced by one step of the implicit Euler method of that length.
function equations(net, closed, h=0.0)
    ps, nn, nx = net.parts, net.nodes, length(net.stores)
    isclosed = Dict(k => closed[j] for (j, k) in enumerate(net.valves))
    fixed = [k for (k, p) in enumerate(ps) if fixesvoltage(p, get(isclosed, k, false))]
    n = nn + length(fixed)
    row, col = Dict(k => nn + j for (j, k) in enumerate(fixed)), Dict(k => j for (j, k) in enumerate(net.stores))
    M, U, R = zeros(n, n), zeros(n, n), zeros(n, nx + net.inputs + 1)
    add!(Z, i, j, v) = (i > 0 && j > 0 && (Z[i, j] += v); nothing)
    pair!(Z, i, j, v) = (add!(Z, i, j, v); add!(Z, j, i, v))
    conductor!(Z, p, q, g) = (add!(Z, p.a, q.a, g); add!(Z, p.b, q.b, g); add!(Z, p.a, q.b, -g); add!(Z, p.b, q.a, -g))
    for (k, p) in enumerate(ps)
        if p.kind === :R
            conductor!(M, p, p, 1 / p.val)
            conductor!(U, p, p, 1.0)
        elseif haskey(row, k)
            i = row[k]
            for Z in (M, U)
                pair!(Z, p.a, i, 1.0); pair!(Z, p.b, i, -1.0)
                p.kind === :T && (pair!(Z, p.c, i, -p.val); pair!(Z, p.d, i, p.val))
            end
            r = p.kind === :C ? h * net.Einv[col[k], col[k]] : p.kind in (:S, :D) ? p.val : 0.0
            r > 0 && (M[i, i] -= r; U[i, i] -= 1.0)
            p.kind === :C && (R[i, col[k]] = 1.0)
            p.kind === :V && (R[i, nx+p.k] = 1.0)
            p.kind === :D && (R[i, end] = p.vf)
        elseif p.kind === :L
            add!(R, p.a, col[k], -1.0); add!(R, p.b, col[k], 1.0)
        elseif p.kind === :I
            add!(R, p.a, nx + p.k, -1.0); add!(R, p.b, nx + p.k, 1.0)
        end
    end
    if h > 0
        for (i, a) in enumerate(net.stores), (j, b) in enumerate(net.stores)
            ps[a].kind === ps[b].kind === :L || continue
            conductor!(M, ps[a], ps[b], h * net.Einv[i, j])
            i == j && conductor!(U, ps[a], ps[b], 1.0)
        end
    end
    return (; M, U, R, row, col, n, free=nullspace(U; atol=1e-9))
end

# Solve M y = r where M leaves something open. First the extra equations T y = s decide, then the limit e → 0 of equal small leakages e in
# all open switches and equal small resistances e in the ideal closed ones. The solution is Y1/e + Y0; Y1 is not zero where a value is infinite.
function solveopen(net, q, T, r, s)
    V, k = q.free, size(q.free, 2)
    k == 0 && return zero(r), q.M \ r
    K = size(T, 1) == 0 ? V : V * nullspace(T * V; atol=1e-9 * max(1.0, maximum(abs, T)))
    L = zeros(q.n, q.n)
    for j in net.valves
        p = net.parts[j]
        haskey(q.row, j) ? (p.val == 0 && (L[q.row[j], q.row[j]] = -1.0)) : (w = drop(p, q.n); L .+= w' * w)
    end
    Y1, S = zero(r), T
    if size(K, 2) > 0
        H = K' * L * K
        rank(H; atol=1e-9) == size(K, 2) || return nothing
        g = K' * r
        g[abs.(g).<1e-9] .= 0.0                           # made of ones and turns ratios only: anything smaller is rounding
        Y1 = K * (H \ g)
        r, S, s = r - L * Y1, [T; K' * L], [s; zeros(size(K, 2), size(r, 2))]
    end
    scale = Float64[maximum(abs, S[i, :]) for i in axes(S, 1)]
    return Y1, ([q.M V; S./scale zeros(k, k)]\[r; s ./ scale])[1:q.n, :]
end

function position(net::Net, closed::Vector{Bool}; h=1e-9)
    ps, nx, nz = net.parts, length(net.stores), length(net.stores) + net.inputs + 1
    # an instant later
    q = equations(net, closed, h)
    y = solveopen(net, q, zeros(0, q.n), q.R, zeros(0, nz))
    y === nothing && return Position((zeros(0, 0) for _ in 1:9)..., UNCONNECTED)
    soon, infinite = zeros(length(net.valves), nz), zeros(length(net.valves), nz)
    for (j, k) in enumerate(net.valves), (Z, Y) in ((infinite, y[1]), (soon, y[2]))
        ps[k].kind === :D || continue
        Z[j:j, :] = closed[j] ? Y[q.row[k]:q.row[k], :] : -drop(ps[k], q.n) * Y
        closed[j] || Z === infinite || (Z[j, end] += ps[k].vf)
    end
    noise = [maximum(abs, y[2][1:net.nodes, :]; dims=1); maximum(abs, y[2][net.nodes+1:end, :]; dims=1, init=0.0)]
    # the equations of the position: what is left open puts constraints N x + n u = 0 on the states, and N x' = 0 replaces the missing equations
    q = equations(net, closed)
    Z = zeros(nx, q.n)                                    # Z y = E x'
    for (j, k) in enumerate(net.stores)
        ps[k].kind === :C ? (Z[j, q.row[k]] = 1.0) : (Z[j:j, :] = drop(ps[k], q.n))
    end
    left = q.free' * q.R
    F = svd(left[:, 1:nx]; full=true)
    r = count(>(1e-9), F.S)
    constraints, rest = F.U[:, 1:r]' * left, F.U[:, r+1:end]' * left
    N, n = constraints[:, 1:nx], constraints[:, nx+1:end]
    problem = maximum(abs, rest; init=0.0) > 1e-9 ? NOPATH : ""
    Y = solveopen(net, q, N * net.Einv * Z, q.R, zeros(r, nz))[2]     # inputs that appear in a constraint must be constant between events
    W = zeros(2length(ps), nz)
    for (k, p) in enumerate(ps)
        W[2k-1:2k-1, :] = drop(p, q.n) * Y
        p.kind === :R && (W[2k, :] = W[2k-1, :] / p.val)
        haskey(q.row, k) && (W[2k, :] = Y[q.row[k], :])
        p.kind === :L && (W[2k, q.col[k]] = 1.0)
        p.kind === :I && (W[2k, nx+p.k] = 1.0)
    end
    AB = net.Einv * Z * Y
    G = net.Einv * N' * inv(Symmetric(N * net.Einv * N'))
    return Position(AB[:, 1:nx], AB[:, nx+1:end], W[:, 1:nx], W[:, nx+1:end], I - G * N, -G * n, soon, infinite, noise, problem)
end

@inline function rowtimes(Z, j, x, u)
    v, nx = 0.0, length(x)
    @inbounds for i in 1:nx; v += Z[j, i] * x[i]; end
    @inbounds for i in eachindex(u); v += Z[j, nx+i] * u[i]; end
    return v
end
@inline function rowsize(Z, j, x, u)
    v, nx = 0.0, length(x)
    @inbounds for i in 1:nx; v += abs(Z[j, i] * x[i]); end
    @inbounds for i in eachindex(u); v += abs(Z[j, nx+i] * u[i]); end
    return v
end

# A diode counts as wrong when its current or voltage is beyond WRONG times the largest current or voltage of the run so far.
# The search for a better position looks 100 times closer, so what is found wrong is always put right.
const WRONG = 1e-9

"""
Find the position in which every diode is right an instant later. With one implicit Euler step every part acts as a resistance, so this is a
linear complementarity problem, which has one solution. Diodes are exchanged until it is found; `lookup` keeps all matrices, so this only multiplies.
"""
function commutate(net::Net, lookup, x, u, closed::Vector{Bool}, size)
    for iter in 1:500
        q = lookup(closed)
        q.problem == UNCONNECTED && return closed, iter, q
        wrong = Int[]
        for (j, k) in enumerate(net.valves)
            net.parts[k].kind === :D || continue
            i = closed[j] ? 2 : 1
            v = rowtimes(q.infinite, j, x, u)
            (abs(v) > 1e-12 * (size[1] + size[2]) ? v < 0 : rowtimes(q.soon, j, x, u) < -WRONG / 100 * size[i] - 1e-15 * rowsize(q.noise, i, x, u)) && push!(wrong, j)
        end
        isempty(wrong) && return closed, iter, q
        closed = copy(closed)
        for j in (iter <= 10 ? wrong : wrong[1:1])         # one at a time, the first one first, always ends for passive parts
            closed[j] = !closed[j]
        end
    end
    error("no consistent position")
end
