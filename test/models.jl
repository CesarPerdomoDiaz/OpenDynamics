# Reference models shared by the tests, the fixtures and the examples.
module RefModels
using OpenDynamics

function wire!(m, ps...; within = "")
    for p in ps
        connect!(m, p; within)
    end
    return m
end

"C01: unit step, y' = -y + u, u = K(1 - y)."
function first_loop(K = 2)
    m = Model("First loop"; id = "first-loop")
    m.description = "A proportional controller around a first-order plant. The exact response is K/(1+K)·(1 − exp(−(1+K)t))."
    add_block!(m, "ref", "control.step"; name = "Reference", at = (0, 70))
    add_block!(m, "err", "control.sum"; name = "Error", signs = "+-", at = (170, 80))
    add_block!(m, "gain", "control.gain"; name = "Controller", K, at = (280, 70))
    add_block!(m, "plant", "control.first_order"; name = "Plant",
        K = 1, tau = 1, x0 = 0, at = (430, 70))
    add_block!(m, "scope", "control.scope"; name = "Scope", at = (640, 70))
    wire!(m, "ref.y" => "err.u1", "err.y" => "gain.u", "gain.y" => "plant.u",
        "plant.y" => "err.u2", "plant.y" => "scope.u1")
    experiment!(m; tStop = 5, outputInterval = 0.01)
    return m
end

"C03: dx/dt = u, u[k] = 1 - x[k], held for 0.1 s."
function sampled_integrator()
    m = Model("Sampled integrator"; id = "sampled-integrator")
    add_block!(m, "one", "control.constant"; name = "Reference", value = 1, at = (0, 70))
    add_block!(m, "err", "control.sum"; name = "Error", signs = "+-", at = (170, 80))
    add_block!(m, "hold", "control.zoh"; name = "Sample and hold", Ts = 0.1, at = (280, 70))
    add_block!(m, "int", "control.integrator"; name = "Integrator", x0 = 0, at = (430, 70))
    add_block!(m, "scope", "control.scope"; name = "Scope", n = 2, at = (640, 60))
    wire!(m, "one.y" => "err.u1", "err.y" => "hold.u", "hold.y" => "int.u",
        "int.y" => "err.u2", "int.y" => "scope.u1", "hold.y" => "scope.u2")
    experiment!(m; tStop = 1, outputInterval = 0.01)
    return m
end

"C04: two clocks sampling one step through unit delays."
function two_clocks(; fast = "fast", slow = "slow", src = "src")
    m = Model("Two clocks"; id = "two-clocks")
    add_block!(m, src, "control.step"; time = 0.1)
    add_block!(m, fast, "control.unit_delay"; Ts = (20, "ms"), x0 = 0)
    add_block!(m, slow, "control.unit_delay"; Ts = (50, "ms"), x0 = 0)
    add_block!(m, "scope", "control.scope"; n = 2)
    wire!(m, "$src.y" => "$fast.u", "$src.y" => "$slow.u",
        "$fast.y" => "scope.u1", "$slow.y" => "scope.u2")
    experiment!(m; tStop = 1, outputInterval = 0.01)
    return m
end

"C05: the reference motor at constant voltage without load."
function motor_open(V = 12)
    m = Model("DC motor at constant voltage"; id = "motor-open")
    add_block!(m, "supply", "control.constant"; name = "Supply",
        value = V, unit = "V", at = (0, 60))
    add_block!(m, "motor", "control.dc_motor"; name = "Motor", at = (180, 50))
    add_block!(m, "scope", "control.scope"; name = "Scope", n = 2, at = (420, 50))
    wire!(m, "supply.y" => "motor.v", "motor.w" => "scope.u1", "motor.i" => "scope.u2")
    experiment!(m; tStop = 20, outputInterval = 0.05)
    return m
end

"C06: saturating PI with conditional integration."
function saturating_pi(; Kp = 1, Ki = 1)
    m = Model("Saturating PI"; id = "saturating-pi")
    add_block!(m, "err", "control.step"; time = 1.0, initial = 2, final = 0)
    add_block!(m, "zero", "control.constant"; value = 0)
    add_block!(m, "pi", "control.discrete_pid"; Kp, Ki, Kd = 0, Ts = 0.1, lower = -1,
        upper = 1, antiwindup = "conditional", method = "forward")
    add_block!(m, "scope", "control.scope")
    wire!(m, "err.y" => "pi.r", "zero.y" => "pi.y", "pi.u" => "scope.u1")
    experiment!(m; tStop = 2, outputInterval = 0.05)
    return m
end

"P01: 1 V step into 1 kOhm and 1 mF."
function rc_circuit()
    m = Model("RC circuit"; id = "rc-circuit")
    m.description = "A physical network: pins carry voltage and current together, unlike signal wires."
    add_block!(m, "step", "control.step"; name = "1 V step", unit = "V", at = (0, 100))
    add_block!(m, "src", "electrical.voltage_source"; name = "Source", at = (160, 100))
    add_block!(m, "r", "electrical.resistor"; name = "R", R = (1, "kΩ"), at = (330, 20))
    add_block!(m, "c", "electrical.capacitor"; name = "C", C = (1, "mF"), at = (500, 100))
    add_block!(m, "vm", "electrical.voltmeter"; name = "Capacitor voltage", at = (640, 100))
    add_block!(m, "gnd", "electrical.ground"; name = "Ground", at = (330, 230))
    add_block!(m, "scope", "control.scope"; name = "Scope", at = (800, 100))
    wire!(m, "step.y" => "src.u", "src.p" => "r.p", "r.n" => "c.p", "c.p" => "vm.p",
        "c.n" => "gnd.p", "src.n" => "gnd.p", "vm.n" => "gnd.p", "vm.v" => "scope.u1")
    experiment!(m; tStop = 1, outputInterval = 0.01)
    return m
end
end
