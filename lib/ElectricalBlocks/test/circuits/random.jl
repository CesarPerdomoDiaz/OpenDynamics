# Random circuits. Each must run to its end with every diode right at every step, or be refused
# for a reason that names the parts.

# With Julia 1.13 the first 4,002 seeds give the circuits of docs/studies/switching.
# With `thyristors`, about half of the diodes get a gate.
function randomcircuit(rng; thyristors = false)
    nn, nsource = rand(rng, 3:6), rand(rng, 1:2)
    between(lo, hi) = 10.0^(lo + (hi - lo) * rand(rng))
    ps, gates = Part[], 0
    add(make, args...; kw...) = push!(ps,
        make("$(uppercasefirst(string(make)))$(length(ps) + 1)", args...; kw...))
    for k in 1:nsource
        add(source, nn + k, 0; input = k)
        add(resistor, nn + k, k, between(-1, 1))
    end
    for n in 1:nn
        rand(rng) < 0.6 && add(resistor, n, 0, between(0, 3))
    end
    for _ in 1:rand(rng, 5:11)
        a = rand(rng, 0:nn)
        b = rand(rng, setdiff(0:nn, a))
        q = rand(rng)
        r = rand(rng, (0.0, 1e-3))
        if q < 0.15
            add(resistor, a, b, between(-1, 3))
        elseif q < 0.35
            add(inductor, a, b, between(-4, -2))
        elseif q < 0.5
            add(capacitor, a, b, between(-6, -4))
        elseif q < 0.88
            vf = rand(rng, (0.0, 0.7))
            if thyristors && rand(rng, Bool)
                add(thyristor, a, b; r, vf, gate = (gates += 1))
            else
                add(diode, a, b; r, vf)
            end
        else
            add(switch, a, b; r, gate = (gates += 1))
        end
    end
    return ps, nn, gates, nsource
end

struct Case
    circuit::Network
    sources::Waves
    phase::Vector{Float64}      # gate k is on from `phase[k]` for `duty[k]` of every millisecond
    duty::Vector{Float64}
end
gates(q::Case, t) = [mod(1000t - q.phase[k], 1) < q.duty[k] for k in eachindex(q.duty)]
function instants(q::Case)
    ts = [(n + q.phase[k] + s) / 1000 for n in -1:20 for k in eachindex(q.duty)
          for s in (0, q.duty[k])]
    return sort!(ts)
end
function run(q::Case; tend = 0.02, kw...)
    travel(q.circuit, q.sources, t -> gates(q, t), instants(q), tend; kw...)
end

function randomcase(seed; thyristors = false)
    rng = Xoshiro(seed)
    ps, nn, ngate, nsource = randomcircuit(rng; thyristors)
    c = Network(ps)
    phase, duty = rand(rng, ngate), 0.2 .+ 0.6rand(rng, ngate)
    amplitude, w = 10 .+ 90rand(rng, nsource), 2pi .* rand(rng, (0.0, 50.0, 400.0), nsource)
    waves = Waves(zeros(nsource), amplitude, w, collect(1.0:nsource) .+ pi / 2)
    return Case(c, waves, phase, duty)
end

"Which states are capacitors, which are coils"
function kinds(seed)
    c = randomcase(seed; thyristors = true).circuit
    return [c.parts[k].kind for k in c.stores]
end

"""
The laws of diode, thyristor and switch at one instant, whatever the search decided. The largest
violation, relative to the largest voltage and current so far.
"""
function violation(c, x, z, u, gate)
    worst, nv = 0.0, nvalves(c)
    volts, amps = Circuits.largest(c, x, z, u)
    for (j, k) in enumerate(c.valves)
        p, (v, i), closed = c.parts[k], branch(c, k, x, z, u), isclosed(c, j, z)
        p.kind === :S && closed != gate[p.k] && return Inf
        p.kind === :S && continue
        fires = p.kind === :D || gate[p.k]
        worst = max(worst, closed ? -i / amps : fires ? (v - p.vf) / volts : 0.0)
    end
    return worst
end

