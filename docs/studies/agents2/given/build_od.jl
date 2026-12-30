# Draws both systems as OpenDynamics models.   julia --project=<editor/server> build_od.jl <output folder>
using OpenDynamics
wire!(m, ps...) = foreach(p -> connect!(m, p), ps)
function linemodel()
    m = Model("Coating line"); m.description = "Five driven rollers and four web spans. See SPEC.md."
    r = [0.10, 0.12, 0.15, 0.12, 0.10]; J = [0.15, 0.30, 0.60, 0.30, 0.15]; b = [0.05, 0.06, 0.10, 0.06, 0.05]; k = [1.2, 1.2, 1.5, 1.2, 1.2]
    R = [0.8, 0.8, 0.6, 0.8, 0.8]; L = [8, 8, 6, 8, 8] ./ 1000; Kp = [4, 6, 8, 6, 4]; Ki = [40, 50, 60, 50, 40]
    len = [1.5, 4.0, 3.0, 1.5]; Tset = [100, 60, 90, 120]; Kpt = [4e-4, 8e-4, 6e-4, 4e-4]; Kit = [8e-4, 1.2e-3, 1.0e-3, 8e-4]
    names = ["Infeed", "Coater", "Dryer", "Cooler", "Outfeed"]
    add_block!(m, "line", "control.profile"; name="Line speed", data=Dict{String,Any}("t" => [0.0, 1.0, 5.0, 14.0], "v" => [0.0, 0.0, 2.0, 2.0], "interp" => "linear"))
    add_block!(m, "unwinder", "control.constant"; name="Unwinder tension", value=80.0)
    add_block!(m, "winder", "control.step"; name="Winder tension", time=9.0, initial=110.0, final=140.0)
    for j in 1:5
        d = "drive$j"
        add_block!(m, d, "core.subsystem"; name="$(names[j]) drive")
        for (id, lab) in (("ref", "speed reference"), ("before", "tension before"), ("after", "tension after")); add_block!(m, "$d/$id", "core.inport"; name=lab, label=lab); end
        add_block!(m, "$d/to_w", "control.gain"; name="1/r", K=1 / r[j], unit="rad/s")
        add_block!(m, "$d/speed", "control.discrete_pid"; name="Speed controller", Kp=Kp[j], Ki=Ki[j], lower=-60.0, upper=60.0, unit="V", Ts=0.005)
        add_block!(m, "$d/motor", "control.dc_motor"; name="Motor and roller", R=R[j], L=L[j], J=J[j], b=b[j], k=k[j])
        add_block!(m, "$d/force", "control.sum"; name="Net web force", signs="+-")
        add_block!(m, "$d/lever", "control.gain"; name="r", K=r[j], unit="N·m")
        add_block!(m, "$d/to_v", "control.gain"; name="r", K=r[j])
        add_block!(m, "$d/v", "core.outport"; name="web speed", label="web speed")
        wire!(m, "$d/ref.y" => "$d/to_w.u", "$d/to_w.y" => "$d/speed.r", "$d/motor.w" => "$d/speed.y", "$d/speed.u" => "$d/motor.v",
            "$d/before.y" => "$d/force.u1", "$d/after.y" => "$d/force.u2", "$d/force.y" => "$d/lever.u", "$d/lever.y" => "$d/motor.tau", "$d/motor.w" => "$d/to_v.u", "$d/to_v.y" => "$d/v.u")
    end
    for s in 1:4
        d = "span$s"
        add_block!(m, d, "core.subsystem"; name="Web span $s")
        for (id, lab) in (("v_in", "speed in"), ("v_out", "speed out"), ("inflow", "tension of entering web")); add_block!(m, "$d/$id", "core.inport"; name=lab, label=lab); end
        add_block!(m, "$d/draw", "control.sum"; name="Speed difference", signs="+-")
        add_block!(m, "$d/EA", "control.gain"; name="Stiffness EA", K=30000.0)
        add_block!(m, "$d/enter", "control.product"; name="Tension carried in", ops="**")
        add_block!(m, "$d/leave", "control.product"; name="Tension carried out", ops="**")
        add_block!(m, "$d/sum", "control.sum"; name="Balance", signs="++-")
        add_block!(m, "$d/perlength", "control.gain"; name="1/length", K=1 / len[s])
        add_block!(m, "$d/tension", "control.integrator"; name="Tension", x0=Float64(Tset[s]))
        add_block!(m, "$d/T", "core.outport"; name="tension", label="tension")
        wire!(m, "$d/v_out.y" => "$d/draw.u1", "$d/v_in.y" => "$d/draw.u2", "$d/draw.y" => "$d/EA.u", "$d/v_in.y" => "$d/enter.u1", "$d/inflow.y" => "$d/enter.u2", "$d/v_out.y" => "$d/leave.u1", "$d/tension.y" => "$d/leave.u2",
            "$d/EA.y" => "$d/sum.u1", "$d/enter.y" => "$d/sum.u2", "$d/leave.y" => "$d/sum.u3", "$d/sum.y" => "$d/perlength.u", "$d/perlength.y" => "$d/tension.u", "$d/tension.y" => "$d/T.u")
        add_block!(m, "sensor$s", "control.first_order"; name="Load cell $s", K=1.0, tau=0.05, x0=Float64(Tset[s]))
        add_block!(m, "setpoint$s", "control.constant"; name="Set tension $s", value=Float64(Tset[s]))
        add_block!(m, "tension$s", "control.discrete_pid"; name="Tension controller $s", Kp=Kpt[s], Ki=Kit[s], lower=-0.05, upper=0.05, Ts=0.02)
        add_block!(m, "hold$s", "control.rate_transition"; name="Trim $s for the speed loops", Ts=0.005); connect!(m, "tension$s.u" => "hold$s.u")
        add_block!(m, "ref$(s+1)", "control.sum"; name="Speed reference $(s+1)", signs="+"^(s + 1))
        wire!(m, "$d.T" => "sensor$s.u", "setpoint$s.y" => "tension$s.r", "sensor$s.y" => "tension$s.y", "drive$s.v" => "$d.v_in", "drive$(s+1).v" => "$d.v_out")
    end
    T(s) = s == 0 ? "unwinder.y" : s == 5 ? "winder.y" : "span$s.T"
    for j in 1:5; wire!(m, T(j - 1) => "drive$j.before", T(j) => "drive$j.after"); end
    for s in 1:4
        connect!(m, T(s - 1) => "span$s.inflow"); connect!(m, "line.y" => "ref$(s+1).u1")
        for q in 1:s; connect!(m, "hold$q.y" => "ref$(s+1).u$(q+1)"); end
        connect!(m, "ref$(s+1).y" => "drive$(s+1).ref")
    end
    connect!(m, "line.y" => "drive1.ref")
    add_block!(m, "tensions", "control.scope"; name="Tensions", n=4); foreach(s -> connect!(m, "span$s.T" => "tensions.u$s"), 1:4)
    add_block!(m, "speeds", "control.scope"; name="Web speeds", n=5); foreach(j -> connect!(m, "drive$j.v" => "speeds.u$j"), 1:5)
    experiment!(m; tStop=14, outputInterval=0.005)
    return arrange!(m)
