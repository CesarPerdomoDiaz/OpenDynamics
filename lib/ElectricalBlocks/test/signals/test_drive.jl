# Several blocks at work together: an inverter with a current controller in turning axes.

"Three coils in a star, fed by the six gates of a bridge at the voltage `supply`."
struct Star <: SignalBlock
    supply::Float64
    inductance::Float64
    resistance::Float64
end
about(::Type{<:Star}) = TEXTS
inports(::Star) = [Port("gates"; size = (6,))]
outports(::Star) = [Port("current"; size = (3,))]
feedthrough(::Star) = [false]
initial_continuous(::Star) = zeros(3)
outputs!(y, ::Star, x, z, u, t) = (y[1] .= x; nothing)
"Voltages of the coils: each leg at a rail, less the voltage of the star point."
function coils(b::Star, g)
    v = ntuple(i -> b.supply * ((g[2i - 1] > 0.5) - 0.5), 3)
    return v .- sum(v) / 3
end
function derivatives!(dx, b::Star, x, z, u, t)
    dx .= (coils(b, u[1]) .- b.resistance .* x) ./ b.inductance
    return nothing
end
function balance(b::Star, x, z, u, t)
    (; supplied = sum(coils(b, u[1]) .* x), lost = b.resistance * sum(abs2, x),
        stored = b.inductance * sum(abs2, x) / 2)
end

"A sampled PI controller for d and q. The output is a reference for the modulator."
struct Regulator <: SignalBlock
    period::Rational{Int}
    wanted::NTuple{2, Float64}
    kp::Float64
    ki::Float64
end
about(::Type{<:Regulator}) = TEXTS
inports(::Regulator) = [Port("current"; size = (3,))]
outports(::Regulator) = [Port("voltage"; size = (3,))]
sample_time(b::Regulator) = b.period
initial_discrete(::Regulator) = zeros(2)
function outputs!(y, b::Regulator, x, z, u, t)
    y[1] .= (
        b.kp * (b.wanted[1] - u[1][1]) + z[1], b.kp * (b.wanted[2] - u[1][2]) + z[2], 0.0)
    return nothing
end
function update!(znext, b::Regulator, x, z, u, t)
    foreach(k -> znext[k] = z[k] + b.ki * (b.wanted[k] - u[1][k]), 1:2)
    return nothing
end

"The same by hand, with complex numbers: the current after N periods of the pulses."
function drive_by_hand(b::Star, c::Regulator, w, N)
    T, a = Float64(c.period), cispi(2 / 3)
    i, sum_ = 0.0im, 0.0im
    for k in 0:(N - 1)
        turn = cis(w * k * T)
        e = complex(c.wanted...) - i / turn
        v = (c.kp * e + sum_) * turn
        sum_ += c.ki * e
        legs = [real(v), real(v * a'), real(v * a)]
        legs .-= (maximum(legs) + minimum(legs)) / 2
        d = clamp.((1 .+ legs) ./ 2, 0, 1)
        times = sort([0; (1 .- d) ./ 2; (1 .+ d) ./ 2; 1])
        for (s, t) in zip(times[1:(end - 1)], times[2:end])
            on = [abs((s + t) / 2 - 0.5) < d[j] / 2 for j in 1:3]
            aim = b.supply * 2 / 3 * (on[1] + on[2] * a + on[3] * a') / b.resistance
            i = aim + (i - aim) * exp(-b.resistance / b.inductance * (t - s) * T)
        end
    end
    return i
end

@testset "a current controller with an inverter" begin
    f, N, w = 10_000, 200, 2pi * 80
    star = Star(400.0, 5e-3, 0.8)
    regulator = Regulator(1 // f, (-3.0, 12.0), 0.1, 0.01)
    i = drive_by_hand(star, regulator, w, N)
    exact = [real(i), real(i * cispi(-2 / 3)), real(i * cispi(2 / 3))]
    cases = [(edges, split) for edges in (false, true), split in (false, true)]
    worst, energy = worst_of(cases) do edges, split
        # the way into turning axes in one step or in two
        blocks = Any["star" => star, "regulator" => regulator,
            "back" => ParkTransform(inverse = true),
            "modulator" => BridgeModulator(common_mode = "space vector", frequency = f)]
        wires = [
            "regulator.voltage" => "back.vector", "back.phases" => "modulator.reference",
            "modulator.gates" => "star.gates"]
        angles = ["back.angle"]
        if split
            append!(blocks, ["clarke" => ClarkeTransform(), "turn" => AxesRotation()])
            append!(wires,
                ["star.current" => "clarke.phases", "clarke.vector" => "turn.vector",
                    "turn.vector" => "regulator.current"])
            push!(angles, "turn.angle")
        else
            push!(blocks, "park" => ParkTransform())
            append!(wires, [
                "star.current" => "park.phases", "park.vector" => "regulator.current"])
            push!(angles, "park.angle")
        end
        r = run_model(
            blocks, wires, N / f; edges, inputs = [a => t -> w * t for a in angles])
        return maximum(abs, last(r, "star.current") - exact) / abs(i), r.energy["star"]
    end
    record("SC10", "currents after 200 periods against the recursion by hand", worst, 1e-9)
    record("SC10", "  energy balance of the coils", energy, 1e-9)
end
