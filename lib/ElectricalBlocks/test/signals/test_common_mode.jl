# The common mode that is added to the references, against space vectors programmed separately.

balanced(M, angle, n) = [M * cos(angle - 2pi * k / n) for k in 0:(n - 1)]
const ANGLES = range(0, 2pi; length = 722)[1:(end - 1)] .+ 0.001

@testset "peaks and differences" begin
    worst = differ = 0.0
    for n in (3, 5), common_mode in ("harmonic", "space vector")
        # With this amplitude the peak is exactly one. It is the most that n phases can give.
        M = 1 / cos(pi / 2n)
        b = ModulationWave(; phases = n, common_mode)
        waves = [evaluate(b, balanced(M, a, n))[1]
                 for a in range(0, 2pi; length = 20n * 12 + 1)]
        worst = max(worst, abs(maximum(maximum, waves) - 1), abs(minimum(minimum, waves) +
                                                                 1))
    end
    record("SC06", "largest wave at the limit of linear modulation, 3 and 5 phases", worst, 1e-12)
    for bridge in ("two levels", "three levels"), (n, stars) in ((3, 1), (5, 1), (6, 2)),
        common_mode in ("harmonic", "space vector", "discontinuous", "discontinuous low",
            "discontinuous high"), a in ANGLES[1:7:end]
        v = balanced(0.83, a, n)
        w = evaluate(ModulationWave(; phases = n, stars, bridge, common_mode), v)[1] - v
        size = n ÷ stars
        differ = max(differ,
            maximum(s -> maximum(w[s]) - minimum(w[s]),
                [((k - 1) * size + 1):(k * size) for k in 1:stars]))
    end
    record("SC06", "  what the phases of a star get, difference between them", differ, 1e-14)
end

"Two levels: share of time of each upper valve, from the sector and the times of its vectors."
function vectors2(M, angle)
    sector = floor(Int, angle / (pi / 3))
    rest = angle - sector * pi / 3
    t1, t2 = sqrt(3) / 2 * M * sin(pi / 3 - rest), sqrt(3) / 2 * M * sin(rest)
    active = ((1, 0, 0), (1, 1, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1), (1, 0, 1))
    return (1 - t1 - t2) / 2 .+ t1 .* active[sector + 1] .+
           t2 .* active[mod(sector + 1, 6) + 1]
end
"""
Three levels: the three nearest vectors and their shares of time, by the rounding method of N.
Celanovic and D. Boroyevich, IEEE Transactions on Industry Applications 37 (2001) 2. A vector is
named by the differences a-b and b-c of its levels.
"""
function vectors3(M, angle)
    v = balanced(M, angle, 3)
    g, h = v[1] - v[2], v[2] - v[3]
    a, b = floor(Int, g), floor(Int, h)
    p, q = g - a, h - b
    return p + q <= 1 ? Dict((a, b) => 1 - p - q, (a + 1, b) => p, (a, b + 1) => q) :
           Dict((a + 1, b + 1) => p + q - 1, (a + 1, b) => 1 - q, (a, b + 1) => 1 - p)
end

@testset "space vectors" begin
    worst = 0.0
    for M in (0.2, 0.7, 1.15), angle in ANGLES

        d = evaluate(ModulationWave(; common_mode = "space vector"), balanced(M, angle, 3))[2]
        worst = max(worst, maximum(abs, d[1:2:5] .- vectors2(M, angle)))
    end
    record("SC07", "two levels: shares of time against sectors and vectors", worst, 1e-13)
    worst = uneven = 0.0
    for M in (0.2, 0.7, 1.15), angle in ANGLES

        d = evaluate(
            ModulationWave(; common_mode = "space vector", bridge = "three levels"),
            balanced(M, angle, 3))[2]
        pairs = [d[4(i - 1) + k] for i in 1:3, k in 1:2]
        # From the beginning of a period to its middle each pair goes on once, at 1 - duty.
        moments = sort([0; vec(1 .- pairs); 1])
        found, list = Dict{Tuple{Int, Int}, Float64}(), Any[]
        for (s, e) in zip(moments[1:(end - 1)], moments[2:end])
            e - s > 1e-13 || continue
            levels = [count(>(1 - (s + e) / 2), pairs[i, :]) for i in 1:3]
            key = (levels[1] - levels[2], levels[2] - levels[3])
            found[key] = get(found, key, 0.0) + e - s
            push!(list, (key, e - s))
        end
        wanted = vectors3(M, angle)
        worst = max(worst,
            maximum(k -> abs(get(found, k, 0.0) - get(wanted, k, 0.0)),
                union(keys(found), keys(wanted))))
        # the first and the last state are the same vector, with equal shares
        length(list) == 4 && (uneven = max(uneven,
            list[1][1] == list[4][1] ? abs(list[1][2] - list[4][2]) : Inf))
    end
    record("SC07", "three levels: shares of time against the nearest vectors", worst, 1e-12)
    record("SC07", "  first against last state of each half period", uneven, 1e-12)
end

@testset "what else a common mode has to do" begin
    # Discontinuous: one leg always rests at a rail.
    for (kind, rests) in ("discontinuous" => w -> 1 - maximum(abs, w),
        "discontinuous low" => w -> minimum(w) + 1, "discontinuous high" =>
        w -> 1 - maximum(w))
        b = ModulationWave(; common_mode = kind)
        @test all(a -> abs(rests(evaluate(b, balanced(0.8, a, 3))[1])) < 1e-14, ANGLES)
    end
    # Vienna rectifier: the voltage follows from the switch and the sign of the current, which is
    # that of the reference. Its average has to be the wave.
    worst = 0.0
    for common_mode in ("none", "harmonic", "space vector"), M in (0.3, 0.9, 1.0),
        a in ANGLES
        v = balanced(M, a, 3)
        w, d = evaluate(ModulationWave(; common_mode, bridge = "Vienna rectifier"), v)
        worst = max(worst, maximum(abs, sign.(v) .* (1 .- d) - w))
    end
    record("SC08", "Vienna rectifier: average voltage against the wave", worst, 1e-14)
    # The modulator keeps every gate on as long as the wave says.
    f = 5e3
    cases = [(phases, stars, sampling, bridge, common_mode)
             for (phases, stars) in ((3, 1), (5, 1), (6, 2)), sampling in ("once", "twice"),
    (bridge, common_mode) in (("two levels", "space vector"),
        ("three levels", "space vector"), ("two levels", "discontinuous"),
        ("Vienna rectifier", "harmonic"), ("three levels", "discontinuous low"))]
    worst = worst_of(cases) do phases, stars, sampling, bridge, common_mode
        v = balanced(0.77, 0.4, phases)
        d = evaluate(ModulationWave(; phases, stars, bridge, common_mode), v)[2]
        r = run_model(
            ["m" => BridgeModulator(;
                phases, stars, bridge, common_mode, sampling, frequency = f)],
            [], 5 / f; inputs = ["m.reference" => t -> v])
        g = r["m.gates"]
        during = [r.t[k] > 1 / f + 1e-12 && r.t[k] <= 5 / f + 1e-12 for k in 2:length(r.t)]
        on = [sum((r.t[k + 1] - r.t[k]) * g[i, k] for k in eachindex(during) if during[k])
              for i in axes(g, 1)]
        return maximum(abs, on * f / 4 - d)
    end
    record("SC09", "time on of every gate against the modulation wave", worst, 1e-11)
end
