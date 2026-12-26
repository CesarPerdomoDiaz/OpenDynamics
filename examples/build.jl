# Regenerates every example and lab file, checks it and runs it once.
#   julia --project=bridge examples/build.jl
# The files are ordinary models: this script only spares drawing them by hand after a format change.
using OpenDynamics
const HERE = @__DIR__
prof(t, v; kw...) = Dict{String,Any}("t" => collect(Float64, t), "v" => collect(Float64, v), (String(k) => x for (k, x) in kw)...)
wire!(m, ps...) = foreach(p -> connect!(m, p), ps)
note!(m, id, text, x, y; w=320) = (add_block!(m, id, "core.note"; name="Note", text, at=(x, y)); m.layout[id]["w"] = w)
wide!(m, id, w) = (m.layout[id]["w"] = w)
show!(m, id, probes...) = (m.layout[id]["shown"] = collect(probes))
flip!(m, id) = (m.layout[id]["flip"] = true)
const DONE = String[]
function put(rel, m; run=true, want=:success)
    file = joinpath(HERE, split(rel, '/')...) * ".od.json"
    mkpath(dirname(file))
    m.id = replace(basename(rel), r"[^A-Za-z0-9]+" => "-")
    bad = filter(d -> d.severity !== :info, check(m))
    run && !isempty(bad) && error("$rel: $(join(bad, "; "))")
    if run
        r = simulate(m)
        r.status === want || error("$rel: $(r.status) $(r.message)")
        println(rpad(rel, 44), r.status, "  ", length(r.t), " samples  residual ", get(r.ledger, "relativeResidual", "–"))
    else
        println(rpad(rel, 44), "left unfinished on purpose")
    end
    savemodel(file, m); rm(file * ".bak"; force=true)
    push!(DONE, rel)
    return m
end

# ---------------------------------------------------------------- Lab 1: a first feedback loop
function loop(name, desc; K=2.0, feedback=true, scope=true)
    m = Model(name); m.description = desc
    add_block!(m, "ref", "control.step"; name="Reference", at=(0, 70))
    add_block!(m, "err", "control.sum"; name="Error", signs="+-", at=(170, 80))
    add_block!(m, "gain", "control.gain"; name="Controller", K, at=(280, 70))
    add_block!(m, "plant", "control.first_order"; name="Plant", at=(430, 70))
    scope && add_block!(m, "scope", "control.scope"; name="Scope", at=(640, 70))
    wire!(m, "ref.y" => "err.u1", "err.y" => "gain.u", "gain.y" => "plant.u")
    feedback && connect!(m, "plant.y" => "err.u2")
    scope && connect!(m, "plant.y" => "scope.u1")
    experiment!(m; tStop=5, outputInterval=0.01)
    return m
end
put("labs/lab1-starter", let m = loop("Lab 1 starter", "Close the loop: connect the plant output to the negative input of Error, then run."; feedback=false)
        note!(m, "todo", "1. Predict the final value for K = 2.\n2. Connect Plant to the − input of Error.\n3. Run, tick Keep, set K = 4, run again.", 0, 200)
        m
    end; run=false)
put("labs/lab1-solution", loop("Lab 1 solution: proportional control", "A proportional controller around a first-order plant. The exact response is K/(1+K)·(1 − exp(−(1+K)t)), so an error of 1/(1+K) always remains."))
put("labs/lab1-pi", let m = Model("Lab 1 solution: PI with a limited actuator")
        m.description = "Integral action removes the steady error. The actuator limit slows the rise; anti-windup prevents the overshoot that the limit would otherwise cause."
        add_block!(m, "ref", "control.step"; name="Reference", at=(0, 50))
        for (k, aw, y0) in (("a", "conditional", 40), ("b", "none", 190))
            nm = k == "a" ? "with anti-windup" : "without"
            add_block!(m, "pi$k", "control.pid"; name="PI $nm", Kp=2.0, Ki=6.0, Kd=0.0, lower=-1.2, upper=1.2, antiwindup=aw, at=(190, y0))
            add_block!(m, "plant$k", "control.first_order"; name="Plant " * uppercase(k), at=(380, y0 + 10))
            wire!(m, "ref.y" => "pi$k.r", "pi$k.u" => "plant$k.u", "plant$k.y" => "pi$k.y")
        end
        add_block!(m, "out", "control.scope"; name="Outputs", n=2, at=(610, 60)); add_block!(m, "act", "control.scope"; name="Actuator", n=2, at=(610, 220))
        wire!(m, "planta.y" => "out.u1", "plantb.y" => "out.u2", "pia.u" => "act.u1", "pib.u" => "act.u2")
        experiment!(m; tStop=8, outputInterval=0.01)
        m
    end)

