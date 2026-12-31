# Converters of modules in series. One arm is compared with the same arm valve by valve, and the
# whole converter with equations written another way.

"An arm of half or full bridges with a capacitor each, joined valve by valve."
function valve_by_valve(kind, modules; C, v0, R, L, r, vf)
    bridge = (kind == "half bridge" ? HalfBridge : FullBridge)(valve = "IGBT",
        resistance = r, forward_voltage = vf, diode_voltage = vf, diode_resistance = r)
    top, low = kind == "half bridge" ? ("out", "n") : ("a", "b")
    blocks = Any["supply" => VoltageSource(), "wire" => Resistor(R), "coil" => Inductor(L)]
    joints, at_ = ["supply.p wire.p", "wire.n coil.a"], "coil.b"
    for m in 1:modules
        push!(blocks, "m$m" => bridge, "c$m" => Capacitor(C, v0), "leak$m" => Resistor(1e9))
        push!(joints, "$at_ m$m.$top", "m$m.p c$m.p leak$m.p", "m$m.n c$m.n leak$m.n")
        at_ = "m$m.$low"
    end
    return circuit(blocks, joints, "supply.n $at_")
end

"The two halves of a list of values."
struct Split <: SignalBlock
    count::Int
end
about(::Type{<:Split}) = TEXTS
inports(b::Split) = [Port("all"; size = (b.count,))]
function outports(b::Split)
    [Port("first_"; size = (b.count ÷ 2,)), Port("second"; size = (b.count ÷ 2,))]
end
function outputs!(y, b::Split, x, z, u, t)
    n = b.count ÷ 2
    foreach(k -> (y[1][k] = u[1][k]; y[2][k] = u[1][n + k]), 1:n)
    return nothing
end

@testset "arm against the same arm valve by valve" begin
    N, C, v0, R, L, r = 3, 4e-3, 100.0, 0.2, 3e-3, 0.02
    # all kinds of states, also without any gate, and a voltage that turns the current round
    lengths = 1e-4 .* [3, 5, 0.1, 6, 2, 8, 0.1, 9, 6, 12, 5, 9]
    ends = cumsum(lengths)
    supply(t) = 260cos(2pi * 180 * t)
    leg_gates = [[1.0, 0.0], [0.0, 1.0], [0.0, 0.0]]
    found = together([
        ("half bridge", 0.0), ("half bridge", 1.3), ("full bridge", 1.3)]) do kind, vf
        legs = kind == "half bridge" ? 1 : 2
        pattern = [reduce(vcat,
                       (j in (6, 9) ? leg_gates[3] :
                        leg_gates[1 + (7j * q + 2q + j) % 3] for q in 1:(legs * N)))
                   for j in eachindex(lengths)]
        gates_ = stairs(ends, pattern)
        arm = circuit(
            ["supply" => VoltageSource(),
                "arm" => ModularArm(; modules = N, module_type = kind, capacitance = C,
                    start_voltage = v0, forward_voltage = vf, resistance = r, arm_inductance = L,
                    arm_resistance = R)], ["supply.p arm.p"], "supply.n arm.n")
        detail = valve_by_valve(kind, N; C, v0, R, L, r, vf)
        part(m) = t -> gates_(t)[(2legs * (m - 1) + 1):(2legs * m)]
        one = simulate(
            ["c" =>
                CircuitBlock(arm; outputs = ("arm.arm_current", "arm.capacitor_voltage"),
                    largest_step = 2e-5)], [], ends[end]; stops = ends[1:(end - 1)],
            inputs = ["c.supply_voltage" => supply, "c.arm_gates" => gates_])
        two = simulate(
            ["c" => CircuitBlock(
                detail; outputs = ["coil.current"; ["c$m.voltage" for m in 1:N]],
                largest_step = 2e-5)], [], ends[end]; stops = ends[1:(end - 1)],
            inputs = ["c.supply_voltage" => supply;
                      ["c.m$(m)_gates" => part(m) for m in 1:N]])
        worst, size_ = 0.0, maximum(abs, two["c.coil_current"])
        for t in ends
            i = two["c.coil_current"][findfirst(==(t), two.t)]
            v = [two["c.c$(m)_voltage"][findfirst(==(t), two.t)] for m in 1:N]
            worst = max(worst, abs(before(one, "c.arm_arm_current", t)[1] - i) / size_,
                maximum(abs, before(one, "c.arm_capacitor_voltage", t) - v) / v0)
        end
        lowest = minimum(minimum(two["c.c$(m)_voltage"]) for m in 1:N)
        return worst, one.energy["c"], size_, lowest
    end
    println("      largest currents: ", join((round(q[3]; digits = 1) for q in found), ", "), " A")
    @test minimum(last, found) > 20           # no capacitor runs empty here
    record("TP20", "arm of modules against valve by valve, with blocked modules", maximum(first, found), 1e-6)
    record("TP20", "  energy balance", maximum(q -> q[2], found), 1e-9)
end