end
function netmodel()
    m = Model("DC network"); m.description = "Five buses, two droop-controlled sources, constant-power loads. See SPEC.md."
    C = [2.0, 1.5, 1.2, 1.5, 1.0] ./ 1000
    add_block!(m, "gnd", "electrical.ground"; name="Return conductor")
    for j in 1:5
        add_block!(m, "bus$j", "electrical.capacitor"; name="Bus $j", C=C[j], x0=380.0); wire!(m, "bus$j.n" => "gnd.p")
    end
    for (c, a, b, R, L) in ((1, 1, 2, 0.04, 60e-6), (2, 2, 3, 0.05, 80e-6), (3, 3, 4, 0.06, 90e-6), (4, 2, 5, 0.05, 70e-6))
        add_block!(m, "cable$(c)R", "electrical.resistor"; name="Cable $c R", R); add_block!(m, "cable$(c)L", "electrical.inductor"; name="Cable $c L", L)
        wire!(m, "bus$a.p" => "cable$(c)R.p", "cable$(c)R.n" => "cable$(c)L.p", "cable$(c)L.n" => "bus$b.p")
    end
    for (s, nm, bus, V0, Rd, tau, Rs, Ls) in (("rectifier", "Rectifier", 1, 385.0, 0.10, 2e-3, 0.02, 50e-6), ("battery", "Battery", 4, 385.0, 0.20, 4e-3, 0.03, 60e-6))
        add_block!(m, "$(s)_V0", "control.constant"; name="$nm V0", value=V0, unit="V")
        add_block!(m, "$(s)_sum", "control.sum"; name="$nm droop", signs="+-")
        add_block!(m, "$(s)_Rd", "control.gain"; name="$nm Rd", K=Rd, unit="V")
        add_block!(m, "$(s)_E", "control.first_order"; name="$nm voltage", K=1.0, tau, x0=V0)
        add_block!(m, "$(s)_source", "electrical.voltage_source"; name=nm)
        add_block!(m, "$(s)_Rs", "electrical.resistor"; name="$nm Rs", R=Rs); add_block!(m, "$(s)_Ls", "electrical.inductor"; name="$nm Ls", L=Ls)
        wire!(m, "$(s)_V0.y" => "$(s)_sum.u1", "$(s)_Rd.y" => "$(s)_sum.u2", "$(s)_sum.y" => "$(s)_E.u", "$(s)_E.y" => "$(s)_source.u", "$(s)_source.n" => "gnd.p", "$(s)_source.p" => "$(s)_Rs.p", "$(s)_Rs.n" => "$(s)_Ls.p", "$(s)_Ls.n" => "bus$bus.p", "$(s)_Ls.i" => "$(s)_Rd.u")
    end
    for (j, P0, P1, ts) in ((2, 8e3, 16e3, 0.10), (4, 6e3, 6e3, 0.0), (5, 5e3, 12e3, 0.20))
        add_block!(m, "load$(j)_P", "control.step"; name="Load $j power", time=ts, initial=P0, final=P1)
        add_block!(m, "load$(j)_i", "control.expression"; name="Load $j P/v", expr="u1/u2", n=2)
        add_block!(m, "load$j", "electrical.current_source"; name="Load $j")
        wire!(m, "load$(j)_P.y" => "load$(j)_i.u1", "bus$j.v" => "load$(j)_i.u2", "load$(j)_i.y" => "load$j.u", "load$j.n" => "bus$j.p", "load$j.p" => "gnd.p")
    end
    add_block!(m, "heater", "electrical.resistor"; name="Heater", R=60.0); wire!(m, "heater.p" => "bus3.p", "heater.n" => "gnd.p")
    add_block!(m, "pv_command", "control.step"; name="PV command", time=0.30, initial=9e3, final=2e3)
    add_block!(m, "pv_P", "control.first_order"; name="PV power", K=1.0, tau=3e-3, x0=9e3)
    add_block!(m, "pv_i", "control.expression"; name="PV P/v", expr="u1/u2", n=2)
    add_block!(m, "pv", "electrical.current_source"; name="PV plant")
    wire!(m, "pv_command.y" => "pv_P.u", "pv_P.y" => "pv_i.u1", "bus3.v" => "pv_i.u2", "pv_i.y" => "pv.u", "pv.p" => "bus3.p", "pv.n" => "gnd.p")
    add_block!(m, "volts", "control.scope"; name="Bus voltages", n=5); foreach(j -> connect!(m, "bus$j.v" => "volts.u$j"), 1:5)
    experiment!(m; tStop=0.4, outputInterval=1e-4)
    return arrange!(m)
end
if abspath(PROGRAM_FILE) == @__FILE__
    out = ARGS[1]
    for (n, f) in (("line", linemodel), ("network", netmodel))
        m = f(); bad = filter(d -> d.severity !== :info, check(m)); isempty(bad) || println(n, ": ", join(string.(bad), "\n"))
        savemodel(joinpath(out, "$n.od.json"), m); rm(joinpath(out, "$n.od.json.bak"); force=true)
        t = time(); r = simulate(m); t1 = time(); r = simulate(m); println(n, " ", r.status, " blocks ", length(outline(m)), " chars; first ", round(t1 - t; digits=2), " s, next ", round(time() - t1; digits=3), " s")
    end
end