# ---------------------------------------------------------------- Control examples
put("control/sampled-loop", let m = Model("Sampled controller")
        m.description = "A continuous integrator controlled through a 0.1 s sample and hold. Between samples the controller output is constant; at the samples x[k] = 1 − 0.9ᵏ."
        add_block!(m, "one", "control.constant"; name="Reference", value=1, at=(0, 70)); add_block!(m, "err", "control.sum"; name="Error", at=(170, 80))
        add_block!(m, "hold", "control.zoh"; name="Sample and hold", Ts=0.1, at=(280, 70)); add_block!(m, "int", "control.integrator"; name="Integrator", at=(430, 70)); add_block!(m, "scope", "control.scope"; name="Scope", n=2, at=(640, 70))
        wire!(m, "one.y" => "err.u1", "err.y" => "hold.u", "hold.y" => "int.u", "int.y" => "err.u2", "int.y" => "scope.u1", "hold.y" => "scope.u2")
        experiment!(m; tStop=5, outputInterval=0.01)
        m
    end)
put("control/motor-speed", let m = Model("Motor speed control")
        m.description = "A sampled PI controller with a 24 V limit drives a DC motor. A load torque arrives at 6 s. Try Ki = 0, or a longer sample time."
        add_block!(m, "ref", "control.step"; name="Speed reference", final=60.0, time=0.5, unit="rad/s", at=(0, 40))
        add_block!(m, "pi", "control.discrete_pid"; name="Speed controller", Kp=0.3, Ki=0.8, Kd=0.0, Ts=0.01, lower=-24.0, upper=24.0, antiwindup="conditional", at=(170, 40))
        add_block!(m, "load", "control.step"; name="Load torque", time=6.0, final=0.05, unit="N·m", at=(340, 180))
        add_block!(m, "motor", "control.dc_motor"; name="Motor", at=(520, 50))
        add_block!(m, "speed", "control.scope"; name="Speed", n=2, at=(760, 20)); add_block!(m, "elec", "control.scope"; name="Current", at=(760, 130))
        wire!(m, "ref.y" => "pi.r", "pi.u" => "motor.v", "load.y" => "motor.tau", "motor.w" => "pi.y", "motor.w" => "speed.u1", "ref.y" => "speed.u2", "motor.i" => "elec.u1")
        experiment!(m; tStop=10, outputInterval=0.01)
        m
    end)
put("control/pendulum", let m = Model("Balancing a pendulum")
        m.description = "State feedback designed by LQR on the linearised pendulum. The motor can give 0.4 N·m at most. Set the initial angle to 0.6 rad: gravity then needs 0.55 N·m, and no gain can save it. The linear design says nothing about that limit."
        A = [0.0 1.0; 9.81/0.5 -0.01/(0.2*0.25)]; B = [0.0; 1/(0.2*0.25);;]
        K = round.(lqr(A, B, [10.0 0; 0 1.0], fill(1.0, 1, 1)).K; digits=4)
        add_block!(m, "fb", "control.state_feedback"; name="LQR feedback", K, states="angle, speed", at=(0, 60)); add_block!(m, "lim", "control.saturation"; name="Torque limit", lower=-0.4, upper=0.4, at=(170, 60))
        add_block!(m, "pend", "control.pendulum"; name="Pendulum", theta0=0.3, at=(330, 50)); add_block!(m, "scope", "control.scope"; name="Angle", at=(560, 20)); add_block!(m, "torque", "control.scope"; name="Torque", at=(560, 160))
        wire!(m, "fb.u" => "lim.u", "lim.y" => "pend.tau", "pend.x" => "fb.x", "pend.theta" => "scope.u1", "lim.y" => "torque.u1")
        experiment!(m; tStop=4, outputInterval=0.005)
        m
    end)
put("control/rc-circuit", let m = Model("RC circuit")
        m.description = "A physical network. Pins carry voltage and current together, unlike signal wires, so the source, resistor and capacitor equations are solved at once."
        add_block!(m, "step", "control.step"; name="1 V step", unit="V", at=(0, 0)); add_block!(m, "gnd1", "electrical.ground"; name="Ground", at=(130, 140)); add_block!(m, "src", "electrical.voltage_source"; name="Source", at=(190, 80)); flip!(m, "src")
        add_block!(m, "r", "electrical.resistor"; name="R", R=(1, "kΩ"), at=(330, 80)); add_block!(m, "c", "electrical.capacitor"; name="C", C=(1, "mF"), at=(480, 80)); add_block!(m, "gnd2", "electrical.ground"; name="Ground", at=(600, 140))
        add_block!(m, "vm", "electrical.voltmeter"; name="Capacitor voltage", at=(480, 180)); add_block!(m, "scope", "control.scope"; name="Scope", at=(640, 220))
        flip!(m, "src")
        wire!(m, "step.y" => "src.u", "src.n" => "gnd1.p", "src.p" => "r.p", "r.n" => "c.p", "c.n" => "gnd2.p", "vm.p" => "c.p", "vm.n" => "c.n", "vm.v" => "scope.u1")
        experiment!(m; tStop=6, outputInterval=0.01)
        m
    end)

