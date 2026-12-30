# Feasibility check, not part of the application: the RC circuit of case P01 in ModelingToolkit, compared with
# the exact response and with this project's own electrical network. Run in its own environment:
#   julia --project=test/reference test/reference/rc.jl
const T0 = time()
using ModelingToolkit, OrdinaryDiffEqTsit5
using ModelingToolkit: t_nounits as t, D_nounits as D
const LOADED = time() - T0
using JSON

@connector function Pin(; name)
    @variables v(t) i(t) [connect = Flow]
    System(Equation[], t, [v, i], []; name)
end
@component function Resistor(; name, R)
    @named p = Pin()
    @named n = Pin()
    @variables v(t)
    @parameters R = R
    System([v ~ p.v - n.v, 0 ~ p.i + n.i, v ~ R * p.i], t, [v], [R]; systems = [p, n], name)
end
@component function Capacitor(; name, C)
    @named p = Pin()
    @named n = Pin()
    @variables v(t)
    @parameters C = C
    System(
        [v ~ p.v - n.v, 0 ~ p.i + n.i, D(v) ~ p.i / C], t, [v], [C]; systems = [p, n], name)
end
@component function Source(; name, V)
    @named p = Pin()
    @named n = Pin()
    @parameters V = V
    System([p.v - n.v ~ V, 0 ~ p.i + n.i], t, [], [V]; systems = [p, n], name)
end
@component function Ground(; name)
    @named g = Pin()
    System([g.v ~ 0], t, [], []; systems = [g], name)
end
timed(f) = (a = time_ns(); r = f(); (r, (time_ns() - a) / 1e9))

function build()
    @named src = Source(V = 1.0)
    @named r = Resistor(R = 1000.0)
    @named c = Capacitor(C = 1e-3)
    @named gnd = Ground()
    @named rc = System(
        [connect(src.p, r.p), connect(r.n, c.p),
            connect(c.n, src.n), connect(src.n, gnd.g)],
        t;
        systems = [src, r, c, gnd])
    return mtkcompile(rc)
end
sys, first_compile = timed(build)
sys, again = timed(build)
prob, problem = timed(() -> ODEProblem(sys, [sys.c.v => 0.0], (0.0, 5.0)))
sol, solve1 = timed(() -> solve(
    prob, Tsit5(); reltol = 1e-9, abstol = 1e-11, saveat = 0.05))
_, solve2 = timed(() -> solve(prob, Tsit5(); reltol = 1e-9, abstol = 1e-11, saveat = 0.05))
v, i = sol[sys.c.v], sol[sys.r.p.i]                     # labelled voltage and current recovered by name
ev, ei = maximum(abs, v .- (1 .- exp.(-sol.t))), maximum(abs, i .- 1e-3 .* exp.(-sol.t))
out = Dict("versions" => string("ModelingToolkit ", pkgversion(ModelingToolkit)),
    "states" => length(unknowns(sys)), "load_s" => LOADED,
    "first_simplify_s" => first_compile, "second_simplify_s" => again,
    "problem_s" => problem, "first_solve_s" => solve1, "second_solve_s" => solve2,
    "voltage_error" => ev, "current_error" => ei)
foreach(k -> println(rpad(k, 20), out[k]), sort!(collect(keys(out))))
@assert ev < 1e-7 && ei < 1e-10
mkpath(joinpath(@__DIR__, "..", "..", "build", "evidence"))
write(joinpath(@__DIR__, "..", "..", "build", "evidence", "mtk.json"), JSON.json(out))
