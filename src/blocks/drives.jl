# Inverters and the controllers that make a machine follow a torque. Voltages are averages over a switching
# period: there is no ripple, but the voltage limit, the losses and the delay-free control loops are there.

const LOSSPARAMS = [
    param(:P0, 50.0; label = "Standby loss", unit = "W", min = 0.0, group = "Losses"),
    param(:Vce, 1.0; label = "Loss per ampere", unit = "V", min = 0.0, group = "Losses",
        doc = "Times the length of the current vector: conduction and switching"),
    param(:Ron, 2e-3; label = "Loss resistance", unit = "Ω", min = 0.0, group = "Losses",
        doc = "Times the square of the length of the current vector")]
"Length of a vector, smooth at zero so that it has a derivative there."
veclength(v) = :($(sqrt)($(sq(v[1])) + $(sq(v[2])) + 1.0e-9))

"""
    besttorque(psi, Ld, Lq, pp, Imax)

Currents that give each torque with the least current, for equally spaced torques from zero to the largest.
"""
function besttorque(psi, Ld, Lq, pp, Imax; n = 41)
    dL = Ld - Lq
    # along a circle of radius I the torque is stationary where 2·ΔL·id² + ψ·id − ΔL·I² = 0; of its roots, the one that opposes the magnets
    # (or, without magnets, magnetises along the axis of the larger inductance)
    idof(I) = abs(dL) < 1e-12 * max(Ld, Lq) ? 0.0 :
              psi == 0 ? sign(dL) * I / sqrt(2) : (-psi + sqrt(psi^2 + 8dL^2 * I^2)) / (4dL)
    torque(I) = (d = idof(I); 1.5pp * (psi + dL * d) * sqrt(max(I^2 - d^2, 0.0)))
    top = torque(Imax)
    ids = map(range(0, top; length = n)) do T
        lo, hi = 0.0, Imax
        for _ in 1:60
            mid = (lo + hi) / 2
            torque(mid) < T ? (lo = mid) : (hi = mid)
        end
        idof(hi)
    end
    return top, ids
end
@inline evenlookup(v::Vector{Float64}, z) = ocv(v, z)         # equally spaced points over 0…1, held at the ends