@testset "gates that change twice at the same instant" begin
    # The simulator only calls when a condition has changed. Each time another one has to hold.
    b = ElectricalBlocks.behaviour(ModularArm(modules = 2))
    x, z = initial_continuous(b), initial_discrete(b)
    on, was = [false, false], [false, false]
    ElectricalBlocks.start!(x, z, b, nothing, 0.0)
    for gates_ in ([1.0, 0, 0, 1], [0.0, 1, 1, 0], [1.0, 0, 1, 0])
        u = (gates_, [5.0])
        ElectricalBlocks.conditions!(on, b, x, z, u, 1.0)
        @test on != was
        foreach(k -> ElectricalBlocks.event!(x, b, k, on[k], z, u, 1.0), findall(on .!=
                                                                                 was))
        was .= on                        # the simulator has not looked again when the next change comes
        @test x[3:4] == [gates_[1] + 2gates_[2], gates_[3] + 2gates_[4]]
    end
end

@testset "a module that is shorted, and one that runs empty" begin
    # Both gates on: the capacitor empties through the leg, C dv/dt = i/2 - v/R, while the current is
    # that of a coil at v/2 + i R/4.
    C, v0, Rs, L, R, V = 1e-3, 100.0, 0.05, 1e-3, 0.3, 40.0
    arm = ModularArm(
        modules = 1, capacitance = C, start_voltage = v0, short_resistance = Rs,
        arm_inductance = L, arm_resistance = R)
    c = CircuitBlock(
        circuit(["supply" => VoltageSource(), "arm" => arm], ["supply.p arm.p"],
            "supply.n arm.n");
        outputs = ("arm.arm_current", "arm.capacitor_voltage"))
    s = simulate(["c" => c], [], 1e-3;
        inputs = ["c.supply_voltage" => t -> V, "c.arm_gates" => t -> [1.0, 1.0]])
    A = [-(R + Rs / 4)/L -1/2L; 1/2C -1/(Rs * C)]
    wanted = after(A, [V / L, 0.0], [0.0, v0], 1e-3)
    record("TP21", "module with both gates on",
        max(abs(last(s, "c.arm_arm_current")[1] / wanted[1] - 1),
            abs(last(s, "c.arm_capacitor_voltage")[1] / wanted[2] - 1)), 1e-7)
    record("TP21", "  energy balance", s.energy["c"], 1e-9)
    # A current upwards empties the capacitor, then the lower diode carries it on.
    # Until then the two are a damped oscillation, afterwards the coil has only its resistance.
    R = 0.05
    arm = ModularArm(modules = 1, capacitance = C, start_voltage = v0, arm_inductance = L,
        arm_resistance = R)
    c = CircuitBlock(
        circuit(["supply" => VoltageSource(), "arm" => arm], ["supply.p arm.p"],
            "supply.n arm.n");
        outputs = ("arm.arm_current", "arm.capacitor_voltage"))
    A, stop = [-R/L -1/L; 1/C 0.0], 4e-3
    at_(t) = after(A, zeros(2), [0.0, v0], t)
    empty = root(t -> at_(t)[2], 1e-3, 2.5e-3)
    left = at_(empty)[1] * exp(-R / L * (stop - empty))
    s = simulate(["c" => c], [], stop;
        inputs = ["c.supply_voltage" => t -> 0.0, "c.arm_gates" => t -> [1.0, 0.0]])
    record("TP21", "module that runs empty: the current stays",
        max(abs(last(s, "c.arm_arm_current")[1] / left - 1),
            abs(last(s, "c.arm_capacitor_voltage")[1]) / v0), 1e-7)
end

"""
A converter with six arms of half bridges by hand. States: currents of the upper and lower arms of
a, b, c and the capacitors, arm by arm in the same order. The load is a star of coils and resistors.
"""
struct ArmsByHand <: SignalBlock
    modules::Int
    V::Float64
    C::Float64
    v0::Float64
    L::Float64
    R::Float64
    load_L::Float64
    load_R::Float64
end
about(::Type{<:ArmsByHand}) = TEXTS
inports(b::ArmsByHand) = [Port("gates"; size = (12b.modules,))]
function outports(b::ArmsByHand)
    [Port("arms"; size = (6,)), Port("capacitors"; size = (6b.modules,))]
end
feedthrough(::ArmsByHand) = [false]
initial_continuous(b::ArmsByHand) = [zeros(6); fill(b.v0, 6b.modules)]
function outputs!(y, b::ArmsByHand, x, z, u, t)
    y[1] .= view(x, 1:6)
    y[2] .= view(x, 7:length(x))
    return nothing
