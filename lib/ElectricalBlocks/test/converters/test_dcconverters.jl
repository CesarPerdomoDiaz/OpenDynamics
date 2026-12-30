# Buck, boost and buck-boost converters against their equations, written by hand for each
# interval. The states are the current of the coil and the voltage of the capacitor.

"A converter with everything that belongs to it, for the solution by hand."
struct Plant
    kind::String
    V::Float64
    L::Float64
    RL::Float64
    C::Float64
    RC::Float64
    R::Float64                          # the load
    first::Tuple{Float64, Float64}      # voltage and resistance of the first valve
    second::Tuple{Float64, Float64}     # ... and of what takes over
end
"The voltage at the load while the current j flows to the output."
output(p::Plant, vc, j) = p.R / (p.R + p.RC) * (vc + p.RC * j)

"""
The rates while the first valve (`charging`) or the second one carries the coil, with the voltage
v and the resistance r of that valve: x' = A x + b.
"""
function rates(p::Plant, charging, (v, r))
    k = p.R / (p.R + p.RC)
    # share of the coil current that reaches the output, and sign of the output voltage there
    share = p.kind == "buck" ? 1.0 : charging ? 0.0 : p.kind == "boost" ? 1.0 : -1.0
    # what drives the coil besides the output
    drive = p.kind == "buck" ? (charging ? p.V : 0.0) :
            p.kind == "boost" ? p.V : (charging ? p.V : 0.0)
    A = [-(r + p.RL + share^2 * k * p.RC)/p.L -share * k/p.L
         share * k/p.C -k/(p.R * p.C)]
    return A, [(drive - v) / p.L, 0.0]
end
"The same while the coil carries no current."
function resting(p::Plant, x, h)
    return [0.0, x[2] * exp(-h / ((p.R + p.RC) * p.C))]
end
"An interval in which the current flows in the direction s only, and rests after it has ended."
function until_rest(p::Plant, x, h, charging, valve; s = 1)
    A, b = rates(p, charging, valve)
    ended(q) = s * after(A, b, x, q)[1] < 0
    ended(h) || return after(A, b, x, h)
    lo, hi = 0.0, h
    for _ in 1:200
        m = (lo + hi) / 2
        lo < m < hi || break
        ended(m) ? (hi = m) : (lo = m)
    end
    return resting(p, after(A, b, x, lo), h - lo)
end

"The block with a supply and a load, and with the values of the plant."
function powered(p::Plant; second = "diode", valve = "GTO", start = (0.0, 0.0),
        diode = p.second)
    b = DCConverter(; p.kind, second, valve, inductance = p.L, coil_resistance = p.RL,
        capacitance = p.C, capacitor_resistance = p.RC, start_current = start[1],
        start_voltage = start[2], resistance = p.first[2], forward_voltage = p.first[1],
        diode_voltage = diode[1], diode_resistance = diode[2])
    return CircuitBlock(
        circuit(
            ["supply" => VoltageSource(), "converter" => b, "load" => Resistor(p.R)],
            ["supply.p converter.in", "converter.out load.p"],
            "supply.n converter.n load.n");
        outputs = ("converter.output_voltage", "converter.coil_current",
            "converter.capacitor_voltage"))
end
"Coil current and capacitor voltage at the end of a run."
state(s) = [last(s, "b.converter_coil_current"), last(s, "b.converter_capacitor_voltage")]

function plant(kind, R; lossless = false)
    lossless ?
    Plant(kind, 48.0, 1e-4, 0.0, 2e-2, 0.0, R, (0.0, 0.0), (0.0, 0.0)) :
    Plant(kind, 48.0, 1e-4, 0.03, 5e-5, 0.02, R, (1.1, 0.02), (0.7, 0.015))
end
const KINDS = ("buck", "boost", "buck-boost")
# A boost converter begins with a full capacitor. From an empty one its diode would conduct
# together with the first valve, which the equations by hand leave out.
first_voltage(kind) = kind == "boost" ? 48.0 : 0.0

@testset "converters with a diode, by hand" begin
    T, D, N = 2e-5, 0.4, 150
    for (load, R, gaps) in (("continuous current", 5.0, false), (
        "interrupted current", 200.0, true))
        found = together(tuple.(KINDS)) do kind
            p = plant(kind, R)
            x, rest = [0.0, first_voltage(kind)], 0
            for _ in 1:N
                x = after(rates(p, true, p.first)..., x, D * T)
                x = until_rest(p, x, (1 - D) * T, false, p.second)
                rest += x[1] == 0
            end
            ends = [(k + q) * T for k in 0:(N - 1) for q in (D, 1)]
            s = simulate(["b" => powered(p; start = (0.0, first_voltage(kind)))],
                [], N * T; stops = ends,
                inputs = ["b.supply_voltage" => t -> p.V,
                    "b.converter_gate" => stairs(ends, repeat([1.0, 0.0], N))])
            j = kind == "buck-boost" ? -x[1] : x[1]
            v = last(s, "b.converter_output_voltage")
            return max(off(state(s), x), abs(v / output(p, x[2], j) - 1)), rest,
            s.energy["b"]
        end
        @test all(q -> (q[2] > N / 2) == gaps, found)
        record("PE08", "buck, boost and buck-boost, $load, 150 periods",
            maximum(first, found), 1e-8)
        record("PE08", "  energy balance", maximum(last, found), 1e-9)
    end