let cat = "Drives"
    register_block!(BlockDef(; type = "drive.inverter", title = "Inverter", category = cat,
        shape = "device", symbol = "inverter", role = :device,
        traits = Dict{Symbol, Any}(:kind => :drive, :source => prm -> nothing),
        doc = "A three-phase inverter between a DC bus and one machine or load, averaged over the switching period. It gives the voltage its controller asks for, up to what the DC bus allows with space-vector modulation, and takes the power and its losses from the bus.",
        params = LOSSPARAMS, ports = prm -> (
            [BUSPORT;
             port(:v; label = "voltage reference", unit = "V", width = 2,
                 doc = "d and q, in the coordinates of the controller");
             port(:wf; label = "frequency", unit = "rad/s", doc = "Electrical speed of those coordinates");
             VBUS; CMD; sourcein()],
            [acport();
             port(:i; label = "current", unit = "A", width = 2,
                 doc = "Measured current, d and q"); POUT;
             port(:use;
                 label = "voltage used",
                 unit = "1",
                 probe = true,
                 doc = "Length of the reference relative to the limit; above 1 the voltage is cut");
             port(:loss; label = "losses", unit = "W", probe = true); MEAS; sourceout()]),
        out = function (b, q)
            ref, v, i = pair(b, :v), pair(b, :ac_v; of = y), pair(b, :ac_i)
            q === :use && return Any[:($(veclength(ref)) * $(sqrt(3)) / $(u(b, :vbus)))]
            q === :ac_v && return Any[:($(ref[k]) / max(1.0, $(y(b, :use)))) for k in 1:2]
            q === :i && return Any[i...]
            q === :loss && return Any[:($(p(b, :P0)) + $(p(b, :Vce)) * $(veclength(i)) +
                         $(p(b, :Ron)) * ($(sq(i[1])) + $(sq(i[2]))))]
            return Any[q === :ac_f ? u(b, :wf) :
                       q === :p ? :(-$(activepower(v, i)) - $(y(b, :loss))) :
                       q === :m_p ? y(b, :p) : 0.0]
        end,
        meters = b -> [Meter("inverter loss", :loss, y(b, :loss)),
            Meter("from bus", :info, :(-$(y(b, :p))))], equations = b -> [
            "v = v*, shortened to |v| ≤ V_bus/√3",
            "P_bus = −1.5·Re(v·i*) − P₀ − V_ce·|i| − R_on·|i|²"]))

    # Voltage reference of a current controller: proportional, integral and the known coupling terms. The integral follows what the
    # inverter could really give, so that it does not run away at the voltage limit.
    limitedratio(b, v) = :(min(1.0, $(u(b, :vbus)) / $(sqrt(3)) / $(veclength(v))))
    CONTROL = [
        param(:bandwidth, 2000.0; label = "Current loop bandwidth",
            unit = "rad/s", min = 1e-3, group = "Control"),
        param(:Imax, 400.0; label = "Current limit", unit = "A", min = 1e-6,
            group = "Control", doc = "Length of the current vector: the peak phase value"),
        param(:reserve, 0.05; label = "Voltage kept in reserve",
            unit = "1", min = 0.0, max = 0.5, group = "Control",
            doc = "Field weakening begins this far below the voltage limit")]
    controlports(extra...) = prm -> (
        [port(:torque; label = "torque reference", unit = TORQUE),
            port(:w; label = "speed", unit = "rad/s"),
            port(:i; label = "current", unit = "A", width = 2),
            port(:vbus; label = "bus voltage", unit = "V")],
        [port(:v; label = "voltage reference", unit = "V", width = 2);
         port(:wf; label = "frequency", unit = "rad/s");
         port(:idref; label = "current reference d", unit = "A", probe = true);
         port(:iqref; label = "current reference q", unit = "A", probe = true); extra...])
    register_block!(BlockDef(; type = "drive.foc",
        title = "Field-Oriented Controller",
        category = cat,
        shape = "rect",
        symbol = "text:FOC",
        doc = "Makes a permanent-magnet or reluctance machine follow a torque with the least current. Above the speed where the voltage runs out it weakens the field. The machine data are the controller's estimates and may differ from the machine.",
        params = [
            param(:Rs, 0.02; label = "Stator resistance",
                unit = "Ω", min = 0.0, group = "Machine"),
            param(:Ld, 0.25e-3; label = "Inductance Ld",
                unit = "H", min = 1e-12, group = "Machine"),
            param(:Lq, 0.6e-3; label = "Inductance Lq",
                unit = "H", min = 1e-12, group = "Machine"),
            param(:psi, 0.07; label = "Magnet flux linkage",
                unit = "Wb", min = 0.0, group = "Machine"),
            param(:pp, 4.0; label = "Pole pairs", min = 1.0, group = "Machine"),
            CONTROL...,
            param(:weaken, 200.0; label = "Field-weakening speed",
                unit = "1/s", min = 0.0, group = "Control")],
        ports = controlports(), nx = b -> 3,
        xnom = b -> [10.0, 10.0, b.prm[:Imax]],
        validate = prm -> prm[:psi] == 0 && prm[:Ld] == prm[:Lq] ?
                          ["a machine without magnets needs different inductances in d and q"] :
                          String[],
        runtime = prm -> [(k => [prm[k]]
                          for k in (:Rs, :Ld, :Lq, :psi, :pp, :bandwidth, :Imax, :reserve, :weaken))...;
                          :top => [besttorque(
                              prm[:psi], prm[:Ld], prm[:Lq], prm[:pp], prm[:Imax])[1]]], tabs = b -> [besttorque(
            b.prm[:psi], b.prm[:Ld], b.prm[:Lq], b.prm[:pp], b.prm[:Imax])[2]],
        out = function (b, q)
            we, i, weak = y(b, :wf), pair(b, :i), x(b, 3)
            q === :wf && return Any[:($(p(b, :pp)) * $(u(b, :w)))]
            q === :idref && return Any[:(max(
                $(evenlookup)($(tab(b, 1)), abs($(u(b, :torque))) / $(p(b, :top))) + $weak,
                -min($(p(b, :psi)) / $(p(b, :Ld)), 0.95 * $(p(b, :Imax)))))]
            # At very high speed the voltage also limits iq. The limit lies between the start of field weakening and the full voltage,
            # so that weakening the field comes first.
            q === :iqref &&
                return Any[:($(iqfor)($(u(b, :torque)), $(y(b, :idref)), $(p(b, :psi)),
                    $(p(b, :Ld)) - $(p(b, :Lq)), $(p(b, :pp)), $(p(b, :Imax)),
                    $(iqroom)(
                        (1 - 0.5 * $(p(b, :reserve))) * $(u(b, :vbus)) / $(sqrt(3)) /
                        max(abs($we), 1.0e-3),
                        $(p(b, :Ld)) * $(y(b, :idref)) + $(p(b, :psi)),
                        $(p(b, :Lq)))))]
            return Any[
                :($(p(b, :bandwidth)) * $(p(b, :Ld)) * ($(y(b, :idref)) - $(i[1])) +
                  $(x(b, 1)) - $we * $(p(b, :Lq)) * $(i[2])),
                :($(p(b, :bandwidth)) * $(p(b, :Lq)) * ($(y(b, :iqref)) - $(i[2])) +
                  $(x(b, 2)) + $we * ($(p(b, :Ld)) * $(i[1]) + $(p(b, :psi))))]
        end,
        deriv = function (b)
            v, i = pair(b, :v; of = y), pair(b, :i)
            back_(k, L) = :($(p(b, :bandwidth)) *
                            ($(p(b, :Rs)) * ($(y(b, k == 1 ? :idref : :iqref)) - $(i[k])) -
                             (1 - $(limitedratio(b, v))) * $(v[k])))
            room = :((1 - $(p(b, :reserve))) * $(u(b, :vbus)) / $(sqrt(3)) -
                     $(veclength(v)))
            rate = :($(p(b, :weaken)) * $room /
                     max(abs($(y(b, :wf))) * $(p(b, :Ld)), 1.0e-3 * $(u(b, :vbus)) /
                                                           $(p(b, :Imax))))
            return Any[back_(1, :Ld), back_(2, :Lq), :($(softint)($(x(b, 3)), -$(p(b, :Imax)), 0.0, $rate))]
        end,
        equations = b -> ["i_d* = least-current value for τ* + field weakening (≤ 0)",
            "i_q* = τ*/(1.5·p·(ψ + (L_d − L_q)·i_d*)), within |i| ≤ I_max and the voltage",
            "v = α·L·(i* − i) + ∫α·R·(i* − i) + coupling, α = bandwidth"]))
    register_block!(BlockDef(; type = "drive.induction_foc",
        title = "Induction Motor Controller",
        category = cat,
        shape = "rect",
        symbol = "text:FOC",
        doc = "Indirect field-oriented control: makes an induction machine follow a torque through an inverter. The slip frequency is computed from the machine data, so wrong data, such as a warm rotor, spoil the torque. The flux is reduced above base speed.",
        params = [
            param(:Rs, 0.8; label = "Stator resistance",
                unit = "Ω", min = 0.0, group = "Machine"),
            param(:Rr, 0.6; label = "Rotor resistance",
                unit = "Ω", min = 1e-9, group = "Machine"),
            param(:Lls, 4e-3; label = "Stator leakage inductance",
                unit = "H", min = 1e-12, group = "Machine"),
            param(:Llr, 4e-3; label = "Rotor leakage inductance",
                unit = "H", min = 1e-12, group = "Machine"),
            param(:Lm, 0.12; label = "Magnetising inductance",
                unit = "H", min = 1e-12, group = "Machine"),
            param(:pp, 2.0; label = "Pole pairs", min = 1.0, group = "Machine"),
            [q.name === :Imax ?
             param(:Imax, 25.0; label = q.label, unit = q.unit,
                 min = q.min, group = q.group, doc = q.doc) : q for q in CONTROL]..., param(
                :flux, 0.95; label = "Rotor flux",
                unit = "Wb", min = 1e-9, group = "Control")],
        ports = controlports(port(:psi; label = "rotor flux", unit = "Wb", probe = true)), nx = b -> 3, x0 = b -> [
            0.0, 0.0, b.prm[:flux]],
        xnom = b -> [10.0, 10.0, b.prm[:flux]],
        runtime = prm -> (Ls = prm[:Lls] + prm[:Lm];
            Lr = prm[:Llr] + prm[:Lm];
            [(k => [prm[k]]
             for k in (:Rs, :Rr, :Lm, :pp, :bandwidth, :Imax, :reserve, :flux))...;
             :Lr => [Lr]; :Ls => [Ls]; :Lk => [Ls - prm[:Lm]^2 / Lr]]),
        out = function (b, q)
            i, psi, we = pair(b, :i), x(b, 3), y(b, :wf)
            q === :psi && return Any[psi]
            q === :wf && return Any[:($(p(b, :pp)) * $(u(b, :w)) +
                         $(p(b, :Rr)) * $(p(b, :Lm)) / $(p(b, :Lr)) * $(i[2]) /
                         max($psi, 0.05 * $(p(b, :flux))))]
            # below the speed where the flux alone would use up the voltage: full flux
            q === :idref && return Any[:($(p(b, :flux)) / $(p(b, :Lm)) * min(1.0,
                0.8 * (1 - $(p(b, :reserve))) * $(u(b, :vbus)) / $(sqrt(3)) /
                max(
                    abs($(p(b, :pp)) * $(u(b, :w))) * $(p(b, :flux)) * $(p(b, :Ls)) /
                    $(p(b, :Lm)), 1.0e-6)))]
            q === :iqref && return Any[:($(iqfor)($(u(b, :torque)), $(y(b, :idref)),
                $(p(b, :Lm)) / $(p(b, :Lr)) * max($psi, 0.05 * $(p(b, :flux))),
                0.0, $(p(b, :pp)), $(p(b, :Imax)), 1.0e30))]
            return Any[
                :($(p(b, :bandwidth)) * $(p(b, :Lk)) * ($(y(b, :idref)) - $(i[1])) +
                  $(x(b, 1)) - $we * $(p(b, :Lk)) * $(i[2])),
                :($(p(b, :bandwidth)) * $(p(b, :Lk)) * ($(y(b, :iqref)) - $(i[2])) +
                  $(x(b, 2)) +
                  $we * ($(p(b, :Lk)) * $(i[1]) + $(p(b, :Lm)) / $(p(b, :Lr)) * $psi))]
        end,
        deriv = function (b)
            v, i = pair(b, :v; of = y), pair(b, :i)
            back_(k) = :($(p(b, :bandwidth)) *
                         ($(p(b, :Rs)) * ($(y(b, k == 1 ? :idref : :iqref)) - $(i[k])) -
                          (1 - $(limitedratio(b, v))) * $(v[k])))
            return Any[back_(1), back_(2), :($(p(b, :Rr)) / $(p(b, :Lr)) *
                                             ($(p(b, :Lm)) * $(i[1]) - $(x(b, 3))))]
        end,
        equations = b -> ["i_d* = ψ*/L_m,  i_q* = τ*·L_r/(1.5·p·L_m·ψ)",
            "ω = p·ω_m + R_r·L_m·i_q/(L_r·ψ)",
            "v = α·L_σ·(i* − i) + ∫α·R·(i* − i) + coupling"]))

    register_block!(BlockDef(; type = "drive.motor",
        title = "Electric Drive (system level)",
        category = cat,
        shape = "device",
        symbol = "drive",
        role = :device,
        traits = Dict{Symbol, Any}(:kind => :drive, :inertia => prm -> prm[:J], :speed0 =>
            prm -> prm[:w0]),
        doc = "Motor, inverter and torque control as one block, for studies over minutes and hours. It delivers the torque asked for within its torque and power ratings, after a short delay, and its losses follow a formula. Use an Inverter with a machine and a controller to see currents and voltages.",
        params = [param(:Tmax, 250.0; label = "Largest torque", unit = TORQUE, min = 1e-6),
            param(:Pmax, 100e3; label = "Largest power", unit = "W", min = 1e-3),
            param(:tau, 0.05; label = "Torque response time", unit = "s", min = 1e-6),
            param(:J, 0.05; label = "Rotor inertia", unit = "kg·m²", min = 0.0),
            param(:w0, 0.0; label = "Initial speed", unit = "rad/s"),
            param(:P0, 150.0; label = "Constant loss",
                unit = "W", min = 0.0, group = "Losses"), param(
                :kc, 0.08; label = "Copper loss", min = 0.0, group = "Losses",
                doc = "W/(N·m)², times the square of the torque"),
            param(:ki, 0.6; label = "Iron and friction loss", min = 0.0,
                group = "Losses", doc = "W·s/rad, times the speed"),
            param(:kw, 0.0008; label = "Windage and eddy loss", min = 0.0,
                group = "Losses", doc = "W·s²/rad², times the square of the speed")],
        ports = prm -> (
            [BUSPORT; port(:torque; label = "torque reference", unit = TORQUE); VBUS; CMD;
             shaftin()],
            [shaftport(); port(:w; label = "speed", unit = "rad/s"); POUT;
             port(:t; label = "torque", unit = TORQUE, probe = true);
             port(:limit; label = "torque limit", unit = TORQUE, probe = true);
             port(:eff; label = "efficiency", unit = "1", probe = true,
                 doc = "Power out by power in, in either direction; 0 near standstill");
             port(:loss; label = "losses", unit = "W", probe = true); MEAS; shaftout()]),
        nx = b -> 1, xnom = b -> [b.prm[:Tmax]],
        out = function (b, q)
            w, T, mech = u(b, :shaft_w), x(b), :($(x(b)) * $(u(b, :shaft_w)))
            q === :w && return Any[w]
            (q === :t || q === :shaft_t) && return Any[T]
            q === :limit &&
                return Any[:(min($(p(b, :Tmax)), $(p(b, :Pmax)) / max(abs($w), 1.0e-3)))]
            q === :loss && return Any[:($(p(b, :P0)) + $(p(b, :kc)) * $(sq(T)) +
                         $(p(b, :ki)) * abs($w) + $(p(b, :kw)) * $(sq(w)))]
            q === :eff && return Any[:($(ratioeff)($mech, $(y(b, :loss))))]
            return Any[q === :p ? :(-$mech - $(y(b, :loss))) : q === :m_p ? y(b, :p) : 0.0]
        end,
        deriv = b -> Any[:(($(sat)($(u(b, :torque)), -$(y(b, :limit)), $(y(b, :limit))) -
                            $(x(b))) / $(p(b, :tau)))],
        meters = b -> [Meter("drive loss", :loss, y(b, :loss)),
            Meter("from bus", :info, :($(neg)($(y(b, :p))))),
            Meter("to bus", :info, :($(pos)($(y(b, :p)))))],
        equations = b -> ["τ_r·dT/dt = clamp(T*, ±min(T_max, P_max/|ω|)) − T",
            "losses = P₀ + k_c·T² + k_i·|ω| + k_w·ω²", "P_bus = −T·ω − losses"]))
end
"Current in q for a torque at a given current in d, within the current limit and a second limit `most`."
@inline function iqfor(T, id, psi, dL, pp, Imax, most)
    k = 1.5pp * (psi + dL * id)
    top = min(sqrt(max(Imax * Imax - id * id, 0.0)), most)
    return sat(abs(k) > 1e-12 ? T / k : zero(T), -top, top)
end
"Largest current in q for which a flux of length `reach` suffices when the flux in d is `d`."
@inline iqroom(reach, d, Lq) = sqrt(max(reach * reach - d * d, 0.0)) / Lq
@inline ratioeff(mech, loss) = mech > loss ? mech / (mech + loss) :
                               mech < -loss ? (-mech - loss) / -mech : zero(mech)