# ---------------------------------------------------------------- Lab 2 and the microgrid examples
const AWE = prof([0, 15, 45, 65, 85], [0, 6000, 0, -2000, 0]; period=100.0)
function microgrid(name, desc; busw=720, y=140)
    m = Model(name); m.description = desc
    add_block!(m, "bus", "microgrid.bus"; name="DC bus", at=(60, y)); wide!(m, "bus", round(Int, busw * 11 / 180) * 20)
    return m
end
across(x) = round(Int, (80 + (x - 80) * 11 / 9) / 10) * 10          # columns, 220 units apart
function device!(m, id, type, x, y; kw...)
    add_block!(m, id, "microgrid." * type; at=(across(x), y), kw...)
    y < 100 && flip!(m, id)
    connect!(m, "$id.bus" => "bus.bus")
end
scopeof!(m, id, name, x, y, sigs...) = (add_block!(m, id, "control.scope"; name, n=length(sigs), at=(across(x), y)); foreach(((k, s),) -> connect!(m, s => "$id.u$k"), enumerate(sigs)))

function lab2(name, desc; sc)
    m = microgrid(name, desc; busw=sc ? 720 : 560)
    device!(m, "load", "load", 80, 230; name="Load step", profile=prof([0, 20, 40], [1000, 4500, 1000]))
    device!(m, "bat", "battery", 260, 230; name="Battery")
    sc && device!(m, "sc", "supercapacitor", 440, 230; name="Supercapacitor")
    device!(m, "ems", "ems", sc ? 620 : 440, 230; name="Energy management", policy=sc ? "hybrid" : "rule")
    x = sc ? 860 : 700
    scopeof!(m, "volt", "Bus voltage", x, 110, "bus.v")
    scopeof!(m, "power", "Branch power", x, 340, (sc ? ("load.p", "bat.p", "sc.p") : ("load.p", "bat.p"))...)
    experiment!(m; tStop=100, outputInterval=0.02, reltol=1e-7, abstol=1e-9)
    return m
end
put("labs/lab2-starter", lab2("Lab 2 starter: battery-only DC bus", "The battery alone carries a 3.5 kW load step. Add a supercapacitor branch and compare."; sc=false))
put("labs/lab2-solution", lab2("Lab 2 solution: hybrid storage", "The supercapacitor takes the fast part of the step and the battery follows slowly. Compare the final stored energies before calling it better."; sc=true))

function awe(name, desc; sc=true, V0=100.0, extra=nothing, ems...)
    m = microgrid(name, desc; busw=sc ? 900 : 720)
    device!(m, "wind", "generator", 80, 230; name="Wind system", profile=AWE)
    device!(m, "load", "load", 260, 230; name="Constant load", profile=extra === nothing ? prof([0], [1400]) : prof([0, 148, 168], [1400, 1400 + extra, 1400]))
    device!(m, "bat", "battery", 440, 230; name="Battery")
    sc && device!(m, "sc", "supercapacitor", 620, 230; name="Supercapacitor", V0)
    device!(m, "ems", "ems", sc ? 800 : 620, 230; name="Energy management", ems...)
    x = sc ? 1040 : 860
    scopeof!(m, "volt", "Bus voltage", x, 110, "bus.v")
    scopeof!(m, "power", "Branch power", x, 340, (sc ? ("wind.p", "bat.p", "sc.p") : ("wind.p", "bat.p"))...)
    experiment!(m; tStop=1000, outputInterval=0.1, reltol=1e-7, abstol=1e-9)
    return m
