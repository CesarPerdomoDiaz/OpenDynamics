# More controllers: machines with a field winding, brushless and DC machines, and direct torque
# control.

"A coil with a resistance and a voltage against it, or a capacitor with a load: c dx/dt = u - e - a x."
struct Store <: SignalBlock
    c::Float64
    a::Float64
end
about(::Type{<:Store}) = About("Test"; group = "Tests", help = "Test.", source = "None")
inports(::Store) = [Port("u"), Port("e")]
outports(::Store) = [Port("x")]
feedthrough(::Store) = [false, false]
initial_continuous(::Store) = [0.0]
outputs!(y, ::Store, x, z, u, t) = (y[1][] = x[1]; nothing)
function derivatives!(dx, b::Store, x, z, u, t)
    (dx[1] = (u[1][] - u[2][] - b.a * x[1]) / b.c; nothing)
end

# ---------------------------------------------------------------- machines with a field winding

const FIELD_REFERENCES = [(0.0, 10.0, 2.0), (-10.0, 25.0, 6.0), (0.0, 90.0, 9.0),
    (0.0, 20.0, 3.0), (5.0, -20.0, 0.5)]
"""
The three currents of a machine at a constant speed, against the exact solution between the
samples and the regulator written once more, with all three currents in one matrix.
"""
function three_currents(
        speed; delay = false, V = 150.0, field_supply = 60.0, samples = 300,
        references = FIELD_REFERENCES)
    b, f = HybridExcitationMachine(), 10e3
    c = FieldCurrentController(; calculation_delay = delay)
    T, w = 1 / f, 4speed
    wanted(k) = references[min(k ÷ 60 + 1, length(references))]
    r = simulate(["m" => b, "c" => c, "v" => average(V)],
        ["m.current" => "c.current", "m.field_current" => "c.field_current",
            "c.reference" => "v.in1", "v.out" => "m.voltage", "c.field_voltage" => "m.field_voltage"],
        samples * T;
        inputs = ["c.current_reference" => t -> collect(wanted(round(Int, t * f))[1:2]),
            "c.field_current_reference" => t -> wanted(round(Int, t * f))[3],
            "c.angle" => t -> speed * t, "c.speed" => t -> speed, "c.supply_voltage" =>
                t -> V,
            "c.field_supply_voltage" => t -> field_supply, "m.angle" => t -> speed * t,
            "m.speed" => t -> speed])
    M = b.mutual_inductance
    L = [b.inductance_d 0 M; 0 b.inductance_q 0; 1.5M 0 b.field_inductance]
    R = Diagonal([b.resistance, b.resistance, b.field_resistance])
    J = [0 w 0; -w 0 0; 0 0 0]
    # the currents, the number 1 and the held voltages, those of the stator as the rotor sees them
    push_ = J * [b.magnet_flux, 0, 0]
    A = [L\(J * L - R) L\push_ L\Matrix(1.0I, 3, 3); zeros(1, 7); zeros(3, 4) J]
    step = exp(A * T)
    # the model of the regulator leaves the turning out
    left = exp(-(L \ R) * T)
    act = (I - left) * inv(R)
    follow = Diagonal(1 .- exp.(-T * [c.bandwidth, c.bandwidth, c.field_bandwidth]))
    i, integral, waiting, worst, size = zeros(3), zeros(3), zeros(3), 0.0, zeros(3)
    phases_, fields = at_samples(r, "m.current", f), at_samples(r, "m.field_current", f)
    errors = zeros(3)
    for k in 0:(samples - 1)
        q = in_axes(phases_[k + 1], w * k * T)
        errors = max.(errors, abs.([real(q), imag(q), fields[k + 1]] - i))
        size = max.(size, abs.(i))
        known = J * (L * i + [b.magnet_flux, 0, 0])
        v = act \ (follow * (collect(wanted(k)) - i)) + integral - known
        long = hypot(v[1], v[2])
        long > V / 2 && (v[1:2] *= V / 2 / long)
        v[3] = min(max(v[3], -field_supply), field_supply)
        integral = act \ ((I - left) * act * (v + known)) + act \ (left * act * integral)
        turn = [cos(w * T / 2) -sin(w * T / 2) 0; sin(w * T / 2) cos(w * T / 2) 0; 0 0 1]
        acts, waiting = delay ? waiting : turn * v, turn * v
        i = (step * [i; 1; acts])[1:3]
    end
    return maximum(errors ./ size)
