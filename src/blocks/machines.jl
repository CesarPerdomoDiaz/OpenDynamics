# Electrical machines on a shaft and a three-phase network, or on a DC supply.
# Quantities are per phase, referred to the stator, with vectors of peak length. Motor convention: currents flow
# into the machine and positive torque accelerates the shaft. A machine driven faster than its field generates.

function machineports(ins...; extra = Port[])
    ([acport(); ins...; acin(); shaftin()],
        [shaftport(); port(:w; label = "speed", unit = "rad/s");
         port(:torque; label = "torque", unit = TORQUE, probe = true); ACP; ACQ; ACI;
         port(:loss; label = "losses", unit = "W", probe = true); extra...; acout();
         shaftout()])
end
const MECH = [
    param(:J, 0.1; label = "Rotor inertia", unit = "kg·m²",
        min = 1e-12, group = "Mechanical"),
    param(:b, 0.0; label = "Viscous friction",
        unit = "N·m·s/rad", min = 0.0, group = "Mechanical"),
    param(:w0, 0.0; label = "Initial speed", unit = "rad/s", group = "Mechanical")]
const POLES = param(:pp, 2.0; label = "Pole pairs", min = 1.0)
const ROTOR = Dict{Symbol, Any}(:inertia => prm -> prm[:J], :speed0 => prm -> prm[:w0])
const START = param(:start,
    "running";
    kind = :enum,
    options = ["running", "switched on"],
    label = "At the start",
    structural = true,
    doc = "running: the fluxes begin at their steady state for the initial speed. switched on: they begin at zero.")
startspeed(b) = get(b.prm, :shaft_w0, b.prm[:w0])
# Outputs that every three-phase machine has. `i` is its stator current in network coordinates.
function machineout(b, q, v, i)
    q === :w && return Any[u(b, :shaft_w)]
    q === :p && return Any[activepower(v, i)]
    q === :q && return Any[reactivepower(v, i)]
    q === :i && return Any[rmsvalue(i)]
    q === :shaft_t && return Any[:($(y(b, :torque)) - $(p(b, :b)) * $(u(b, :shaft_w)))]
    return nothing
end
friction(b) = :($(p(b, :b)) * $(sq(u(b, :shaft_w))))

