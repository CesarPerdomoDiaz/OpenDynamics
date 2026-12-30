# The run loop of the study. It uses the solver of the engine and finds events the same way: inside a step, from the solver's own interpolation.
include("circuit.jl")
using OpenDynamics
const SciMLBase = OpenDynamics.SciMLBase
using .SciMLBase: ODEProblem, ODEFunction, init, step!, add_tstop!, change_t_via_interpolation!, derivative_discontinuity!
const Tsit5 = OpenDynamics.OrdinaryDiffEqTsit5.Tsit5
implicit() = Main.Rodas5P(autodiff=Base.require(Base.PkgId(Base.UUID("47edcb42-4c32-4615-8424-f2b9edc5f35b"), "ADTypes")).AutoFiniteDiff())

struct Refused <: Exception; reason::String; end
Base.showerror(io::IO, e::Refused) = print(io, "refused: ", e.reason)

mutable struct Run
    net::Net
    kept::Dict{Tuple{Vector{Bool},Float64},Position}
    pos::Position
    closed::Vector{Bool}
    u::Vector{Float64}
    source!::Any
    size::Vector{Float64}         # largest voltage and current so far
end
at(r, t) = (r.source!(r.u, t); r.u[end] = 1.0; r.u)
lookup(r, closed, h) = get!(() -> position(r.net, closed; h), r.kept, (closed, h))
function rhs!(dx, x, r, t)
    A, B, u = r.pos.A, r.pos.B, at(r, t)
    fill!(dx, 0.0)
    @inbounds for j in axes(A, 2), i in axes(A, 1); dx[i] += A[i, j] * x[j]; end
    @inbounds for j in axes(B, 2), i in axes(B, 1); dx[i] += B[i, j] * u[j]; end
    return nothing
end
"Row 2k−1 is the voltage of part k and row 2k its current."
function branch(r, row, x, t)
    u, s = at(r, t), 0.0
    @inbounds for j in eachindex(x); s += r.pos.C[row, j] * x[j]; end
    @inbounds for j in eachindex(u); s += r.pos.D[row, j] * u[j]; end
    return s
end
# Not negative while every diode is right.
function guards!(g, r, x, t)
    for (j, k) in enumerate(r.net.valves)
        p = r.net.parts[k]
        g[j] = p.kind === :S ? 1.0 : r.closed[j] ? branch(r, 2k, x, t) + WRONG * r.size[2] : p.vf - branch(r, 2k - 1, x, t) + WRONG * r.size[1]
    end
end
function measure!(r, x, t)
    for k in eachindex(r.net.parts), i in 1:2
        r.size[i] = max(r.size[i], abs(branch(r, 2k - 2 + i, x, t)))
    end
    r.size[2] = max(r.size[2], r.size[1] * r.net.conductance)
end