end
"At rest and without limits each current follows by itself, as 1 - exp(-bandwidth k T)."
function three_at_rest()
    b, c, goal = HybridExcitationMachine(), FieldCurrentController(), [-10.0, 20.0, 4.0]
    r = simulate(["m" => b, "c" => c, "v" => average(1000.0)],
        ["m.current" => "c.current", "m.field_current" => "c.field_current",
            "c.reference" => "v.in1", "v.out" => "m.voltage", "c.field_voltage" => "m.field_voltage"],
        0.01;
        inputs = ["c.current_reference" => t -> goal[1:2],
            "c.field_current_reference" => t -> goal[3],
            "c.supply_voltage" => t -> 1000.0, "c.field_supply_voltage" => t -> 1000.0,
            ["$q" => t -> 0.0 for q in ("c.angle", "c.speed", "m.angle", "m.speed")]...])
    worst = 0.0
    fields = at_samples(r, "m.field_current", 10e3)
    for (k, i) in enumerate(at_samples(r, "m.current", 10e3))
        q = vector(i)
        found = [real(q), imag(q), fields[k]]
        wanted = goal .* (1 .-
                  exp.(-(k - 1) * 1e-4 .* [c.bandwidth, c.bandwidth, c.field_bandwidth]))
        worst = max(worst, maximum(abs, (found - wanted) ./ goal))
    end
    return worst
end

"""
The best three currents against a search over the field current. For each of them, the best d and q
come from the plan that is compared with a search in MD11. If `alone`, d is searched as well, in a
loop within the other one, and nothing of the package is used.
"""
function best_three(m, speed, part, alone)
    b = FieldCurrentReference(; m..., resistance = 0.05, field_resistance = 3.0)
    V, w, M, k, I = 200.0, 4speed, b.mutual_inductance, 6.0, 60.0
    reach = speed == 0 ? Inf : (0.95 * V / 2 - 0.05I) / w
    N(d, f) = b.magnet_flux + M * f + (b.inductance_d - b.inductance_q) * d
    size(d, q, f) = hypot(b.magnet_flux + M * f + b.inductance_d * d, b.inductance_q * q)
    heat(d, q, f) = 1.5 * 0.05 * (d^2 + q^2) + 3f^2
    low, high = max(b.lowest_field_current, -b.magnet_flux / M), b.highest_field_current
    fine = 1e-9
    plan(f) = PHYSICS.CurrentPlan(
        max(0.0, b.magnet_flux + M * f), b.inductance_d, b.inductance_q, k, I, Inf, false)
    function top(d, f)
        room, ring = reach^2 - (b.magnet_flux + M * f + b.inductance_d * d)^2, I^2 - d^2
        N(d, f) >= 0 && room >= 0 && ring >= 0 || return -Inf
        return k * N(d, f) * min(sqrt(ring), sqrt(room) / b.inductance_q)
    end
    function strongest(f)
        alone && return highest(d -> top(d, f), -I, I; n = 200, fine)[1]
        local d, q = PHYSICS.strongest(plan(f), reach)
        return size(d, q, f) > reach * (1 + 1e-9) ? -Inf : k * N(d, f) * q
    end
    largest = highest(strongest, low, high; n = 400, fine = alone ? fine : 1e-13)[1]
    largest > 0 || return 0.0
    torque = part * largest
    function saving(d, f)
        across = torque == 0 ? 0.0 : torque / (k * N(d, f))
        N(d, f) > 0 || torque == 0 && N(d, f) >= 0 || return -Inf
        size(d, across, f) <= reach && hypot(d, across) <= I || return -Inf
        return -heat(d, across, f)
    end
    function thriftiest(f)
        alone && return highest(d -> saving(d, f), -I, I; n = 200, fine)[1]
        strongest(f) >= abs(torque) || return -Inf
        local d, q, _ = PHYSICS.plan(plan(f), torque, reach)
        return -heat(d, q, f)
    end
    # the field current first, then d and q for just that one
    y = (zeros(2), fill(0.0), fill(0.0))
    given_(f) = (fill(torque), fill(f), fill(speed), fill(V))
    outputs!(y, b, Float64[], Float64[], given_(0.0), 0.0)
    f = y[2][]
    outputs!(y, b, Float64[], Float64[], given_(f), 0.0)
    d, q = y[1]
    over = max(hypot(d, q) / I, isfinite(reach) ? size(d, q, f) / reach : 0.0, 1.0) - 1
    kept = abs(k * N(d, f) * q - y[3][]) / largest
    abs(part) > 1 && return max(over, kept, abs(abs(y[3][]) / largest - 1))
    least = -highest(thriftiest, low, high; n = 400, fine = alone ? fine : 1e-13)[1]
    return max(over, kept, abs(y[3][] - torque) / largest, abs(heat(d, q, f) - least) / 300)