end
function derivatives!(dx, b::ArmsByHand, x, z, u, t)
    N = b.modules
    on(k, m) = u[1][2((k - 1) * N + m) - 1] > 0.5
    v = [sum(on(k, m) * x[6 + (k - 1) * N + m] for m in 1:N) for k in 1:6]
    up, low = 1:2:5, 2:2:6
    # The difference of the arms is the phase current, their mean goes round through the supply.
    out, round_ = x[up] - x[low], (x[up] + x[low]) / 2
    inner = (v[low] - v[up]) / 2                                     # against the middle of the supply
    drive = inner - (b.R / 2 + b.load_R) * out
    dout = (drive .- sum(drive) / 3) / (b.L / 2 + b.load_L)
    dround = ((b.V .- v[up] - v[low]) / 2 - b.R * round_) / b.L
    dx[up], dx[low] = dround + dout / 2, dround - dout / 2
    for k in 1:6, m in 1:N

        dx[6 + (k - 1) * N + m] = on(k, m) * x[k] / b.C
    end
    return nothing
end

@testset "converter with six arms" begin
    N, V, C, L, R = 4, 800.0, 3e-3, 2e-3, 0.1
    v0, stop, w = V / N, 0.02, 2pi * 50
    hand = ArmsByHand(N, V, C, v0, L, R, 3e-3, 4.0)
    c = circuit(
        ["supply" => VoltageSource(),
            "arms" => ModularConverter(modules = N, capacitance = C, start_voltage = v0,
                arm_inductance = L, arm_resistance = R),
            "load" => ThreePhaseLoad(resistance = [4.0], inductance = [3e-3])],
        ["supply.p arms.p", "arms.abc load.abc"], "supply.n arms.n")
    # the upper arm of a phase gets the opposite reference of the lower one
    wave(t) = [s * 0.8cos(w * t - (k - 1) * 2pi / 3) for k in 1:3 for s in (-1, 1)]
    s = simulate(
        [
            "m" => ModuleModulator(phases = 6, modules = N, module_type = "half bridge",
                frequency = 1050.0),
            "c" => CircuitBlock(c; outputs = (
                "arms.arm_current", "arms.capacitor_voltage", "load.current")),
            "hand" => hand],
        ["m.gates" => "c.arms_gates", "m.gates" => "hand.gates"], stop;
        inputs = ["m.reference" => wave, "c.supply_voltage" => t -> V])
    # The circuit takes a current for zero below 1e-9 of what the supply can drive through 0.1 Ω.
    record("TP22", "converter with 24 modules: arms and capacitors",
        max(off(last(s, "c.arms_arm_current"), last(s, "hand.arms")),
            off(last(s, "c.arms_capacitor_voltage"), last(s, "hand.capacitors"))), 1e-6)
    record("TP22", "  energy balance", s.energy["c"], 1e-9)
    @test maximum(abs, last(s, "c.load_current")) > 40
end

@testset "leg of modules" begin
    # One leg between two halves of a supply, and two single arms in its place.
    N, V, w = 3, 600.0, 2pi * 50
    values_ = (modules = N, module_type = "full bridge", capacitance = 2e-3,
        start_voltage = V / N, arm_inductance = 2e-3, arm_resistance = 0.1)
    halves = ["supply1" => VoltageSource(), "supply2" => VoltageSource(),
        "coil" => Inductor(3e-3), "load" => Resistor(5.0)]
    one = circuit([halves; "leg" => ModularLeg(; values_...)],
        ["supply1.p leg.p", "supply2.n leg.n", "leg.a coil.a", "coil.b load.p"],
        "supply1.n supply2.p load.n")
    two = circuit(
        [halves; "upper" => ModularArm(; values_...); "lower" => ModularArm(; values_...)],
        ["supply1.p upper.p", "supply2.n lower.n",
            "upper.n lower.p coil.a", "coil.b load.p"],
        "supply1.n supply2.p load.n")
    n = 4N
    halved = Split(2n)
    s = simulate(
        ["m" => ModuleModulator(phases = 2, modules = N, frequency = 1050.0),
            "half" => halved,
            "one" =>
                CircuitBlock(one; outputs = ("leg.arm_current", "leg.capacitor_voltage")),
            "two" => CircuitBlock(two;
                outputs = ("upper.arm_current", "lower.arm_current",
                    "upper.capacitor_voltage", "lower.capacitor_voltage"))],
        ["m.gates" => "one.leg_gates", "m.gates" => "half.all",
            "half.first_" => "two.upper_gates", "half.second" => "two.lower_gates"], 0.01;
        inputs = ["m.reference" => t -> [0.5 - 0.4cos(w * t), 0.5 + 0.4cos(w * t)];
                  ["$c.supply$(k)_voltage" => t -> V / 2 for c in ("one", "two")
                   for k in 1:2]])
    pair(what) = [last(s, "two.upper_$what"); last(s, "two.lower_$what")]
    # Both circuits take small currents for zero, as in the converter above, but not in the same order.
    record("TP22", "leg of full bridges against two arms",
        max(off(last(s, "one.leg_arm_current"), pair("arm_current")),
            off(last(s, "one.leg_capacitor_voltage"), pair("capacitor_voltage"))), 1e-6)
    record("TP22", "  energy balance", s.energy["one"], 1e-9)
    @test maximum(abs, s["one.leg_arm_current"]) > 20
end
