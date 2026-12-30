# The same families in ModelingToolkit, built from components as a user would.   julia --project=test/reference test/benchmarks/scaling/mtk.jl
t0 = time_ns();
using ModelingToolkit, OrdinaryDiffEqTsit5, JSON;
const LOAD = (time_ns() - t0) / 1e9
using ModelingToolkit: t_nounits as t, D_nounits as D
include("models.jl")
println("load ", round(LOAD; digits = 1), " s")
function stage(tau; name)
    (@parameters tau = tau; @variables u(t) y(t) = 0.0;
        System([D(y) ~ (u - y) / tau], t, [u, y], [tau]; name))
end
function chain(n)
    _, _, tau = chainmatrix(n)
    ss = [stage(tau[i]; name = Symbol(:s, i)) for i in 1:n]
    System([ss[1].u ~ 1.0; [ss[i].u ~ ss[i - 1].y for i in 2:n]],
        t, [], []; systems = ss, name = :chain)
end
@connector function Pin(; name)
    @variables v(t) i(t) [connect = Flow]
    System(Equation[], t, [v, i], []; name)
end
function onep(eqs, vars, pars; name)
    @named p = Pin()
    @named n = Pin()
    @variables v(t) i(t)
    System([v ~ p.v - n.v; 0 ~ p.i + n.i; i ~ p.i; eqs(v, i)],
        t, [v, i, vars...], pars; systems = [p, n], name)
end
R(r; name) = (@parameters r = r; onep((v, i) -> v ~ r * i, [], [r]; name))
L(l; name) = (@parameters l = l; onep((v, i) -> D(i) ~ v / l, [], [l]; name))
C(c; name) = (@parameters c = c; onep((v, i) -> D(v) ~ i / c, [], [c]; name))
V(; name) = onep((v, i) -> v ~ 1.0, [], []; name)
G(; name) = (@named g = Pin(); System([g.v ~ 0], t, [], []; systems = [g], name))
function ladder(n)
    @named src = V()
    @named gnd = G()
    ss = System[src, gnd]
    eqs = Equation[connect(src.n, gnd.g)]
    prev = src.p
    u0 = Pair[]
    for k in 1:n
        r = R(LADDER.R; name = Symbol(:R, k))
        l = L(LADDER.L; name = Symbol(:L, k))
        c = C(LADDER.C; name = Symbol(:C, k))
        g = R(1 / LADDER.G; name = Symbol(:G, k))
        append!(ss, [r, l, c, g])
        append!(eqs, [connect(prev, r.p), connect(r.n, l.p),
            connect(l.n, c.p, g.p), connect(c.n, g.n, gnd.g)])
        prev = l.n
        push!(u0, l.i => 0.0, c.v => 0.0)
    end
    System(eqs, t, [], []; systems = ss, name = :ladder), u0
end
rows = Any[]
function measure(kind, n, sys, u0, tend, exact, var)
    GC.gc()
    simp = @elapsed s = mtkcompile(sys)
    prob_ = @elapsed prob = ODEProblem(s, u0, (0.0, tend))
    go() = solve(prob, Tsit5(); reltol = 1e-8, abstol = 1e-10, saveat = tend / 10)
    first = @elapsed sol = go()
    warm = minimum(@elapsed(go()) for _ in 1:5)
    err = maximum((abs(sol(tt; idxs = var(s)) - x) for (tt, x) in exact); init = 0.0)
    push!(rows,
        Dict("family" => kind, "size" => n, "simplify" => simp,
            "problem" => prob_, "first" => first, "warm" => warm,
            "error" => err, "states" => length(unknowns(s)), "load" => LOAD))
    println(rpad(kind, 8), lpad(n, 5), "  simplify ", round(simp; digits = 2),
        " s  problem ", round(prob_; digits = 2), " s  first ",
        round(first; digits = 2), " s  warm ", round(1e3warm; digits = 2),
        " ms  error ", round(err; sigdigits = 2), "  states ", length(unknowns(s)))
end
measure("warm-up", 3, chain(3), [], 5.0, [], s -> nothing)
for n in (isempty(ARGS) ? (10, 100, 300) : parse.(Int, split(ARGS[1], ',')))
    A, b, _ = chainmatrix(n)
    ts = 0.5:0.5:5
    k = min(n, 5)
    measure("chain", n, chain(n), [], 5.0,
        collect(zip(ts, [x[k] for x in exactstep(A, b, ts)])),
        s -> getproperty(s, Symbol(:s, k)).y)
end
for n in (isempty(ARGS) ? (5, 20, 60) :
          length(ARGS) > 1 ? parse.(Int, split(ARGS[2], ',')) : ())
    A, b = laddermatrix(n)
    ts = 0.005:0.005:0.05
    sys, u0 = ladder(n)
    measure(
        "ladder", n, sys, u0, 0.05, collect(zip(ts, [x[2n] for x in exactstep(A, b, ts)])),
        s -> getproperty(s, Symbol(:C, n)).v)
end
open(io -> JSON.print(io, rows, 1), joinpath(@__DIR__, "..", "results", "scaling-mtk.json"), "w")