end
function best_three()
    machines = [(; magnet_flux, inductance_d, inductance_q, lowest_field_current,
                    current_limit = 60.0)
                for (magnet_flux, inductance_d, inductance_q) in ((0.06, 0.6e-3, 0.8e-3), (
        0.0, 1.2e-3, 0.7e-3), (0.1, 1e-3, 1e-3))
                for lowest_field_current in (0.0, -8.0)]
    points = [(m, speed, part, false) for m in machines
              for speed in (0.0, 150.0, 300.0, 900.0)
              for part in (-1.3, 0.0, 0.2, -0.7, 0.95)]
    alone = [(m, speed, part, true) for m in machines[[1, 3]] for speed in (0.0, 300.0)
             for part in (1.3, 0.5)]
    search(list) = maximum(at_once(q -> () -> best_three(q...), list))
    return search(points), length(points), search(alone), length(alone)
end

"A machine with a field winding in a closed loop. The field is fed by a full bridge of its own."
function field_drive(V, speed, pulses)
    machine = (
        resistance = 0.05, inductance_d = 0.6e-3, inductance_q = 0.8e-3, magnet_flux = 0.06,
        mutual_inductance = 5e-3, field_resistance = 5.0, pole_pairs = 4)
    limits = (voltage_limit = 1.15, lowest_field_current = -8.0)
    V_f = 100.0
    c = FieldWindingControl(; machine..., limits..., bandwidth = 1500.0)
    blocks = Pair{String, Any}["m" => HybridExcitationMachine(; machine...), "c" => c,
        "s" => Shaft(inertia = 0.01, initial_speed = speed),
        "n" => SpeedController(proportional_gain = 0.6, integral_time = 0.02, torque_limit = 25.0)]
    wires = ["s.angle" => "m.angle", "s.speed" => "m.speed", "s.angle" => "c.angle",
        "s.speed" => "c.speed", "s.speed" => "n.speed", "n.torque_reference" => "c.torque_reference",
        "m.current" => "c.current", "m.field_current" => "c.field_current", "m.torque" => "s.torque",
        "legs.out" => "m.voltage"]
    supplies = ["c"]
    if pulses
        append!(blocks,
            ["mod" => BridgeModulator(common_mode = "space vector", frequency = 10e3),
                "legs" => bridge(V),
                "fmod" => ModuleModulator(phases = 1, modules = 1, frequency = 10e3),
                "pack" => Map(q -> (q,), (); out = (1,)), "full" =>
                    Map(g -> V_f * (g[1] - g[3]), (4,))])
        append!(wires,
            ["c.reference" => "mod.reference", "mod.gates" => "legs.in1",
                "c.field_reference" => "pack.in1", "pack.out" => "fmod.reference",
                "fmod.gates" => "full.in1", "full.out" => "m.field_voltage"])
    else
        append!(blocks,
            ["mod" => ModulationWave(common_mode = "space vector"), "legs" => average(V),
                "ref" => FieldCurrentReference(; machine..., limits...),
                "cur" =>
                    FieldCurrentController(; machine..., voltage_limit = 1.15, bandwidth = 1500.0)])
        append!(wires,
            ["c.reference" => "mod.reference", "mod.wave" => "legs.in1",
                "c.field_voltage" => "m.field_voltage", "n.torque_reference" => "ref.torque_reference",
                "m.field_current" => "ref.field_current", "s.speed" => "ref.speed",
                "ref.current_reference" => "cur.current_reference",
                "ref.field_current_reference" => "cur.field_current_reference",
                "m.current" => "cur.current", "m.field_current" => "cur.field_current",
                "s.angle" => "cur.angle", "s.speed" => "cur.speed"])
        append!(supplies, ["ref", "cur"])
    end
    r = simulate(blocks, wires, 0.06; edges = true, reltol = 1e-7, abstol = 1e-9,
        inputs = ["s.load" => t -> 5.0, "n.speed_reference" => t -> speed,
            ["$q.supply_voltage" => t -> V for q in supplies]...,
            ["$q.field_supply_voltage" => t -> V_f for q in supplies if q != "ref"]...])
    span = 5 * 2pi / (4speed)
    found = (torque = mean_of(r, "m.torque", span), speed = mean_of(r, "s.speed", span),
        field = mean_of(r, "m.field_current", span))
    pulses && return found
    return (; found...,
        wired = max(apart(r["c.reference"], r["cur.reference"]),
            apart(r["c.field_reference"], r["cur.field_reference"])))