"""
    simulate(net, x0, source!, gates, instants, tend)

`source!(u, t)` fills the inputs, `gates(t)` gives the state of every gate between the `instants` at which one may change. `mean` asks for the
mean of a branch row from `from` on, and `trace(run, x, t)` is called at the end of every step.
"""
function simulate(net::Net, x0, source!, gates, instants, tend; alg=Tsit5(), reltol=1e-8, abstol=1e-10, dtmax=Inf, maxsteps=200_000, mean=0, from=0.0, trace=nothing)
    nv = length(net.valves)
    r = Run(net, Dict{Tuple{Vector{Bool},Float64},Position}(), position(net, fill(false, nv)), fill(false, nv), zeros(net.inputs + 1), source!, [1e-12, 1e-12])
    for q in range(0, tend; length=50); r.size[1] = max(r.size[1], maximum(abs, at(r, q)[1:end-1]; init=0.0)); end
    r.size[1] = max(r.size[1], maximum((p.vf for p in net.parts); init=0.0)); r.size[2] = max(r.size[2], r.size[1] * net.conductance)
    x, g, gnew, gmid = copy(x0), zeros(nv), zeros(nv), zeros(nv)
    changes, tries, integral, started = 0, 0, 0.0, false
    function change!(x, t, gate)
        guess = copy(r.closed)
        if started
            x .= r.pos.P * x + r.pos.Q * at(r, t)          # what the solver drifted off the constraints
            guards!(g, r, x, t)
            for j in 1:nv; g[j] < 0 && (guess[j] = !guess[j]); end
        end
        for (j, k) in enumerate(net.valves); net.parts[k].kind === :S && (guess[j] = gate[net.parts[k].k]); end
        local xn
        for h in (1e-9, 1e-11, 1e-13)                      # a circuit may settle faster than h: then the position does not hold now, so look closer
            closed, n, q = commutate(net, c -> lookup(r, c, h), x, copy(at(r, t + h)), guess, r.size)
            tries = max(tries, n)
            isempty(q.problem) || throw(Refused(q.problem))
            xn = q.P * x + q.Q * at(r, t)
            r.closed, r.pos = closed, q
            guards!(g, r, xn, t)
            minimum(g; init=0.0) >= 0 && break
        end
        d = maximum(abs, xn - x; init=0.0)
        d <= 1e-6 * maximum(r.size) || throw(Refused("a stored current or voltage would have to jump by $(round(d; sigdigits=4)) at t = $(round(t; sigdigits=6)) s and lose $(round((x' * net.E * x - xn' * net.E * xn) / 2; sigdigits=4)) J"))
        x .= xn
        changes += 1; started = true
    end
    ts = [0.0; filter(t -> 0 < t < tend, instants); tend]
    change!(x, 0.0, gates((ts[1] + ts[2]) / 2))
    integ = init(ODEProblem{true}(ODEFunction{true,SciMLBase.FullSpecialize}(rhs!), x, (0.0, tend), r), alg; reltol, abstol, dtmax, dt=1e-6 * tend, save_everystep=false, save_start=false, save_end=false, dense=false, calck=true, maxiters=typemax(Int))
    xs, steps = similar(x), 0
    state!(t) = t == integ.t ? copyto!(xs, integ.u) : integ(xs, t)      # a step may have no length, and then there is nothing to interpolate
    for s in 1:length(ts)-1
        gate = gates((ts[s] + ts[s+1]) / 2)
        s > 1 && (change!(integ.u, ts[s], gate); derivative_discontinuity!(integ, true))
        guards!(g, r, integ.u, ts[s])
        ts[s+1] < tend && add_tstop!(integ, ts[s+1])
        while integ.t < ts[s+1]
            t0 = integ.t
            step!(integ)
            (steps += 1) > maxsteps && error("more than $maxsteps steps at t = $(integ.t) after $changes changes")
            hit, left = Inf, t0
            for q in 1:4
                tq = q == 4 ? integ.t : t0 + (integ.t - t0) * q / 4
                state!(tq); guards!(gnew, r, xs, tq)
                for j in 1:nv
                    gnew[j] < 0 || continue
                    a, b = left, min(tq, hit)
                    while b - a > 1e-15 * max(1.0, b) + 1e-16
                        m = (a + b) / 2
                        (m <= a || m >= b) && break
                        state!(m); guards!(gmid, r, xs, m)
                        gmid[j] < 0 ? (b = m) : (a = m)
                    end
                    hit = b
                end
                hit < Inf && break
                left = tq
            end
            t1 = min(hit, integ.t)
            if mean > 0 && t1 > max(t0, from)
                a = max(t0, from)
                for (z, w) in ((-sqrt(0.6), 5 / 9), (0.0, 8 / 9), (sqrt(0.6), 5 / 9))
                    tm = (a + t1) / 2 + z * (t1 - a) / 2
                    state!(tm); integral += w * (t1 - a) / 2 * branch(r, mean, xs, tm)
                end
            end
            state!(t1); measure!(r, xs, t1)
            trace === nothing || trace(r, xs, t1)
            if hit < Inf
                hit < integ.t && (change_t_via_interpolation!(integ, hit); hit < ts[s+1] && add_tstop!(integ, ts[s+1]))
                change!(integ.u, hit, gate)
                derivative_discontinuity!(integ, true)
            end
        end
    end
    return (; x=copy(integ.u), mean=integral / (tend - from), changes, steps, evaluations=integ.stats.nf, positions=length(r.kept), tries, run=r)
end