"""
Kirchhoff's laws and the law of every part, for the matrices of a position and without nodal
analysis. The largest error, relative to the largest coefficient.
"""
function lawerror(c::Network, q)
    nx, ps = nstates(c), c.parts
    nz = nx + ninputs(c) + 1
    W, X = [q.C q.D], [I(nx) zeros(nx, nz - nx)]
    v(k) = W[(2k - 1):(2k - 1), :]
    i(k) = W[(2k):(2k), :]
    input(k) = Float64[j == nx + k for _ in 1:1, j in 1:nz]
    current, volts = zeros(c.nodes, nz), zeros(0, nz)
    incidence = zeros(0, c.nodes)
    function wire(a, b, f, k)
        e = zeros(1, c.nodes)
        a > 0 && (current[a:a, :] += f * i(k); e[a] += 1)
        b > 0 && (current[b:b, :] -= f * i(k); e[b] -= 1)
        return e
    end
    for (k, p) in enumerate(ps)
        incidence, volts = [incidence; wire(p.a, p.b, 1.0, k)], [volts; v(k)]
        p.kind === :T || continue
        incidence = [incidence; p.val * wire(p.c, p.d, -p.val, k)]
        volts = [volts; v(k)]
    end
    # currents add up to zero, and voltages come from potentials
    errors = Any[current, incidence * (incidence \ volts) - volts]
    slope = c.E * [q.A q.B]
    for (k, p) in enumerate(ps)
        j, s = findfirst(==(k), c.valves), findfirst(==(k), c.stores)
        push!(errors,
            if p.kind === :R
                v(k) - p.val * i(k)
            elseif p.kind === :V
                v(k) - input(p.k)
            elseif p.kind === :I
                i(k) - input(p.k)
            elseif p.kind === :C
                [v(k) - X[s:s, :]; i(k) - slope[s:s, :]]
            elseif p.kind === :L
                [i(k) - X[s:s, :]; v(k) - slope[s:s, :]]
            elseif p.kind === :T
                zeros(1, nz)
            elseif !q.closed[j]
                i(k)
            else
                v(k) - p.val * i(k) - p.vf * input(ninputs(c) + 1)
            end)
    end
    # On its constraints the state is P x + Q u, so the laws are asked for there.
    on = [q.P q.Q; zeros(nz - nx, nx) I(nz - nx)]
    return maximum(e -> maximum(abs, e * on; init = 0.0), errors) /
           max(1.0, maximum(abs, W))
end

"""
How far the states go when a circuit was refused because of a jump, relative to full scale: the
same circuit, with 1 µΩ in the ideal valves and 1 GΩ across all of them, has to make the jump by
itself within a tenth of a microsecond.
"""
function jumps(c, x, z, u, gate)
    ps = Part[]
    for (k, p) in enumerate(c.parts)
        valve = p.kind in (:S, :D, :H)
        r = valve && p.val == 0 ? 1e-6 : p.val
        push!(ps, Part(p.name, p.kind, p.a, p.b, r, p.vf, p.k, p.c, p.d, p.x0))
        valve && push!(ps, resistor("leak$k", p.a, p.b, 1e9))
    end
    s = Network(ps)
    y = travel(s, constant(u...), t -> gate, Float64[], 1e-7; x0 = copy(x),
        z0 = [z[1:(end - 2)]; 0; 0]).x
    full = Circuits.largest(c, x, z, u)
    return maximum(abs(y[j] - x[j]) / full[c.parts[k].kind === :C ? 1 : 2]
    for (j, k) in enumerate(c.stores))
end