end

# ---------------------------------------------------------------- one current, one voltage

"""
A regulator and what it regulates, c dx/dt = u - e - a x, against the exact recursion. `gain` is
the output per error, `share` what the integral takes over in one period.
"""
function one_loop(
        block, wires, inputs, store, f; gain, share, forward, wanted, e, low, high, samples)
    r = simulate(
        ["c" => block, "s" => store], ["s.x" => first(wires), last(wires) => "s.u"],
        samples / f; inputs = [inputs; "s.e" => e], stops = [k / f
                                                             for k in 100:100:(samples - 1)])
    x, integral, exact = 0.0, 0.0, Float64[]
    a = store.a > 0 ? exp(-store.a / store.c / f) : 1.0
    for k in 0:(samples - 1)
        push!(exact, x)
        t = (k + 0.5) / f
        asked = gain * (wanted(t) - x) + integral + forward(t)
        u = min(max(asked, low), high)
        integral += share * (gain * (wanted(t) - x) + u - asked)
        x = store.a > 0 ? a * x + (1 - a) / store.a * (u - e(t)) :
            x + (u - e(t)) / store.c / f
    end
    return apart(at_samples(r, "s.x", f), exact)
end
"A DC machine at a changing speed. The voltage limit is reached in between."
function dc_current(bridge)
    R, L, K, f, V = 0.5, 5e-3, 0.5, 10e3, 60.0
    wanted(t) = t < 0.02 ? 15.0 : t < 0.04 ? 60.0 : 4.0
    speed(t) = t < 0.03 ? 50.0 : 80.0
    c = DCCurrentController(; bridge)
    left = 1 - exp(-R / L / f)
    return one_loop(c, "c.current" => "c.voltage",
        ["c.current_reference" => wanted, "c.speed" => speed, "c.supply_voltage" => t -> V],
        Store(L, R), f; gain = (1 - exp(-1000 / f)) * R / left, share = left,
        forward = t -> K * speed(t), wanted, e = t -> K * speed(t),
        low = bridge == "one direction" ? 0.0 : -V, high = V, samples = 700)
