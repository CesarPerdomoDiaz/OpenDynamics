# The controllers. Sampled loops are compared with the exact sampled model of what they control,
# references with the optimum that a plain search finds, and drives with pulses with the same
# drives on averaged voltages.

"Any function of the inputs, without states."
struct Map{F} <: SignalBlock
    f::F
    sizes::Vector{Tuple{Vararg{Int}}}
    out::Tuple{Vararg{Int}}
end
Map(f, sizes...; out = ()) = Map(f, Tuple{Vararg{Int}}[sizes...], out)
about(::Type{<:Map}) = About("Test"; group = "Tests", help = "Test.", source = "None")
inports(b::Map) = [Port("in$k"; size) for (k, size) in enumerate(b.sizes)]
outports(b::Map) = [Port("out"; size = b.out)]
function outputs!(y, b::Map, x, z, u, t)
    (y[1] .= b.f(map(v -> v isa Array{<:Any, 0} ? v[] : v, u)...); nothing)
end

"The value of a signal at the samples n = 0, 1, ... of a controller, without the end of the run."
function at_samples(r, name, frequency)
    column(k) = r.signals[name][k]
    return [column(searchsortedlast(r.t, Float64(n // Int(frequency))))
            for n in 0:(round(Int, r.t[end] * frequency) - 1)]
end
in_axes(i, angle) = conj(cis(angle)) * vector(i)
"The mean over the last `span` seconds."
function mean_of(r, name, span)
    k = findfirst(>=(r.t[end] - span), r.t):length(r.t)
    v, t = r[name][k], r.t[k]
    return sum((v[1:(end - 1)] + v[2:end]) / 2 .* diff(t)) / (t[end] - t[1])
end

"A bridge on average: half the supply times the wave, as far as the rails allow."
average(V) = Map(w -> V / 2 .* clamp.(w, -1, 1), (3,); out = (3,))
"The legs of a bridge with ideal valves."
function bridge(V)
    Map(g -> (V * (g[1] - 0.5), V * (g[3] - 0.5), V * (g[5] - 0.5)), (6,); out = (3,))
end

# ---------------------------------------------------------------- the current controller

"The current of a machine at rest after a step of the reference, against 1 - exp(-bandwidth k T)."
function step_at_rest()
    b = PermanentMagnetMachine()
    c = CurrentController(bandwidth = 1500.0)
    r = simulate(["m" => b, "c" => c, "v" => average(200.0)],
        ["m.current" => "c.current", "c.reference" => "v.in1", "v.out" => "m.voltage"], 0.004;
        inputs = ["c.current_reference" => t -> [-15.0, 20.0], "c.angle" => t -> 0.3,
            "c.speed" => t -> 0.0, "c.supply_voltage" => t -> 200.0, "m.angle" => t -> 0.3,
            "m.speed" => t -> 0.0])
    i = [in_axes(q, 1.2) for q in at_samples(r, "m.current", 10e3)]
    wanted = [(1 - exp(-0.15k)) * complex(-15, 20) for k in 0:(length(i) - 1)]
    return apart(i, wanted)
end

const REFERENCES = [(0.0, 10.0), (-10.0, 25.0), (0.0, 90.0), (0.0, 25.0), (5.0, -20.0)]
"""
The same at a high speed, with references that the voltage cannot reach in between. The machine
between two samples is solved exactly, and the controller is written down once more, in matrices.
Returns the difference, and for how many samples the voltage stays at its limit after the
reference has become possible again.
"""
function step_at_speed(delay; feedforward = true, priority = "none")
    b, f, V, speed = PermanentMagnetMachine(), 10e3, 110.0, 110.0
    T, w, R, limit = 1 / f, 4speed, b.resistance, 1.0
    c = CurrentController(; voltage_limit = limit, calculation_delay = delay, feedforward, priority)
    wanted(k) = REFERENCES[min(k ÷ 60 + 1, 5)]
    r = simulate(["m" => b, "c" => c, "v" => average(V)],
        ["m.current" => "c.current", "c.reference" => "v.in1", "v.out" => "m.voltage"], 299T;
        inputs = ["c.current_reference" => t -> collect(wanted(round(Int, t * f))),
            "c.angle" => t -> speed * t, "c.speed" => t -> speed, "c.supply_voltage" =>
                t -> V,
            "m.angle" => t -> speed * t, "m.speed" => t -> speed])
    # flux linkages d and q, the number 1, and the held voltage as the rotor sees it
    L = [b.inductance_d, b.inductance_q]
    A = [-R/L[1] w R*b.magnet_flux/L[1] 1 0
         -w -R/L[2] 0 0 1
         0 0 0 0 0
         0 0 0 0 w
         0 0 0 -w 0]
    step, turn = exp(A * T), [0 -1; 1 0]
    a = exp.(-R * T ./ L)
    gain = (1 - exp(-c.bandwidth * T)) * R ./ (1 .- a)
    flux, integral, waiting = [b.magnet_flux, 0.0], zeros(2), zeros(2)
    found = at_samples(r, "m.current", f)
    worst, held_up, size = 0.0, 0, 0.0
    for k in 0:298
        i = (flux - [b.magnet_flux, 0]) ./ L
        worst = max(worst, abs(in_axes(found[k + 1], w * k * T) - complex(i...)))
        size = max(size, abs(complex(i...)))
        coupling = feedforward ? w * turn * flux : zeros(2)
        v = gain .* (collect(wanted(k)) - i) + integral + coupling
        if hypot(v...) > limit * V / 2
            k >= 180 && k < 240 && (held_up += 1)
            v = priority == "q" ?
                [sign(v[1]) * sqrt((limit * V / 2)^2 - min(abs(v[2]), limit * V / 2)^2),
                clamp(v[2], -limit * V / 2, limit * V / 2)] :
                v * limit * V / 2 / hypot(v...)
        end
        integral = a .* integral + (1 .- a) .* (v - coupling)
        # as the rotor sees the voltage at the beginning of the period in which it acts
        early = w * T / 2
        v = [cos(early) -sin(early); sin(early) cos(early)] * v
        acts = delay ? waiting : v
        waiting = v
        flux = (step * [flux; 1; acts])[1:2]
    end
    return worst / size, held_up
end

# ---------------------------------------------------------------- the best currents

"The largest value of f between a and b, and where. A search that only compares values."
function highest(f, a, b; n = 20_000, fine = 1e-13)
    fine *= b - a
    while true
        x = range(a, b; length = n)
        k = argmax(f.(x))
        step = (b - a) / (n - 1)
        step < fine && return f(x[k]), x[k]
        a, b = max(a, x[k] - 2step), min(b, x[k] + 2step)
        n = 60
    end
end
"""
Errors of the plan for a machine at one point: of the torque where it is limited, else of the
length of the current, and how far a limit is exceeded.
"""
function against_search(found, torque, reach; flux, L_d, L_q, k, most, most_d = Inf)
    size(d, q) = hypot(flux + L_d * d, L_q * q)
    strength(d) = k * (flux + (L_d - L_q) * d)
    function top(d)
        room, ring = reach^2 - (flux + L_d * d)^2, most^2 - d^2
        room >= 0 && ring >= 0 || return -Inf
        return strength(d) * min(sqrt(ring), sqrt(room) / L_q)
    end
    largest, _ = highest(top, -most, min(most, most_d))
    d, q, T = found
    over = max(hypot(d, q) / most, isfinite(reach) ? size(d, q) / reach : 0.0, 1.0) - 1
    kept = abs(strength(d) * q - T) / max(largest, 1e-9)
    abs(torque) >= largest && return max(abs(abs(T) / largest - 1), over, kept)
    function saving(d)
        c = strength(d)
        across = torque == 0 ? 0.0 : torque / c
        (torque == 0 || c > 0) && size(d, across) <= reach && hypot(d, across) <= most ||
            return -Inf
        return -hypot(d, across)
    end
    least, _ = highest(saving, -most, min(most, most_d))
    return max(abs(hypot(d, q) + least) / most, over, kept, abs(T - torque) / largest)
end
function best_currents()
    worst, points = 0.0, 0
    for (flux, L_d, L_q, most) in ((0.1, 0.5e-3, 1e-3, 50.0), (0.1, 0.5e-3, 1e-3, 300.0),
        (0.1, 0.8e-3, 0.8e-3, 90.0), (0.1, 0.8e-3, 0.8e-3, 200.0), (
        0.05, 1.2e-3, 0.7e-3, 120.0),
        (0.0, 0.1, 0.02, 20.0), (0.0, 0.02, 0.1, 20.0))
        c = CurrentReference(; magnet_flux = flux, inductance_d = L_d, inductance_q = L_q,
            current_limit = most, resistance = 0.01)
        for speed in (0.0, 60.0, 150.0, 400.0, 1500.0), part in (-1.2, -0.6, 0.0, 0.3, 0.9)

            V, torque = 200.0, part * 6 * (flux + abs(L_d - L_q) * most / 2) * most / 1.3
            y = (zeros(2), fill(0.0))
            outputs!(y, c, Float64[], Float64[], (fill(torque), fill(speed), fill(V)), 0.0)
            reach = (0.95 * V / 2 - 0.01 * most) / (4speed)
            # beyond this speed the magnets alone need more voltage than there is
            flux - L_d * most > reach && continue
            worst = max(worst, against_search(
                (y[1]..., y[2][]), torque, reach; flux, L_d, L_q,
                k = 6.0, most))
            points += 1
        end
    end
    # an induction machine, whose flux may not exceed its rated one
    for speed in (0.0, 300.0, 500.0, 1200.0), part in (0.1, 0.5, 0.95, 1.2)

        b = InductionControl(flux_choice = "least current", current_limit = 25.0)
        p, reach = PHYSICS.currentplan(b), 300.0 / speed
        L_d, L_q, most_d = p.L_d, p.L_q, b.rated_flux / b.magnetising_inductance
        torque = part * 3 * (L_d - L_q) * most_d * 24.0
        worst = max(worst,
            against_search(PHYSICS.plan(p, torque, reach), torque, reach;
                flux = 0.0, L_d, L_q, k = 3.0, most = 25.0, most_d))
        points += 1
    end
    return worst, points
end

# ---------------------------------------------------------------- the speed controller

function speed_loop()
    J, B, f, kp, Ti, most = 0.05, 0.02, 1000.0, 3.0, 0.05, 20.0
    wanted(t) = t < 0.6 ? 80.0 : -20.0
    load(t) = t < 0.3 ? 0.0 : 8.0
    r = simulate(
        ["s" => Shaft(inertia = J, viscous_friction = B),
            "c" => SpeedController(
                proportional_gain = kp, integral_time = Ti, torque_limit = most,
                sampling_frequency = f)],
        ["s.speed" => "c.speed", "c.torque_reference" => "s.torque"], 1.0;
        inputs = ["c.speed_reference" => wanted, "s.load" => load], stops = [0.3, 0.6])
    speed, held, exact = 0.0, 0.0, Float64[]        # `held` is the torque less the proportional part
    for k in 0:999
        push!(exact, speed)
        t = k / f
        asked = kp * (wanted(t) - speed) + held
        torque = min(max(asked, -most), most)
        held += (kp * (wanted(t) - speed) - asked + torque) / (Ti * f)
        final = (torque - load(t)) / B
        speed = final + (speed - final) * exp(-B / J / f)
    end
    return apart(at_samples(r, "s.speed", f), exact)
end

# ---------------------------------------------------------------- drives

"""
A machine with its shaft, its controller and a speed controller, on a bridge with pulses or on its
average. It begins at the wanted speed. On average, others run beside the controller that are to say the
same.
"""
function drive(machine, control, V; pulses, speed, load, gain, torque_limit, inertia, stop,
        beside = [], wires = [], ports = ["angle", "speed"])
    pulses && (beside = wires = [])
    given = (common_mode = "space vector",)
    feeding = pulses ?
              [
        "mod" => BridgeModulator(; given..., frequency = 10e3), "legs" => bridge(V)] :
              ["mod" => ModulationWave(; given...), "legs" => average(V)]
    fed = ["$name.supply_voltage"
           for (name, b) in ["c" => control; beside]
           if any(p -> p.name == "supply_voltage", inports(b))]
    own = [["s.$p" => "m.$p" for p in ("angle", "speed")];
           ["s.$p" => "c.$p" for p in ports]]
    return simulate(
        ["m" => machine, "c" => control, "s" => Shaft(; inertia, initial_speed = speed),
            "n" =>
                SpeedController(; proportional_gain = gain, integral_time = 0.02, torque_limit),
            feeding..., beside...],
        [own; "s.speed" => "n.speed"; "n.torque_reference" => "c.torque_reference";
         "m.current" => "c.current"; "m.torque" => "s.torque";
         "c.reference" => "mod.reference";
         (pulses ? "mod.gates" : "mod.wave") => "legs.in1"; "legs.out" => "m.voltage";
         wires], stop;
        edges = true, reltol = 1e-7, abstol = 1e-9,
        inputs = ["n.speed_reference" => t -> speed, "s.load" => t -> load,
            [q => t -> V for q in fed]...])
end
"Synchronous drive below and beyond the speed at which the voltage runs out."
function synchronous_drive(V, speed, pulses)
    data = (
        resistance = 0.05, inductance_d = 0.5e-3, inductance_q = 1e-3, magnet_flux = 0.1,
        pole_pairs = 4)
    limits = (voltage_limit = 1.15, sampling_frequency = 10e3)
    r = drive(PermanentMagnetMachine(; data...),
        SynchronousControl(; data..., limits..., bandwidth = 1500.0), V; pulses, speed,
        load = 5.0, gain = 0.6, torque_limit = 25.0, inertia = 0.01, stop = 0.06,
        beside = ["ref" => CurrentReference(; data..., limits...),
            "cur" => CurrentController(; data..., limits..., bandwidth = 1500.0),
            "est" => TorqueEstimator()],
        wires = ["n.torque_reference" => "ref.torque_reference", "s.speed" => "ref.speed",
            "ref.current_reference" => "cur.current_reference", "m.current" => "cur.current",
            "s.angle" => "cur.angle", "s.speed" => "cur.speed", "m.current" => "est.current",
            "s.angle" => "est.angle"])
    span = 5 * 2pi / (4speed)
    found = (torque = mean_of(r, "m.torque", span), speed = mean_of(r, "s.speed", span))
    pulses && return found
    return (; found..., wired = apart(r["c.reference"], r["cur.reference"]),
        estimate = apart(r["est.torque"], r["m.torque"]), d = r["c.current_reference"][1, end])
end
function induction_drive(V, speed, pulses, flux_choice; stop = 0.06)
    data = (rotor_resistance = 0.8, rotor_leakage_inductance = 5e-3,
        magnetising_inductance = 0.15, pole_pairs = 2)
    b = InductionControl(; data..., flux_choice, bandwidth = 1500.0, voltage_limit = 1.15,
        flux_gain = 9.0)
    ratio = 0.15 / 0.155
    r = drive(InductionMachine(; data...), b, V; pulses, speed, load = 10.0, gain = 1.0,
        torque_limit = 20.0, inertia = 0.02, stop, ports = ["speed"],
        beside = ["obs" => RotorFluxObserver(; data...),
            "seen" => Map(v -> ratio * v, ()),
            "cur" =>
                CurrentController(; resistance = 1.0, flux_input = true, pole_pairs = 1,
                    inductance_d = PHYSICS.seen_leakage(b), inductance_q = PHYSICS.seen_leakage(b),
                    bandwidth = 1500.0, voltage_limit = 1.15),
            "real" => Map(v -> hypot(v...), (2,))],
        wires = ["m.current" => "obs.current",
            "s.speed" => "obs.speed", "obs.flux" => "seen.in1",
            "seen.out" => "cur.flux", "obs.angle" => "cur.angle", "obs.field_speed" => "cur.speed",
            "c.current_reference" => "cur.current_reference", "m.current" => "cur.current",
            "m.rotor_flux" => "real.in1"])
    span = 0.03
    found = (torque = mean_of(r, "m.torque", span), speed = mean_of(r, "s.speed", span))
    pulses && return found
    return (; found..., asked = mean_of(r, "n.torque_reference", span),
        flux = mean_of(r, "c.flux", span), real = mean_of(r, "real.out", span),
        wired = apart(r["c.reference"], r["cur.reference"]))
end

"The observer beside a machine that is switched to the mains: largest error of the flux vector."
function observer_error(frequency)
    r = simulate(
        ["m" => InductionMachine(), "s" => Shaft(inertia = 0.02),
            "v" => Supply(mains(325.0)),
            "o" => RotorFluxObserver(sampling_frequency = frequency)],
        ["v.voltage" => "m.voltage", "s.angle" => "m.angle", "s.angle" => "v.angle",
            "s.speed" => "m.speed", "s.speed" => "o.speed", "m.current" => "o.current",
            "m.torque" => "s.torque"], 0.1; inputs = ["s.load" => t -> 5.0])
    seen = at_samples(r, "o.flux", frequency) .* cis.(at_samples(r, "o.angle", frequency))
    real_ = [complex(q...) for q in at_samples(r, "m.rotor_flux", frequency)]
    torque = apart(at_samples(r, "o.torque", frequency), at_samples(r, "m.torque", frequency))
    return apart(seen, real_), torque
end

"Voltage and frequency control: the voltages against a formula, and the speed against the equivalent circuit."
function scalar()
    b, V, load = InductionMachine(), 650.0, 12.0
    c = ScalarControl(ramp = 200.0, boost_voltage = 15.0)
    speed = 2pi * 40 / 2                                  # 40 Hz
    r = simulate(
        ["m" => b, "c" => c, "v" => average(V),
            "s" => Shaft(inertia = 0.02, viscous_friction = 0.0)],
        ["c.reference" => "v.in1", "v.out" => "m.voltage", "s.angle" => "m.angle",
            "s.speed" => "m.speed", "m.torque" => "s.torque"], 1.2; reltol = 1e-8,
        inputs = ["c.speed_reference" => t -> speed, "c.supply_voltage" => t -> V,
            "s.load" => t -> load])
    T, angle, worst = 1e-4, 0.0, 0.0
    for (k, m) in enumerate(at_samples(r, "c.reference", 10e3))
        f = min(200k * T, 40.0)
        size = (15 + 310f / 50) / (V / 2)
        worst = max(worst, abs(vector(m) - size * cis(angle + pi * f * T)))
        angle += 2pi * f * T
    end
    w, U = 2pi * 40, 15 + 310 * 40 / 50
    function torque(slip)
        Zr, Zm = b.rotor_resistance / slip + im * w * b.rotor_leakage_inductance,
        im * w * b.magnetising_inductance
        I = U / (b.resistance + im * w * b.leakage_inductance + Zm * Zr / (Zm + Zr))
        return 3 / w * abs2(I * Zm / (Zm + Zr)) * b.rotor_resistance / slip
    end
    low, high = 1e-6, 0.05
    for _ in 1:60
        middle = (low + high) / 2
        torque(middle) < load ? (low = middle) : (high = middle)
    end
    return worst, abs(mean_of(r, "s.speed", 0.05) / (speed * (1 - low)) - 1)
end

# ---------------------------------------------------------------- valves

"How often the valves that are on do not belong to the phases with the flat tops."
function wrong_steps()
    b, c, wrong = BrushlessMachine(), SixStepCommutation(), 0
    for k in 0:719, side in (1.0, -1.0)

        angle = (k + 0.5) * 2pi / 720 / 4 - 3.0
        i = PHYSICS.voltage_per_speed(b, angle)
        e = collect(unclarke(i...)) ./ b.voltage_constant * side
        x, g = [-1.0], (zeros(6),)
        u = (fill(angle), fill(side), fill(1.0))
        ElectricalBlocks.event!(x, c, 1, true, [0.0], u, 1.0)
        outputs!(g, c, x, [0.0], u, 1.0)
        for p in 1:3
            on = g[1][2p - 1] - g[1][2p]
            wrong += on != 0 ? abs(e[p] - on) > 1e-12 : abs(e[p]) > 1 - 1e-6
        end
    end
    return wrong
end
"""
The blocks and wires of a brushless machine at a bridge of ideal valves and diodes, all as a
circuit: each phase is a resistor, a coil and the induced voltage. "s" is the shaft, "c" the
commutation, "pwm" the modulator, and "i" has the three currents.
"""
function brushless_circuit(b, shaft, commutation)
    c = Circuit()
    place!(c, "supply", VoltageSource())
    ground!(c, "supply.n")
    for k in 1:3
        place!(c, "up$k", IdealSwitch())
        place!(c, "low$k", IdealSwitch())
        place!(c, "dup$k", IdealDiode())
        place!(c, "dlow$k", IdealDiode())
        place!(c, "r$k", Resistor(b.resistance))
        place!(c, "l$k", Inductor(b.inductance))
        place!(c, "e$k", VoltageSource())
        join!(c, "supply.p", "up$k.a", "dup$k.cathode")
        join!(c, "up$k.b", "low$k.a", "dup$k.anode", "dlow$k.cathode", "r$k.p")
        ground!(c, "low$k.b", "dlow$k.anode")
        join!(c, "r$k.n", "l$k.a")
        join!(c, "l$k.b", "e$k.p")
    end
    join!(c, "e1.n", "e2.n", "e3.n")
    phase(q) = unclarke(PHYSICS.voltage_per_speed(b, q)...)
    blocks = Pair{String, Any}[
        "p" => CircuitBlock(c; outputs = ["l$k.current" for k in 1:3]), "s" => shaft,
        "c" => commutation, "pwm" => PulseWidthModulator(frequency = 10e3),
        "i" => Map((i1, i2, i3) -> (i1, i2, i3), (), (), (); out = (3,)),
        "t" => Map((q, i) -> sum(phase(q) .* (i[1], i[2], i[3])), (), (3,)),
        ["g$k" => Map(g -> g[k], (6,)) for k in 1:6]...,
        ["k$k" => Map((q, w) -> w * phase(q)[k], (), ()) for k in 1:3]...]
    wires = ["s.angle" => "c.angle", "pwm.gate" => "c.pulse", "t.out" => "s.torque",
        "s.angle" => "t.in1", "i.out" => "t.in2"]
    for k in 1:3
        append!(wires,
            ["p.l$(k)_current" => "i.in$k",
                "s.angle" => "k$k.in1", "s.speed" => "k$k.in2",
                "k$k.out" => "p.e$(k)_voltage", "g$(2k - 1).out" => "p.up$(k)_gate",
                "g$(2k).out" => "p.low$(k)_gate"])
    end
    append!(wires, ["c.gates" => "g$k.in1" for k in 1:6])
    return blocks, wires
end
"The mean speed at a constant duty cycle."
function six_step_drive(duty, V, load)
    blocks, wires = brushless_circuit(BrushlessMachine(inductance = 0.1e-3),
        Shaft(inertia = 2e-4, viscous_friction = 0.0, initial_speed = 5V * duty),
        SixStepCommutation())
    r = simulate(blocks, wires, 0.05; edges = true, reltol = 1e-6, abstol = 1e-8,
        inputs = [
            "p.supply_voltage" => t -> V, "s.load" => t -> load, "c.drive" => t -> 1.0,
            "pwm.duty" => t -> duty])
    return mean_of(r, "s.speed", 0.01)
end

"Switching instants of three coils with a neutral, against logarithms."
function hysteresis()
    E, R, L = 50.0, 2.0, 5e-3
    b = PermanentMagnetMachine(resistance = R, inductance_d = L, inductance_q = L,
        zero_inductance = L, magnet_flux = 0.0, connection = "star with neutral")
    wanted, band, stop = [10.0, -4.0, 0.0], 1.5, 0.02
    r = simulate(["m" => b, "c" => HysteresisControl(band = band), "v" => bridge(2E)],
        ["m.current" => "c.current", "c.gates" => "v.in1", "v.out" => "m.voltage"], stop;
        inputs = ["c.current_reference" => t -> wanted, "m.angle" => t -> 0.0,
            "m.speed" => t -> 0.0])
    worst, count_ = 0.0, 0
    for k in 1:3
        g = r["c.gates"][2k - 1, :]
        found = [r.t[n] for n in 2:length(g) if g[n] != g[n - 1]]
        # from zero, first with the lower valve, which a current far below its reference ends at once
        i, up, t, exact = 0.0, wanted[k] > band, 0.0, up_at_once(wanted[k], band)
        while true
            goal = up ? E / R : -E / R
            edge = wanted[k] + (up ? band : -band)
            t += L / R * log((goal - i) / (goal - edge))
            t < stop || break
            push!(exact, t)
            i, up = edge, !up
        end
        length(found) == length(exact) || return Inf, 0
        worst = max(worst, maximum(abs, found - exact))
        count_ += length(exact)
    end
    return worst, count_
end
up_at_once(wanted, band) = wanted > band ? [0.0] : Float64[]

# ---------------------------------------------------------------- the tests

const CONTROL = at_start(
    rest = step_at_rest, plain = () -> step_at_speed(false), late = () -> step_at_speed(true),
    bare = () -> step_at_speed(false; feedforward = false, priority = "q"), best = best_currents,
    speed = speed_loop,
    pm1 = () -> synchronous_drive(400.0, 150.0, true),
    pm2 = () -> synchronous_drive(400.0, 150.0, false),
    pm3 = () -> synchronous_drive(120.0, 200.0, true),
    pm4 = () -> synchronous_drive(120.0, 200.0, false),
    im1 = () -> induction_drive(650.0, 100.0, true, "constant"),
    im2 = () -> induction_drive(650.0, 100.0, false, "constant"),
    im3 = () -> induction_drive(400.0, 150.0, true, "least current"),
    im4 = () -> induction_drive(400.0, 150.0, false, "least current"),
    im5 = () -> induction_drive(650.0, 100.0, false, "constant"; stop = 0.4),
    im6 = () -> induction_drive(400.0, 150.0, false, "least current"; stop = 0.4),
    coarse = () -> observer_error(10e3), fine = () -> observer_error(20e3), scalar = scalar,
    six1 = () -> six_step_drive(1.0, 24.0, 0.5),
    six2 = () -> six_step_drive(0.6, 24.0, 0.5), band = hysteresis)
result(name) = fetch(CONTROL[name])

@testset "current controller" begin
    record("MD09", "current after a step at rest, against 1 - exp(-bandwidth k T)", result(:rest), 1e-9)
    record("MD10", "currents at high speed against the exact sampled model", result(:plain)[1], 1e-8)
    record("MD10", "  with one period to calculate", result(:late)[1], 1e-8)
    record("MD10", "  without feedforward, with priority for q", result(:bare)[1], 1e-8)
    record("MD10", "  samples at the limit after the reference is possible again",
        result(:plain)[2] + result(:late)[2], 0)
    # the limiter as a block, against the geometry
    for (priority, wanted) in (("none", (30.0, 40.0)), ("d", (50.0, 0.0)), (
        "q", (0.0, 50.0)))
        y = (zeros(2), fill(0.0))
        outputs!(y, VoltageLimiter(; priority), Float64[],
            Float64[], ([60.0, 80.0], fill(100.0)), 0.0)
        @test y[1] ≈ collect(wanted) && y[2][] == 1
        outputs!(y, VoltageLimiter(; priority), Float64[],
            Float64[], ([-6.0, 8.0], fill(100.0)), 0.0)
        @test y[1] == [-6.0, 8.0] && y[2][] == 0
    end
end
@testset "current references" begin
    worst, points = result(:best)
    record("MD11", "best currents at $points points against a search", worst, 1e-9)
    @test points > 150
end
@testset "speed controller" begin
    record("MD12", "speed, load step and limit against the exact recursion", result(:speed), 1e-8)
end
@testset "drives with pulses and on average" begin
    for (what, a, b) in (("synchronous drive", :pm1, :pm2),
        ("synchronous drive with a weakened field", :pm3, :pm4),
        ("induction drive", :im1, :im2),
        ("induction drive with least current and a weakened field", :im3, :im4))
        p, q = result(a), result(b)
        id = startswith(what, "sync") ? "MD13" : "MD15"
        record(
            id, "$what: mean torque, pulses against average", abs(p.torque / q.torque -
                                                                  1), 1e-3)
        record(id, "  mean speed", abs(p.speed / q.speed - 1), 1e-3)
        record(id, "  the same made of single blocks", q.wired, 1e-12)
        if id == "MD13"
            record(id, "  torque estimator against the machine", q.estimate, 1e-12)
        else
            steady = result(a == :im1 ? :im5 : :im6)
            record(id, "  flux that the observer finds", abs(steady.flux / steady.real - 1), 1e-3)
            record(id, "  torque that is asked for", abs(steady.asked / steady.torque - 1), 1e-3)
        end
    end
    # the second pair would need more voltage than there is without weakening the field
    @test result(:pm4).d < result(:pm2).d - 5 && result(:im6).real < 0.8 * result(:im5).real
end
@testset "rotor flux observer" begin
    coarse, fine = result(:coarse), result(:fine)
    record("MD14", "rotor flux and torque at the start on the mains, 10 kHz", maximum(coarse), 1e-3)
    record("MD14", "  what is left of the error at 20 kHz", fine[1] / coarse[1], 0.3)
end
@testset "voltage and frequency control" begin
    record("MD16", "voltages during and after the ramp, against a formula", result(:scalar)[1], 1e-9)
    record("MD16", "  speed under load against the equivalent circuit", result(:scalar)[2], 1e-3)
end
@testset "six steps" begin
    record("MD17", "wrong valves in 1440 positions", wrong_steps(), 0)
    for (duty, speed) in zip((1.0, 0.6), (result(:six1), result(:six2)))
        # the supply feeds two resistances and two induced voltages; the torque gives the current
        current = 0.5 / (2 * 0.05)
        wanted = (24duty - 2 * 0.2 * current) / (2 * 0.05)
        record(
            "MD17", "  speed with a duty cycle of $duty, without commutation", abs(speed /
                                                                                   wanted -
                                                                                   1), 5e-2)
    end
end
@testset "hysteresis" begin
    worst, number = result(:band)
    record("MD18", "$number switching instants against logarithms, in seconds", worst, 1e-9)
    @test number > 50
end
@testset "settings of the controllers" begin
    @test_throws "no torque" CurrentReference(magnet_flux = 0.0, inductance_q = 0.5e-3)
    @test_throws "no torque" SynchronousControl(magnet_flux = 0.0, inductance_q = 0.5e-3)
    @test_throws "boost voltage" ScalarControl(boost_voltage = 400.0)
    @test ElectricalBlocks.sample_time(CurrentController(sampling_frequency = 30e3)) ==
          1 // 30000
end
