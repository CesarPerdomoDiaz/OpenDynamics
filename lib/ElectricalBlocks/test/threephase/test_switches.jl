# Switch, breaker and fault.

@testset "each pole opens at the zero of its own current" begin
    w, V, R, L, Rs, Ls = 2pi * 50, 325.0, 5.0, 12e-3, 0.4, 2e-3
    amplitudes = [V + 0im, 0.8V * cis(-2.2), 1.1V * cis(2.0)]
    all_, none = fill(true, 3), fill(false, 3)
    told, back, stop = 0.0312, 0.052, 0.06
    runs = [("star", "together"), ("star with neutral", "together"), ("star", "one by one")]
    results = together(runs) do connection, poles
        off_ = poles == "together" ? none : [true, false, true]
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(Rs, Ls),
                "breaker" => ThreePhaseBreaker(poles, 0.0),
                "load" => ThreePhaseLoad(; connection, resistance = [R], inductance = [L])],
            ["grid.abc breaker.abc1", "breaker.abc2 load.abc"],
            connection == "star" ? "grid.n" : "grid.n load.n")
        gate(t) = told <= t < back ? off_ : all_
        s = simulate(
            ["c" =>
                CircuitBlock(c; outputs = ("breaker.current", "breaker.voltage"), largest_step = 2e-4)],
            [], stop; stops = [told, back],
            inputs = ["c.grid_voltage" => waves(amplitudes, w),
                poles == "together" ? "c.breaker_gate" => (t -> Float64(gate(t)[2])) :
                "c.breaker_gates" => (t -> Float64.(gate(t)))])
        # with an open common point the currents add up to zero
        ways(closed) = connection == "star" ?
                       (n = count(closed);
            n < 2 ? zeros(3, 0) : Matrix(1.0I, 3, 3)[:, closed] * nullspace(ones(1, n))) :
                       Matrix(1.0I, 3, 3)[:, closed]
        m = ByHand(
            (L + Ls) * I(3), _ -> -(R + Rs) * Matrix(1.0I, 3, 3), Matrix(1.0I, 3, 3), ways,
            x -> x, (x, _) -> zeros(3), amplitudes, w)
        seen, opened = run_by_hand(
            m, [
                (0.0, all_, none), (told, off_, none), (back, all_, none)], stop)
        late = [abs(ending(s, "c.breaker_current", j, back) - t) for (_, j, t) in opened]
        worst = [maximum(abs, before(s, "c.breaker_current", t) - x) / (V / R)
                 for (x, t) in zip(seen[2:end], (told, back, stop))]
        return (late, maximum(worst), s.energy["c"])
    end
    # in a star without neutral the last two poles open together, and only the first is listed
    @test length.(first.(results)) == [2, 3, 1]
    record("TP09", "breaker: times of opening, s", maximum(q -> maximum(q[1]), results), 1e-9)
    # A pole counts as open when its current is within 2e-9 of the largest one, a little early.
    record("TP09", "  currents before, between and after", maximum(q -> q[2], results), 1e-7)
    record("TP09", "  energy balance", maximum(last, results), 1e-9)
end

"Currents of a fault into the block, by the formulas for symmetrical components."
function fault_currents(kind, earth, E, Z1, Z0, R, Re)
    Z1, Z0 = Z1 + R, Z0 + R + 3Re
    kind == 3 && return phases(E / Z1, 0, 0)
    kind == 1 && return (i = E / (2Z1 + Z0); phases(i, i, i))
    earth || return (i = E / 2Z1; phases(i, -i, 0))
    i = E / (Z1 + Z1 * Z0 / (Z1 + Z0))
    return phases(i, -i * Z0 / (Z1 + Z0), -i * Z1 / (Z1 + Z0))
end