end
function dc_voltage(measured)
    C, f, load = 2e-3, 1e3, t -> t < 0.3 ? 0.0 : 20.0
    wanted(t) = t < 0.1 ? 100.0 : 400.0
    c = DCVoltageController(capacitance = C, integral_time = 0.04)
    return one_loop(c, "c.voltage" => "c.current_reference",
        ["c.voltage_reference" => wanted, "c.load_current" => measured ? load : t -> 0.0],
        Store(C, 0.0), f; gain = (1 - exp(-100 / f)) * C * f, share = 1 / f / 0.04,
        forward = measured ? load : t -> 0.0, wanted, e = load, low = -50.0, high = 50.0,
        samples = 600)
end
"""
The current of a brushless machine that is held, with the average voltage of the pulses, against
1 - exp(-bandwidth k T).
"""
function brushless_at_rest(chopping, wanted)
    b, V = BrushlessMachine(), 100.0
    c = BrushlessCurrentController(; chopping)
    # step 3 of the commutation: phase a at the upper rail, b at the lower one
    line(duty, drive) = V * drive * (chopping == "both" ? 2duty - 1 : duty)
    r = simulate(
        ["c" => c, "s" => Store(2b.inductance, 2b.resistance),
            "v" => Map(line, (), ()), "i" => Map(i -> (i, -i, 0.0), (); out = (3,))],
        ["c.duty" => "v.in1", "c.drive" => "v.in2", "v.out" => "s.u", "s.x" => "i.in1",
            "i.out" => "c.current"], 0.005;
        inputs = [
            "s.e" => t -> 0.0, "c.current_reference" => t -> wanted, "c.speed" => t -> 0.0,
            "c.angle" => t -> deg2rad(240) / 4, "c.supply_voltage" => t -> V])
    exact = [wanted * (1 - exp(-0.1k)) for k in 0:49]
    return apart(at_samples(r, "s.x", 10e3), exact)
end
"The same machine as a circuit with valves: mean torque by the torque that belongs to the reference."
function brushless_drive(chopping, wanted, speed)
    b = BrushlessMachine(inductance = 1e-3)
    blocks, wires = brushless_circuit(b,
        Shaft(inertia = 10.0, viscous_friction = 0.0, initial_speed = speed),
        SixStepCommutation(; chopping))
    push!(blocks, "r" => BrushlessCurrentController(; chopping, inductance = 1e-3))
    append!(wires,
        ["i.out" => "r.current", "s.angle" => "r.angle", "s.speed" => "r.speed",
            "r.duty" => "pwm.duty", "r.drive" => "c.drive"])
    r = simulate(blocks, wires, 0.03; edges = true, reltol = 1e-6, abstol = 1e-8,
        inputs = ["p.supply_voltage" => t -> 100.0, "r.supply_voltage" => t -> 100.0,
            "s.load" => t -> 0.0, "r.current_reference" => t -> wanted])
    return mean_of(r, "t.out", 2pi / 4 / abs(speed) * 2) / (2b.voltage_constant * wanted)
end

# ---------------------------------------------------------------- direct torque control