end
const SYN = " Synthetic profile: 30 s at +6 kW, 20 s at −2 kW in every 100 s cycle."
put("microgrid/awe-battery-only", awe("Wind cycle, battery only", "One battery absorbs a cyclic wind generator." * SYN; sc=false, policy="rule"))
put("microgrid/awe-hybrid", awe("Wind cycle, hybrid storage", "Slow demand goes to the battery, the rest to the supercapacitor." * SYN; policy="hybrid"))
put("microgrid/awe-predictive", awe("Wind cycle, predictive supervision", "A rolling plan every 5 s, forecasting that the last cycle repeats. It uses past measurements only." * SYN; policy="predictive", step=5.0, horizon=20, forecast="periodic", period=100.0, peak=0.05))
put("microgrid/awe-constrained", awe("Wind cycle, constrained", "The supercapacitor starts almost empty and 5 kW of extra load arrives at 148 s for 20 s, while the wind system is reeling in and consumes power itself. All demand is still served, with the supercapacitor near 78 A and the battery close to its 25 A limit. Delete the supercapacitor and set the policy to rule to see about 11 Wh go unserved." * SYN; V0=62.0, extra=5000.0, policy="hybrid"))
put("microgrid/one-day-dispatch", let m = microgrid("One day of energy dispatch", "A house with PV, a battery and a time-of-use tariff at 15-minute intervals. Switch the policy to rule: the cost falls from 1.13 to 0.96, but only because the day then ends with an empty battery instead of the 30 % it began with. The forecast is perfect, so the plan is a bound, not a promise."; busw=900)
        h(v) = v .* 3600
        device!(m, "pv", "pv", 80, 230; name="PV", profile=prof(h(6:0.5:18.5), [round(4000 * sin(pi * (k - 6) / 12.5)^2) for k in 6:0.5:18.5]))
        device!(m, "load", "load", 260, 230; name="House", sheddable=0.0, profile=prof(h([0, 6, 8, 12, 14, 18, 22]), [300, 1500, 500, 1200, 500, 2500, 600]))
        device!(m, "bat", "store", 440, 230; name="Battery", energy=8.0, soc0=0.3, Pmax=3000.0)
        device!(m, "grid", "grid", 620, 230; name="Grid", importmax=4000.0, exportmax=4000.0, price=prof(h([0, 7, 18, 22]), [0.12, 0.22, 0.38, 0.12]), feedin=prof([0], [0.05]))
        device!(m, "ems", "ems", 800, 230; name="Energy management", policy="predictive", step=900.0, horizon=96, forecast="perfect", terminal=1.0, terminalprice=0.5)
        scopeof!(m, "power", "Power", 1040, 230, "pv.p", "load.p", "bat.p", "grid.p"); scopeof!(m, "level", "Battery level", 1040, 390, "bat.soc")
        experiment!(m; mode="dispatch", dispatchInterval=900, tStop=86400)
        m
    end)
put("microgrid/branch-taken-apart", let m = microgrid("A storage branch taken apart", "The Battery block on the left and the converter with its cell on the right contain the same equations. Open the subsystem to see inside."; busw=720)
        device!(m, "load", "load", 80, 230; name="Load", profile=prof([0, 5], [1000, 3000])); device!(m, "bat", "battery", 260, 230; name="Battery")
        add_block!(m, "branch", "core.subsystem"; name="Battery branch", at=(across(440), 220))
        add_block!(m, "branch/dc", "core.inport"; name="DC", kind="power", label="DC", at=(0, 60)); add_block!(m, "branch/conv", "microgrid.converter"; name="Converter", at=(160, 100)); add_block!(m, "branch/cell", "microgrid.battery_cell"; name="Cell", at=(400, 110))
        wire!(m, "branch/dc.t" => "branch/conv.bus", "branch/conv.i" => "branch/cell.i", "branch/cell.v" => "branch/conv.v", "branch/cell.status" => "branch/conv.status", "branch.dc" => "bus.bus")
        device!(m, "ems", "ems", 640, 230; name="Energy management", policy="rule")
        scopeof!(m, "volt", "Bus voltage", 860, 110, "bus.v")
        experiment!(m; tStop=20, outputInterval=0.01)
        m
    end)
put("microgrid/reversible-drive", let m = microgrid("Reversible drive", "The shaft torque reverses at 3 s: the machine changes from motor to generator and the current in the bus changes sign. A battery holds the bus."; busw=560)
        device!(m, "drive", "drive", 80, 230; name="Drive", w0=100.0, J=2.0)
        add_block!(m, "iref", "control.step"; name="Current reference", time=3.0, initial=10.0, final=-10.0, unit="A", at=(-120, 230)); add_block!(m, "shaft", "control.step"; name="Shaft torque", time=3.0, initial=-14.0, final=14.0, unit="N·m", at=(-120, 330))
        wire!(m, "iref.y" => "drive.iref", "shaft.y" => "drive.shaft")
        device!(m, "bat", "battery", 300, 230; name="Battery"); device!(m, "ems", "ems", 480, 230; name="Energy management", policy="rule")
        scopeof!(m, "volt", "Bus voltage", 700, 110, "bus.v"); scopeof!(m, "mech", "Speed", 700, 230, "drive.w"); scopeof!(m, "power", "Bus power", 700, 340, "drive.p", "bat.p")
        experiment!(m; tStop=6, outputInterval=0.005)
        m
    end)
println(length(DONE), " example files written")
