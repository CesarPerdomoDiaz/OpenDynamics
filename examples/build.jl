# Regenerates every example and lab file, checks it and runs it once.
#   julia --project=editor/server examples/build.jl
# The files are ordinary models: this script only spares drawing them by hand after a format change.
using OpenDynamics
const HERE = @__DIR__
function prof(t, v; kw...)
    Dict{String, Any}("t" => collect(Float64, t), "v" => collect(Float64, v),
        (String(k) => x for (k, x) in kw)...)
end
wire!(m, ps...) = foreach(p -> connect!(m, p), ps)
function note!(m, id, text, x, y; w = 320)
    (add_block!(m, id, "core.note"; name = "Note", text, at = (x, y));
        m.layout[id]["w"] = w)
end
wide!(m, id, w) = (m.layout[id]["w"] = w)
show!(m, id, probes...) = (m.layout[id]["shown"] = collect(probes))
flip!(m, id) = (m.layout[id]["flip"] = true)
"State what the example must do. `put` refuses to write it if it does not."
function demand!(m, cs...; kw...)
    (m.extra["checks"] = Dict{String, Any}(
        "checks" => [Dict{String, Any}(String(k) => v for (k, v) in pairs(c)) for c in cs],
        (String(k) => v for (k, v) in kw)...))
end
const DONE = String[]
function put(rel, m; run = true, want = :success)
    file = joinpath(HERE, split(rel, '/')...) * ".od.json"
    mkpath(dirname(file))
    m.id = replace(basename(rel), r"[^A-Za-z0-9]+" => "-")
    bad = filter(d -> d.severity !== :info, check(m))
    run && !isempty(bad) && error("$rel: $(join(bad, "; "))")
    if run
        r = simulate(m)
        r.status === want || error("$rel: $(r.status) $(r.message)")
        println(rpad(rel, 44), r.status, "  ", length(r.t),
            " samples  residual ", get(r.ledger, "relativeResidual", "–"))
        if haskey(m.extra, "checks")
            v = verify(m, m.extra["checks"])
            v["status"] == "passed" ||
                error("$rel does not do what it states: $(join((c["message"] for c in v["checks"] if c["status"] != "passed"), " ")) $(join((p["message"] for p in v["problems"]), " "))")
            println(" "^44, v["summary"])
        end
    else
        println(rpad(rel, 44), "left unfinished on purpose")
    end
    savemodel(file, m)
    rm(file * ".bak"; force = true)
    push!(DONE, rel)
    return m
end

# ---------------------------------------------------------------- Lab 1: a first feedback loop
function loop(name, desc; K = 2.0, feedback = true, scope = true)
    m = Model(name)
    m.description = desc
    add_block!(m, "ref", "control.step"; name = "Reference", at = (0, 70))
    add_block!(m, "err", "control.sum"; name = "Error", signs = "+-", at = (170, 80))
    add_block!(m, "gain", "control.gain"; name = "Controller", K, at = (280, 70))
    add_block!(m, "plant", "control.first_order"; name = "Plant", at = (430, 70))
    scope && add_block!(m, "scope", "control.scope"; name = "Scope", at = (640, 70))
    wire!(m, "ref.y" => "err.u1", "err.y" => "gain.u", "gain.y" => "plant.u")
    feedback && connect!(m, "plant.y" => "err.u2")
    scope && connect!(m, "plant.y" => "scope.u1")
    experiment!(m; tStop = 5, outputInterval = 0.01)
    return m
end
put("labs/lab1-starter",
    let m = loop("Lab 1 starter",
            "Close the loop: connect the plant output to the negative input of Error, then run.";
            feedback = false)
        note!(m,
            "todo",
            "1. Predict the final value for K = 2.\n2. Connect Plant to the − input of Error.\n3. Run, tick Keep, set K = 4, run again.",
            0,
            200)
        m
    end;
    run = false)
put("labs/lab1-solution",
    let m = loop("Lab 1 solution: proportional control",
            "A proportional controller around a first-order plant. The exact response is K/(1+K)·(1 − exp(−(1+K)t)), so an error of 1/(1+K) always remains.")
        demand!(m,
            (id = "end", kind = "final", signal = "plant.y",
                target = 0.6667, tolerance = 0.005),
            (id = "settle", kind = "settling", signal = "plant.y",
                target = 0.6667, tolerance = 0.0133, limit = 1.4),
            (id = "stable", kind = "stable"))
        m
    end)
put("labs/lab1-pi",
    let m = Model("Lab 1 solution: PI with a limited actuator")
        m.description = "Integral action removes the steady error. The actuator limit slows the rise; anti-windup prevents the overshoot that the limit would otherwise cause."
        add_block!(m, "ref", "control.step"; name = "Reference", at = (0, 50))
        for (k, aw, y0) in (("a", "conditional", 40), ("b", "none", 190))
            nm = k == "a" ? "with anti-windup" : "without"
            add_block!(m, "pi$k", "control.pid"; name = "PI $nm", Kp = 2.0, Ki = 6.0,
                Kd = 0.0, lower = -1.2, upper = 1.2, antiwindup = aw, at = (190, y0))
            add_block!(m, "plant$k", "control.first_order";
                name = "Plant " * uppercase(k), at = (380, y0 + 10))
            wire!(m, "ref.y" => "pi$k.r", "pi$k.u" => "plant$k.u", "plant$k.y" => "pi$k.y")
        end
        add_block!(m, "out", "control.scope"; name = "Outputs", n = 2, at = (610, 60))
        add_block!(m, "act", "control.scope"; name = "Actuator", n = 2, at = (610, 220))
        wire!(m, "planta.y" => "out.u1", "plantb.y" => "out.u2",
            "pia.u" => "act.u1", "pib.u" => "act.u2")
        experiment!(m; tStop = 8, outputInterval = 0.01)
        m
    end)

# ---------------------------------------------------------------- Control examples
put("control/sampled-loop",
    let m = Model("Sampled controller")
        m.description = "A continuous integrator controlled through a 0.1 s sample and hold. Between samples the controller output is constant; at the samples x[k] = 1 − 0.9ᵏ."
        add_block!(
            m, "one", "control.constant"; name = "Reference", value = 1, at = (0, 70))
        add_block!(m, "err", "control.sum"; name = "Error", at = (170, 80))
        add_block!(
            m, "hold", "control.zoh"; name = "Sample and hold", Ts = 0.1, at = (280, 70))
        add_block!(m, "int", "control.integrator"; name = "Integrator", at = (430, 70))
        add_block!(m, "scope", "control.scope"; name = "Scope", n = 2, at = (640, 70))
        wire!(m, "one.y" => "err.u1", "err.y" => "hold.u", "hold.y" => "int.u",
            "int.y" => "err.u2", "int.y" => "scope.u1", "hold.y" => "scope.u2")
        experiment!(m; tStop = 5, outputInterval = 0.01)
        m
    end)
put("control/motor-speed",
    let m = Model("Motor speed control")
        m.description = "A sampled PI controller with a 24 V limit drives a DC motor. A load torque arrives at 6 s. Try Ki = 0, or a longer sample time."
        add_block!(m, "ref", "control.step"; name = "Speed reference",
            final = 60.0, time = 0.5, unit = "rad/s", at = (0, 40))
        add_block!(m, "pi", "control.discrete_pid"; name = "Speed controller",
            Kp = 0.3, Ki = 0.8, Kd = 0.0, Ts = 0.01, lower = -24.0,
            upper = 24.0, antiwindup = "conditional", at = (170, 40))
        add_block!(m, "load", "control.step"; name = "Load torque",
            time = 6.0, final = 0.05, unit = "N·m", at = (340, 180))
        add_block!(m, "motor", "control.dc_motor"; name = "Motor", at = (520, 50))
        add_block!(m, "speed", "control.scope"; name = "Speed", n = 2, at = (760, 20))
        add_block!(m, "elec", "control.scope"; name = "Current", at = (760, 130))
        wire!(m, "ref.y" => "pi.r", "pi.u" => "motor.v", "load.y" => "motor.tau",
            "motor.w" => "pi.y", "motor.w" => "speed.u1",
            "ref.y" => "speed.u2", "motor.i" => "elec.u1")
        experiment!(m; tStop = 10, outputInterval = 0.01)
        demand!(m,
            (id = "settle", kind = "settling", signal = "motor.w",
                target = 60, tolerance = 1.2, from = 0.5, to = 5.9, limit = 3),
            (id = "dip", kind = "minimum", signal = "motor.w", limit = 58, from = 6),
            (id = "end", kind = "final", signal = "motor.w", target = 60, tolerance = 0.3),
            (id = "current", kind = "maximum", signal = "motor.i", limit = 12),
            (id = "voltage", kind = "magnitude", signal = "pi.u", limit = 24),
            (id = "stable", kind = "stable"))
        m
    end)
put("control/pendulum",
    let m = Model("Balancing a pendulum")
        m.description = "State feedback designed by LQR on the linearised pendulum. The motor can give 0.4 N·m at most. Set the initial angle to 0.6 rad: gravity then needs 0.55 N·m, and no gain can save it. The linear design says nothing about that limit."
        A = [0.0 1.0; 9.81/0.5 -0.01/(0.2*0.25)]
        B = [0.0; 1/(0.2*0.25);;]
        K = round.(lqr(A, B, [10.0 0; 0 1.0], fill(1.0, 1, 1)).K; digits = 4)
        add_block!(m, "fb", "control.state_feedback"; name = "LQR feedback",
            K, states = "angle, speed", at = (0, 60))
        add_block!(m, "lim", "control.saturation"; name = "Torque limit",
            lower = -0.4, upper = 0.4, at = (170, 60))
        add_block!(
            m, "pend", "control.pendulum"; name = "Pendulum", theta0 = 0.3, at = (330, 50))
        add_block!(m, "scope", "control.scope"; name = "Angle", at = (560, 20))
        add_block!(m, "torque", "control.scope"; name = "Torque", at = (560, 160))
        wire!(m, "fb.u" => "lim.u", "lim.y" => "pend.tau", "pend.x" => "fb.x",
            "pend.theta" => "scope.u1", "lim.y" => "torque.u1")
        experiment!(m; tStop = 4, outputInterval = 0.005)
        demand!(m,
            (id = "upright", kind = "final",
                signal = "pend.theta", target = 0, tolerance = 0.01),
            (id = "falls", kind = "magnitude", signal = "pend.theta", limit = 0.4),
            (id = "torque", kind = "magnitude", signal = "lim.y", limit = 0.4))
        m
    end)
put("control/cart-pole",
    let m = Model("Cart and pole")
        m.description = "The cart has to move under the falling pole and still come back to where it started. LQR state feedback with a 15 N limit. Try a shorter pole, or an initial angle of 0.6 rad."
        M, mp, l, g = 1.0, 0.1, 0.5, 9.81
        A = [0 1 0 0; 0 0 -mp*g/M 0; 0 0 0 1; 0 0 (M+mp)*g/(M*l) 0.0]
        B = [0; 1/M; 0; -1/(M*l);;]
        K = round.(lqr(A, B, [4.0 0 0 0; 0 1 0 0; 0 0 20 0; 0 0 0 1], fill(0.2, 1, 1)).K; digits = 3)
        add_block!(m, "fb", "control.state_feedback"; name = "LQR feedback",
            K, states = "position, speed, angle, angular speed")
        add_block!(m, "lim", "control.saturation";
            name = "Force limit", lower = -15.0, upper = 15.0)
        add_block!(m, "cart", "control.cart_pole"; name = "Cart and pole", theta0 = 0.25)
        add_block!(m, "angle", "control.scope"; name = "Angle")
        add_block!(m, "place", "control.scope"; name = "Position")
        wire!(m, "fb.u" => "lim.u", "lim.y" => "cart.F", "cart.state" => "fb.x",
            "cart.theta" => "angle.u1", "cart.x" => "place.u1")
        experiment!(m; tStop = 8, outputInterval = 0.01)
        demand!(m,
            (id = "upright", kind = "settling", signal = "cart.theta",
                target = 0, tolerance = 0.01, limit = 4),
            (id = "home", kind = "final", signal = "cart.x", target = 0, tolerance = 0.02),
            (id = "rail", kind = "magnitude", signal = "cart.x", limit = 1.0),
            (id = "force", kind = "magnitude", signal = "lim.y", limit = 15),
            (id = "stable", kind = "stable"),
            (id = "energy", kind = "energy_balance"))
        arrange!(m)
    end)