"""
Direct torque control with a table, sample by sample: the machine at a constant speed solved
exactly, the rules written once more. Returns how many samples differ in a valve, the difference of
the torque, by how much the torque leaves its band, its largest change in one period, and the part
of the wanted torque that is possible after 49 ms.
"""
function table_by_hand(f, speed)
    b = InductionMachine()
    c = DirectTorqueControl(sampling_frequency = f, current_limit = 60.0)
    V, T, N = 600.0, 1 / f, round(Int, 0.1f)
    wanted(k) = k < 0.05f ? 12.0 : k < 0.075f ? -8.0 : 3.0
    r = simulate(["m" => b, "c" => c, "v" => bridge(V)],
        ["m.current" => "c.current", "c.gates" => "v.in1", "v.out" => "m.voltage"], 0.1;
        reltol = 1e-10, inputs = ["c.torque_reference" => t -> wanted(round(Int, t * f)),
            "c.speed" => t -> speed, "c.supply_voltage" => t -> V, "m.angle" =>
                t -> speed * t,
            "m.speed" => t -> speed])
    Lm, Ls, Lr = b.magnetising_inductance, b.magnetising_inductance + b.leakage_inductance,
    b.magnetising_inductance + b.rotor_leakage_inductance
    w, L = b.pole_pairs * speed, [Ls Lm; Lm Lr]
    A = -[b.resistance 0; 0 b.rotor_resistance] * inv(L) + [0 0; 0 im*w]
    step = exp([A [1, 0]; 0 0 0] * T)
    # the observer: rotor flux, current and its slope
    D = b.rotor_resistance / Lr
    watch = exp([(-D+im * w) D*Lm 0; 0 0 1; 0 0 0] * T)
    flux, seen, last_i = zeros(ComplexF64, 2), 0.0im, 0.0im
    more, push_, vector_, wrong, worst, largest = false, 0, 0, 0, 0.0, 0.0
    gates, torques = at_samples(r, "c.gates", f), at_samples(r, "m.torque", f)
    history, goals = Float64[], Float64[]
    for k in 0:(N - 1)
        i = (L \ flux)[1]
        k > 0 && (seen = (watch * [seen, last_i, (i - last_i) / T])[1])
        last_i = i
        stator = Lm / Lr * seen + (Ls - Lm^2 / Lr) * i
        torque = 1.5 * 2 * imag(conj(stator) * i)
        push!(history, 1.5 * 2 * imag(conj(flux[1]) * i))
        worst = max(worst, abs(torques[k + 1] - history[end]))
        largest = max(largest, abs(history[end]))
        slip = b.rotor_resistance * Lm / Lr *
               (abs(seen) == 0 ? 0.0 : imag(conj(seen) * i) / abs(seen)) /
               max(abs(seen), 0.05)
        room = (0.95 * V / sqrt(3) - b.resistance * abs(i)) / abs(w + slip)
        # the current that is wanted, along the rotor flux and across it
        rotor, seen_L, size = Lm / Lr * abs(seen), Ls - Lm^2 / Lr, min(0.9, room)
        lead = asin(clamp(wanted(k) * seen_L / (3 * max(rotor, 0.05) * size), -sind(45), sind(45)))
        aim = (size * cis(lead) - rotor) / seen_L
        abs(aim) > 60 && (aim *= 60 / abs(aim))
        goal, possible = abs(rotor + seen_L * aim), 3rotor * imag(aim)
        goal - abs(stator) > 0.01 && (more = true)
        goal - abs(stator) < -0.01 && (more = false)
        e = possible - torque
        push!(goals, possible)
        if abs(e) > 0.5
            push_ = e > 0 ? 1 : -1
        elseif push_ * e <= 0
            push_ = 0
        end
        sector = floor(Int, mod(rad2deg(angle(stator)) + 30, 360) / 60) + 1
        if push_ == 0 && goal - abs(stator) > 0.02
            vector_ = sector
        elseif push_ == 0
            vector_ = vector_ in (2, 4, 6, 7) ? 7 : 0
        else
            row = more ? (push_ > 0 ? (2, 3, 4, 5, 6, 1) : (6, 1, 2, 3, 4, 5)) :
                  (push_ > 0 ? (3, 4, 5, 6, 1, 2) : (5, 6, 1, 2, 3, 4))
            vector_ = row[sector]
        end
        legs = digits(Bool, (0, 1, 3, 2, 6, 4, 5, 7)[vector_ + 1]; base = 2, pad = 3)
        wrong += [gates[k + 1][j] > 0.5 for j in (1, 3, 5)] != legs
        v = vector_ in (0, 7) ? 0.0im : 2V / 3 * cispi((vector_ - 1) / 3)
        flux = (step * [flux; v])[1:2]
    end
    calm = [k
            for k in 0:(N - 2)
            if k > 0.02f && all(q -> !(0 <= k - q < 0.005f), (0.05f, 0.075f))]
    beyond = maximum(abs(history[k + 1] - goals[k + 1]) - 0.5 for k in calm)
    change = maximum(abs(history[k + 2] - history[k + 1]) for k in calm)
    return wrong, worst / largest, beyond, change, goals[round(Int, 0.049f)] / 12
