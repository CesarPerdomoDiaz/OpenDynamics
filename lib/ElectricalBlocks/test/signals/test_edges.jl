# Every edge of the modulators against intervals worked out by hand.

"Intervals of time, joined where one ends as the next begins, without those that are empty."
function joined(list, T)
    out = Vector{Float64}[]
    for (a, b) in list
        b - a < 1e-9T && continue
        !isempty(out) && a - out[end][2] < 1e-9T ? (out[end][2] = b) : push!(out, [a, b])
    end
    return out
end
"What lies between the intervals."
gaps(list) = [[list[k][2], list[k + 1][1]] for k in 1:(length(list) - 1)]
"The pulse of a period that begins at s: its first half has the duty cycle d1, its second d2."
pulse(s, T, d1, d2) = [(s + (1 - d1) * T / 2, s + T / 2), (s + T / 2, s + (1 + d2) * T / 2)]

"""
The intervals in which each gate of a leg is on. `wave(h)` is the reference in half period h.
"""
function leg(bridge, wave, periods, T, begin_, dead)
    # one list for each pair: above the middle of the supply, and above its lower end
    shares = bridge == "two levels" ? (w -> (1 + w) / 2,) : (w -> w, w -> 1 + w)
    on = map(shares) do share
        d(h) = clamp(share(wave(h)), 0, 1)
        joined(reduce(vcat, pulse(begin_(k), T, d(2k), d(2k + 1)) for k in periods), T)
    end
    late(list) = [[a + dead, b] for (a, b) in list if b - a > dead]
    if bridge == "Vienna rectifier"
        # on at the middle level: around a pulse to the upper one, or beside one to the lower
        middle = Tuple{Float64, Float64}[]
        for k in periods,
            (h, a, up) in ((2k, begin_(k), true), (2k + 1, begin_(k) + T / 2, false))

            w = clamp(wave(h), -1, 1)
            part = w > 0 ? (up ? (0, 1 - w) : (w, 1)) : (up ? (-w, 1) : (0, 1 + w))
            push!(middle, a .+ part .* (T / 2))
        end
        return [joined(middle, T)]
    end
    return [[late(q) for q in on];
            [late(gaps([[[-1.0, -1.0]]; q; [[1.0, 1.0]]])) for q in on]]
end
"The largest error of an edge between t0 and t1."
function worst_edge(r, name, wanted, t0, t1)
    inside(q) = filter(t -> t0 < t < t1, q)
    return maximum(zip(edges_of(r, name), wanted)) do (found, list)
        max(distance(inside(found.rises), inside([q[1] for q in list])),
            distance(inside(found.falls), inside([q[2] for q in list])))
    end
end

# references with changes of every size, whole periods at a rail, and pulses and gaps of a
# thousandth of a period
function reference(h, i)
    (0.8sin(0.9h + 2i), 0.998, -0.998, 0.3, 1.2, -1.2, 0.001 - 1, 0.0, -0.002,
        0.6cos(h * i))[mod1(3h + i, 10)]
end

@testset "edges of the bridge modulator" begin
    f, N = 8e3, 7
    T = 1 / f
    for bridge in ("two levels", "three levels", "Vienna rectifier")
        cases = [(phases, sampling, dead, edges)
                 for phases in 1:6, sampling in ("once", "twice"),
                     dead in (0.0, 0.01T),
                     edges in (false, true) if bridge != "Vienna rectifier" || dead == 0]
        worst = worst_of(cases) do phases, sampling, dead, edges
            phase = 0.15(phases - 1)
            b = BridgeModulator(;
                phases, bridge, sampling, phase, frequency = f, dead_time = dead)
            step(h) = sampling == "twice" ? h : 2fld(h, 2)
            # the references change in the middle of each half period, where it must not matter
            given(t) = (
                h = floor(Int, 2(t * f - phase) + 0.5); [reference(h, i) for i in 1:phases])
            r = run_model(
                ["m" => b], [], (N + phase)T; inputs = ["m.reference" => given], edges,
                stops = [(h / 2 + 0.25 + phase)T for h in -2:2N], start = phase * T)
            wanted = reduce(vcat,
                leg(bridge, h -> reference(step(h), i), -1:(N + 1), T,
                    k -> (k + phase)T, dead) for i in 1:phases)
            t0 = (1 + phase)T
            return worst_edge(r, "m.gates", wanted, t0 - 1e-12, (N + phase)T - 1e-12)
        end
        record("SC01", "$bridge, 1 to 6 phases: largest error of an edge in s", worst, 1e-12)
    end
