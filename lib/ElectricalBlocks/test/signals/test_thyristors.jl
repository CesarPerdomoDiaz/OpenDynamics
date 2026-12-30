# Thyristor pulses: at the right angle, and with a bridge that they fire.

const FIRST = (1, 6, 3, 2, 5, 4)      # a+, c-, b+, a-, c+, b- in the port

@testset "pulses at the right angle" begin
    w = 2pi * 50
    # an angle that jumps back after each turn, one that does not, and a frequency that changes
    angles = (t -> rem2pi(w * t + 0.7, RoundNearest), t -> w * t - 2.0, t -> w * t + 900t^2)
    cases = [(k, angle, pulses, firing, width, double)
             for (k, angle) in enumerate(angles), pulses in ("6", "12"),
    firing in (0.0, 0.9, 2.6, Float64(pi)),
    (width, double) in ((0.35, true), (pi / 3, true), (0.02, false), (2.0, false))]
    worst = worst_of(cases) do k, angle, pulses, firing, width, double
        local worst = 0.0
        b = ThyristorPulses(; pulses, width, double)
        r = run_model(["p" => b], [], 0.05; inputs = [
            "p.angle" => angle, "p.firing" => t -> firing])
        e = edges_of(r, "p.gates")
        whole(t) = (0.7 + w * t, w * t - 2.0, w * t + 900t^2)[k]
        for g in 1:(pulses == "6" ? 1 : 2), v in 0:5

            found = e[6(g - 1) + FIRST[v + 1]]
            # diodes would take over at -π/3, 0, π/3 ...; the second bridge is 30° later
            begins = -pi / 3 + v * pi / 3 + firing + (g - 1) * pi / 6
            spans = Vector{Float64}[]
            for n in -2:5, again in (double ? (0, pi / 3) : (0,))

                a = begins + 2pi * n + again
                !isempty(spans) && a - spans[end][2] < 1e-9 ? (spans[end][2] = a + width) :
                push!(spans, [a, a + width])
            end
            inside(q) = filter(q -> whole(0) + 1e-6 < q < whole(0.05) - 1e-6, q)
            worst = max(
                worst, distance(inside(whole.(found.rises)), inside(first.(spans))),
                distance(inside(whole.(found.falls)), inside(last.(spans))))
        end
        return worst
    end
    record("SC11", "largest error of a pulse in rad, 6 and 12 pulses", worst, 1e-12)
end

"""
A bridge whose current never ends: in each half the valve that was fired keeps conducting until
another one is fired and has the better voltage. The state is the integral of the voltage.
"""
struct IdealBridge <: SignalBlock
    amplitude::Float64
    late::Float64          # rad behind the grid
    place::Int             # of the first gate, less one
end
about(::Type{<:IdealBridge}) = TEXTS
inports(::IdealBridge) = [Port("gates"; size = (12,)), Port("angle")]
outports(::IdealBridge) = [Port("integral")]
feedthrough(::IdealBridge) = [false, false]
initial_continuous(::IdealBridge) = [0.0, 1.0, 1.0]
outputs!(y, ::IdealBridge, x, z, u, t) = (y[1][] = x[1]; nothing)
voltage(b::IdealBridge, u, i) = b.amplitude * cos(u[2][] - b.late - (i - 1) * 2pi / 3)
function taker(b, x, u, half)       # the fired valve with a better voltage, or 0
    s, now = half == 1 ? 1 : -1, round(Int, x[1 + half])
    for i in 1:3
        u[1][b.place + 2(i - 1) + half] > 0.5 && i != now &&
            s * (voltage(b, u, i) - voltage(b, u, now)) > 0 && return i
    end
    return 0
end
function derivatives!(dx, b::IdealBridge, x, z, u, t)
    dx .= (voltage(b, u, round(Int, x[2])) - voltage(b, u, round(Int, x[3])), 0.0, 0.0)
    return nothing
end
condition_count(::IdealBridge) = 2
function conditions!(on, b::IdealBridge, x, z, u, t)
    (foreach(k -> on[k] = taker(b, x, u, k) > 0, 1:2); nothing)
end
function event!(x, b::IdealBridge, k, on, z, u, t)
    (i = taker(b, x, u, k)) > 0 && (x[1 + k] = i)
    return nothing
end

@testset "a rectifier with 12 pulses" begin
    worst, w = 0.0, 2pi * 50
    for firing in (0.3, 1.0, 2.2)
        r = run_model(
            ["pulses" => ThyristorPulses(pulses = "12"),
                "upper" => IdealBridge(325.0, 0.0, 0),
                "lower" => IdealBridge(325.0, pi / 6, 6)],
            ["pulses.gates" => "upper.gates", "pulses.gates" => "lower.gates"], 0.06; stops = [0.04],
            inputs = ["pulses.angle" => t -> w * t, "pulses.firing" => t -> firing,
                "upper.angle" => t -> w * t, "lower.angle" => t -> w * t])
        k = findfirst(==(0.04), r.t)
        for name in ("upper", "lower")
            mean = (last(r, "$name.integral") - r["$name.integral"][k]) / 0.02
            worst = max(worst, abs(mean / (3sqrt(3) / pi * 325) - cos(firing)))
        end
    end
    record("SC12", "mean voltage of two bridges against 3√3/π V cos α", worst, 1e-8)
end

@testset "a firing angle that changes" begin
    # Down by a right angle and up again: afterwards every valve is fired once in each period, at
    # the new angle.
    w = 2pi * 50
    firing(t) = 0.05 < t < 0.11 ? 0.4 : 0.4 + pi / 2
    r = run_model(["p" => ThyristorPulses(double = false)], [], 0.2; stops = [0.05, 0.11],
        inputs = ["p.angle" => t -> w * t, "p.firing" => firing])
    worst = 0.0
    for (v, i) in enumerate(FIRST),
        (from, to) in ((0.02, 0.05), (0.065, 0.11), (0.125, 0.2))

        wanted = filter(t -> from < t < to,
            [(-2pi / 3 + v * pi / 3 + firing((from + to) / 2) + 2pi * n) / w for n in 0:10])
        found = filter(t -> from < t < to, edges_of(r, "p.gates")[i].rises)
        worst = max(worst, distance(found, wanted))
    end
    record("SC13", "after a jump of the firing angle: largest error in s", worst, 1e-12)
    for pulses in ("6", "12"), double in (false, true)

        @test check(ThyristorPulses(; pulses, double))
    end
    @test_throws "cannot be larger" ThyristorPulses(width = 1.5)
end