end

"Direct torque control with space vectors in a closed loop, with pulses or on average."
function vector_drive(V, speed, pulses; stop = 0.06)
    b = InductionMachine()
    c = DirectTorqueVectorControl(voltage_limit = 1.15, current_limit = 40.0)
    r = drive(b, c, V; pulses, speed, load = 10.0, gain = 1.0, torque_limit = 20.0,
        inertia = 0.02, stop, ports = ["speed"],
        beside = ["real" => Map(v -> hypot(v...), (2,))], wires = ["m.stator_flux" => "real.in1"])
    span = 0.03
    found = (torque = mean_of(r, "m.torque", span), speed = mean_of(r, "s.speed", span))
    pulses && return found
    return (; found..., asked = mean_of(r, "n.torque_reference", span),
        flux = mean_of(r, "c.flux", span), real = mean_of(r, "real.out", span))
end
"A step of the torque at a constant speed: the largest current, and how much of the step is missing after 2 ms."
function vector_step()
    b, c, speed = InductionMachine(), DirectTorqueVectorControl(current_limit = 30.0), 80.0
    r = simulate(["m" => b, "c" => c, "v" => average(650.0)],
        ["m.current" => "c.current", "c.reference" => "v.in1", "v.out" => "m.voltage"], 0.24;
        reltol = 1e-7, abstol = 1e-9, stops = [0.2],
        inputs = [
            "c.torque_reference" => t -> t < 0.2 ? 0.0 : 15.0, "c.speed" => t -> speed,
            "c.supply_voltage" => t -> 650.0, "m.angle" => t -> speed * t, "m.speed" =>
                t -> speed])
    most = maximum(abs(vector(i)) for i in at_samples(r, "m.current", 10e3))
    torque = at_samples(r, "m.torque", 10e3)
    return most, 1 - torque[2021] / 15, 1 - torque[end] / 15
end

# ---------------------------------------------------------------- the tests

const MORE = at_start(
    rest = three_at_rest, plain = () -> three_currents(90.0), late = () -> three_currents(90.0; delay = true),
    best = best_three, f1 = () -> field_drive(300.0, 120.0, true),
    f2 = () -> field_drive(300.0, 120.0, false),
    f3 = () -> field_drive(120.0, 300.0, true), f4 = () -> field_drive(120.0, 300.0, false),
    dc = () -> max(dc_current("one direction"), dc_current("both directions")),
    voltage = () -> max(dc_voltage(true), dc_voltage(false)),
    held = () -> maximum(brushless_at_rest(c, i) for c in ("upper", "both")
    for i in (12.0, -12.0)),
    b1 = () -> brushless_drive("upper", 10.0, 200.0), b2 = () -> brushless_drive("both", 10.0, 200.0),
    b3 = () -> brushless_drive("both", -10.0, 200.0),
    table = () -> table_by_hand(20e3, 100.0), slow = () -> table_by_hand(20e3, 30.0),
    fast = () -> table_by_hand(40e3, 30.0),
    both = () -> table_by_hand(40e3, 100.0),
    v1 = () -> vector_drive(650.0, 100.0, true), v2 = () -> vector_drive(650.0, 100.0, false),
    v3 = () -> vector_drive(400.0, 150.0, true), v4 = () -> vector_drive(400.0, 150.0, false),
    v5 = () -> vector_drive(650.0, 100.0, false; stop = 0.4),
    v6 = () -> vector_drive(400.0, 150.0, false; stop = 0.4), step = vector_step)