put("control/servo-drive",
    let m = Model("Servo drive with a PM machine")
        m.description = "Field-oriented control of a permanent-magnet synchronous machine. Two current controllers sample at 0.1 ms, the speed controller at 1 ms. The d current is held at zero, so all current makes torque. A load of 3 N·m arrives at 0.1 s."
        R, Ld, Lq, wc = 0.5, 4e-3, 6e-3, 2000.0            # current loops: 2000 rad/s, the controller zero cancels the winding
        # speed controller: found by `tune` as the fastest settling that keeps every check below
        add_block!(m, "ref", "control.step"; at = (0, 0), name = "Speed reference",
            time = 0.02, final = 80.0, unit = "rad/s")
        add_block!(m, "zero", "control.constant"; at = (360, 150),
            name = "No d current", value = 0.0, unit = "A")
        add_block!(m, "speed", "control.discrete_pid"; at = (150, 0),
            name = "Speed controller", Kp = 0.465, Ki = 43.6, b = 0.0,
            Kd = 0.0, Ts = (1, "ms"), lower = -15.0, upper = 15.0, unit = "A")
        add_block!(m, "rate", "control.rate_transition"; at = (360, 0),
            name = "1 ms to 0.1 ms", Ts = (0.1, "ms"))
        for (k, L, y) in (("d", Ld, 150), ("q", Lq, 0))
            add_block!(m, "i$k", "control.discrete_pid"; at = (510, y),
                name = "Current controller $k", Kp = round(L * wc; digits = 3),
                Ki = round(R * wc; digits = 1), Kd = 0.0,
                Ts = (0.1, "ms"), lower = -57.7, upper = 57.7, unit = "V")
            add_block!(m, "sum$k", "control.expression";
                at = (720, y - 10), name = "Decoupling $k", n = 3,
                expr = k == "d" ? "u1 - 4*u2*0.006*u3" : "u1 + 4*u2*(0.004*u3 + 0.12)")
            add_block!(m, "lim$k", "control.saturation"; at = (940, y),
                name = "Inverter limit $k", lower = -57.7, upper = 57.7)
        end
        add_block!(m, "machine", "control.pmsm"; at = (1120, 40), name = "Machine")
        add_block!(m, "load", "control.step"; at = (960, 250),
            name = "Load torque", time = 0.1, final = 3.0, unit = "N·m")
        add_block!(m, "s1", "control.scope"; at = (1390, 0), name = "Speed", n = 2)
        add_block!(m, "s2", "control.scope"; at = (1390, 130), name = "Currents", n = 2)
        wire!(m, "ref.y" => "speed.r", "machine.w" => "speed.y",
            "speed.u" => "rate.u", "rate.y" => "iq.r", "machine.iq" => "iq.y",
            "zero.y" => "id.r", "machine.id" => "id.y", "id.u" => "sumd.u1",
            "machine.w" => "sumd.u2", "machine.iq" => "sumd.u3",
            "iq.u" => "sumq.u1", "machine.w" => "sumq.u2", "machine.id" => "sumq.u3",
            "sumd.y" => "limd.u", "sumq.y" => "limq.u", "limd.y" => "machine.vd", "limq.y" => "machine.vq",
            "load.y" => "machine.tau", "machine.w" => "s1.u1",
            "ref.y" => "s1.u2", "machine.id" => "s2.u1", "machine.iq" => "s2.u2")
        experiment!(m; tStop = 0.2, outputInterval = 1e-4)
        demand!(m,
            (id = "settle", kind = "settling", signal = "machine.w", target = 80,
                tolerance = 1.6, from = 0.02, to = 0.099, limit = 0.06),
            (id = "dip", kind = "minimum", signal = "machine.w", limit = 70, from = 0.1),
            (id = "end", kind = "final", signal = "machine.w",
                target = 80, tolerance = 0.8),
            (id = "current", kind = "magnitude", signal = "machine.iq", limit = 16),
            (id = "field", kind = "magnitude", signal = "machine.id", limit = 0.5), (
                id = "voltage", kind = "magnitude", signal = "limq.y", limit = 57.7),
            (id = "stable", kind = "stable"), (id = "energy", kind = "energy_balance"))
        m
    end)
put("control/rc-circuit",
    let m = Model("RC circuit")
        m.description = "A physical network. Pins carry voltage and current together, unlike signal wires, so the source, resistor and capacitor equations are solved at once."
        add_block!(m, "step", "control.step"; name = "1 V step", unit = "V", at = (0, 0))
        add_block!(m, "gnd1", "electrical.ground"; name = "Ground", at = (130, 140))
        add_block!(m, "src", "electrical.voltage_source"; name = "Source", at = (190, 80))
        flip!(m, "src")
        add_block!(
            m, "r", "electrical.resistor"; name = "R", R = (1, "kΩ"), at = (330, 80))
        add_block!(
            m, "c", "electrical.capacitor"; name = "C", C = (1, "mF"), at = (480, 80))
        add_block!(m, "gnd2", "electrical.ground"; name = "Ground", at = (600, 140))
        add_block!(
            m, "vm", "electrical.voltmeter"; name = "Capacitor voltage", at = (480, 180))
        add_block!(m, "scope", "control.scope"; name = "Scope", at = (640, 220))
        flip!(m, "src")
        wire!(
            m, "step.y" => "src.u", "src.n" => "gnd1.p", "src.p" => "r.p", "r.n" => "c.p",
            "c.n" => "gnd2.p", "vm.p" => "c.p", "vm.n" => "c.n", "vm.v" => "scope.u1")
        experiment!(m; tStop = 6, outputInterval = 0.01)
        m
    end)

# ---------------------------------------------------------------- Lab 2 and the microgrid examples
const AWE = prof([0, 15, 45, 65, 85], [0, 6000, 0, -2000, 0]; period = 100.0)
function microgrid(name, desc; busw = 720, y = 140)
    m = Model(name)
    m.description = desc
    add_block!(m, "bus", "microgrid.bus"; name = "DC bus", at = (60, y))
    wide!(m, "bus", round(Int, busw * 11 / 180) * 20)
    return m
end
across(x) = round(Int, (80 + (x - 80) * 11 / 9) / 10) * 10          # columns, 220 units apart
function device!(m, id, type, x, y; kw...)
    add_block!(m, id, "microgrid." * type; at = (across(x), y), kw...)
    y < 100 && flip!(m, id)
    connect!(m, "$id.bus" => "bus.bus")
end
function scopeof!(m, id, name, x, y, sigs...)
    (add_block!(m, id, "control.scope"; name, n = length(sigs), at = (across(x), y));
        foreach(((k, s),) -> connect!(m, s => "$id.u$k"), enumerate(sigs)))
end

function lab2(name, desc; sc)
    m = microgrid(name, desc; busw = sc ? 720 : 560)
    device!(m, "load", "load", 80, 230; name = "Load step",
        profile = prof([0, 20, 40], [1000, 4500, 1000]))
    device!(m, "bat", "battery", 260, 230; name = "Battery")
    sc && device!(m, "sc", "supercapacitor", 440, 230; name = "Supercapacitor")
    device!(m, "ems", "ems", sc ? 620 : 440, 230;
        name = "Energy management", policy = sc ? "hybrid" : "rule")
    x = sc ? 860 : 700
    scopeof!(m, "volt", "Bus voltage", x, 110, "bus.v")
    scopeof!(m, "power", "Branch power", x, 340,
        (sc ? ("load.p", "bat.p", "sc.p") : ("load.p", "bat.p"))...)
    experiment!(m; tStop = 100, outputInterval = 0.02, reltol = 1e-7, abstol = 1e-9)
    demand!(m,
        (id = "bus", kind = "between", signal = "bus.v",
            lower = sc ? 399 : 395, upper = sc ? 401 : 405),
        (id = "battery", kind = "maximum", signal = "bat.i", limit = sc ? 21 : 26),
        (id = "served", kind = "energy", quantity = "unserved", limit = 0.001, unit = "Wh"),
        (id = "balance", kind = "energy_balance"))
    return m
end
put("labs/lab2-starter",
    lab2("Lab 2 starter: battery-only DC bus",
        "The battery alone carries a 3.5 kW load step. Add a supercapacitor branch and compare.";
        sc = false))
put("labs/lab2-solution",
    lab2("Lab 2 solution: hybrid storage",
        "The supercapacitor takes the fast part of the step and the battery follows slowly. Compare the final stored energies before calling it better.";
        sc = true))

function awe(name, desc; sc = true, V0 = 100.0, extra = nothing, ems...)
    m = microgrid(name, desc; busw = sc ? 900 : 720)
    device!(m, "wind", "generator", 80, 230; name = "Wind system", profile = AWE)
    device!(m,
        "load",
        "load",
        260,
        230;
        name = "Constant load",
        profile = extra === nothing ? prof([0], [1400]) :
                  prof([0, 148, 168], [1400, 1400 + extra, 1400]))
    device!(m, "bat", "battery", 440, 230; name = "Battery")
    sc && device!(m, "sc", "supercapacitor", 620, 230; name = "Supercapacitor", V0)
    device!(m, "ems", "ems", sc ? 800 : 620, 230; name = "Energy management", ems...)
    x = sc ? 1040 : 860
    scopeof!(m, "volt", "Bus voltage", x, 110, "bus.v")
    scopeof!(m, "power", "Branch power", x, 340,
        (sc ? ("wind.p", "bat.p", "sc.p") : ("wind.p", "bat.p"))...)
    experiment!(m; tStop = 1000, outputInterval = 0.1, reltol = 1e-7, abstol = 1e-9)
    return m
end
const SYN = " Synthetic profile: 30 s at +6 kW, 20 s at −2 kW in every 100 s cycle."
put("microgrid/awe-battery-only",
    awe("Wind cycle, battery only", "One battery absorbs a cyclic wind generator." * SYN;
        sc = false, policy = "rule"))
put("microgrid/awe-hybrid",
    awe("Wind cycle, hybrid storage",
        "Slow demand goes to the battery, the rest to the supercapacitor." * SYN;
        policy = "hybrid"))
put("microgrid/awe-predictive",
    awe("Wind cycle, predictive supervision",
        "A rolling plan every 5 s, forecasting that the last cycle repeats. It uses past measurements only." *
        SYN;
        policy = "predictive",
        step = 5.0,
        horizon = 20,
        forecast = "periodic",
        period = 100.0,
        peak = 0.05))
put("microgrid/awe-constrained",
    awe("Wind cycle, constrained",
        "The supercapacitor starts almost empty and 5 kW of extra load arrives at 148 s for 20 s, while the wind system is reeling in and consumes power itself. All demand is still served, with the supercapacitor near 78 A and the battery close to its 25 A limit. Delete the supercapacitor and set the policy to rule to see about 11 Wh go unserved." *
        SYN;
        V0 = 62.0,
        extra = 5000.0,
        policy = "hybrid"))
put("microgrid/one-day-dispatch",
    let m = microgrid("One day of energy dispatch",
            "A house with PV, a battery and a time-of-use tariff at 15-minute intervals. Switch the policy to rule: the cost falls from 1.13 to 0.96, but only because the day then ends with an empty battery instead of the 30 % it began with. The forecast is perfect, so the plan is a bound, not a promise.";
            busw = 900)
        h(v) = v .* 3600
        device!(m,
            "pv",
            "pv",
            80,
            230;
            name = "PV",
            profile = prof(h(6:0.5:18.5), [round(4000 * sin(pi * (k - 6) / 12.5)^2)
                                           for k in 6:0.5:18.5]))
        device!(m,
            "load",
            "load",
            260,
            230;
            name = "House",
            sheddable = 0.0,
            profile = prof(h([0, 6, 8, 12, 14, 18, 22]), [
                300, 1500, 500, 1200, 500, 2500, 600]))
        device!(m, "bat", "store", 440, 230; name = "Battery",
            energy = 8.0, soc0 = 0.3, Pmax = 3000.0)
        device!(m, "grid", "grid", 620, 230; name = "Grid",
            importmax = 4000.0, exportmax = 4000.0,
            price = prof(h([0, 7, 18, 22]), [0.12, 0.22, 0.38, 0.12]),
            feedin = prof([0], [0.05]))
        device!(m, "ems", "ems", 800, 230; name = "Energy management",
            policy = "predictive", step = 900.0, horizon = 96,
            forecast = "perfect", terminal = 1.0, terminalprice = 0.5)
        scopeof!(m, "power", "Power", 1040, 230, "pv.p", "load.p", "bat.p", "grid.p")
        scopeof!(m, "level", "Battery level", 1040, 390, "bat.soc")
        experiment!(m; mode = "dispatch", dispatchInterval = 900, tStop = 86400)
        m
    end)