end

@testset "edges of modules in series" begin
    f, N = 1e3, 6
    T = 1 / f
    cases = [(type, modules, sampling, edges)
             for type in ("full bridge", "half bridge"), modules in (1, 3, 5),
    sampling in ("once", "twice"), edges in (false, true)]
    worst = worst_of(cases) do type, modules, sampling, edges
        b = ModuleModulator(;
            phases = 2, modules, module_type = type, frequency = f, sampling,
            dead_time = 0.02T)
        m(t) = [0.9sin(700t), -0.7cos(500t)]
        r = run_model(["m" => b], [], N * T; inputs = ["m.reference" => m], edges)
        wanted = Any[]
        for i in 1:2, k in 1:modules, sign in (type == "full bridge" ? (1, -1) : (1,))
            shift = (k - 1) / modules / (type == "full bridge" ? 2 : 1)
            at(h) = ((sampling == "twice" ? h : 2fld(h, 2)) / 2 + shift)T
            append!(wanted, leg("two levels", h -> sign * m(at(h))[i], -1:N, T,
                q -> (q + shift)T, 0.02T))
        end
        return worst_edge(r, "m.gates", wanted, 2T, N * T - 1e-12)
    end
    record("SC02", "modules in series: largest error of an edge in s", worst, 1e-12)
end

"All crossings of a function with zero, from a fine grid and by halving."
function crossings(f, t0, t1, n)
    ts, found = range(t0, t1; length = n + 1), Float64[]
    for (a, b) in zip(ts[1:(end - 1)], ts[2:end])
        (f(a) > 0) == (f(b) > 0) && continue
        while a < (m = a + (b - a) / 2) < b
            (f(m) > 0) == (f(a) > 0) ? (a = m) : (b = m)
        end
        push!(found, b)
    end
    return found
end
triangle(p) = 4abs(p - floor(p) - 0.5) - 1       # 1 where a period begins, -1 in its middle

@testset "natural sampling" begin
    f, worst = 2e3, 0.0
    slow(t, i) = 0.95sin(2pi * 50t - 2pi * i / 3)
    # this one crosses the triangle several times in a half period
    fast(t, i) = 0.9sin(2pi * 1.7f * t + i)
    for (m, limit) in ((slow, 0.0), (fast, 2e-6)), edges in (false, true)

        b = BridgeModulator(; frequency = f, sampling = "natural", largest_step = limit)
        r = run_model(["m" => b], [], 20 / f; edges,
            inputs = ["m.reference" => t -> [m(t, i) for i in 1:3]])
        for i in 1:3
            wanted = crossings(t -> m(t, i) - triangle(t * f), 1e-9, 20 / f - 1e-9, 200_000)
            found = edges_of(r, "m.gates")[2i - 1]
            both = filter(>(1e-9), sort([found.rises; found.falls]))
            worst = max(worst, distance(both, wanted))
        end
    end
    record("SC03", "natural sampling: largest error of an edge in s", worst, 1e-12)
end

@testset "blocks and settings of the modulators" begin
    for T in (BridgeModulator, ModulationWave),
        bridge in ("two levels", "three levels", "Vienna rectifier"),
        common_mode in ("none", "harmonic", "space vector", "discontinuous",
            "discontinuous low", "discontinuous high")
        bridge == "Vienna rectifier" && startswith(common_mode, "disc") && continue
        @test check(T(; bridge, common_mode)) && check(T(; bridge, common_mode, phases = 5))
        @test check(T(; bridge, common_mode, phases = 6, stars = 2))
    end
    for sampling in ("once", "twice", "natural"),
        module_type in ("full bridge", "half bridge")

        @test check(BridgeModulator(; sampling, dead_time = 1e-6))
        @test check(ModuleModulator(; sampling, module_type, modules = 3))
    end
    for (given, words) in (((; dead_time = 1e-3), "not shorter than half a period"),
        ((; phases = 4, stars = 3), "cannot be shared"),
        ((; phases = 1, common_mode = "space vector"), "at least two phases"),
        ((; phases = 4, common_mode = "harmonic"), "only if their number is odd"),
        ((; bridge = "Vienna rectifier", common_mode = "discontinuous"),
        "against the direction"),
        ((; bridge = "Vienna rectifier", dead_time = 1e-6), "needs no dead time"))
        @test_throws words BridgeModulator(; given...)
    end
end
