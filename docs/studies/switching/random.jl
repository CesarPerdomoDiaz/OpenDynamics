# Random circuits.   julia --project=editor/server docs/studies/switching/random.jl 1 300
# Each must run to its end with every diode right at every step, or be refused for a reason that can be explained.
using OrdinaryDiffEqRosenbrock, Random
include("run.jl")
function randomnet(rng)
    nn, nsource = rand(rng, 3:6), rand(rng, 1:2)
    between(lo, hi) = 10.0^(lo + (hi - lo) * rand(rng))
    ps, gates = Part[], 0
    for k in 1:nsource; push!(ps, part(:V, nn + k, 0; k), part(:R, nn + k, k, between(-1, 1))); end
    for n in 1:nn; rand(rng) < 0.6 && push!(ps, part(:R, n, 0, between(0, 3))); end
    for _ in 1:rand(rng, 5:11)
        a = rand(rng, 0:nn); b = rand(rng, setdiff(0:nn, a)); q = rand(rng); r = rand(rng, (0.0, 1e-3))
        push!(ps, q < 0.15 ? part(:R, a, b, between(-1, 3)) : q < 0.35 ? part(:L, a, b, between(-4, -2)) : q < 0.5 ? part(:C, a, b, between(-6, -4)) :
                  q < 0.88 ? part(:D, a, b, r; vf=rand(rng, (0.0, 0.7))) : part(:S, a, b, r; k=(gates += 1)))
    end
    return ps, nn, gates, nsource
end
function campaign(seeds; seconds=55)
    seen, failures, t0 = Dict{String,Int}(), String[], time()
    changes = tries = done = 0; worst = 0.0
    note(k) = (seen[k] = get(seen, k, 0) + 1)
    for seed in seeds
        time() - t0 > seconds && break
        done += 1
        rng = Xoshiro(seed)
        ps, nn, ngate, nsource = randomnet(rng)
        used(n) = any(p -> n in (p.a, p.b), ps)
        all(used, 1:nn) || (note("not a circuit: a node without parts"); continue)
        net, T = Net(ps), 1e-3
        phase, duty = rand(rng, ngate), 0.2 .+ 0.6rand(rng, ngate)
        amplitude, w = 10 .+ 90rand(rng, nsource), 2pi .* rand(rng, (0.0, 50.0, 400.0), nsource)
        gates(t) = [mod(t / T - phase[k], 1) < duty[k] for k in 1:ngate]
        instants = sort!([(n + phase[k] + s) * T for n in -1:20 for k in 1:ngate for s in (0, duty[k])])
        source!(u, t) = (for k in 1:nsource; u[k] = amplitude[k] * cos(w[k] * t + k); end)
        wrong = 0.0
        function trace(r, x, t)                            # the law of an ideal diode, whatever the search decided
            for (j, k) in enumerate(net.valves)
                net.parts[k].kind === :D || continue
                wrong = max(wrong, r.closed[j] ? -branch(r, 2k, x, t) / r.size[2] : (branch(r, 2k - 1, x, t) - net.parts[k].vf) / r.size[1])
            end
        end
        try
            s = simulate(net, zeros(length(net.stores)), source!, gates, instants, 0.02; alg=implicit(), reltol=1e-7, abstol=1e-9, maxsteps=20_000, trace, dtmax=maximum(w) > 0 ? 2pi / maximum(w) / 40 : Inf)
            changes += s.changes; tries = max(tries, s.tries); worst = max(worst, wrong)
            wrong < 1e-6 ? note("ran, every diode right") : (note("ran, a diode wrong"); push!(failures, "$seed: a diode is wrong by $(round(wrong; sigdigits=2))"))
        catch e
            e isa InterruptException && rethrow()
            e isa Refused ? note("refused: " * (startswith(e.reason, "a stored") ? "a stored current or voltage would have to jump" : e.reason)) : (note("not solved"); push!(failures, "$seed: " * first(sprint(showerror, e), 120)))
        end
    end
    return (; done, seen, failures, changes, tries, worst, seconds=time() - t0)
end
if abspath(PROGRAM_FILE) == @__FILE__
    campaign(1:2)
    lo, hi = parse.(Int, ARGS)
    c = campaign(lo:hi)
    println("$(c.done) circuits, seeds $lo to $(lo + c.done - 1), $(round(c.seconds; digits=0)) s: $(c.changes) changes, at most $(c.tries) tries, largest error of a diode $(round(c.worst; sigdigits=2)) of full scale")
    foreach(((k, n),) -> println("  ", lpad(n, 5), "  ", k), sort!(collect(c.seen); by=last, rev=true))
    foreach(f -> println("  ! ", f), c.failures)
end
