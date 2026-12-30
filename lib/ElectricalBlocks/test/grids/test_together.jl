# Exciter, stabiliser and governor around one machine on a stiff grid.

"""
One machine on a stiff grid for small swings, with the six constants of P. Kundur, Power System
Stability and Control, section 12.3. A block for this test only.
"""
struct SmallMachine <: EB.SignalBlock end
const SIX = (0.8, 0.9, 0.35, 1.4, -0.1, 0.4)
const INERTIA, OPEN, DAMPING, TURN = 3.5, 7.0, 1.0, 2pi * 50
inports(::SmallMachine) = [Port("field_voltage"), Port("power")]
function outports(::SmallMachine)
    [Port("speed"), Port("terminal_voltage"), Port("angle")]
end
feedthrough(::SmallMachine) = [false, false]
initial_continuous(::SmallMachine) = zeros(3)          # angle, speed, flux of the field
function outputs!(y, ::SmallMachine, x, z, u, t)
    y[1][], y[2][], y[3][] = x[2], 1.0 + SIX[5] * x[1] + SIX[6] * x[3], x[1]
    return nothing
end
function derivatives!(dx, ::SmallMachine, x, z, u, t)
    k1, k2, k3, k4, _, _ = SIX
    dx[1] = TURN * x[2]
    dx[2] = (u[2][] - 0.8 - k1 * x[1] - k2 * x[3] - DAMPING * x[2]) / (2INERTIA)
    dx[3] = (u[1][] - 2.0 - x[3] / k3 - k4 * x[1]) / OPEN
    return nothing
end

@testset "around one machine" begin
    k1, k2, k3, k4, k5, k6 = SIX
    parts(gain) = [
        "machine" => SmallMachine(),
        "exciter" => DCExciter(; gain = 60.0, time = 0.03, exciter_time = 0.3,
            feedback_gain = 0.02, feedback_time = 0.6, STRAIGHT..., filter_time = 0.02,
            lower = -50.0, upper = 50.0, lowest_voltage = -50.0),
        "stabiliser" => SpeedStabiliser(; gain, lower = -9.0, upper = 9.0, lead_1 = 0.25,
            lag_1 = 0.03, lead_2 = 0.25, lag_2 = 0.03),
        "governor" => SteamGovernor()]
    wires = ["exciter.field_voltage" => "machine.field_voltage",
        "governor.power" => "machine.power", "machine.speed" => "stabiliser.in",
        "machine.speed" => "governor.speed", "stabiliser.signal" => "exciter.stabiliser",
        "machine.terminal_voltage" => "exciter.terminal_voltage"]
    # the whole plant as one linear model: 1 angle, 2 speed, 3 flux, 4 measured voltage,
    # 5 regulator, 6 exciter, 7 feedback, 8 to 11 stabiliser, 12 valve, 13 turbine
    function plant(gain)
        Exact(
            [summed(TURN), ((1.0, 0.0), (DAMPING, 2INERTIA)),
                ((k3, 0.0), (1.0, k3 * OPEN)),
                lagged(1.0, 0.02), lagged(60.0, 0.03), ((1.0, 0.0), (1.0, 0.3)),
                washed(0.02, 0.6), lagged(gain, 0.02), washed(10.0, 10.0),
                leading(0.25, 0.03), leading(0.25, 0.03), lagged(1.0, 0.4), leading(2.0, 7.0)],
            [(1, 2, 1.0), (2, 13, 1.0), (2, 1, -k1),
                (2, 3, -k2), (3, 6, 1.0), (3, 1, -k4),
                (4, 1, k5), (4, 3, k6), (5, -1, 1.0), (5, 4, -1.0), (5, 7, -1.0), (
                    5, 11, 1.0),
                (6, 5, 1.0), (7, 6, 1.0), (8, 2, 1.0), (9, 8, 1.0), (10, 9, 1.0),
                (11, 10, 1.0), (12, 2, -20.0), (12, -2, 1.0), (13, 12, 1.0)],
            [[(1, 1.0)], [(6, 1.0)]], 2)
    end
    worst, slowest = 0.0, Float64[]
    for gain in (0.0, 8.0)
        m = plant(gain)
        push!(slowest, maximum(real, filter(q -> abs(imag(q)) > 3, eigvals(m.A))))
        r = simulate(parts(gain), wires, 5.0;
            inputs = ["exciter.reference" => t -> t < 0.5 ? 0.0 : 0.02,
                "governor.load_reference" => t -> t < 1.5 ? 0.0 : 0.05],
            stops = [0.5, 1.5], reltol = 1e-11, abstol = 1e-13)
        keep = [k
                for k in unique(round.(Int, range(2, length(r.t); length = 300)))
                if !(r.t[k] in (0.5, 1.5))]
        wanted = answers(m, [0.0, 0.5, 1.5], [0.0 0.02 0.02; 0.0 0.0 0.05], r.t[keep])
        worst = max(worst,
            maximum(abs(r["machine.angle"][k] - w[1]) for (k, w) in zip(keep, wanted)),
            maximum(abs(r["exciter.field_voltage"][k] - 2.0 - w[2])
            for (k, w) in zip(keep, wanted)))
    end
    record("GR19", "machine, exciter, stabiliser and governor against one linear model", worst, 1e-9)
    # what a stabiliser is for: the swing dies away faster
    @test slowest[2] < slowest[1] - 0.2
end