end

@testset "voltage ratio and ripple against the formulas" begin
    # Without losses and with a large capacitor. The run begins at the values of the formulas and
    # has to stay there. The capacitor moves little even with a wrong ratio, so its drift counts
    # as what it is: the mean current that is missing, as a part of the load current.
    T, D, N = 2e-5, 0.4, 20
    ratio = Dict("buck" => D, "boost" => 1 / (1 - D), "buck-boost" => -D / (1 - D))
    for (load, R) in (("continuous current", 5.0), ("interrupted current", 100.0))
        worst = ripple = 0.0
        for kind in KINDS
            p = plant(kind, R; lossless = true)
            K = 2p.L / (R * T)
            gaps = R > 50
            # Erickson and Maksimović: steady state, and chapter 5 for interrupted current
            M = !gaps ? ratio[kind] :
                kind == "buck" ? 2 / (1 + sqrt(1 + 4K / D^2)) :
                kind == "boost" ? (1 + sqrt(1 + 4D^2 / K)) / 2 : -D / sqrt(K)
            across = kind == "buck" ? p.V * (1 - M) : p.V      # over the coil while it charges
            swing = across * D * T / p.L
            mean = kind == "buck" ? M * p.V / R : abs(M) * p.V / R / (1 - D)
            low = gaps ? 0.0 : mean - swing / 2
            ends = [(k + q) * T for k in 0:(N - 1) for q in (D, 1)]
            s = simulate(["b" => powered(p; start = (low, M * p.V))], [], N * T;
                stops = ends, inputs = ["b.supply_voltage" => t -> p.V,
                    "b.converter_gate" => stairs(ends, repeat([1.0, 0.0], N))])
            i = s["b.converter_coil_current"][s.t .> (N - 1.01) * T]
            v, i_end = last(s, "b.converter_output_voltage"),
            last(s, "b.converter_coil_current")
            worst = max(worst, abs(v / (M * p.V) - 1) * R * p.C / (N * T),
                abs(i_end - low) / swing)
            ripple = max(ripple, abs((maximum(i) - minimum(i)) / swing - 1))
        end
        record("PE09", "voltage ratio against the formula, $load", worst, 1e-2)
        record("PE09", "  ripple of the current against the formula", ripple, 1e-2)
    end
end

@testset "converters for both directions" begin
    # A little load, so that the current reverses in each period, and gaps in which both valves
    # are off. Then a diode carries it on, whichever way it flows.
    T, N, dead = 2e-5, 100, 3e-7
    d(k) = 0.45 + 0.1sin(k)
    # With an IGBT the voltage jumps where the current passes zero. Zero is judged against the
    # largest voltage over the smallest resistance, here 80 V over 20 mΩ, so that moment is a
    # little uncertain. Without the resistances of coil and capacitor it is sharp.
    for (valve, vf, small, limit) in (
        ("MOSFET", 0.0, 1.0, 1e-8), ("IGBT", 1.1, 1.0, 1e-6), ("IGBT", 1.1, 0.0, 1e-8))
        found = together(tuple.(KINDS)) do kind
            q = plant(kind, 60.0)
            p = Plant(
                q.kind, q.V, q.L, small * q.RL, q.C, small * q.RC, q.R, (vf, 0.02), q.second)
            diode = p.second
            against((v, r)) = (-v, r)            # for a current the other way
            # which way through a valve that is on, for the present direction
            forward = p.first
            channel(x) = valve == "MOSFET" ? p.first : p.second
            function interval(x, h, charging)
                # The current may change its direction, and then takes the other device.
                one = charging ? forward : channel(x)
                two = charging ? against(channel(x)) : against(forward)
                way = x[1] > 0 || x[1] == 0 && charging ? one : two
                A, b = rates(p, charging, way)
                y = after(A, b, x, h)
                (x[1] == 0 || y[1] * x[1] >= 0) && return y
                lo, hi = 0.0, h
                for _ in 1:200
                    m = (lo + hi) / 2
                    lo < m < hi || break
                    after(A, b, x, m)[1] * x[1] > 0 ? (lo = m) : (hi = m)
                end
                x0 = [0.0, after(A, b, x, lo)[2]]
                A, b = rates(p, charging, way == one ? two : one)
                return after(A, b, x0, h - lo)
            end
            pause(x) = x[1] > 0 ? until_rest(p, x, dead, false, diode) :
                       until_rest(p, x, dead, true, against(diode); s = -1)
            x, back = [0.0, first_voltage(kind)], 0
            lengths, gates = Float64[], Vector{Float64}[]
            order(first_, second_) = kind == "boost" ? [second_, first_] : [first_, second_]
            for k in 1:N
                x = interval(x, d(k) * T - dead, true)
                x = pause(x)
                x = interval(x, (1 - d(k)) * T - dead, false)
                back += x[1] < 0
                x = pause(x)
                append!(lengths, [d(k) * T - dead, dead, (1 - d(k)) * T - dead, dead])
                append!(gates, [order(1.0, 0.0), [0.0, 0.0], order(0.0, 1.0), [0.0, 0.0]])
            end
            ends = cumsum(lengths)
            s = simulate(
                ["b" => powered(p; second = "valve", valve,
                    start = (0.0, first_voltage(kind)))],
                [],
                ends[end];
                stops = ends[1:(end - 1)], inputs = ["b.supply_voltage" => t -> p.V,
                    "b.converter_gates" => stairs(ends, gates)])
            return off(state(s), x), back, s.energy["b"]
        end
        @test all(q -> q[2] > N / 4, found)
        what = small == 0 ? ", coil and capacitor ideal" : ""
        record("PE10", "both directions with $(valve)s and dead time$what",
            maximum(first, found), limit)
        record("PE10", "  energy balance", maximum(last, found), 1e-9)
    end
