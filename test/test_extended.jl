# The slower suite: many random diagrams with fixed seeds, event stress and solver convergence.
using OpenDynamics, LinearAlgebra, Random

# A random network of n first-order plants. Each input is a sum of gains on randomly chosen plants plus a step.
function network(rng, n)
    m = Model("random")
    ids = shuffle(rng, ["b$(k)" for k in 1:4n])                     # block order must not matter
    plant(i) = ids[i]
    sm(i) = ids[n + i]
    gn(i, j) = "g$(i)_$(j)"
    K, tau, M, r = 0.5 .+ rand(rng, n), 0.2 .+ rand(rng, n), zeros(n, n), randn(rng, n)
    for i in 1:n
        src = randperm(rng, n)[1:rand(rng, 1:min(3, n))]
        add_block!(m, plant(i), "control.first_order"; K = K[i], tau = tau[i], x0 = 0)
        add_block!(m, sm(i), "control.sum"; signs = "+"^(length(src) + 1))
        add_block!(m, "r$i", "control.constant"; value = r[i])
        connect!(m, "r$i.y" => "$(sm(i)).u1")
        connect!(m, "$(sm(i)).y" => "$(plant(i)).u")
        for (k, j) in enumerate(src)
            M[i, j] = 0.6randn(rng)
            add_block!(m, gn(i, j), "control.gain"; K = M[i, j])
            connect!(m, "$(gn(i, j)).y" => "$(sm(i)).u$(k + 1)")
            push!(get!(m.extra, "later", Any[]), ("$(plant(j)).y", "$(gn(i, j)).u"))
        end
    end
    foreach(((a, b),) -> connect!(m, a => b), pop!(m.extra, "later"))
    return m, Diagonal(1 ./ tau) * (Diagonal(K) * M - I), (K ./ tau) .* r,
    [plant(i) for i in 1:n]
end

@testset "random linear networks against the matrix exponential" begin
    rng, worst = Xoshiro(20261226), 0.0
    for trial in 1:120
        n = rand(rng, 1:8)
        m, A, b, names = network(rng, n)
        r = simulate(m; tStop = 2, outputInterval = 0.5, reltol = 1e-9, abstol = 1e-11)
        F = exp(0.5 * [A b; zeros(1, n + 1)])
        z = [zeros(n); 1.0]
        for k in eachindex(r.t)
            y = [r["$q.y"][k] for q in names]
            worst = max(worst, maximum(abs, y .- z[1:n]) / max(1, maximum(abs, z[1:n])))
            z = F * z
        end
    end
    record("X01", "120 random networks, largest error", worst, 1e-6)
end

@testset "random loops are refused exactly when a direct cycle exists" begin
    rng, wrong, loops, ran = Xoshiro(7), 0, 0, 0
    for trial in 1:200
        n = rand(rng, 3:10)
        kinds = [rand(rng) < 0.7 ? :gain : :plant for _ in 1:n]
        from = [rand(rng, 1:n) for _ in 1:n]
        m = Model("loops")
        for i in 1:n
            kinds[i] === :gain ? add_block!(m, "b$i", "control.gain"; K = 0.5) :
            add_block!(m, "b$i", "control.first_order")
        end
        for i in 1:n
            connect!(m, "b$(from[i]).y" => "b$i.u")
        end
        # each block has one input: walk upstream from every block through gains only
        cyclic = any(1:n) do i
            j = i
            for _ in 1:(n + 1)
                kinds[j] === :gain || return false
                j = from[j]
            end
            true
        end
        codes = [q.code for q in check(m) if q.severity === :error]
        loops += cyclic
        cyclic == ("algebraic-loop" in codes) || (wrong += 1)
        cyclic || (ran += simulate(m; tStop = 0.1).status === :success)
    end
    println("      $loops of 200 diagrams have a direct loop; ", ran, " of the others ran")
    record("X02", "wrongly classified random diagrams", wrong, 0)
    @test ran == 200 - loops && 30 < loops < 170
end

@testset "event stress" begin
    # x' = +1 or -1 between two thresholds one apart: a switch every second for 5,000 s
    m = Model("relay")
    add_block!(m, "int", "control.integrator"; x0 = 0)
    add_block!(m, "sw", "control.relay"; on = 0.5, off = -0.5, yon = -1, yoff = 1)
    connect!(m, "int.y" => "sw.u")
    connect!(m, "sw.y" => "int.u")
    r = simulate(m; tStop = 5000, outputInterval = 10)
    times = [e.t for e in r.events if occursin("switch", e.message)]
    @test r.status === :success && length(times) == 5000
    record("X03", "relay: largest error of 5,000 switch times [s]",
        maximum(abs, times .- (0.5 .+ (0:4999))), 1e-6)
    # 40 coprime clocks: all ticks counted, none lost
    m = Model("clocks")
    add_block!(m, "u", "control.sine")
    periods = [7 + 2k for k in 0:39]
    for p in periods
        add_block!(m, "d$p", "control.unit_delay"; Ts = (p, "ms"))
        connect!(m, "u.y" => "d$p.u")
    end
    r = simulate(m; tStop = 2)
    @test sort(r.meta["ticks"]) == sort([fld(2000, p) + 1 for p in periods])
end