more(name) = fetch(MORE[name])

@testset "current controller with field winding" begin
    record("MD19", "three currents after a step at rest, against 1 - exp(-bandwidth k T)", more(:rest), 1e-9)
    record("MD19", "  at high speed and with limits, against the exact sampled model", more(:plain), 1e-8)
    record("MD19", "  with one period to calculate", more(:late), 1e-8)
end
@testset "current references with field winding" begin
    worst, points, alone, few = more(:best)
    record("MD20", "best field current at $points points against a search", worst, 1e-9)
    record("MD20", "  all three currents at $few points against a search", alone, 1e-6)
    @test_throws "lowest field current" FieldCurrentReference(lowest_field_current = 20.0)
    @test_throws "too large" FieldWindingControl(mutual_inductance = 9e-3)
end
@testset "drives, second part" begin
    for (id, what, a, b) in (("MD21", "drive with field winding", :f1, :f2),
        ("MD21", "drive with field winding, field weakened", :f3, :f4),
        ("MD25", "direct torque control with space vectors", :v1, :v2),
        ("MD25", "the same with a weakened field", :v3, :v4))
        p, q = more(a), more(b)
        record(
            id, "$what: mean torque, pulses against average", abs(p.torque / q.torque -
                                                                  1), 1e-3)
        record(id, "  mean speed", abs(p.speed / q.speed - 1), 1e-3)
        if id == "MD21"
            record(
                id, "  mean field current, by the largest one", abs(p.field - q.field) /
                                                                10, 1e-3)
            record(id, "  the same made of single blocks", q.wired, 1e-12)
        else
            steady = more(a == :v1 ? :v5 : :v6)
            record(id, "  torque that is asked for", abs(steady.asked / steady.torque - 1), 5e-3)
            record(
                id, "  flux of the stator that it finds", abs(steady.flux / steady.real -
                                                              1), 5e-3)
        end
    end
    @test more(:f4).field < 0 < more(:f2).field && more(:v6).real < 0.8 * more(:v5).real
end
@testset "one current and one voltage" begin
    record("MD22", "current of a DC machine against the exact recursion", more(:dc), 1e-8)
    record("MD22", "voltage of a capacitor against the exact recursion", more(:voltage), 1e-8)
    record("MD23", "brushless machine at rest against 1 - exp(-bandwidth k T)", more(:held), 1e-9)
    for (name, what) in ((:b1, "upper valve pulsed"), (:b2, "both pulsed"), (
        :b3, "both pulsed, braking"))
        record(
            "MD23", "  torque by twice voltage constant and reference, $what", abs(more(name) -
                                                                                   1), 7e-2)
    end
end
@testset "direct torque control" begin
    runs = map(more, (:table, :slow, :fast, :both))
    record("MD24", "samples of 12000 with another valve than by hand", sum(first, runs), 0)
    record("MD24", "  torque against the exact solution", maximum(q[2] for q in runs), 1e-6)
    record("MD24", "  way beyond the band by the largest change in one period",
        maximum(q[3] / q[4] for q in runs), 1)
    record("MD24", "  the same way at twice the frequency",
        max(runs[3][3] / runs[2][3], runs[4][3] / runs[1][3]), 0.7)
    # the flux is built up by then, and the whole torque is possible
    @test all(q -> q[5] > 1 - 1e-9, runs)
    most, soon, late_ = more(:step)
    record("MD25", "largest current by its limit, while the flux is built up", most / 30, 1.02)
    record("MD25", "  part of a torque step that is missing after 2 ms", abs(soon), 0.1)
    record("MD25", "  and after 40 ms", abs(late_), 5e-3)
end