put("microgrid/passing-cloud",
    let m = microgrid("A cloud passes",
            "Sunlight falls from 1000 to 250 W/m² within 5 s and returns. The array loses three quarters of its power while the load stays. The supercapacitor bridges the ramp and the battery follows. The module data are those of a real 200 W panel.";
            busw = 900)
        device!(m,
            "pv",
            "pv_array",
            80,
            230;
            name = "PV array",
            strings = 2,
            irradiance = prof([0, 30, 35, 70, 75], [1000, 1000, 250, 250, 1000];
                interp = "linear", unit = "W/m²"),
            ambient = prof([0], [22]; unit = "°C"))
        device!(m, "load", "load", 260, 230; name = "Load", profile = prof([0], [2500]))
        device!(m, "bat", "battery", 440, 230; name = "Battery")
        device!(m, "sc", "supercapacitor", 620, 230; name = "Supercapacitor")
        device!(m, "ems", "ems", 800, 230; name = "Energy management", policy = "hybrid")
        scopeof!(m, "volt", "Bus voltage", 1040, 110, "bus.v")
        scopeof!(m, "power", "Power", 1040, 340, "pv.p", "bat.p", "sc.p")
        experiment!(m; tStop = 120, outputInterval = 0.05, reltol = 1e-7, abstol = 1e-9)
        demand!(m,
            (id = "bus", kind = "between", signal = "bus.v", lower = 399, upper = 401),
            (id = "battery", kind = "magnitude", signal = "bat.i", limit = 20),
            (id = "served", kind = "energy",
                quantity = "unserved", limit = 0.001, unit = "Wh"),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("microgrid/island-day",
    let m = microgrid("A day on an island",
            "A PV array, a battery and a generator set supply a village load without a grid. The plan runs the generator only for what sun and battery cannot cover. Forecasts are perfect, so this is a bound.";
            busw = 900)
        h(v) = v .* 3600
        device!(m,
            "pv",
            "pv_array",
            80,
            230;
            name = "PV array",
            strings = 3,
            irradiance = prof(h(5:0.5:19.5),
                [round(max(0, 950 * sin(pi * (k - 5.5) / 13.5))^1.2 / 950^0.2) *
                 (5.5 < k < 19) for k in 5:0.5:19.5];
                unit = "W/m²"),
            ambient = prof(h([0, 6, 10, 14, 18, 22]), [17, 16, 21, 26, 23, 19]; unit = "°C"))
        device!(m, "load", "load", 260, 230; name = "Village", sheddable = 0.0,
            profile = prof(h([0, 6, 9, 17, 22]), [500, 1300, 900, 2300, 800]))
        device!(m, "bat", "store", 440, 230; name = "Battery",
            energy = 12.0, soc0 = 0.4, Pmax = 4000.0)
        device!(m, "gen", "genset", 620, 230; name = "Generator set")
        device!(m, "ems", "ems", 800, 230; name = "Energy management",
            policy = "predictive", step = 900.0, horizon = 96,
            forecast = "perfect", terminal = 1.0, terminalprice = 0.5)
        scopeof!(m, "power", "Power", 1040, 230, "pv.p", "load.p", "bat.p", "gen.p")
        scopeof!(m, "level", "Battery level", 1040, 390, "bat.soc")
        experiment!(m; mode = "dispatch", dispatchInterval = 900, tStop = 86400)
        demand!(m,
            (id = "served", kind = "energy",
                quantity = "unserved", limit = 0.001, unit = "kWh"),
            (id = "level", kind = "energy",
                quantity = "bat.stored", lower = -0.01, unit = "kWh"),
            (id = "generator", kind = "maximum", signal = "gen.p", limit = 3000),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("microgrid/branch-taken-apart",
    let m = microgrid("A storage branch taken apart",
            "The Battery block on the left and the converter with its cell on the right contain the same equations. Open the subsystem to see inside.";
            busw = 720)
        device!(m, "load", "load", 80, 230; name = "Load",
            profile = prof([0, 5], [1000, 3000]))
        device!(m, "bat", "battery", 260, 230; name = "Battery")
        add_block!(m, "branch", "core.subsystem";
            name = "Battery branch", at = (across(440), 220))
        add_block!(m, "branch/dc", "core.inport"; name = "DC",
            kind = "power", label = "DC", at = (0, 60))
        add_block!(
            m, "branch/conv", "microgrid.converter"; name = "Converter", at = (160, 100))
        add_block!(
            m, "branch/cell", "microgrid.battery_cell"; name = "Cell", at = (400, 110))
        wire!(m, "branch/dc.t" => "branch/conv.bus",
            "branch/conv.i" => "branch/cell.i", "branch/cell.v" => "branch/conv.v",
            "branch/cell.status" => "branch/conv.status", "branch.dc" => "bus.bus")
        device!(m, "ems", "ems", 640, 230; name = "Energy management", policy = "rule")
        scopeof!(m, "volt", "Bus voltage", 860, 110, "bus.v")
        experiment!(m; tStop = 20, outputInterval = 0.01)
        m
    end)
put("microgrid/reversible-drive",
    let m = microgrid("Reversible drive",
            "The shaft torque reverses at 3 s: the machine changes from motor to generator and the current in the bus changes sign. A battery holds the bus.";
            busw = 560)
        device!(m, "drive", "drive", 80, 230; name = "Drive", w0 = 100.0, J = 2.0)
        add_block!(m, "iref", "control.step"; name = "Current reference", time = 3.0,
            initial = 10.0, final = -10.0, unit = "A", at = (-120, 230))
        add_block!(m, "shaft", "control.step"; name = "Shaft torque", time = 3.0,
            initial = -14.0, final = 14.0, unit = "N·m", at = (-120, 330))
        wire!(m, "iref.y" => "drive.iref", "shaft.y" => "drive.shaft")
        device!(m, "bat", "battery", 300, 230; name = "Battery")
        device!(m, "ems", "ems", 480, 230; name = "Energy management", policy = "rule")
        scopeof!(m, "volt", "Bus voltage", 700, 110, "bus.v")
        scopeof!(m, "mech", "Speed", 700, 230, "drive.w")
        scopeof!(m, "power", "Bus power", 700, 340, "drive.p", "bat.p")
        experiment!(m; tStop = 6, outputInterval = 0.005)
        m
    end)
# ---------------------------------------------------------------- machines, drives and vehicles
function scope!(m, id, name, x, y, sigs...)
    (add_block!(m, id, "control.scope"; name, n = length(sigs), at = (x, y));
        foreach(((k, s),) -> connect!(m, s => "$id.u$k"), enumerate(sigs)))
end
put("machines/wind-generator",
    let m = Model("Wind turbine with an induction generator")
        m.description = "A small wind turbine drives an induction machine that is connected straight to the grid. The wind swings between 8 and 12 m/s. The machine turns slightly faster than the grid frequency and generates; capacitors supply part of the reactive power it needs."
        add_block!(m, "wind", "control.sine"; name = "Wind speed", amplitude = 2.0,
            frequency = 0.6, bias = 10.0, unit = "m/s", at = (0, 130))
        add_block!(m, "rotor", "shaft.wind_turbine"; name = "Wind turbine",
            R = 1.9, J = 6.0, w0 = 50.5, at = (140, 120))
        show!(m, "rotor", "p")
        add_block!(m, "gear", "shaft.gear"; name = "Gear 1 : 3.12",
            ratio = 1 / 3.12, b = 0.05, at = (300, 120))
        add_block!(m, "gen", "machine.induction"; name = "Induction machine",
            J = 0.03, b = 0.002, at = (460, 120))
        flip!(m, "gen")
        show!(m, "gen", "p", "q")
        add_block!(m, "caps", "ac.capacitor"; name = "Capacitor bank",
            Q = 2500.0, at = (600, 260))
        add_block!(m, "load", "ac.load"; name = "Local load", P = 2000.0, at = (720, 260))
        add_block!(m, "grid", "ac.grid"; name = "Grid", at = (840, 120))
        flip!(m, "grid")
        add_block!(
            m, "sign", "control.gain"; name = "Generator sign", K = -1.0, at = (620, 380))
        add_block!(m, "signq", "control.gain"; name = "Generator sign Q",
            K = -1.0, at = (620, 470))
        scope!(m, "power", "Generated P and Q", 780, 420, "sign.y", "signq.y")
        scope!(m, "mech", "Speed", 300, 420, "gen.w")
        wire!(m, "wind.y" => "rotor.wind", "rotor.shaft" => "gear.a",
            "gear.b" => "gen.shaft", "gen.ac" => "grid.ac", "gen.ac" => "caps.ac",
            "gen.ac" => "load.ac", "gen.p" => "sign.u", "gen.q" => "signq.u")
        experiment!(m; tStop = 20, outputInterval = 0.01, reltol = 1e-7, abstol = 1e-7)
        demand!(
            m, (id = "generates", kind = "maximum", signal = "gen.p", limit = 0, from = 1),
            (id = "current", kind = "magnitude", signal = "gen.i", limit = 12, from = 1),
            (id = "speed", kind = "between", signal = "gen.w", lower = 157, upper = 163),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("machines/direct-start",
    let m = Model("Starting an induction motor on the grid")
        m.description = "A 5.5 kW motor is switched straight onto the grid and accelerates a fan. The start takes several times the rated current, and the torque swings at 50 Hz while the flux builds up. Then compare a wound rotor with extra resistance."
        add_block!(m, "grid", "ac.grid"; name = "Grid", at = (0, 100))
        add_block!(m, "motor", "machine.induction"; name = "Induction motor",
            J = 0.05, start = "switched on", at = (200, 100))
        show!(m, "motor", "torque", "i")
        add_block!(
            m, "fan", "shaft.load"; name = "Fan", T = 30.0, wn = 150.0, at = (400, 100))
        scope!(m, "speed", "Speed", 160, 260, "motor.w")
        scope!(m, "torque", "Torque", 270, 260, "motor.torque")
        scope!(m, "current", "Current", 380, 260, "motor.i")
        wire!(m, "grid.ac" => "motor.ac", "motor.shaft" => "fan.shaft")
        experiment!(m; tStop = 1, outputInterval = 0.001)
        demand!(
            m, (id = "runs", kind = "minimum", signal = "motor.w", limit = 145, from = 0.6),
            (id = "inrush", kind = "maximum", signal = "motor.i", limit = 100),
            (id = "steady", kind = "maximum", signal = "motor.i", limit = 13, from = 0.8),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("machines/voltage-dip",
    let m = Model("A synchronous generator rides through a voltage dip")
        m.description = "The grid voltage falls to 30 % for 150 ms. The sudden currents heat the windings of this small machine and brake it, so its load angle first falls back, then swings forward when the voltage returns. It stays in step. Try a longer dip, or a heavier rotor."
        add_block!(m, "volt", "control.pulse"; name = "Voltage", amplitude = -0.7,
            period = 100.0, duty = 0.0015, delay = 1.0, at = (0, 30))
        add_block!(
            m, "one", "control.constant"; name = "Rated", value = 1.0, at = (0, 120))
        add_block!(m, "level", "control.sum"; name = "Level", signs = "++", at = (140, 70))
        add_block!(m, "grid", "ac.grid"; name = "Grid", at = (240, 50))
        add_block!(m, "gen", "machine.synchronous"; name = "Synchronous generator",
            J = 1.2, delta0 = 22.0, at = (440, 50))
        show!(m, "gen", "delta", "p")
        add_block!(m, "engine", "shaft.torque"; name = "Engine", at = (640, 50))
        flip!(m, "engine")
        add_block!(m, "torque", "control.constant"; name = "Engine torque",
            value = 50.0, unit = "N·m", at = (800, 60))
        flip!(m, "torque")
        add_block!(m, "e", "control.constant"; name = "Excitation",
            value = 1.3, unit = "pu", at = (340, -60))
        scope!(m, "angle", "Load angle", 440, 230, "gen.delta")
        scope!(m, "power", "Power", 550, 230, "gen.p")
        scope!(m, "speed", "Speed", 660, 230, "gen.w")
        wire!(m, "volt.y" => "level.u1", "one.y" => "level.u2",
            "level.y" => "grid.level", "grid.ac" => "gen.ac",
            "gen.shaft" => "engine.shaft", "torque.y" => "engine.tau", "e.y" => "gen.e")
        experiment!(m; tStop = 6, outputInterval = 0.002)
        demand!(m,
            (id = "in step", kind = "magnitude", signal = "gen.delta", limit = 2.5),
            (id = "settles", kind = "variation",
                signal = "gen.delta", limit = 0.05, from = 5),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("machines/speed-control",
    let m = Model("Speed control of an induction motor")
        m.description = "An inverter with field-oriented control turns an induction motor into a servo: a PI controller asks for torque, and the current loops deliver it within milliseconds. A load comes on at 1 s."
        add_block!(m, "bus", "microgrid.bus"; name = "DC bus", C = 0.005, V0 = 600.0,
            Vnom = 600.0, Vmin = 400.0, Vmax = 750.0, at = (420, 0))
        wide!(m, "bus", 480)
        add_block!(m, "supply", "ev.battery"; name = "DC supply",
            ocv = [600.0, 601.0], energy = 20.0, R = 0.1, at = (740, 100))
        add_block!(m, "ref", "control.step"; name = "Speed wanted", time = 0.2,
            initial = 0.0, final = 140.0, unit = "rad/s", at = (-80, 150))
        add_block!(m, "pi", "control.pid"; name = "Speed controller", Kp = 3.0,
            Ki = 30.0, lower = -60.0, upper = 60.0, at = (60, 140))
        add_block!(m, "foc", "drive.induction_foc";
            name = "Induction motor controller", Imax = 30.0, at = (240, 120))
        add_block!(m, "inv", "drive.inverter"; name = "Inverter", at = (440, 100))
        add_block!(m, "motor", "machine.induction"; name = "Induction motor",
            J = 0.05, start = "switched on", at = (680, 230))
        show!(m, "motor", "torque")
        add_block!(m, "load", "shaft.torque"; name = "Load", at = (860, 230))
        flip!(m, "load")
        add_block!(m, "tau", "control.step"; name = "Load torque", time = 1.0,
            final = -30.0, unit = "N·m", at = (1020, 240))
        flip!(m, "tau")
        scope!(m, "speed", "Speed", 700, 400, "motor.w", "ref.y")
        scope!(m, "torque", "Torque", 820, 400, "motor.torque", "pi.u")
        wire!(m, "ref.y" => "pi.r", "pi.u" => "foc.torque", "foc.v" => "inv.v",
            "foc.wf" => "inv.wf", "inv.i" => "foc.i", "bus.v" => "foc.vbus",
            "motor.w" => "pi.y", "motor.w" => "foc.w", "inv.bus" => "bus.bus",
            "supply.bus" => "bus.bus", "inv.ac" => "motor.ac",
            "motor.shaft" => "load.shaft", "tau.y" => "load.tau")
        experiment!(m; tStop = 2, outputInterval = 0.001)
        demand!(m,
            (id = "settles", kind = "settling", signal = "motor.w",
                target = 140, tolerance = 2, limit = 0.95, to = 1),
            (id = "load", kind = "minimum", signal = "motor.w", limit = 130, from = 1),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("vehicle/electric-car",
    let m = Model("Electric car on the urban cycle")
        m.description = "A 1600 kg car follows the European urban cycle. Braking energy goes back to the battery as far as the motor allows; the friction brakes do the rest. Set the driver's largest braking torque of the motor to 0 to see what recovery is worth."
        add_block!(m, "bus", "microgrid.bus"; name = "High-voltage bus", C = 0.005,
            V0 = 378.0, Vnom = 370.0, low = 0.8, high = 1.1, at = (280, 0))
        wide!(m, "bus", 560)
        add_block!(m, "cycle", "ev.cycle"; name = "Drive cycle", at = (-60, 110))
        add_block!(m, "driver", "ev.driver"; name = "Driver", at = (80, 110))
        add_block!(m, "motor", "drive.motor"; name = "Motor and inverter", at = (300, 100))
        add_block!(m, "gear", "shaft.gear"; name = "Gear 9 : 1", b = 0.002, at = (520, 90))
        add_block!(m, "car", "ev.vehicle"; name = "Car", at = (700, 90))
        add_block!(m, "battery", "ev.battery"; name = "Battery", at = (520, -180))
        flip!(m, "battery")
        add_block!(m, "aux", "microgrid.load"; name = "Lights and electronics",
            profile = prof([0], [300]), Vlow = 200.0, at = (300, -180))
        flip!(m, "aux")
        scope!(m, "speed", "Speed", 900, 80, "cycle.v", "car.v")
        scope!(m, "power", "Battery level", 340, -300, "battery.soc")
        wire!(m, "cycle.v" => "driver.vref", "driver.torque" => "motor.torque",
            "driver.brake" => "car.brake", "motor.bus" => "bus.bus",
            "battery.bus" => "bus.bus", "aux.bus" => "bus.bus",
            "motor.shaft" => "gear.a", "gear.b" => "car.shaft", "car.v" => "driver.v")
        experiment!(m; tStop = 195, outputInterval = 0.1,
            reltol = 1e-6, abstol = 1e-6)
        demand!(m,
            (id = "follows", kind = "magnitude", signal = "cycle.v - car.v", limit = 0.5),
            (id = "energy", kind = "maximum", signal = "battery.used", limit = 500000),
            (id = "bus", kind = "between", signal = "bus.v", lower = 340, upper = 400),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("vehicle/traction-motor",
    let m = Model("Full acceleration with a permanent-magnet motor")
        m.description = "The drivetrain in detail: battery, inverter, buried-magnet motor and field-oriented control. At about 10 m/s the voltage runs out; the controller then weakens the field with a negative d current, and torque falls while power stays."
        add_block!(m, "bus", "microgrid.bus"; name = "High-voltage bus", C = 0.002,
            V0 = 378.0, Vnom = 370.0, low = 0.8, high = 1.1, at = (340, 0))
        wide!(m, "bus", 480)
        add_block!(m, "battery", "ev.battery"; name = "Battery", at = (660, 80))
        add_block!(m, "pedal", "control.ramp"; name = "Pedal", slope = 1000.0,
            time = 0.1, unit = "N·m", at = (-60, 120))
        add_block!(m, "top", "control.saturation"; name = "Torque limit",
            lower = 0.0, upper = 220.0, at = (60, 120))
        add_block!(
            m, "foc", "drive.foc"; name = "Field-oriented controller", at = (190, 100))
        add_block!(m, "inv", "drive.inverter"; name = "Inverter", at = (400, 80))
        show!(m, "inv", "use")
        add_block!(m, "motor", "machine.pmsm"; name = "Permanent-magnet motor",
            J = 0.05, at = (620, 230))
        show!(m, "motor", "torque", "id", "iq")
        add_block!(
            m, "gear", "shaft.gear"; name = "Gear 9 : 1", b = 0.002, at = (800, 230))
        add_block!(m, "car", "ev.vehicle"; name = "Car", at = (960, 230))
        scope!(m, "torque", "Torque", 560, 400, "motor.torque")
        scope!(m, "currents", "Currents d and q", 700, 400, "motor.id", "motor.iq")
        scope!(m, "speed", "Speed of the car", 1130, 240, "car.v")
        scope!(m, "use", "Voltage used", 900, 90, "inv.use")
        wire!(m, "pedal.y" => "top.u", "top.y" => "foc.torque", "foc.v" => "inv.v",
            "foc.wf" => "inv.wf", "inv.i" => "foc.i", "bus.v" => "foc.vbus",
            "motor.w" => "foc.w", "inv.bus" => "bus.bus", "battery.bus" => "bus.bus",
            "inv.ac" => "motor.ac", "motor.shaft" => "gear.a", "gear.b" => "car.shaft")
        experiment!(m; tStop = 12, outputInterval = 0.005,
            reltol = 1e-6, abstol = 1e-6)
        demand!(m, (id = "100 km/h", kind = "reach", signal = "car.v", limit = 27.8),
            (id = "voltage", kind = "maximum", signal = "inv.use", limit = 1.02),
            (id = "current", kind = "maximum", signal = "inv.i[2]", limit = 400),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("vehicle/charge-and-return",
    let m = Model("Charging a car and feeding back")
        m.description = "A bidirectional charger takes 11 kW from the three-phase grid. At 60 s it turns round and supplies the house with 5 kW from the car's battery."
        add_block!(m, "grid", "ac.grid"; name = "Grid", at = (0, 160))
        add_block!(m, "house", "ac.load"; name = "House", P = 5000.0, at = (150, 290))
        add_block!(m, "charger", "ac.converter"; name = "Charger",
            S = 11e3 / 0.95, at = (280, 160))
        flip!(m, "charger")
        add_block!(m, "bus", "microgrid.bus"; name = "Car", C = 0.005, V0 = 363.0,
            Vnom = 370.0, low = 0.8, high = 1.1, at = (260, 300))
        wide!(m, "bus", 480)
        add_block!(
            m, "battery", "ev.battery"; name = "Battery", soc0 = 0.5, at = (560, 160))
        flip!(m, "battery")
        add_block!(m, "plan", "control.step"; name = "Power into the car", time = 60.0,
            initial = 10500.0, final = -5000.0, unit = "W", at = (300, 40))
        scope!(m, "power", "Grid power", 0, 0, "grid.p")
        scope!(m, "level", "Battery level", 480, 40, "battery.soc")
        show!(m, "grid", "p")
        wire!(m, "grid.ac" => "charger.ac", "grid.ac" => "house.ac",
            "charger.bus" => "bus.bus", "battery.bus" => "bus.bus",
            "plan.y" => "charger.pref")
        experiment!(m; tStop = 120, outputInterval = 0.05,
            reltol = 1e-6, abstol = 1e-6)
        demand!(m,
            (id = "connection", kind = "magnitude", signal = "grid.p", limit = 17000),
            (id = "supplies itself", kind = "magnitude",
                signal = "grid.p", limit = 300, from = 61),
            (id = "balance", kind = "energy_balance"))
        m
    end)
# ---------------------------------------------------------------- blocks of the electrical library
put("electrical/pulsed-drive",
    let m = Model("A drive with every pulse of its inverter")
        m.description = "Speed control of a permanent-magnet motor. The space-vector modulator gives 10,000 pulses per second to each leg of the inverter, so the currents show their real ripple."
        add_block!(m, "wanted", "control.step"; name = "Wanted speed", time = 0.005,
            final = 100.0, unit = "rad/s", at = (0, 40))
        add_block!(m, "outer", "library.speed_controller"; name = "Speed controller",
            proportional_gain = 1.5, integral_time = 0.2, torque_limit = 25.0, at = (
                130, 40))
        add_block!(m, "rate", "control.rate_transition"; name = "1 kHz to 10 kHz",
            Ts = 1e-4, at = (310, 40))
        add_block!(m, "supply", "control.constant"; name = "Supply voltage",
            value = 400.0, unit = "V", at = (310, 150))
        add_block!(
            m, "inner", "library.synchronous_control"; name = "Torque and current control",
            voltage_limit = 1.15, calculation_delay = true, at = (450, 40))
        add_block!(
            m, "pulses", "library.bridge_modulator"; name = "Space-vector modulator",
            common_mode = "space vector", at = (680, 50))
        add_block!(m, "legs", "control.matrix_gain"; name = "Inverter legs, ±200 V",
            K = [j == 2i - 1 ? 200.0 : j == 2i ? -200.0 : 0.0 for i in 1:3, j in 1:6], at = (
                820, 50))
        add_block!(
            m, "motor", "library.permanent_magnet_machine"; name = "Motor", at = (960, 40))
        add_block!(m, "load", "control.step"; name = "Load", time = 0.08, final = 10.0,
            unit = "N·m", at = (1000, 160))
        add_block!(m, "shaft", "library.shaft"; name = "Shaft", at = (1180, 40))
        scope!(m, "speeds", "Speed", 1420, 40, "wanted.y", "shaft.speed")
        scope!(m, "currents", "Currents of the phases", 1180, 160, "motor.current")
        scope!(m, "gates", "Gates", 820, 160, "pulses.gates")
        wire!(m, "wanted.y" => "outer.speed_reference", "shaft.speed" => "outer.speed",
            "outer.torque_reference" => "rate.u", "rate.y" => "inner.torque_reference",
            "supply.y" => "inner.supply_voltage", "motor.current" => "inner.current",
            "shaft.angle" => "inner.angle", "shaft.speed" => "inner.speed",
            "inner.reference" => "pulses.reference", "pulses.gates" => "legs.u",
            "legs.y" => "motor.voltage", "shaft.angle" => "motor.angle",
            "shaft.speed" => "motor.speed", "motor.torque" => "shaft.torque",
            "load.y" => "shaft.load")
        experiment!(m; tStop = 0.12, outputInterval = 1e-4)
        demand!(m,
            (id = "speed", kind = "settling", signal = "shaft.speed", target = 100.0,
                tolerance = 3.0, from = 0.005, to = 0.079, limit = 0.055),
            (id = "under load", kind = "between", signal = "shaft.speed",
                lower = 90.0, upper = 103.0, from = 0.08),
            (id = "current", kind = "magnitude", signal = "motor.current[1]", limit = 65.0),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/phase-locked-loop",
    let m = Model("Following a weak grid")
        m.description = "A phase-locked loop finds angle, frequency and amplitude of three voltages at 49.5 Hz. At 0.2 s phase b loses 60 % of its voltage. The loop keeps the angle of the positive sequence, and the measurements show how unequal the phases are."
        for (k, name, place) in ((1, "a", (180, 0)), (2, "b", (0, 90)), (
            3, "c", (180, 190)))
            add_block!(m, name, "control.sine"; name = "Phase $name", amplitude = 325.0,
                frequency = 2pi * 49.5, phase = -2pi * (k - 1) / 3, unit = "V", at = place)
        end
        add_block!(
            m, "dip", "control.step"; name = "Dip of phase b", time = 0.2, initial = 1.0,
            final = 0.4, at = (0, 190))
        add_block!(m, "left", "control.product"; name = "What is left", at = (130, 100))
        add_block!(m, "abc", "control.mux"; name = "Three phases", n = 3, at = (320, 90))
        add_block!(m, "pll", "library.phase_locked_loop";
            name = "Phase-locked loop", at = (400, 0))
        add_block!(
            m, "park", "library.park_transform"; name = "Park transform", at = (620, 80))
        add_block!(m, "rms", "library.rms_measurement"; name = "RMS values", channels = 3,
            frequency_input = true, at = (620, 180))
        add_block!(m, "parts", "library.sequence_measurement";
            name = "Sequences", at = (620, 280))
        scope!(m, "frequency", "Frequency", 860, 0, "pll.frequency")
        scope!(m, "dq", "Voltages d, q and zero", 860, 80, "park.vector")
        scope!(m, "values", "RMS value of each phase", 860, 180, "rms.rms")
        scope!(m, "sequences", "Amplitudes of the sequences", 860, 280, "parts.amplitude")
        wire!(m, "a.y" => "abc.u1", "b.y" => "left.u1",
            "dip.y" => "left.u2", "left.y" => "abc.u2",
            "c.y" => "abc.u3", "abc.y" => "pll.voltage", "abc.y" => "park.phases",
            "pll.angle" => "park.angle", "abc.y" => "rms.signal", "pll.frequency" => "rms.frequency",
            "abc.y" => "parts.phases")
        experiment!(m; tStop = 0.5, outputInterval = 5e-4)
        demand!(m,
            (id = "locked", kind = "between",
                signal = "pll.frequency", lower = 49.4, upper = 49.6,
                from = 0.15, to = 0.199),
            (id = "still locked", kind = "between", signal = "pll.frequency",
                lower = 49.2, upper = 49.8, from = 0.4),
            (id = "phase b", kind = "final", signal = "rms.rms[2]",
                target = 0.4 * 325 / sqrt(2), tolerance = 0.5))
        m
    end)
put("electrical/exciter-and-stabiliser",
    let m = Model("A generator that stops swinging")
        k1, k2, k3, k4, k5, k6 = 0.8, 0.9, 0.35, 1.4, -0.1, 0.4      # P. Kundur, Power System Stability and Control, section 12.3
        turn, inertia, open_, damping = 100pi, 3.5, 7.0, 1.0
        m.description = "A generator on a stiff grid, described for small swings, with exciter, stabiliser and governor. The voltage reference rises at 1 s and the load at 6 s. The exciter reaches its limit on the way. Without the stabiliser the swings last much longer: set its gain to 0."
        add_block!(m, "voltage", "control.step"; name = "Voltage reference",
            time = 1.0, final = 0.08, at = (0, 60))
        add_block!(
            m, "exciter", "library.dc_exciter"; name = "Exciter", gain = 60.0, time = 0.03,
            exciter_time = 0.3, feedback_gain = 0.02, feedback_time = 0.6, filter_time = 0.02,
            lower = -3.0, upper = 3.0, at = (150, 40))
        add_block!(m, "stabiliser", "library.speed_stabiliser";
            name = "Stabiliser", gain = 8.0, lead_1 = 0.25,
            lag_1 = 0.03, lead_2 = 0.25, lag_2 = 0.03, lower = -0.01, upper = 0.01, at = (
                170, 170))
        flip!(m, "stabiliser")
        add_block!(m, "power", "control.step"; name = "Load reference",
            time = 6.0, final = 0.05, at = (0, 320))
        add_block!(
            m, "governor", "library.steam_governor"; name = "Governor", at = (150, 310))
        add_block!(m, "one", "control.constant"; name = "One", at = (270, 430))
        add_block!(
            m, "inputs", "control.mux"; name = "Inputs", n = 3, at = (400, 150))
        add_block!(m, "machine", "control.state_space"; name = "Generator on a stiff grid",
            A = [0 turn 0; -k1/2inertia -damping/2inertia -k2/2inertia;
                 -k4/open_ 0 -1/(k3 * open_)],
            B = [0 0 0; 0 1/2inertia -0.8/2inertia; 1/open_ 0 -2/open_],
            C = [0.0 1 0; k5 0 k6; 1 0 0], D = [0.0 0 0; 0 0 1; 0 0 0], at = (490, 160))
        add_block!(m, "outputs", "control.demux"; name = "Outputs",
            sizes = [1, 1, 1], at = (630, 150))
        scope!(m, "swing", "Speed deviation", 740, 60, "outputs.y1")
        scope!(m, "terminal", "Terminal voltage", 740, 160, "outputs.y2")
        scope!(m, "field", "Field voltage", 400, 30, "exciter.field_voltage")
        wire!(m, "voltage.y" => "exciter.reference",
            "outputs.y2" => "exciter.terminal_voltage",
            "stabiliser.signal" => "exciter.stabiliser", "outputs.y1" => "stabiliser.in",
            "outputs.y1" => "governor.speed", "power.y" => "governor.load_reference",
            "exciter.field_voltage" => "inputs.u1", "governor.power" => "inputs.u2", "one.y" => "inputs.u3",
            "inputs.y" => "machine.u", "machine.y" => "outputs.u")
        experiment!(m; tStop = 15, outputInterval = 0.02)
        demand!(m,
            (id = "field", kind = "maximum", signal = "exciter.field_voltage", limit = 3.5),
            (id = "swing", kind = "magnitude", signal = "outputs.y1", limit = 0.01),
            (id = "quiet", kind = "magnitude",
                signal = "outputs.y1", limit = 0.0005, from = 13.0))
        m
    end)
put("electrical/buck-converter",
    let m = Model("A buck converter with a switch and a diode")
        m.description = "A switch and a diode turn 24 V into 10 V, a hundred thousand times per second. The current of the coil rises and falls in straight lines, and at a small load it touches zero: raise the resistance of the load to 40 Ω and look again."
        add_block!(m, "supply_value", "control.constant"; name = "24 V",
            value = 24.0, unit = "V", at = (0, 10))
        add_block!(m, "supply", "library.voltage_source"; name = "Supply", at = (120, 100))
        add_block!(m, "duty", "control.constant"; name = "Duty cycle",
            value = 0.45, at = (120, -100))
        add_block!(m, "pulses", "library.pulse_width_modulator"; name = "Modulator",
            frequency = 100e3, at = (240, -100))
        add_block!(m, "valve", "library.ideal_switch"; name = "Switch", at = (360, 0))
        add_block!(m, "freewheel", "library.ideal_diode"; name = "Diode",
            forward_voltage = 0.7, at = (360, 100))
        add_block!(
            m, "coil", "library.inductor"; name = "Coil", inductance = 1e-4, at = (520, 0))
        add_block!(m, "output", "library.capacitor"; name = "Capacitor",
            capacitance = 1e-4, at = (680, 100))
        add_block!(m, "load", "library.resistor"; name = "Load",
            resistance = 4.0, at = (840, 100))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (560, 190))
        flip!(m, "supply")
        show!(m, "coil", "current")
        show!(m, "load", "voltage")
        scope!(m, "ripple", "Current of the coil", 660, -110, "coil.current")
        scope!(m, "voltage", "Output voltage", 960, 180, "load.voltage")
        wire!(m, "supply_value.y" => "supply.voltage", "duty.y" => "pulses.duty",
            "pulses.gate" => "valve.gate", "supply.p" => "valve.a", "valve.b" => "coil.a",
            "freewheel.cathode" => "coil.a", "coil.b" => "output.p", "coil.b" => "load.p",
            "supply.n" => "earth.p", "freewheel.anode" => "earth.p", "output.n" => "earth.p",
            "load.n" => "earth.p")
        experiment!(m; tStop = 4e-3, outputInterval = 2e-6)
        demand!(m,
            (id = "voltage", kind = "final", signal = "load.voltage",
                target = 10.4, tolerance = 0.3),
            (id = "ripple", kind = "variation",
                signal = "load.voltage", limit = 0.05, from = 3.8e-3),
            (id = "balance", kind = "energy_balance"))
        m
    end)
"A power station as a subsystem: a machine with exciter, governor and, if wanted, a stabiliser."
function station!(
        m, id, name, x, y; machine, exciter, governor, power = "power", flip = false,
        stabiliser = false, machine_settings, exciter_settings = (;))
    add_block!(m, id, "core.subsystem"; name, at = (x, y))
    flip && flip!(m, id)
    put!(part, type, title, at; prm...) = add_block!(
        m, "$id/$part", type; name = title, at, prm...)
    put!("m", "library.$machine", "Machine", (420, 100); machine_settings...)
    show!(m, "$id/m", "terminal_voltage", "field_current", "active_power")
    put!("e", "library.$exciter", "Exciter", (180, 60); exciter_settings...)
    put!("g", "library.$governor", "Governor", (180, 230))
    put!("bus", "core.outport", "Grid", (610, 120); kind = "grid")
    put!("speed", "core.outport", "Speed", (610, 220))
    within(a, b) = connect!(m, a => b; within = id)
    within("m.bus", "bus.t")
    within("m.speed", "speed.u")
    within("m.terminal_voltage", "e.terminal_voltage")
    within("e.field_voltage", "m.field_voltage")
    within("m.speed", "g.speed")
    within("g.$power", "m.mechanical")
    exciter == "dc_exciter" || within("m.field_current", "e.field_current")
    if stabiliser
        put!("s", "library.speed_stabiliser", "Stabiliser", (10, 100))
        within("m.speed", "s.in")
        within("s.signal", "e.stabiliser")
    end
end
put("electrical/nine-bus-grid",
    let m = Model("Three power stations and nine buses")
        m.description = "A well-known small grid for studies with phasors. The load flow finds the voltages, and all machines and controllers start at rest. At 1 s, a short circuit at bus 7 lasts for 83 ms, then the line to bus 5 opens. The stations swing against each other and stay in step. Make the fault longer, up to 0.3 s, and see when they no longer do."
        bus!(k, x, y, w; prm...) = (
            add_block!(m, "bus$k", "grid.bus"; name = "Bus $k", at = (x, y), prm...);
            wide!(m, "bus$k", w))
        for (k, x, y, w) in ((2, 180, 120, 80), (8, 660, 120, 100), (9, 900, 120, 140), (
            3, 1160, 120, 80),
            (5, 380, 330, 170), (6, 890, 330, 170), (4, 600, 520, 260), (1, 640, 690, 180))
            bus!(k, x, y, w)
        end
        bus!(7, 380, 120, 140; fault = "three phases", fault_from = 1.0, fault_to = 1.083)
        line!(id, name, a, b, at, R, X, B; prm...) = (
            add_block!(m, id, "grid.line"; name, R, X, B, at, prm...);
            wire!(m, "$id.a" => "bus$a.bus", "$id.b" => "bus$b.bus"))
        line!("line75", "Line 7–5", 7, 5, (410, 200), 0.032,
            0.161, 0.306; out = true, out_from = 1.083)
        line!("line78", "Line 7–8", 7, 8, (550, 110), 0.0085, 0.0576, 0.149)
        line!("line89", "Line 8–9", 8, 9, (790, 110), 0.0119, 0.1008, 0.209)
        line!("line96", "Line 9–6", 9, 6, (930, 200), 0.039, 0.1738, 0.358)
        line!("line54", "Line 5–4", 5, 4, (550, 420), 0.01, 0.068, 0.176)
        line!("line64", "Line 6–4", 6, 4, (810, 420), 0.017, 0.092, 0.158)
        flip!(m, "line64")
        for (id, name, a, b, at, X) in (("t1", "Transformer 1", 4, 1, (680, 600), 0.0576),
            ("t2", "Transformer 2", 2, 7, (280, 110), 0.0625), (
            "t3", "Transformer 3", 9, 3, (1060, 110), 0.0586))
            add_block!(m, id, "grid.transformer"; name, X, at)
            wire!(m, "$id.a" => "bus$a.bus", "$id.b" => "bus$b.bus")
        end
        for (id, name, k, at, P, Q) in (("load5", "Load A", 5, (400, 390), 125.0, 50.0),
            ("load6", "Load B", 6, (960, 390), 90.0, 30.0), (
            "load8", "Load C", 8, (670, 190), 100.0, 35.0))
            add_block!(m, id, "grid.load"; name, P, Q, current = 0.3, power = 0.2, at)
            connect!(m, "$id.bus" => "bus$k.bus")
        end
        station!(
            m, "station1", "Hydro station", 440, 660; machine = "salient_pole_machine",
            exciter = "static_exciter", governor = "hydro_governor", exciter_settings = (;
                upper = 8.0),
            machine_settings = (;
                rating = 250.0, inertia = 9.0, q_subtransient_reactance = 0.25,
                start_voltage = 1.04, balances = true))
        station!(m, "station2", "Coal station", 0, 90; machine = "round_rotor_machine",
            exciter = "dc_exciter", governor = "steam_turbine_governor", power = "first_power", stabiliser = true,
            machine_settings = (;
                rating = 200.0, start_active_power = 0.815, start_voltage = 1.025))
        station!(m, "station3", "Gas station", 1330, 90;
            machine = "transient_machine", flip = true,
            exciter = "source_controlled_exciter", governor = "steam_governor",
            machine_settings = (;
                rating = 120.0, start_active_power = 0.85 / 1.2, start_voltage = 1.025))
        wire!(m, "station1.bus" => "bus1.bus", "station2.bus" => "bus2.bus", "station3.bus" => "bus3.bus")
        scope!(m, "speeds", "Speeds", 210, 720, "station1.speed",
            "station2.speed", "station3.speed")
        scope!(m, "voltage", "Voltage at bus 5", 640, 310, "bus5.v")
        show!(m, "bus5", "v")
        experiment!(m; tStop = 10, outputInterval = 0.01)
        demand!(m,
            (id = "at rest", kind = "variation",
                signal = "bus5.v", limit = 1e-6, to = 0.99),
            (id = "in step", kind = "magnitude",
                signal = "station2.speed - station3.speed", limit = 0.02),
            (id = "voltage comes back", kind = "minimum",
                signal = "bus5.v", limit = 0.9, from = 3))
        m
    end)
put("electrical/motor-on-the-grid",
    let m = Model("An induction motor starts a loaded trolley")
        m.description = "A breaker connects a motor to the grid at 0.1 s. The motor has one wire for each phase and a terminal for its shaft. Gear and trolley are the older mechanical blocks. The current at the start is several times the one while running, and the torque swings around zero before the motor gains speed."
        add_block!(m, "wave", "library.three_phase_sine"; name = "400 V, 50 Hz",
            amplitude = 326.6, frequency = 50.0, at = (0, 100))
        add_block!(m, "grid", "library.three_phase_voltage_source"; name = "Grid",
            resistance = 0.05, inductance = 1e-4, at = (180, 100))
        add_block!(m, "gate", "control.step"; name = "Close at 0.1 s", time = 0.1,
            at = (330, -10))
        add_block!(
            m, "breaker", "library.three_phase_breaker"; name = "Breaker", at = (340, 100))
        add_block!(
            m, "meter", "library.three_phase_meter"; name = "Meter", at = (500, 100))
        add_block!(m, "motor", "library.induction_motor"; name = "Induction motor",
            resistance = 0.8, rotor_resistance = 0.6, leakage_inductance = 4e-3,
            rotor_leakage_inductance = 4e-3, magnetising_inductance = 0.12, pole_pairs = 2,
            inertia = 0.05, viscous_friction = 0.0, at = (670, 90))
        show!(m, "motor", "torque")
        add_block!(m, "gear", "shaft.gear"; name = "Gear 9 : 1", b = 0.002, at = (850, 90))
        add_block!(m, "trolley", "ev.vehicle"; name = "Trolley, 800 kg", m = 800.0,
            r = 0.2, Jw = 0.5, CdA = 1.5, Crr = 0.015, at = (1010, 90))
        add_block!(m, "earth", "electrical.ground"; name = "Earth", at = (450, 230))
        scope!(m, "currents", "Currents of the motor", 480, 260, "meter.current")
        scope!(m, "torque", "Torque", 740, 260, "motor.torque")
        scope!(m, "speed", "Speed of the trolley", 1190, 100, "trolley.v")
        wire!(m, "wave.phases" => "grid.voltage", "gate.y" => "breaker.gate",
            "grid.abc" => "breaker.abc1", "breaker.abc2" => "meter.abc1",
            "meter.abc2" => "motor.abc", "motor.shaft" => "gear.a", "gear.b" => "trolley.shaft",
            "grid.n" => "earth.p", "meter.n" => "earth.p")
        experiment!(m; tStop = 2.5, outputInterval = 1e-3, reltol = 1e-7, abstol = 1e-6)
        demand!(m,
            (id = "current at the start", kind = "reach",
                signal = "meter.current[1]", limit = 60.0),
            (id = "current while running",
                kind = "magnitude", signal = "meter.current[1]",
                limit = 15.0, from = 2.3),
            (id = "speed", kind = "final", signal = "trolley.v",
                target = 3.4, tolerance = 0.1),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/grid-with-fault",
    let m = Model("A short circuit behind a transformer")
        m.description = "A 20 kV grid feeds a load at 400 V through a cable and a transformer. At 60 ms phase a touches earth at the load. The breaker is told to open at 120 ms, and each of its poles opens at the next zero of its own current."
        add_block!(m, "wave", "library.three_phase_sine"; name = "20 kV, 50 Hz",
            amplitude = 20e3 * sqrt(2 / 3), at = (0, 90))
        add_block!(m, "grid", "library.three_phase_voltage_source"; name = "Grid",
            resistance = 1.0, inductance = 0.013, at = (190, 80))
        add_block!(
            m, "cable", "library.three_phase_line"; name = "Cable, 5 km", length = 5e3,
            sections = 1, capacitance = 2.5e-10, zero_capacitance = 2e-10, at = (350, 80))
        add_block!(m, "transformer", "library.three_phase_transformer";
            name = "Transformer Dyn11", at = (510, 80))
        add_block!(
            m, "gate", "control.step"; name = "Open at 120 ms", time = 0.12, initial = 1.0,
            final = 0.0, at = (510, -40))
        add_block!(
            m, "breaker", "library.three_phase_breaker"; name = "Breaker", at = (670, 80))
        add_block!(m, "meter", "library.three_phase_meter"; name = "Meter", at = (830, 80))
        add_block!(m, "load", "library.three_phase_rated_load";
            name = "Load, 100 kW", active_power = [100e3],
            inductive_power = [30e3], at = (1000, 210))
        add_block!(
            m, "phases", "electrical.phase_splitter"; name = "Phases", at = (1000, 60))
        add_block!(m, "when", "control.step"; name = "Fault at 60 ms",
            time = 0.06, at = (1000, -50))
        add_block!(m, "fault", "library.fault"; name = "Phase a to earth",
            resistance = 0.005, at = (1170, 30))
        add_block!(m, "end_b", "library.open_end"; name = "b", at = (1170, 90))
        add_block!(m, "end_c", "library.open_end"; name = "c", at = (1170, 140))
        add_block!(m, "earth", "electrical.ground"; name = "Earth", at = (600, 220))
        add_block!(
            m, "earth2", "electrical.ground"; name = "Earth at the load", at = (1300, 90))
        scope!(m, "currents", "Currents to the load", 890, 270, "meter.current")
        scope!(m, "voltages", "Voltages at the load", 760, 270, "meter.voltage")
        wire!(m, "wave.phases" => "grid.voltage", "grid.abc" => "cable.abc1",
            "cable.abc2" => "transformer.abc1",
            "transformer.abc2" => "breaker.abc1", "gate.y" => "breaker.gate", "breaker.abc2" => "meter.abc1",
            "meter.abc2" => "load.abc", "meter.abc2" => "phases.abc",
            "phases.a" => "fault.a", "when.y" => "fault.gate",
            "phases.b" => "end_b.a", "phases.c" => "end_c.a", "fault.b" => "earth2.p", "grid.n" => "earth.p",
            "cable.n" => "earth.p", "transformer.n2" => "earth.p", "meter.n" => "earth.p")
        experiment!(m; tStop = 0.16, outputInterval = 1e-4,
            reltol = 1e-7, abstol = 1e-6)
        demand!(m,
            (id = "load current", kind = "magnitude",
                signal = "meter.current[2]", limit = 260.0, to = 0.06),
            (id = "fault current", kind = "reach",
                signal = "meter.current[1]", limit = 3000.0),
            (id = "cleared", kind = "magnitude",
                signal = "meter.current[1]", limit = 0.01, from = 0.135),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/inverter-with-valves",
    let m = Model("An inverter made of three half bridges")
        m.description = "Six transistors with their diodes make three phases of a direct voltage of 600 V. The load is a star of resistors and coils, whose centre is not connected. Between two transistors of a leg lies a dead time of 1 µs, in which the diodes carry the current."
        add_block!(m, "wanted", "library.three_phase_sine";
            name = "Wanted voltages", amplitude = 0.9, at = (0, -120))
        add_block!(m, "pulses", "library.bridge_modulator"; name = "Modulator, 10 kHz",
            common_mode = "space vector", dead_time = 1e-6, at = (180, -120))
        add_block!(
            m, "each", "control.demux"; name = "Legs", sizes = [2, 2, 2], at = (310, -130))
        add_block!(m, "value", "control.constant"; name = "600 V",
            value = 600.0, unit = "V", at = (0, 60))
        add_block!(m, "supply", "library.voltage_source"; name = "Supply", at = (120, 120))
        flip!(m, "supply")
        add_block!(m, "phases", "electrical.phase_splitter";
            name = "Three phases", at = (600, 140))
        flip!(m, "phases")
        add_block!(
            m, "meter", "library.three_phase_meter"; name = "Meter", at = (760, 140))
        add_block!(m, "load", "library.three_phase_rated_load";
            name = "Load, 10 kW", at = (960, 220))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (140, 420))
        for (k, leg) in enumerate(("a", "b", "c"))
            add_block!(
                m, leg, "library.half_bridge"; name = "Leg $leg", at = (400, 140k - 140))
            wire!(m, "supply.p" => "$leg.p", "supply.n" => "$leg.n",
                "each.y$k" => "$leg.gates",
                "$leg.out" => "phases.$leg")
        end
        scope!(m, "currents", "Currents of the load", 740, 300, "meter.current")
        scope!(
            m, "voltages", "Voltages between the phases", 880, 300, "meter.line_voltage")
        wire!(m, "wanted.phases" => "pulses.reference",
            "pulses.gates" => "each.u", "value.y" => "supply.voltage",
            "supply.n" => "earth.p", "phases.abc" => "meter.abc1",
            "meter.abc2" => "load.abc", "meter.n" => "earth.p")
        experiment!(m; tStop = 0.04, outputInterval = 2e-5)
        demand!(m,
            (id = "current", kind = "magnitude", signal = "meter.current[1]", limit = 25.0),
            (id = "enough current", kind = "reach",
                signal = "meter.current[1]", limit = 14.0),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/direct-voltage-link",
    let m = Model("Power through a link with direct voltage")
        V, w = 3400.0, 100pi               # peak value of a phase, and turns of the grid
        arm, coil = 2e-3, 1e-3             # inductance of an arm and of the grid in front of it
        m.description = "Two grids that do not run in step exchange 4 MW over a cable with 8 kV direct voltage, and after 0.1 s the power turns round. Each converter has 24 modules with a capacitor of 2 kV. Station 1 sets the power, station 2 keeps the direct voltage."
        arms = [j == cld(i, 2) ? (isodd(i) ? -1.0 : 1.0) : 0.0 for i in 1:6, j in 1:3]
        # What flows down through both arms of a leg and is not shared equally by the three legs only
        # heats. A voltage against it acts like a resistance of 1 Ω, but without its losses.
        even = [1 / 8000 * ((cld(i, 2) == cld(j, 2)) - 1 / 3) for i in 1:6, j in 1:6]
        for (k, x, turn, from, to) in ((1, 0, 1, "station", "grid"), (
            2, 1640, -1, "grid", "station"))
            at(d, y) = (x + turn * d, y)
            add_block!(
                m, "wave$k", "library.three_phase_sine"; name = "Voltages of grid $k",
                amplitude = V, phase = k == 1 ? 0.0 : 0.6, at = at(0, 210))
            add_block!(m, "grid$k", "library.three_phase_voltage_source"; name = "Grid $k",
                resistance = 0.01, inductance = coil, at = at(170, 200))
            add_block!(m, "open$k", "library.open_end";
                name = "Star not earthed", at = at(170, 310))
            add_block!(m, "meter$k", "library.three_phase_meter";
                name = "Meter $k", at = at(330, 200))
            add_block!(m, "station$k", "library.modular_converter";
                name = "Station $k", modules = 4,
                capacitance = 8e-3, start_voltage = 2000.0, arm_inductance = arm,
                arm_resistance = 0.02, at = at(520, 190))
            add_block!(
                m, "arms$k", "control.matrix_gain"; name = "Upper and lower arms", K = arms,
                at = at(350, 40))
            add_block!(
                m, "pulses$k", "library.module_modulator"; name = "Pulses for 24 modules",
                phases = 6, modules = 4, module_type = "half bridge", frequency = 610.0,
                sampling = "twice", at = at(530, 40))
            add_block!(
                m, "power$k", "library.instantaneous_power"; name = "Power of grid $k",
                at = at(330, 400))
            add_block!(
                m, "even$k", "control.matrix_gain"; name = "Same current in all legs",
                K = even, at = at(490, -60))
            add_block!(
                m, "both$k", "control.sum"; name = "Sum", signs = "++",
                at = at(k == 1 ? 445 : 405, 45))     # mirrored, its width counts
            wire!(m, "wave$k.phases" => "grid$k.voltage", "grid$k.n" => "open$k.a",
                "grid$k.n" => "meter$k.n", "$from$k.abc" => "meter$k.abc1",
                "meter$k.abc2" => "$to$k.abc", "arms$k.y" => "both$k.u1", "station$k.arm_current" => "even$k.u",
                "even$k.y" => "both$k.u2", "both$k.y" => "pulses$k.reference",
                "pulses$k.gates" => "station$k.gates", "wave$k.phases" => "power$k.voltage",
                "meter$k.current" => "power$k.current")
        end
        foreach(q -> flip!(m, q),
            (
                "wave2", "grid2", "station1", "arms2", "both2", "pulses2", "power2", "meter1",
                "meter2"))
        # station 1: the current follows the wanted power
        add_block!(m, "plan", "library.programmed_signal"; name = "Wanted power",
            times = [0.0, 0.01, 0.03, 0.1, 0.13], values = [0.0, 0.0, 4e6, 4e6, -4e6], at = (
                -330, -120))
        add_block!(
            m, "amps", "control.matrix_gain"; name = "Current d and q for this power",
            K = [0.0; 1 / 1.5V;;], at = (-170, -120))
        add_block!(m, "axes", "control.expression"; name = "Axis q on the voltage",
            expr = "u1 - pi/2", n = 1, at = (-20, 110))
        add_block!(m, "turns", "control.constant"; name = "50 Hz",
            value = w, unit = "rad/s", at = (-20, 20))
        add_block!(m, "level1", "control.constant"; name = "8 kV",
            value = 8000.0, unit = "V", at = (-20, -70))
        add_block!(m, "control1", "library.current_controller"; name = "Current control",
            resistance = 0.4, inductance_d = coil + arm / 2, inductance_q = coil + arm / 2,
            magnet_flux = V / w, pole_pairs = 1, bandwidth = 500.0, voltage_limit = 1.0,
            sampling_frequency = 4000.0, at = (150, -30))
        # station 2: keeps the direct voltage
        add_block!(m, "level2", "control.constant"; name = "Wanted voltage",
            value = 8000.0, unit = "V", at = (1680, -110))
        add_block!(m, "fifty", "control.constant"; name = "50 Hz",
            value = 50.0, unit = "Hz", at = (1680, 60))
        add_block!(m, "control2", "library.rectifier_controller"; name = "Voltage control",
            resistance = 0.4, inductance = coil + arm / 2, capacitance = 2 * 6 * 8e-3 / 4,
            current_bandwidth = 500.0, voltage_bandwidth = 150.0, current_limit = 1500.0,
            voltage_limit = 1.0, sampling_frequency = 4000.0, at = (1450, -40))
        foreach(q -> flip!(m, q), ("level2", "fifty", "control2"))
        # the cable between them
        add_block!(m, "cable", "library.inductor"; name = "Cable, coil",
            inductance = 2e-3, at = (700, 170))
        add_block!(m, "wire", "library.resistor"; name = "Cable, 0.2 Ω",
            resistance = 0.2, at = (820, 170))
        add_block!(
            m, "sensor", "library.power_sensor"; name = "Direct side", at = (940, 170))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (900, 290))
        add_block!(m, "four", "control.selector";
            name = "Upper arm of phase a", index = [1, 2, 3, 4],
            width = 24, at = (660, 330))
        scope!(m, "powers", "Power: grid 1 gets, grid 2 gives",
            820, 460, "power1.active", "power2.active")
        scope!(m, "direct", "Direct voltage", 1010, 340, "sensor.voltage")
        scope!(m, "currents", "Currents of grid 1", 420, 500, "meter1.current")
        scope!(m, "modules", "Its four capacitors", 780, 330, "four.y")
        wire!(m, "plan.value" => "amps.u", "amps.y" => "control1.current_reference",
            "meter1.current" => "control1.current", "wave1.angle" => "axes.u1",
            "axes.y" => "control1.angle", "turns.y" => "control1.speed",
            "level1.y" => "control1.supply_voltage", "control1.reference" => "arms1.u",
            "station1.p" => "cable.a", "cable.b" => "wire.p", "wire.n" => "sensor.a",
            "sensor.b" => "station2.p", "station1.n" => "earth.p", "station2.n" => "earth.p",
            "sensor.n" => "earth.p", "level2.y" => "control2.voltage_reference",
            "sensor.voltage" => "control2.direct_voltage", "meter2.current" => "control2.current",
            "wave2.phases" => "control2.grid_voltage", "wave2.angle" => "control2.angle",
            "fifty.y" => "control2.grid_frequency", "control2.reference" => "arms2.u",
            "station1.capacitor_voltage" => "four.u")
        show!(m, "station1", "capacitor_voltage", "arm_current")
        show!(m, "station2", "arm_current")
        experiment!(m; tStop = 0.2, outputInterval = 2e-4, reltol = 1e-6, abstol = 1e-4)
        demand!(m,
            # mean values over whole periods, because the pulses leave a ripple
            (id = "power", kind = "mean", signal = "power1.active", lower = 3.9e6,
                upper = 4.1e6, from = 0.06, to = 0.1),
            (id = "reversed", kind = "mean", signal = "power1.active", lower = -4.2e6,
                upper = -3.9e6, from = 0.18, to = 0.2),
            (id = "direct voltage", kind = "mean",
                signal = "sensor.voltage", lower = 7900.0,
                upper = 8100.0, from = 0.06, to = 0.1),
            (id = "capacitors", kind = "between",
                signal = "station1.capacitor_voltage[1]",
                lower = 1750.0, upper = 2250.0),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/drive-at-weak-grid",
    let m = Model("A motor drive at a weak grid")
        flux, coil = 0.2, 3e-3
        m.description = "Six diodes, a capacitor and an inverter feed a motor of 5 kW. The diodes take their current in short blocks, and because the grid is weak, its voltage is distorted for every neighbour. At 0.1 s the load of the motor rises, and the distortion grows with it. Give the grid a tenth of its inductance and look again."
        add_block!(m, "wave", "library.three_phase_sine"; name = "400 V, 50 Hz",
            amplitude = 400 * sqrt(2 / 3), phase = 0.2, at = (0, 210))
        add_block!(
            m, "grid", "library.three_phase_voltage_source"; name = "Weak grid, 56 kVA",
            resistance = 0.3, inductance = 9e-3, at = (160, 200))
        add_block!(
            m, "open", "library.open_end"; name = "Star not earthed", at = (160, 320))
        add_block!(
            m, "meter", "library.three_phase_meter"; name = "Where neighbours are joined",
            at = (330, 200))
        add_block!(m, "choke", "library.three_phase_rlc"; name = "Choke of the drive",
            resistance = [0.05], inductance = [1e-3], at = (490, 200))
        add_block!(m, "diodes", "library.diode_rectifier";
            name = "Six diodes", diode_voltage = 1.0, at = (640, 200))
        add_block!(m, "store", "library.capacitor"; name = "Capacitor", capacitance = 5e-4,
            start_voltage = 530.0, at = (790, 220))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (800, 330))
        add_block!(m, "inverter", "library.three_phase_bridge";
            name = "Inverter", at = (940, 200))
        add_block!(m, "motor", "library.permanent_magnet_motor"; name = "Motor",
            resistance = 0.2, inductance_d = coil, inductance_q = coil, magnet_flux = flux,
            pole_pairs = 4, inertia = 0.01, initial_speed = 250.0, at = (1110, 200))
        add_block!(m, "load", "control.step"; name = "Load, negative: it brakes",
            time = 0.1, initial = -4.0,
            final = -18.0, unit = "N·m", at = (1290, 60))
        add_block!(
            m, "brake", "library.torque_source"; name = "What it drives", at = (1290, 220))
        flip!(m, "brake")
        add_block!(m, "wanted", "control.constant"; name = "Wanted speed", value = 250.0,
            unit = "rad/s", at = (500, -20))
        add_block!(m, "outer", "library.speed_controller"; name = "Speed controller",
            proportional_gain = 1.5, integral_time = 0.03, torque_limit = 30.0,
            sampling_frequency = 1000.0, at = (640, -30))
        add_block!(m, "rate", "control.rate_transition";
            name = "1 kHz to 5 kHz", Ts = 2e-4, at = (790, -30))
        add_block!(
            m, "inner", "library.synchronous_control"; name = "Torque and current control",
            resistance = 0.2, inductance_d = coil, inductance_q = coil, magnet_flux = flux,
            pole_pairs = 4, current_limit = 40.0, voltage_limit = 1.15, bandwidth = 800.0,
            sampling_frequency = 5000.0, calculation_delay = true, at = (930, -40))
        add_block!(m, "pulses", "library.bridge_modulator"; name = "Pulses, 5 kHz",
            common_mode = "space vector", frequency = 5000.0, at = (1120, -30))
        add_block!(m, "one", "control.selector"; name = "Phase a",
            index = [1], width = 3, at = (330, 420))
        add_block!(
            m, "bad", "library.distortion_measurement"; name = "Distortion of the voltage",
            at = (450, 410))
        scope!(m, "currents", "Currents from the grid", 330, 540, "meter.current")
        scope!(m, "voltages", "Voltages of the neighbours", 520, 540, "meter.voltage")
        scope!(m, "distortion", "Distortion, 0.05 is 5 %", 640, 420, "bad.distortion")
        scope!(m, "direct", "Voltage of the capacitor", 860, 420, "store.voltage")
        scope!(m, "speed", "Speed", 1110, 420, "motor.speed")
        scope!(m, "motor_currents", "Currents of the motor", 1290, 420, "motor.current")
        wire!(
            m, "wave.phases" => "grid.voltage", "grid.n" => "open.a", "grid.n" => "meter.n",
            "grid.abc" => "meter.abc1", "meter.abc2" => "choke.abc1", "choke.abc2" => "diodes.abc",
            "diodes.p" => "store.p", "diodes.n" => "earth.p", "store.n" => "earth.p",
            "store.p" => "inverter.p", "inverter.n" => "earth.p", "inverter.abc" => "motor.abc",
            "motor.shaft" => "brake.a", "load.y" => "brake.torque",
            "wanted.y" => "outer.speed_reference", "motor.speed" => "outer.speed",
            "outer.torque_reference" => "rate.u", "rate.y" => "inner.torque_reference",
            "motor.current" => "inner.current", "motor.angle" => "inner.angle",
            "motor.speed" => "inner.speed", "store.voltage" => "inner.supply_voltage",
            "inner.reference" => "pulses.reference", "pulses.gates" => "inverter.gates",
            "meter.voltage" => "one.u", "one.y" => "bad.signal")
        show!(m, "store", "voltage")
        show!(m, "motor", "speed", "angle", "current")
        experiment!(m; tStop = 0.24, outputInterval = 1e-4)
        demand!(m,
            (id = "speed", kind = "between",
                signal = "motor.speed", lower = 235.0, upper = 255.0),
            (id = "speed comes back", kind = "between",
                signal = "motor.speed", lower = 249.0,
                upper = 251.0, from = 0.22),
            (id = "direct voltage", kind = "between",
                signal = "store.voltage", lower = 440.0,
                upper = 620.0),
            (id = "motor current", kind = "magnitude",
                signal = "motor.current[1]", limit = 30.0),
            (id = "distorted", kind = "reach", signal = "bad.distortion", limit = 0.05),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/solar-plant-with-fault",
    let m = Model("A solar plant rides through a fault")
        coil, boost = 5e-3, 2e-3
        m.description = "Solar cells of 9 kW feed a grid at the end of a line. The controller looks for the voltage at which the cells give most. From 0.6 s to 0.75 s all phases of the line touch each other: the plant stays connected, supports the voltage with reactive current, takes less from the cells, and comes back. Both converters are described by mean values, without pulses."
        add_block!(m, "light", "control.constant"; name = "Light",
            value = 1000.0, unit = "W/m^2", at = (-20, 170))
        add_block!(m, "warm", "control.constant"; name = "Cells at 25 °C",
            value = 298.15, unit = "K", at = (-20, 260))
        add_block!(
            m, "cells", "library.solar_array"; name = "Solar cells", modules_in_series = 12,
            strings = 3, capacitance = 1e-4, start_voltage = 330.0, at = (120, 200))
        add_block!(m, "boost", "library.average_dc_converter";
            name = "Boost converter", kind = "boost",
            inductance = boost, coil_resistance = 0.05, supply_capacitance = 0.0, capacitance = 1e-3,
            start_voltage = 700.0, at = (290, 200))
        add_block!(
            m, "bridge", "library.average_bridge"; name = "Bridge", inductance = coil,
            resistance = 0.1, supply_capacitance = 0.0, at = (470, 200))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (300, 330))
        add_block!(m, "meter", "library.three_phase_meter";
            name = "Meter of the plant", at = (650, 200))
        add_block!(m, "near", "library.three_phase_impedance"; name = "Line, near part",
            resistance = 0.05, inductance = 2e-4, zero_resistance = 0.15,
            zero_inductance = 6e-4, at = (810, 200))
        add_block!(
            m, "when", "library.programmed_signal"; name = "Fault from 0.6 to 0.75 s",
            times = [0.0, 0.6, 0.75], values = [0.0, 1.0, 0.0], shape = "steps", at = (
                930, 70))
        add_block!(m, "fault", "library.three_phase_fault"; name = "Fault", phases = "abc",
            earth = false, resistance = 0.35, at = (960, 310))
        add_block!(m, "far", "library.three_phase_impedance"; name = "Line, far part",
            resistance = 0.2, inductance = 1.5e-3, zero_resistance = 0.6,
            zero_inductance = 4.5e-3, at = (1090, 200))
        add_block!(m, "grid", "library.three_phase_voltage_source";
            name = "Grid", resistance = 0.0,
            inductance = 0.0, at = (1250, 200))
        flip!(m, "grid")
        add_block!(m, "wave", "library.three_phase_sine";
            name = "400 V, 50 Hz", amplitude = 325.0, at = (1410, 190))
        flip!(m, "wave")
        add_block!(
            m, "open", "library.open_end"; name = "Star not earthed", at = (1390, 320))
        add_block!(m, "loop", "library.phase_locked_loop";
            name = "Phase-locked loop", at = (650, -10))
        flip!(m, "loop")
        add_block!(m, "wanted", "control.constant"; name = "Wanted direct voltage",
            value = 700.0, unit = "V", at = (60, 30))
        add_block!(m, "nothing", "control.constant"; name = "No reactive power",
            value = 0.0, unit = "var", at = (60, -70))
        add_block!(m, "control", "library.solar_plant_controller";
            name = "Controller of the plant",
            boost_inductance = boost, array_capacitance = 1e-4, start_voltage = 330.0,
            inductance = coil, resistance = 0.1, capacitance = 1e-3,
            calculation_delay = true, at = (330, -90))
        add_block!(m, "from_cells", "control.product";
            name = "Power of the cells", at = (150, 430))
        add_block!(m, "to_grid", "library.instantaneous_power";
            name = "Power into the grid", at = (650, 430))
        scope!(m, "powers", "Power of cells and grid", 930, 500,
            "from_cells.y", "to_grid.active", "to_grid.reactive")
        scope!(m, "search", "Voltage of the cells", 330, 430,
            "cells.voltage", "control.array_reference")
        scope!(m, "direct", "Direct voltage", 470, 430, "boost.output_voltage")
        scope!(m, "currents", "Currents of the plant", 930, 400, "meter.current")
        scope!(m, "voltages", "Voltages at the plant", 760, 570, "meter.voltage")
        wire!(m, "light.y" => "cells.light",
            "warm.y" => "cells.temperature", "cells.p" => "boost.in",
            "cells.n" => "earth.p", "boost.n" => "earth.p", "boost.out" => "bridge.p", "bridge.n" => "earth.p",
            "bridge.abc" => "meter.abc1", "meter.abc2" => "near.abc1", "near.abc2" => "fault.abc",
            "near.abc2" => "far.abc1", "when.value" => "fault.gate", "far.abc2" => "grid.abc",
            "wave.phases" => "grid.voltage", "grid.n" => "open.a", "meter.n" => "grid.n",
            "meter.voltage" => "loop.voltage", "loop.angle" => "control.angle",
            "loop.frequency" => "control.grid_frequency", "cells.voltage" => "control.array_voltage",
            "boost.coil_current" => "control.array_current", "wanted.y" => "control.direct_reference",
            "boost.output_voltage" => "control.direct_voltage", "meter.current" => "control.grid_current",
            "meter.voltage" => "control.grid_voltage", "nothing.y" => "control.reactive_power",
            "control.duty" => "boost.duty", "control.reference" => "bridge.reference",
            "cells.voltage" => "from_cells.u1", "cells.current" => "from_cells.u2",
            "meter.voltage" => "to_grid.voltage", "meter.current" => "to_grid.current")
        show!(m, "cells", "voltage", "current")
        show!(m, "boost", "coil_current", "output_voltage")
        experiment!(m; tStop = 1.0, outputInterval = 5e-4, reltol = 1e-6, abstol = 1e-4)
        demand!(m,
            (id = "best point", kind = "mean",
                signal = "from_cells.y", lower = 8.3e3, upper = 8.9e3,
                from = 0.4, to = 0.6),
            (id = "support", kind = "reach", signal = "to_grid.reactive", limit = 2.0e3),
            (id = "direct voltage", kind = "between",
                signal = "boost.output_voltage", lower = 640.0, upper = 800.0),
            (id = "current", kind = "magnitude", signal = "meter.current[1]", limit = 30.0),
            (id = "back again", kind = "mean",
                signal = "to_grid.active", lower = 8.0e3, upper = 9.0e3,
                from = 0.92, to = 1.0),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/timer-oscillator",
    let m = Model("A blinking light with a timer")
        m.description = "The capacitor is charged through both resistors and discharged through the lower one. The timer turns round at one and at two thirds of the supply, so the light is on for 0.693 (R1 + R2) C = 0.52 s and off for 0.693 R2 C = 0.33 s, whatever the supply is. Change the capacitor and count again."
        # The timer has all pins but those of its supply on the right. Each branch has a rail and a
        # ground of its own, so that the wires stay short.
        add_block!(m, "supply", "library.supply_rail";
            name = "9 V", voltage = 9.0, at = (40, 110))
        flip!(m, "supply")
        add_block!(m, "timer", "library.threshold_timer"; name = "Timer", at = (200, 120))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (110, 300))
        add_block!(m, "store", "library.capacitor"; name = "C, 10 µF",
            capacitance = 1e-5, at = (420, 0))
        add_block!(m, "earth_c", "electrical.ground"; name = "Ground", at = (560, 40))
        add_block!(m, "lower", "library.resistor"; name = "R2, 47 kΩ",
            resistance = 47e3, at = (420, 100))
        add_block!(m, "upper", "library.resistor"; name = "R1, 27 kΩ",
            resistance = 27e3, at = (600, 100))
        flip!(m, "lower")
        flip!(m, "upper")
        add_block!(m, "supply_r", "library.supply_rail";
            name = "9 V", voltage = 9.0, at = (760, 90))
        add_block!(m, "control", "library.open_end"; name = "Not used", at = (420, 190))
        add_block!(m, "series", "library.resistor"; name = "R3, 680 Ω",
            resistance = 680.0, at = (420, 300))
        add_block!(
            m, "light", "library.light_emitting_diode"; name = "Light", at = (580, 300))
        add_block!(m, "earth_l", "electrical.ground"; name = "Ground", at = (720, 340))
        show!(m, "store", "voltage")
        show!(m, "light", "current")
        scope!(m, "voltage", "Voltage of the capacitor", 900, 0, "store.voltage")
        scope!(m, "shine", "Current of the light", 900, 290, "light.current")
        wire!(m, "supply.v" => "timer.p", "timer.n" => "earth.p",
            "timer.trigger" => "store.p", "timer.threshold" => "store.p",
            "store.n" => "earth_c.p", "store.p" => "lower.n", "lower.p" => "upper.n",
            "timer.discharge" => "lower.p", "upper.p" => "supply_r.v",
            "timer.reset" => "supply_r.v", "timer.control" => "control.a",
            "timer.out" => "series.p", "series.n" => "light.anode",
            "light.cathode" => "earth_l.p")
        experiment!(m; tStop = 5.0, outputInterval = 2e-3)
        # Four periods from the first time that the light goes out: 1.0986 · 0.74 s = 0.813 s
        on, off = log(2) * 74e3 * 1e-5, log(2) * 47e3 * 1e-5
        current = (9.0 - 1.8) / (680 + 10 + 10)
        first_, period = log(3) * 74e3 * 1e-5, on + off
        demand!(m,
            (id = "share of the time with light",
                kind = "mean", signal = "light.current",
                from = first_, to = first_ + 4period,
                lower = 0.995 * current * on / period, upper = 1.005 * current * on /
                                                               period),
            (id = "dark before the end of a period",
                kind = "maximum", signal = "light.current",
                limit = 1e-6, from = first_ + 3period + 0.01, to = first_ + 3period + off -
                                                                   0.01),
            (id = "light after it", kind = "minimum", signal = "light.current",
                limit = 0.99current, from = first_ + 3period + off + 0.01,
                to = first_ + 4period - 0.01),
            (id = "thresholds", kind = "between", signal = "store.voltage",
                lower = 2.99, upper = 6.01, from = first_),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/stepper-motor",
    let m = Model("A stepper motor turns a load by half a turn")
        m.description = "Each pulse moves the motor on by 1.8 degrees, so 100 pulses make half a turn. The driver counts the pulses and switches its valves so that the currents stay near 2 A. After the last pulse the motor holds its place against the load, only a little behind the exact angle. With a larger inertia or faster pulses it loses steps, which the driver does not notice."
        add_block!(m, "pulses", "control.pulse"; name = "128 pulses/s", period = 1 / 128,
            duty = 0.5, delay = 1 / 32, at = (0, 0))
        add_block!(m, "end", "control.step"; name = "Stop after 100", time = 0.81,
            initial = 1.0, final = 0.0, at = (0, 90))
        add_block!(m, "steps", "control.product"; name = "Steps", at = (150, 40))
        add_block!(m, "on", "control.constant"; name = "Forward and on", value = 1.0,
            at = (150, 130))
        add_block!(m, "value", "control.constant"; name = "24 V", value = 24.0, unit = "V",
            at = (0, 220))
        add_block!(m, "supply", "library.voltage_source"; name = "Supply", at = (130, 230))
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (200, 340))
        add_block!(m, "driver", "library.stepper_motor_driver"; name = "Driver",
            stepping = "one winding", peak_current = 2.0, band = 0.1, at = (330, 100))
        add_block!(
            m, "motor", "library.stepper_motor"; name = "Stepper motor", at = (530, 100))
        add_block!(m, "wheel", "shaft.inertia"; name = "Load",
            J = 1e-4, b = 0.01, at = (700, 100))
        add_block!(m, "weight", "shaft.torque"; name = "Weight", at = (860, 100))
        flip!(m, "weight")
        add_block!(m, "pull", "control.constant"; name = "Pulls back", value = -0.1,
            unit = "N·m", at = (1000, 110))
        flip!(m, "pull")
        show!(m, "driver", "position")
        show!(m, "motor", "winding_current", "angle")
        scope!(
            m, "currents", "Currents of the windings", 480, 270, "motor.winding_current")
        scope!(m, "angle", "Angle of the shaft", 640, 270, "motor.angle")
        scope!(m, "count", "Pulses counted", 330, 270, "driver.position")
        wire!(
            m, "pulses.y" => "steps.u1", "end.y" => "steps.u2", "steps.y" => "driver.step",
            "on.y" => "driver.direction", "on.y" => "driver.enable", "value.y" => "supply.voltage",
            "supply.p" => "driver.p", "supply.n" => "driver.n", "supply.n" => "earth.p",
            "driver.a1" => "motor.a1", "driver.a2" => "motor.a2", "driver.b1" => "motor.b1",
            "driver.b2" => "motor.b2", "motor.shaft" => "wheel.shaft",
            "wheel.shaft" => "weight.shaft", "pull.y" => "weight.tau")
        experiment!(m; tStop = 1, outputInterval = 2e-4)
        demand!(m,
            (id = "all pulses counted", kind = "final", signal = "driver.position",
                target = 100, tolerance = 0.1),
            (id = "half a turn", kind = "final", signal = "motor.angle",
                target = 3.1416, tolerance = 0.005),
            (id = "current", kind = "magnitude",
                signal = "motor.winding_current[1]", limit = 2.2),
            (id = "balance", kind = "energy_balance"))
        m
    end)
put("electrical/wind-turbine",
    let m = Model("A wind turbine in a gust")
        m.description = "A turbine of 2 MW turns its generator without a gear. In weak wind the torque of the generator grows with the square of the speed, which keeps the blades where they take the most from the wind. In strong wind the torque stays at its rated value and the pitch of the blades holds the speed, also in a gust of 19 m/s."
        add_block!(m, "wind", "library.programmed_signal"; name = "Wind with a gust",
            times = [0.0, 5.0, 10.0, 25.0, 32.0, 45.0, 47.0, 49.0, 52.0],
            values = [8.0, 8.0, 10.0, 10.0, 14.0, 14.0, 19.0, 19.0, 14.0], at = (380, 40))
        add_block!(m, "turbine", "library.wind_turbine"; name = "Turbine", at = (560, 40))
        # the turbine loses 3.3 MW per radian when its blades begin to turn, and twice as much at 0.2 rad
        add_block!(m, "pitch", "library.pitch_controller"; name = "Pitch controller",
            sensitivity = 3.3e6, doubling_pitch = 0.2, at = (560, -80))
        flip!(m, "pitch")
        # at 8 m/s the best speed is 6.325 · 8 / 40 rad/s
        add_block!(m, "shaft", "library.shaft"; name = "Rotor and generator",
            inertia = 6e6, viscous_friction = 0.0, initial_speed = 1.265, at = (960, 50))
        # 3.412e5 = ½ ρ π R⁵ · 0.438 / 6.325³, and 1.0526e6 N·m are 2 MW at 1.9 rad/s
        add_block!(m, "law", "control.expression"; name = "Torque for the best speed",
            expr = "-min(3.412e5*u1^2, 1.0526e6)", n = 1, at = (-80, 200))
        add_block!(m, "supply", "control.constant"; name = "Direct voltage",
            value = 1100.0, unit = "V", at = (0, 320))
        add_block!(m, "control", "library.synchronous_control"; name = "Generator control",
            resistance = 2e-3, inductance_d = 5.5e-4, inductance_q = 5.5e-4,
            magnet_flux = 4.0, pole_pairs = 60, current_limit = 4000.0,
            voltage_limit = 1.15, bandwidth = 200.0, sampling_frequency = 1000.0,
            calculation_delay = true, at = (200, 200))
        add_block!(m, "inverter", "control.gain"; name = "Inverter, mean values",
            K = [550.0], unit = "V", at = (420, 210))
        add_block!(m, "generator", "library.permanent_magnet_machine"; name = "Generator",
            resistance = 2e-3, inductance_d = 5.5e-4, inductance_q = 5.5e-4,
            zero_inductance = 2e-4, magnet_flux = 4.0, pole_pairs = 60, at = (560, 200))
        add_block!(m, "brake", "control.gain"; name = "Holds back",
            K = [-1.0], unit = "N·m", at = (790, 200))
        add_block!(m, "power", "library.instantaneous_power";
            name = "Electrical power", at = (760, 320))
        scope!(m, "winds", "Wind", 1280, -80, "wind.value")
        scope!(m, "speeds", "Speed of the rotor", 1280, 0, "shaft.speed")
        scope!(m, "blades", "Pitch of the blades", 1280, 80, "pitch.pitch")
        scope!(
            m, "part", "Part taken from the wind", 1280, 160, "turbine.power_coefficient")
        scope!(m, "powers", "Powers",
            1280, 240, "turbine.power", "power.active")
        wire!(m, "wind.value" => "turbine.wind_speed", "shaft.speed" => "turbine.speed",
            "pitch.pitch" => "turbine.pitch", "shaft.speed" => "pitch.speed",
            "turbine.torque" => "shaft.torque", "shaft.speed" => "law.u1",
            "law.y" => "control.torque_reference", "supply.y" => "control.supply_voltage",
            "generator.current" => "control.current", "shaft.angle" => "control.angle",
            "shaft.speed" => "control.speed", "control.reference" => "inverter.u",
            "inverter.y" => "generator.voltage", "shaft.angle" => "generator.angle",
            "shaft.speed" => "generator.speed", "generator.torque" => "brake.u",
            "brake.y" => "shaft.load", "inverter.y" => "power.voltage",
            "generator.current" => "power.current")
        experiment!(m; tStop = 65, outputInterval = 0.01)
        demand!(m,
            (id = "best part", kind = "between", signal = "turbine.power_coefficient",
                lower = 0.435, upper = 0.4383, from = 18.0, to = 25.0,
                title = "In weak wind the blades take the most they can, a part of 0.438"),
            (id = "blades rest", kind = "magnitude", signal = "pitch.pitch",
                limit = 1e-6, to = 25.0, title = "In weak wind the blades are not turned"),
            (id = "gust", kind = "maximum", signal = "shaft.speed", limit = 2.09,
                title = "The speed never passes its rated value by more than 10 %"),
            (id = "speed", kind = "settling", signal = "shaft.speed", target = 1.9,
                tolerance = 0.01, from = 52.0, limit = 10.0,
                title = "After the gust the rated speed comes back"),
            # solved from the formula of the turbine for 2 MW at 14 m/s and 1.9 rad/s
            (id = "pitch", kind = "final", signal = "pitch.pitch", target = 0.2387,
                tolerance = 0.003, title = "The pitch at which 14 m/s give just 2 MW"),
            # 2 MW less 3/2 · 2 mΩ · (2924 A)²
            (id = "power", kind = "mean", signal = "power.active", lower = -1.98e6,
                upper = -1.97e6, from = 62.0,
                title = "2 MW less the heat in the windings, 26 kW"))
        m
    end)
put("electrical/island",
    let m = Model("Two converters keep an island alive")
        m.description = "No grid is there: a converter of 20 kW and one of 10 kW make the voltage of the island together. They do not talk to each other. The frequency falls a little with the power that each one gives, and because it is the same everywhere, the power is shared as 2 to 1. At 0.5 s a second load is switched on."
        add_block!(m, "set", "control.constant"; name = "No set power",
            value = 0.0, at = (-10, 210))
        add_block!(m, "value", "control.constant"; name = "700 V",
            value = 700.0, unit = "V", at = (170, 130))
        add_block!(m, "supply", "library.voltage_source"; name = "Direct voltage",
            steady = true, at = (310, 200))
        flip!(m, "supply")
        add_block!(m, "earth", "electrical.ground"; name = "Ground", at = (400, 290))
        for (k, size, R, y, name) in (
            ("one", 20e3, 0.1, 0, "20 kW"), ("two", 10e3, 0.2, 400, "10 kW"))
            add_block!(m, "control_$k", "library.grid_forming_controller";
                name = "Control, $name", rated_power = size, inertia_constant = 0.5,
                virtual_resistance = R, sampling_frequency = 2000.0, at = (180, y - 40))
            add_block!(m, k, "library.average_bridge"; name = "Converter, $name",
                inductance = 2e-3, resistance = 0.05, supply_capacitance = 0.0, at = (
                    470, y))
            show!(m, k, "current", "supply_voltage")
            wire!(m, "supply.p" => "$k.p", "supply.n" => "$k.n",
                "control_$k.reference" => "$k.reference",
                "$k.current" => "control_$k.current",
                "$k.supply_voltage" => "control_$k.direct_voltage",
                "set.y" => "control_$k.power_reference",
                "set.y" => "control_$k.reactive_reference")
        end
        add_block!(m, "meter", "library.three_phase_meter"; name = "Meter",
            neutral = false, at = (690, 200))
        add_block!(m, "load", "library.three_phase_rated_load"; name = "Load, 12 kW",
            active_power = [12e3], inductive_power = [4e3], at = (900, 100))
        add_block!(m, "when", "control.step"; name = "On at 0.5 s",
            time = 0.5, at = (740, 80))
        add_block!(
            m, "switch", "library.three_phase_switch"; name = "Switch", at = (880, 250))
        add_block!(m, "more", "library.three_phase_rated_load"; name = "Load, 9 kW",
            active_power = [9e3], inductive_power = [3e3], at = (1050, 250))
        add_block!(m, "rms", "library.rms_measurement"; name = "RMS values",
            channels = 3, frequency_input = true, at = (900, -60))
        scope!(m, "powers", "Powers",
            1280, -60, "control_one.active", "control_two.active")
        scope!(m, "frequencies", "Frequencies", 1280, 40,
            "control_one.frequency", "control_two.frequency")
        scope!(m, "voltages", "Line voltages, RMS", 1280, 140, "rms.rms")
        scope!(m, "currents", "Currents to the loads", 1280, 240, "meter.current")
        wire!(m, "one.abc" => "meter.abc1", "two.abc" => "meter.abc1",
            "supply.n" => "earth.p", "value.y" => "supply.voltage",
            "meter.abc2" => "load.abc", "meter.abc2" => "switch.abc1",
            "when.y" => "switch.gate", "switch.abc2" => "more.abc",
            "meter.line_voltage" => "rms.signal", "control_one.frequency" => "rms.frequency")
        experiment!(m; tStop = 1.0, outputInterval = 5e-4, reltol = 1e-6, abstol = 1e-5)
        ratio = "control_one.active / control_two.active"
        demand!(m,
            (id = "shared", kind = "settling", signal = ratio, target = 2.0,
                tolerance = 0.02, from = 0.05, to = 0.499, limit = 0.35,
                title = "20 kW and 10 kW share the first load as 2 to 1"),
            (id = "shared again", kind = "settling", signal = ratio, target = 2.0,
                tolerance = 0.02, from = 0.5, limit = 0.35,
                title = "They share the larger load in the same way"),
            # both worked out by hand from the droops, the coils and the loads
            (id = "frequency", kind = "final", signal = "control_one.frequency",
                target = 49.62, tolerance = 0.005, to = 0.499,
                title = "2 % of 50 Hz for the full 30 kW: 49.62 Hz with the first load"),
            (id = "lower frequency", kind = "final", signal = "control_two.frequency",
                target = 49.355, tolerance = 0.005,
                title = "49.355 Hz with both loads, the same at the other converter"),
            (id = "voltage", kind = "between", signal = "rms.rms[1]", lower = 380.0,
                upper = 400.0, from = 0.1,
                title = "The voltage stays within 5 % below 400 V"),
            (id = "last voltage", kind = "final", signal = "rms.rms[1]",
                target = 382.8, tolerance = 0.5,
                title = "The voltage that droops and coils leave with both loads"),
            (id = "balance", kind = "energy_balance"))
        m
    end)
println(length(DONE), " example files written")