let cat = "Machines"
    # -------------------------------------------------------- induction machine, stator and rotor flux as states
    solve2(prm) = (Ls = prm[:Lls] + prm[:Lm]; Lr = prm[:Llr] + prm[:Lm];
        D = Ls * Lr - prm[:Lm]^2; (Lr / D, Ls / D, prm[:Lm] / D))
    function inductionstart(b)
        (b.prm[:start] == "running" && haskey(b.prm, :ac_v0) && b.prm[:ac_f0] != 0) ||
            return zeros(4)
        a, r, m = solve2(b.prm)
        w = b.prm[:ac_f0]
        slip = w - b.prm[:pp] * startspeed(b)
        rr = b.prm[:Rr] + get(b.prm, :Rext, 0.0)
        M = [b.prm[:Rs]*a+im*w -b.prm[:Rs]*m; -rr*m rr*r+im*slip]
        f = M \ [b.prm[:ac_v0], 0.0im]
        return [real(f[1]), imag(f[1]), real(f[2]), imag(f[2])]
    end
    function inductionout(b, q)
        s, r = (x(b, 1), x(b, 2)), (x(b, 3), x(b, 4))
        is = q === :ac_i ?
             Any[:($(p(b, :a)) * $(s[k]) - $(p(b, :m)) * $(r[k])) for k in 1:2] :
             pair(b, :ac_i; of = y)
        q === :ac_i && return is
        q === :torque &&
            return Any[:(1.5 * $(p(b, :pp)) * ($(s[1]) * $(is[2]) - $(s[2]) * $(is[1])))]
        q === :slip && return Any[:(1 -
                     $(p(b, :pp)) * $(u(b, :shaft_w)) / max($(u(b, :ac_f)), 1.0e-3))]
        q === :ir &&
            return Any[:($(p(b, :r)) * $(r[k]) - $(p(b, :m)) * $(s[k])) for k in 1:2]
        if q === :loss
            ir = pair(b, :ir; of = y)
            return Any[:(1.5 * ($(p(b, :Rs)) * ($(sq(is[1])) + $(sq(is[2]))) +
                          $(p(b, :Rr)) * ($(sq(ir[1])) + $(sq(ir[2])))) + $(friction(b)))]
        end
        return machineout(b, q, pair(b, :ac_v), is)
    end
    function inductionderiv(b; vr = (0.0, 0.0))
        v, i, ir, w = pair(b, :ac_v), pair(b, :ac_i; of = y), pair(b, :ir; of = y),
        u(b, :ac_f)
        slip = :($w - $(p(b, :pp)) * $(u(b, :shaft_w)))
        Any[:($(v[1]) - $(p(b, :Rs)) * $(i[1]) + $w * $(x(b, 2))),
            :($(v[2]) - $(p(b, :Rs)) * $(i[2]) - $w * $(x(b, 1))),
            :($(vr[1]) - $(p(b, :Rr)) * $(ir[1]) + $slip * $(x(b, 4))), :($(vr[2]) -
                                                                          $(p(b, :Rr)) *
                                                                          $(ir[2]) -
                                                                          $slip *
                                                                          $(x(b, 3)))]
    end
    inductionrun(prm) = ((a, r, m) = solve2(prm);
        [:a => [a], :r => [r], :m => [m], :Rs => [prm[:Rs]],
            :Rr => [prm[:Rr] + get(prm, :Rext, 0.0)], :pp => [prm[:pp]], :b => [prm[:b]]])
    inductionstore(b) = Pair{String, Any}["magnetic" => :(0.75 * ($(x(b, 1)) * $(y(b, :ac_i, 1)) + $(x(
        b, 2)) * $(y(b, :ac_i, 2)) + $(x(b, 3)) * $(y(b, :ir, 1)) + $(x(b, 4)) * $(y(b, :ir, 2))))]
    # A 5.5 kW, 400 V, 50 Hz, 4-pole machine of ordinary proportions; not a particular product.
    winding = [param(:Rs, 0.8; label = "Stator resistance", unit = "Ω", min = 1e-9),
        param(:Rr, 0.6; label = "Rotor resistance", unit = "Ω", min = 1e-9),
        param(:Lls, 4e-3; label = "Stator leakage inductance", unit = "H", min = 1e-12),
        param(:Llr, 4e-3; label = "Rotor leakage inductance", unit = "H", min = 1e-12),
        param(:Lm, 0.12; label = "Magnetising inductance", unit = "H", min = 1e-12), POLES]
    slipport = [port(:slip; label = "slip", unit = "1", probe = true);
                port(:ir; hidden = true, width = 2, unit = "A")]
    eqs = ["dψ_s/dt = v − R_s·i_s − jω·ψ_s", "dψ_r/dt = v_r − R_r·i_r − j(ω − p·ω_m)·ψ_r",
        "ψ_s = L_s·i_s + L_m·i_r,  ψ_r = L_r·i_r + L_m·i_s",
        "τ = 1.5·p·(ψ_sd·i_sq − ψ_sq·i_sd)"]
    register_block!(BlockDef(; type = "machine.induction",
        title = "Induction Machine",
        category = cat,
        shape = "physical",
        symbol = "induction",
        doc = "A squirrel-cage asynchronous machine, the most common industrial motor and the generator of simple wind turbines. The fluxes are states, so start-up currents and voltage sags are included. Saturation and iron loss are not.",
        params = [winding; START; MECH], ports = prm -> machineports(; extra = slipport), traits = ROTOR,
        runtime = inductionrun, nx = b -> 4, x0 = inductionstart,
        xnom = b -> ones(4), out = inductionout, deriv = b -> inductionderiv(b),
        meters = b -> [Meter("copper and friction loss", :loss, y(b, :loss))], stores = inductionstore, equations = b -> replace.(
            eqs, "v_r − " => "−")))
    register_block!(BlockDef(; type = "machine.wound_rotor",
        title = "Wound-Rotor Machine",
        category = cat,
        shape = "physical",
        symbol = "woundrotor",
        doc = "An asynchronous machine with slip rings. Add resistance to the rotor for a gentle start, or feed the rotor with a voltage as in a doubly fed wind generator. Rotor quantities are referred to the stator and given in the rotating coordinates of the network.",
        params = [winding;
                  param(:Rext, 0.0; label = "External rotor resistance",
                      unit = "Ω", min = 0.0); START; MECH],
        ports = prm -> machineports(
            port(:vrd; label = "rotor voltage d", unit = "V", optional = true),
            port(:vrq; label = "rotor voltage q", unit = "V", optional = true);
            extra = [slipport;
                     port(:pr; label = "rotor power", unit = "W", probe = true,
                         doc = "Electrical power fed into the slip rings")]),
        traits = ROTOR, runtime = inductionrun,
        nx = b -> 4,
        x0 = inductionstart,
        xnom = b -> ones(4),
        out = (b, q) -> q === :pr ?
                        Any[activepower((u(b, :vrd), u(b, :vrq)), pair(b, :ir; of = y))] :
                        inductionout(b, q),
        deriv = b -> inductionderiv(b; vr = (u(b, :vrd), u(b, :vrq))),
        meters = b -> [Meter("copper and friction loss", :loss, y(b, :loss)),
            Meter("rotor supply", :input, :($(pos)($(y(b, :pr))))),
            Meter("rotor feedback", :export, :($(neg)($(y(b, :pr)))))], stores = inductionstore, equations = b -> eqs))

    # -------------------------------------------------------- permanent-magnet and reluctance machines, currents as states
    # The rotor angle relative to the network coordinates is a state. A controller that works in rotor coordinates keeps it at zero.
    turn(v, c, s) = (:($(v[1]) * $c + $(v[2]) * $s), :($(v[2]) * $c - $(v[1]) * $s))       # network → rotor
    back(v, c, s) = (:($(v[1]) * $c - $(v[2]) * $s), :($(v[2]) * $c + $(v[1]) * $s))       # rotor → network
    function pmout(b, q)
        c, s, i = y(b, :cs, 1), y(b, :cs, 2), (x(b, 1), x(b, 2))
        q === :cs && return Any[:($(cos)($(x(b, 3)))), :($(sin)($(x(b, 3))))]
        q === :ac_i && return Any[back(i, c, s)...]
        q === :id && return Any[i[1]]
        q === :iq && return Any[i[2]]
        q === :torque && return Any[:(1.5 * $(p(b, :pp)) *
                     ($(p(b, :psi)) + ($(p(b, :Ld)) - $(p(b, :Lq))) * $(i[1])) *
                     $(i[2]))]
        q === :loss &&
            return Any[:(1.5 * $(p(b, :Rs)) * ($(sq(i[1])) + $(sq(i[2]))) + $(friction(b)))]
        return machineout(b, q, pair(b, :ac_v), pair(b, :ac_i; of = y))
    end
    function pmderiv(b)
        v, we = turn(pair(b, :ac_v), y(b, :cs, 1), y(b, :cs, 2)),
        :($(p(b, :pp)) * $(u(b, :shaft_w)))
        Any[
            :(($(v[1]) - $(p(b, :Rs)) * $(x(b, 1)) + $we * $(p(b, :Lq)) * $(x(b, 2))) /
              $(p(b, :Ld))), :(($(v[2]) - $(p(b, :Rs)) * $(x(b, 2)) -
                                $we * ($(p(b, :Ld)) * $(x(b, 1)) + $(p(b, :psi)))) /
                               $(p(b, :Lq))), :($we - $(u(b, :ac_f)))]
    end
    rotorports = [port(:id; label = "current d", unit = "A", probe = true);
                  port(:iq; label = "current q", unit = "A", probe = true);
                  port(:cs; hidden = true, width = 2)]
    pmrun(prm) = [k => [get(prm, k, 0.0)] for k in (:Rs, :Ld, :Lq, :psi, :pp, :b)]
    pmstore(b) = Pair{String, Any}["magnetic" => :(0.75 * ($(p(b, :Ld)) * $(sq(x(b, 1))) + $(p(
        b, :Lq)) * $(sq(x(b, 2)))))]
    # Of the size used in small electric cars; not a particular product.
    pmsm = BlockDef(; type = "machine.pmsm",
        title = "Permanent-Magnet Machine",
        category = cat,
        shape = "physical",
        symbol = "pmsm",
        doc = "A synchronous machine with magnets in the rotor, as in most electric cars. Different inductances in d and q describe buried magnets, which add reluctance torque. Feed it from an Inverter with a Field-Oriented Controller. Saturation and iron loss are not included.",
        params = [param(:Rs, 0.02; label = "Stator resistance", unit = "Ω", min = 1e-9),
            param(:Ld, 0.25e-3; label = "Inductance Ld", unit = "H", min = 1e-12),
            param(:Lq, 0.6e-3; label = "Inductance Lq", unit = "H", min = 1e-12),
            param(:psi, 0.07; label = "Magnet flux linkage", unit = "Wb", min = 0.0),
            param(:pp, 4.0; label = "Pole pairs", min = 1.0),
            param(:delta0, 0.0; label = "Initial rotor angle", unit = "deg",
                doc = "Electrical, relative to the network coordinates"), MECH...],
        ports = prm -> machineports(; extra = rotorports), traits = ROTOR, runtime = pmrun, nx = b -> 3,
        x0 = b -> [0.0, 0.0, deg2rad(b.prm[:delta0])],
        xnom = b -> [10.0, 10.0, 1.0], out = pmout, deriv = pmderiv,
        meters = b -> [Meter("copper and friction loss", :loss, y(b, :loss))], stores = pmstore,
        equations = b -> ["L_d·di_d/dt = v_d − R·i_d + p·ω·L_q·i_q",
            "L_q·di_q/dt = v_q − R·i_q − p·ω·(L_d·i_d + ψ)",
            "τ = 1.5·p·(ψ + (L_d − L_q)·i_d)·i_q", "dδ/dt = p·ω − ω_network"])
    register_block!(pmsm)
    register_block!(variant(pmsm;
        type = "machine.reluctance",
        title = "Synchronous Reluctance Machine",
        symbol = "reluctance",
        doc = "A synchronous machine without magnets or rotor windings. Its torque comes only from the difference between the inductances in d and q. Saturation, which matters in real ones, is not included.",
        params = [param(:Rs, 0.5; label = "Stator resistance", unit = "Ω", min = 1e-9),
            param(:Ld, 0.12; label = "Inductance Ld", unit = "H", min = 1e-12),
            param(:Lq, 0.03; label = "Inductance Lq", unit = "H", min = 1e-12),
            POLES,
            param(:delta0, 0.0; label = "Initial rotor angle", unit = "deg",
                doc = "Electrical, relative to the network coordinates"),
            MECH...],
        equations = b -> ["L_d·di_d/dt = v_d − R·i_d + p·ω·L_q·i_q",
            "L_q·di_q/dt = v_q − R·i_q − p·ω·L_d·i_d",
            "τ = 1.5·p·(L_d − L_q)·i_d·i_q", "dδ/dt = p·ω − ω_network"]))

    # -------------------------------------------------------- synchronous machine with field and damper windings
    # d: stator, field, damper. q: stator, damper. Rotor angle δ: q axis (the direction of the field voltage) ahead of the network d axis.
    dmat(prm) = inv([prm[:Ll]+prm[:Lmd] prm[:Lmd] prm[:Lmd];
                     prm[:Lmd] prm[:Llf]+prm[:Lmd] prm[:Lmd];
                     prm[:Lmd] prm[:Lmd] prm[:Llkd]+prm[:Lmd]])
    qmat(prm) = inv([prm[:Ll]+prm[:Lmq] prm[:Lmq]; prm[:Lmq] prm[:Llkq]+prm[:Lmq]])
    fieldvolts(prm) = prm[:Rf] * peak(prm[:V]) / (omega(prm[:f]) * prm[:Lmd])      # for rated voltage at no load and rated speed
    function syncstart(b)
        prm, d = b.prm, deg2rad(b.prm[:delta0])
        prm[:start] == "running" && haskey(prm, :ac_v0) && prm[:ac_f0] != 0 ||
            return [0.0, 0.0, 0.0, 0.0, 0.0, d]
        w = prm[:ac_f0]
        v = prm[:ac_v0] * cis(pi / 2 - d)                       # in rotor coordinates; at no load v lies on q
        ifd = peak(prm[:V]) / (omega(prm[:f]) * prm[:Lmd])      # excitation 1
        Ld, Lq = prm[:Ll] + prm[:Lmd], prm[:Ll] + prm[:Lmq]
        i = [prm[:Rs] -w*Lq; w*Ld prm[:Rs]] \ [real(v), imag(v) - w * prm[:Lmd] * ifd]
        return [
            Ld * i[1] + prm[:Lmd] * ifd, prm[:Lmd] * i[1] + (prm[:Llf] + prm[:Lmd]) * ifd,
            prm[:Lmd] * (i[1] + ifd), Lq * i[2], prm[:Lmq] * i[2], d]
    end
    register_block!(BlockDef(; type = "machine.synchronous",
        title = "Synchronous Machine",
        category = cat,
        shape = "physical",
        symbol = "synchronous",
        doc = "A machine with a field winding and dampers, as in power stations and ship generators. It must turn at the speed of the network; its load angle grows with the power, and it falls out of step beyond the limit. `excitation` 1 gives rated voltage at no load.",
        params = [param(:Rs, 0.2; label = "Stator resistance", unit = "Ω", min = 0.0),
            param(
                :Ll, 1.5e-3; label = "Stator leakage inductance", unit = "H", min = 1e-12),
            param(:Lmd, 0.024; label = "Magnetising inductance d", unit = "H", min = 1e-12),
            param(:Lmq, 0.014; label = "Magnetising inductance q", unit = "H", min = 1e-12),
            param(:Rf, 0.02; label = "Field resistance", unit = "Ω", min = 1e-9), param(
                :Llf, 2.5e-3; label = "Field leakage inductance", unit = "H", min = 1e-12),
            param(:Rkd, 0.25; label = "Damper resistance d", unit = "Ω", min = 1e-9),
            param(:Llkd, 1.2e-3; label = "Damper leakage d", unit = "H", min = 1e-12),
            param(:Rkq, 0.3; label = "Damper resistance q", unit = "Ω", min = 1e-9),
            param(:Llkq, 1.5e-3; label = "Damper leakage q", unit = "H", min = 1e-12),
            POLES,
            RATEDV,
            RATEDF,
            param(:delta0, 0.0; label = "Initial load angle", unit = "deg"), START,
            MECH[1:2]...,
            param(:w0, 157.07963267948966; label = "Initial speed",
                unit = "rad/s", group = "Mechanical")],
        ports = prm -> machineports(
            port(:e; label = "excitation", unit = "pu", optional = true, default = 1.0);
            extra = [port(:delta; label = "load angle", unit = "rad", probe = true);
                     port(:ifield; label = "field current", unit = "A",
                         probe = true, doc = "Referred to the stator");
                     port(:cs; hidden = true, width = 2);
                     port(:idq; hidden = true, width = 2);
                     port(:dampers; hidden = true, width = 2)]), traits = ROTOR,
        runtime = prm -> [
            :D => vec(dmat(prm)), :Q => vec(qmat(prm)), :vf => [fieldvolts(prm)],
            (k => [prm[k]] for k in (:Rs, :Rf, :Rkd, :Rkq, :pp, :b))...], nx = b -> 6, x0 = syncstart, xnom = b -> ones(6),
        out = function (b, q)
            c, s, i, k = y(b, :cs, 1), y(b, :cs, 2), pair(b, :idq; of = y),
            pair(b, :dampers; of = y)
            row(M, n, r, first_) = addall(Any[:($(p(b, M, r + (j - 1) * n)) *
                                                $(x(b, first_ + j))) for j in 1:n])
            q === :cs && return Any[:($(sin)($(x(b, 6)))), :(-$(cos)($(x(b, 6))))]             # rotor d axis = network axis turned by δ − 90°
            q === :idq && return Any[row(:D, 3, 1, 0), row(:Q, 2, 1, 3)]
            q === :ifield && return Any[row(:D, 3, 2, 0)]
            q === :dampers && return Any[row(:D, 3, 3, 0), row(:Q, 2, 2, 3)]
            q === :ac_i && return Any[back(i, c, s)...]
            q === :delta && return Any[x(b, 6)]
            q === :torque && return Any[:(1.5 * $(p(b, :pp)) *
                         ($(x(b, 1)) * $(i[2]) - $(x(b, 4)) * $(i[1])))]
            q === :loss &&
                return Any[:(1.5 * ($(p(b, :Rs)) * ($(sq(i[1])) + $(sq(i[2]))) +
                              $(p(b, :Rf)) * $(sq(y(b, :ifield))) +
                              $(p(b, :Rkd)) * $(sq(k[1])) + $(p(b, :Rkq)) * $(sq(k[2]))) +
                             $(friction(b)))]
            return machineout(b, q, pair(b, :ac_v), pair(b, :ac_i; of = y))
        end,
        deriv = function (b)
            v, we, i = turn(pair(b, :ac_v), y(b, :cs, 1), y(b, :cs, 2)),
            :($(p(b, :pp)) * $(u(b, :shaft_w))), pair(b, :idq; of = y)
            Any[:($(v[1]) - $(p(b, :Rs)) * $(i[1]) + $we * $(x(b, 4))),
                :($(u(b, :e)) * $(p(b, :vf)) - $(p(b, :Rf)) * $(y(b, :ifield))),
                :(-$(p(b, :Rkd)) * $(y(b, :dampers, 1))),
                :($(v[2]) - $(p(b, :Rs)) * $(i[2]) - $we * $(x(b, 1))), :(-$(p(b, :Rkq)) *
                                                                          $(y(b, :dampers, 2))), :($we -
                                                                                                   $(u(
                    b, :ac_f)))]
        end,
        meters = b -> [Meter("winding and friction loss", :loss, y(b, :loss)),
            Meter("field supply", :input, :(1.5 * $(u(b, :e)) * $(p(b, :vf)) *
                                            $(y(b, :ifield))))],
        stores = b -> Pair{String, Any}["magnetic" => :(0.75 * ($(x(b, 1)) * $(y(b, :idq, 1)) + $(x(
            b, 2)) * $(y(b, :ifield)) + $(x(b, 3)) * $(y(b, :dampers, 1)) + $(x(b, 4)) * $(y(b, :idq, 2)) + $(x(
            b, 5)) * $(y(b, :dampers, 2))))],
        equations = b -> [
            "dψ_d/dt = v_d − R_s·i_d + p·ω·ψ_q", "dψ_q/dt = v_q − R_s·i_q − p·ω·ψ_d",
            "dψ_f/dt = v_f − R_f·i_f,  damper windings with v = 0",
            "τ = 1.5·p·(ψ_d·i_q − ψ_q·i_d)", "dδ/dt = p·ω − ω_network"]))

    # -------------------------------------------------------- DC machine
    register_block!(BlockDef(; type = "machine.dc",
        title = "DC Machine",
        category = cat,
        shape = "physical",
        symbol = "dcmachine",
        doc = "A commutator machine on a shaft with magnets or a field winding. A series winding gives a high starting torque and runs away without load; a shunt winding holds the speed. The flux is proportional to the field current.",
        params = [
            param(
                :field, "magnets"; kind = :enum, options = ["magnets", "series", "shunt"],
                label = "Field", structural = true),
            param(:Ra, 0.5; label = "Armature resistance", unit = "Ω", min = 1e-9),
            param(:La, 5e-3; label = "Armature inductance", unit = "H", min = 1e-12),
            param(:k, 1.0; label = "Machine constant",
                unit = "V·s/rad", min = 1e-9, doc = "With magnets"),
            param(:Laf, 0.05; label = "Mutual inductance to the field", unit = "H",
                min = 1e-12, doc = "With a winding: back-EMF = Laf·i_field·ω"), param(
                :Rf, 0.3; label = "Field resistance", unit = "Ω", min = 1e-9,
                doc = "A shunt winding needs far more than a series winding"),
            param(:Lf, 10e-3; label = "Field inductance", unit = "H", min = 1e-12),
            MECH...],
        ports = prm -> ([port(:v; label = "voltage", unit = "V"); shaftin()],
            [shaftport(); port(:w; label = "speed", unit = "rad/s");
             port(:i; label = "current", unit = "A");
             port(:ifield; label = "field current", unit = "A", probe = true);
             port(:torque; label = "torque", unit = TORQUE, probe = true);
             port(:p; label = "electrical power", unit = "W", probe = true);
             port(:loss; label = "losses", unit = "W", probe = true); shaftout()]),
        traits = ROTOR, nx = b -> b.prm[:field] == "shunt" ? 2 : 1,
        xnom = b -> b.prm[:field] == "shunt" ? [10.0, 1.0] : [10.0],
        out = function (b, q)
            f, ia = b.prm[:field], x(b, 1)
            flux = f == "magnets" ? p(b, :k) : :($(p(b, :Laf)) * $(y(b, :ifield)))
            q === :w && return Any[u(b, :shaft_w)]
            q === :i && return Any[f == "shunt" ? :($ia + $(x(b, 2))) : ia]
            q === :ifield &&
                return Any[f == "magnets" ? 0.0 : f == "series" ? ia : x(b, 2)]
            q === :torque && return Any[:($flux * $ia)]
            q === :p && return Any[:($(u(b, :v)) * $(y(b, :i)))]
            q === :loss && return Any[:($(p(b, :Ra)) * $(sq(ia)) +
                         $(p(b, :Rf)) * $(sq(y(b, :ifield))) + $(friction(b)))]
            return Any[:($(y(b, :torque)) - $(p(b, :b)) * $(u(b, :shaft_w)))]
        end,
        deriv = function (b)
            f, ia, w = b.prm[:field], x(b, 1), u(b, :shaft_w)
            f == "magnets" &&
                return Any[:(($(u(b, :v)) - $(p(b, :Ra)) * $ia - $(p(b, :k)) * $w) /
                             $(p(b, :La)))]
            f == "series" && return Any[:(($(u(b, :v)) -
                          ($(p(b, :Ra)) + $(p(b, :Rf)) + $(p(b, :Laf)) * $w) * $ia) /
                         ($(p(b, :La)) + $(p(b, :Lf))))]
            return Any[
                :(($(u(b, :v)) - $(p(b, :Ra)) * $ia - $(p(b, :Laf)) * $(x(b, 2)) * $w) /
                  $(p(b, :La))), :(($(u(b, :v)) - $(p(b, :Rf)) * $(x(b, 2))) /
                                   $(p(b, :Lf)))]
        end,
        meters = b -> [Meter("electrical input", :input, y(b, :p)),
            Meter("copper and friction loss", :loss, y(b, :loss))],
        stores = b -> Pair{String, Any}["magnetic" => b.prm[:field] == "series" ?
                                                      :(0.5 * ($(p(b, :La)) + $(p(b, :Lf))) * $(sq(x(b, 1)))) :
                                                      b.prm[:field] == "shunt" ?
                                                      :(0.5 * $(p(b, :La)) * $(sq(x(b, 1))) + 0.5 * $(p(
            b, :Lf)) * $(sq(x(b, 2)))) : :(0.5 * $(p(b, :La)) * $(sq(x(b, 1))))],
        equations = b -> b.prm[:field] == "magnets" ?
                         ["L_a·di/dt = v − R_a·i − k·ω", "τ = k·i"] :
                         b.prm[:field] == "series" ?
                         [
            "(L_a + L_f)·di/dt = v − (R_a + R_f)·i − L_af·i·ω", "τ = L_af·i²"] :
                         ["L_a·di_a/dt = v − R_a·i_a − L_af·i_f·ω",
            "L_f·di_f/dt = v − R_f·i_f", "τ = L_af·i_f·i_a"]))
end