@testset "error follows the tolerance" begin
    exact(t) = 2 / 3 * (1 - exp(-3t))
    errs = [(r = simulate(RefModels.first_loop(); reltol = q, abstol = q / 100);
                maximum(abs, r["plant.y"] .- exact.(r.t)))
            for q in (1e-4, 1e-6, 1e-8, 1e-10)]
    println("      ", errs)
    @test issorted(errs; rev = true)
    record("X04", "error at the tightest tolerance", errs[end], 1e-9)
    rk = [(
              r = simulate(RefModels.first_loop(); solver = "rk4", dt = h, outputInterval = 0.1);
              maximum(abs, r["plant.y"] .- exact.(r.t))) for h in (0.1, 0.05, 0.025)]
    record("X05", "RK4 order differs from 4 by", abs(log2(rk[2] / rk[3]) - 4), 0.2)
end

@testset "X07 no verdict is wrong" begin
    # Second-order step responses are known exactly. Demands are placed at random around the true value, many of them close to it
    # or impossible, and judged here from the formula on a fine grid, without the program's own measuring code.
    rng = Xoshiro(20261227)
    wrong = String[]
    n = 0
    counts = Dict("passed" => 0, "failed" => 0, "inconclusive" => 0)
    grid(f, T) = (t = range(0, T; length = 400_001); (t, f.(t)))
    for trial in 1:60
        z, w, g = 0.05 + 1.6rand(rng), 0.5 + 4rand(rng),
        rand(rng, (-1, 1)) * (0.5 + 3rand(rng))
        T = 12.0
        abs(z - 1) < 0.02 && (z = 1.1)
        r1, r2 = -z * w + w * sqrt(complex(z^2 - 1)), -z * w - w * sqrt(complex(z^2 - 1))
        exact(t) = g * real(1 + (r2 * exp(r1 * t) - r1 * exp(r2 * t)) / (r1 - r2))
        t, y = grid(exact, T)
        m = Model("s")
        add_block!(m, "u", "control.step")
        add_block!(
            m, "p", "control.transfer_function"; num = [g * w^2], den = [1, 2z * w, w^2])
        connect!(m, "u.y" => "p.u")
        experiment!(m; tStop = T, outputInterval = 3)
        near(v) = v +
                  rand(rng, (-1, 1)) * (abs(v) + 0.01) * rand(rng, (1e-7, 1e-3, 0.03, 0.5))
        demands = Tuple{Dict{String, Any}, Float64, Bool}[]           # demand, true value, is it met
        add(k, v, met; kw...) = push!(demands,
            (
                merge(Dict{String, Any}("kind" => k, "signal" => "p.y"),
                    Dict{String, Any}(String(a) => b for (a, b) in kw)),
                v,
                met))
        hi, lo = maximum(y), minimum(y)
        L = near(hi)
        add("maximum", hi, hi <= L; limit = L)
        L = near(lo)
        add("minimum", lo, lo >= L; limit = L)
        L = near(maximum(abs, y))
        L > 0 && add("magnitude", maximum(abs, y), maximum(abs, y) <= L; limit = L)
        tol = abs(g) * rand(rng, (0.001, 0.02, 0.05))
        goal = rand(rng) < 0.3 ? 1.3g : g          # a goal it never settles at, now and then
        k = findlast(abs.(y .- goal) .> tol)
        ts = k === nothing ? 0.0 : k == length(y) ? Inf : t[k + 1]
        L = isfinite(ts) ? max(near(ts), 0.01) : 5.0
        add("settling", ts, ts <= L; target = goal, tolerance = tol, limit = L)
        os = max(0.0, 100maximum((y .- g) .* sign(g)) / abs(g))
        L = max(near(os), 0.0)
        add("overshoot", os, os <= L; target = g, limit = L)
        a, b = findfirst(y ./ goal .>= 0.1), findfirst(y ./ goal .>= 0.9)
        tr = a === nothing || b === nothing ? Inf : t[b] - t[a]
        L = isfinite(tr) ? max(near(tr), 0.001) : 5.0
        add("rise", tr, tr <= L; target = goal, limit = L)
        d = max(1e-9, abs(near(y[end]) - y[end]))
        tg = near(y[end])
        add("final", y[end], abs(y[end] - tg) <= d; target = tg, tolerance = d)
        q = sqrt(sum(abs2, y) / length(y))
        L = near(q)
        add("rms", q, q <= L; limit = L)
        for (c, v, met) in demands
            s = verify(m, Dict("checks" => [c]))["checks"][1]
            n += 1
            counts[s["status"]] = get(counts, s["status"], 0) + 1
            # the reference itself is good to about 1e-4 relative here; a verdict is wrong only beyond that
            lim = c["kind"] == "final" ? c["tolerance"] : c["limit"]
            val = c["kind"] == "final" ? abs(v - c["target"]) : v
            close_ = isfinite(val) && abs(val - lim) <= 2e-4 * (abs(val) + abs(lim)) + 1e-4
            (s["status"] == "passed" && !met || s["status"] == "failed" && met) &&
                !close_ &&
                push!(wrong, "$(c) true value $v: $(s["status"]) $(s["message"])")
            s["status"] == "invalid" && push!(wrong, "$(c): $(s["message"])")
        end
    end
    println("      $n random demands: $counts")
    foreach(q -> println("      ", first(q, 300)), first(wrong, 8))
    record("X07", "wrong verdicts on random demands", length(wrong), 0)
end