@testset "faults of every kind" begin
    w, E, R = 2pi * 50, 8e3, 0.7
    R1, L1, R0, L0 = 0.4, 6e-3, 1.5, 17e-3
    # the formulas are for a alone or b with c; the others are the same, some phases later
    kinds = (("a", 0), ("b", 1), ("c", 2), ("bc", 0), ("ca", 1), ("ab", 2), ("abc", 0))
    cases = [(names, turn, Re) for (names, turn) in kinds
             for Re in (0.0, 1.9, Inf)
             if length(names) > 1 || Re < Inf]
    worst = together(cases) do names, turn, Re
        earth = Re < Inf
        Re = earth ? Re : 0.0
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(0.0, 0.0),
                "inside" => ThreePhaseImpedance(R1, L1, R0, L0),
                "fault" => ThreePhaseFault(; phases = names, earth, resistance = R,
                    earth_resistance = Re, clears = "at once"),
                "leak" =>
                    ThreePhaseLoad(connection = "star with neutral", resistance = [1e9],
                        inductance = [0.0])],
            ["grid.abc inside.abc1", "inside.abc2 fault.abc leak.abc"],
            "grid.n leak.n" * (earth ? " fault.n" : ""))
        y = answer(
            CircuitBlock(c; outputs = earth ? ["fault.current", "fault.earth_current"] :
                                      "fault.current"),
            w, "grid_voltage" => phases(E, 0, 0); on = ["fault_gate"])
        i = fault_currents(
            length(names), earth, E, R1 + im * w * L1, R0 + im * w * L0, R, Re)
        i = circshift(i, turn) * TURN^-turn
        return max(off(y["fault_current"], i),
            earth ? abs(y["fault_earth_current"] - sum(i)) / maximum(abs, i) : 0.0)
    end
    record("TP10", "faults against the formulas of symmetrical components", maximum(worst), 1e-7)
end

@testset "switches" begin
    # A load moves from one grid to the other and back, and then loses phase b.
    V1, V2, R, r = [10.0, -4.0, 7.0], [3.0, 8.0, -5.0], [2.0, 3.0, 5.0], 0.1
    c = circuit(
        ["one" => ThreePhaseVoltageSource(0.0, 0.0),
            "two" => ThreePhaseVoltageSource(0.0, 0.0),
            "change" => PositionSwitch(poles = 3, positions = 2, resistance = r),
            "switch" => ThreePhaseSwitch("one by one", r),
            "main" => ThreePhaseSwitch("together", r),
            "load" => ThreePhaseLoad(connection = "star with neutral", resistance = R,
                inductance = [0.0])],
        ["one.abc change.abc1", "two.abc change.abc2", "change.abc switch.abc1",
            "switch.abc2 main.abc1", "main.abc2 load.abc"], "one.n two.n load.n")
    pick(t, values_...) = values_[clamp(floor(Int, t) + 1, 1, length(values_))]
    s = simulate(
        ["c" =>
            CircuitBlock(c; outputs = ("load.current", "switch.current", "main.voltage"))], [], 4.0;
        stops = [1.0, 2.0, 3.0], maxstep = 0.25,
        inputs = ["c.one_voltage" => t -> V1, "c.two_voltage" => t -> V2,
            "c.change_gates" => t -> pick(t, [1.0, 0.0], [0.0, 1.0], [1.0, 0.0]),
            "c.switch_gates" => t -> pick(t, ones(3), ones(3), [1.0, 0.0, 1.0]),
            "c.main_gate" => t -> pick(t, 1.0, 1.0, 1.0, 0.0)])
    worst = 0.0
    for (t, V, on) in ((0.5, V1, ones(3)), (1.5, V2, ones(3)), (2.5, V1, [1, 0, 1]), (
        3.5, V1, zeros(3)))
        k = findlast(<=(t), s.t)
        i = V .* on ./ (R .+ 3r)
        worst = max(worst, maximum(abs, s["c.load_current"][:, k] - i),
            maximum(abs, s["c.switch_current"][:, k] - i))
        t < 3 && (worst = max(worst, maximum(abs, s["c.main_voltage"][:, k] - r * i)))
    end
    record("TP11", "a load between two grids, poles together and one by one, A", worst, 1e-9)
    record("TP11", "  energy balance", s.energy["c"], 1e-9)
end