"Run the circuits of `seeds` and count what became of them."
function campaign(seeds; thyristors = false, tend = 0.02, kw...)
    seen, failures, lk = Dict{String, Int}(), String[], ReentrantLock()
    total, shifted = zeros(5), 0      # changes, move of a state, largest violation, error of the laws, needless
    Threads.@threads :dynamic for seed in seeds
        outcome, text, more, far = "", "", zeros(5), Inf
        try
            q = randomcase(seed; thyristors)
            c = q.circuit
            s = run(q; tend, kw...,
                watch = (x, z, u, t, gate) -> (more[3] = max(more[3],
                    violation(c, x, z, u, gate))),
                refused = (x, z, u, gate) -> (far = jumps(c, x, z, u, gate)))
            more[1], more[2] = s.changes, s.moved
            more[4] = maximum(p -> lawerror(c, p), Circuits.kept(c.positions))
            outcome = more[3] < 1e-8 && more[4] < 1e-8 ? "ran" : "wrong"
            text = "violation $(more[3]), laws $(more[4])"
        catch e
            e isa InterruptException && rethrow()
            text = first(sprint(showerror, e), 200)
            if !(e isa Refusal) || e.code === :undecided
                outcome = "not solved"
            elseif isempty(e.parts) && !occursin("has no parts", e.reason)
                outcome = "wrong"
            elseif e.code === :jump && far < 1e-6
                outcome, text = "wrong", "refused, but the states move by $far only"
            else
                outcome = "refused: $(e.code)"
            end
        end
        lock(lk) do
            seen[outcome] = get(seen, outcome, 0) + 1
            outcome in ("wrong", "not solved") && push!(failures, "seed $seed: $text")
            shifted += more[2] > 3e-8
            total[1] += more[1]
            total[2:end] .= max.(total[2:end], more[2:end])
        end
    end
    return (; seen, failures = sort!(failures), changes = Int(total[1]), moved = total[2],
        violation = total[3], laws = total[4], shifted)
end

"""
Any parts between any nodes, also those that make no sense: sources of both kinds, ideal
transformers and valves of all kinds, without a resistor behind a source.
"""
function anyparts(seed)
    rng = Xoshiro(seed)
    nn, ps, inputs, gates = rand(rng, 3:6), Part[], 0, 0
    pair() = (a = rand(rng, 0:nn); (a, rand(rng, setdiff(0:nn, a))))
    for k in 1:(nn + rand(rng, 3:9))
        kind = k == 1 ? :V :
               rand(rng, (:V, :I, :R, :R, :L, :L, :C, :C, :S, :S, :D, :D, :Q, :T))
        kind in (:S, :D, :Q) && count(Circuits.isvalve, ps) == 6 && continue
        name, (a, b), r = "$kind$k", pair(), rand(rng, (0.0, 0.02))
        push!(ps,
            kind === :V ? source(name, a, b; input = (inputs += 1)) :
            kind === :I ? currentsource(name, a, b; input = (inputs += 1)) :
            kind === :R ? resistor(name, a, b, 10.0^rand(rng, -1:2)) :
            kind === :L ? inductor(name, a, b, 1e-3rand(rng, 1:9)) :
            kind === :C ? capacitor(name, a, b, 1e-6rand(rng, 1:9)) :
            kind === :S ? switch(name, a, b; r, gate = (gates += 1)) :
            kind === :D ? diode(name, a, b; r, vf = rand(rng, (0.0, 0.7))) :
            kind === :Q ? thyristor(name, a, b; r, gate = (gates += 1)) :
            transformer(name, a, b, pair()..., rand(rng, (0.5, 1.0, 1.0, 3.0))))
    end
    return ps
end

"""
Every position of the networks of `seeds`: each has to obey the laws, or to be refused with the
names of parts, either when the network is made or, if only this position is impossible, there.
"""
function everyposition(seeds)
    seen, failures, laws, lk = Dict{String, Int}(), String[], 0.0, ReentrantLock()
    count!(what) = (seen[what] = get(seen, what, 0) + 1)
    Threads.@threads :dynamic for seed in seeds
        ps = anyparts(seed)
        outcome, text, worst, usable, blocked = "made", "", 0.0, 0, 0
        try
            c = Network(ps)
            for m in 0:(2 ^ nvalves(c) - 1)
                q = Position(c, [isodd(m >> (j - 1)) for j in 1:nvalves(c)])
                if isempty(q.conflict) && isempty(q.moving)
                    usable, worst = usable + 1, max(worst, lawerror(c, q))
                else
                    blocked += 1
                end
            end
            worst < 1e-9 || (text = "laws $worst")
        catch e
            e isa InterruptException && rethrow()
            text = first(sprint(showerror, e), 200)
            if e isa Refusal && (!isempty(e.parts) || occursin("has no parts", e.reason))
                outcome, text = "refused: $(e.code)", ""
            end
        end
        lock(lk) do
            count!(outcome)
            seen["positions"] = get(seen, "positions", 0) + usable
            seen["impossible positions"] = get(seen, "impossible positions", 0) + blocked
            laws = max(laws, worst)
            isempty(text) || push!(failures, "seed $seed: $text")
        end
    end
    return (; seen, failures = sort!(failures), laws)
end