end

@testset "converters in a closed loop" begin
    # A sampled controller for the output voltage and the modulator. For both directions the gate
    # driver stands in between and makes two gates of one.
    f, N = 50_000, 250
    T = 1 / f
    full(kind) = kind == "boost" ? 70.0 : 0.0           # its diode has to rest at first
    cases = [(kind, second) for kind in KINDS for second in ("diode", "valve")]
    found = together(cases) do kind, second
        p = plant(kind, 6.0)
        second == "valve" &&
            (p = Plant(p.kind, p.V, p.L, p.RL, p.C, p.RC, p.R, (0.0, 0.02), (0.0, 0.02)))
        s_ = kind == "buck-boost" ? -1.0 : 1.0
        aim = s_ * (kind == "buck" ? 20.0 : kind == "boost" ? 70.0 : 30.0)
        c = Regulator(1 // f, s_ * 0.001,
            s_ * (kind == "buck" ? 4e-4 : 1.2e-4), 0.05, 0.75, 0.3, 0)
        x, sum_ = [0.0, full(kind)], c.first
        seen = output(p, x[2], 0.0)
        share = kind == "buck" || kind == "boost" ? 1.0 : -1.0
        for k in 0:(N - 1)
            duty = regulate(c, aim - seen, sum_)
            sum_ += c.ki * (aim - seen)
            for (on, h) in ((false, (1 - duty) / 2), (true, duty), (false, (1 - duty) / 2))
                x = on ? after(rates(p, true, p.first)..., x, h * T) :
                    second == "valve" ? after(rates(p, false, p.second)..., x, h * T) :
                    until_rest(p, x, h * T, false, p.second)
            end
            seen = output(p, x[2], share * x[1])
        end
        blocks = Any[
            "b" => powered(p; second,
                valve = second == "valve" ? "MOSFET" : "GTO",
                diode = second == "valve" ? (2.0, 0.02) : p.second, start = (
                    0.0, full(kind))),
            "control" => c, "pwm" => PulseWidthModulator(frequency = f)]
        wires = ["b.converter_output_voltage" => "control.measured",
            "control.output" => "pwm.duty"]
        if second == "valve"
            push!(blocks, "driver" => GateDriver(
                turn_on_delay = 0.0, turn_off_delay = 0.0, dead_time = 0.0))
            push!(wires, "pwm.gate" => "driver.command")
            if kind == "boost"
                push!(blocks, "turn" => Turned())
                append!(wires,
                    ["driver.gates" => "turn.gates", "turn.turned" => "b.converter_gates"])
            else
                push!(wires, "driver.gates" => "b.converter_gates")
            end
        else
            push!(wires, "pwm.gate" => "b.converter_gate")
        end
        s = simulate(blocks, wires, N * T; edges = kind != "boost",
            inputs = [
                "b.supply_voltage" => t -> p.V, "control.wanted" => t -> aim])
        return off(state(s), x), seen / aim, s.energy["b"]
    end
    println("      reached of the wanted voltage: ", [round(q[2]; digits = 4)
                                                      for q in found])
    @test all(q -> abs(q[2] - 1) < 0.05, found)
    record("PE11", "six converters with a voltage controller, 250 periods",
        maximum(first, found), 1e-7)
    record("PE11", "  energy balance", maximum(last, found), 1e-9)
end
