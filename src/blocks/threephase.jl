# Three-phase network parts. See src/physical.jl for the meaning of v, i and the rotating coordinates.
# Ratings are line-to-line RMS volts, as on a name plate; inside, vectors have the peak phase value as length.
# Power taken by a part: P = 1.5·(vd·id + vq·iq), Q = 1.5·(vq·id − vd·iq), with Q > 0 for an inductor.

peak(V) = V * sqrt(2 / 3)
omega(f) = 2pi * f
activepower(v, i) = :(1.5 * ($(v[1]) * $(i[1]) + $(v[2]) * $(i[2])))
reactivepower(v, i) = :(1.5 * ($(v[2]) * $(i[1]) - $(v[1]) * $(i[2])))
rmsvalue(i) = :($(sqrt)(0.5 * ($(sq(i[1])) + $(sq(i[2])))))
pair(b, name; of = u) = (of(b, name, 1), of(b, name, 2))
# d/dt of a current through R and L in coordinates turning at w, for a voltage v across it
function rlderiv(v, i, R, L, w)
    Any[:(($(v[1]) - $R * $(i[1])) / $L + $w * $(i[2])), :(($(v[2]) - $R * $(i[2])) / $L -
                                                           $w * $(i[1]))]
end
const ACP = port(:p; label = "active power", unit = "W", probe = true)
const ACQ = port(:q; label = "reactive power", unit = "var", probe = true)
const ACI = port(
    :i; label = "current", unit = "A", probe = true, doc = "RMS value per phase")
const RATEDV = param(:V, 400.0; label = "Line voltage", unit = "V",
    min = 1e-3, doc = "Between two phases, RMS")
const RATEDF = param(:f, 50.0; label = "Frequency", unit = "Hz", min = 1e-3)

# Series resistance and inductance of a load that takes P and Q at its rated voltage.
function loadimpedance(prm)
    (d = prm[:P]^2 + prm[:Q]^2;
        (prm[:V]^2 * prm[:P] / d, prm[:V]^2 * prm[:Q] / d / omega(prm[:f])))
end
bankcapacitance(prm) = prm[:Q] / (omega(prm[:f]) * prm[:V]^2)

let cat = "Three-Phase"
    register_block!(BlockDef(; type = "ac.grid",
        title = "Three-Phase Grid",
        category = cat,
        shape = "physical",
        symbol = "acgrid",
        doc = "A stiff public grid: balanced voltages of fixed size and frequency. Join a Three-Phase Line to it for a weak grid. The optional input scales the voltage, for example to 0.5 during a sag.",
        params = [RATEDV, RATEDF, param(:angle, 0.0; label = "Phase angle", unit = "deg")],
        ports = prm -> (
            [port(:level; label = "voltage factor", optional = true, default = 1.0);
             sourcein()],
            [acport(); port(:p; label = "power delivered", unit = "W", probe = true);
             port(:q; label = "reactive power delivered", unit = "var", probe = true); ACI;
             sourceout()]),
        traits = Dict{Symbol, Any}(:source => prm -> omega(prm[:f]),
            :voltage0 => prm -> peak(prm[:V]) * cis(deg2rad(prm[:angle]))),
        runtime = prm -> [:vd => [peak(prm[:V]) * cosd(prm[:angle])],
            :vq => [peak(prm[:V]) * sind(prm[:angle])], :w => [omega(prm[:f])]],
        out = function (b, q)
            v, i = pair(b, :ac_v; of = y), pair(b, :ac_i)
            q === :ac_v &&
                return Any[:($(u(b, :level)) * $(p(b, :vd))), :($(u(b, :level)) *
                                                                $(p(b, :vq)))]
            return Any[q === :ac_f ? p(b, :w) :
                       q === :p ? activepower(v, i) :
                       q === :q ? reactivepower(v, i) : rmsvalue(i)]
        end,
        meters = b -> [Meter("import", :input, :($(pos)($(y(b, :p))))),
            Meter("export", :export, :($(neg)($(y(b, :p)))))], equations = b -> ["v = √(2/3)·V·e^{jθ}"]))
    register_block!(BlockDef(; type = "ac.line",
        title = "Three-Phase Line",
        category = cat,
        shape = "physical",
        symbol = "line",
        doc = "Resistance and inductance in series, per phase: a cable, a filter or the impedance of a weak grid. A capacitor bank or a resistive load has to hold the voltage at its far end.",
        params = [param(:R, 0.1; label = "Resistance", unit = "Ω", min = 0.0),
            param(:L, 1e-3; label = "Inductance", unit = "H", min = 1e-12)],
        ports = prm -> ([acport(:a); acin(:a); acin(:b)],
            [acport(:b); ACI; port(:loss; label = "losses", unit = "W", probe = true);
             acout(:a); acout(:b)]), traits = Dict{Symbol, Any}(:branch => prm -> 1.0),
        nx = b -> 2, xnom = b -> [10.0, 10.0],
        out = (b, q) -> (i = (x(b, 1), x(b, 2));
            q === :a_i ? Any[x(b, 1), x(b, 2)] :
            q === :b_i ? Any[:(-$(x(b, 1))), :(-$(x(b, 2)))] :
            q === :i ? Any[rmsvalue(i)] :
            Any[:(1.5 * $(p(b, :R)) * ($(sq(i[1])) + $(sq(i[2]))))]),
        deriv = function (b)
            va, vb = pair(b, :a_v), pair(b, :b_v)
            return rlderiv(Any[:($(va[k]) - $(vb[k])) for k in 1:2],
                (x(b, 1), x(b, 2)), p(b, :R), p(b, :L), u(b, :a_f))
        end,
        meters = b -> [Meter("line loss", :loss, y(b, :loss))], stores = b -> Pair{
            String, Any}["magnetic" => :(0.75 * $(p(b, :L)) * ($(sq(x(b, 1))) + $(sq(x(b, 2)))))],
        equations = b -> ["L·di/dt = v_a − v_b − (R + jωL)·i"]))
    register_block!(BlockDef(; type = "ac.transformer",
        title = "Transformer",
        category = cat,
        shape = "physical",
        symbol = "transformer",
        doc = "A three-phase transformer with its short-circuit impedance. The magnetising current and the phase shift of a delta winding are left out. The voltage at the far side needs a capacitor bank or a resistive load.",
        params = [param(:S, 100e3; label = "Rated power", unit = "VA", min = 1e-3),
            param(:V1, 20000.0; label = "Line voltage at a", unit = "V", min = 1e-3),
            param(:V2, 400.0; label = "Line voltage at b", unit = "V", min = 1e-3),
            param(:uk, 0.04; label = "Short-circuit voltage",
                unit = "pu", min = 1e-6, max = 1.0),
            param(:ur, 0.01; label = "Resistive part of it",
                unit = "pu", min = 0.0, max = 1.0),
            RATEDF],
        validate = prm -> prm[:ur] < prm[:uk] ? String[] :
                          ["the resistive part must be smaller than the short-circuit voltage"],
        ports = prm -> ([acport(:a; label = "a"); acin(:a); acin(:b)],
            [acport(:b; label = "b"); ACI;
             port(:loss; label = "losses", unit = "W", probe = true); acout(:a); acout(:b)]), traits = Dict{
            Symbol, Any}(:branch => prm -> prm[:V1] / prm[:V2]),
        runtime = prm -> (Z = prm[:V2]^2 / prm[:S];
            [:n => [prm[:V1] / prm[:V2]], :R => [prm[:ur] * Z],
                :L => [sqrt(prm[:uk]^2 - prm[:ur]^2) * Z / omega(prm[:f])]]), nx = b -> 2, xnom = b -> fill(
            sqrt(2) * b.prm[:S] / (sqrt(3) * b.prm[:V2]), 2),
        out = (b, q) -> (i = (x(b, 1), x(b, 2));
            q === :a_i ? Any[:($(i[1]) / $(p(b, :n))), :($(i[2]) / $(p(b, :n)))] :
            q === :b_i ? Any[:(-$(i[1])), :(-$(i[2]))] :
            q === :i ? Any[rmsvalue(i)] :
            Any[:(1.5 * $(p(b, :R)) * ($(sq(i[1])) + $(sq(i[2]))))]),
        deriv = function (b)
            va, vb = pair(b, :a_v), pair(b, :b_v)
            return rlderiv(Any[:($(va[k]) / $(p(b, :n)) - $(vb[k])) for k in 1:2],
                (x(b, 1), x(b, 2)), p(b, :R), p(b, :L), u(b, :a_f))
        end,
        meters = b -> [Meter("winding loss", :loss, y(b, :loss))], stores = b -> Pair{
            String, Any}["magnetic" => :(0.75 * $(p(b, :L)) * ($(sq(x(b, 1))) + $(sq(x(b, 2)))))],
        equations = b -> ["L·di/dt = v_a/n − v_b − (R + jωL)·i", "i_a = i/n, n = V_a/V_b"]))
    register_block!(BlockDef(; type = "ac.load",
        title = "Three-Phase Load",
        category = cat,
        shape = "terminal",
        symbol = "acload",
        doc = "A balanced load given by the power it takes at rated voltage: a resistance, a resistance with an inductance, or a load that takes the same power whatever the voltage.",
        params = [
            param(:kind, "resistive"; kind = :enum,
                options = ["resistive", "inductive", "power"],
                label = "Behaviour", structural = true),
            param(:P, 10e3; label = "Active power", unit = "W", min = 0.0),
            param(:Q, 3e3; label = "Reactive power", unit = "var",
                doc = "Not used by a resistive load."),
            RATEDV,
            RATEDF],
        validate = prm -> prm[:kind] == "resistive" && prm[:P] <= 0 ?
                          ["a resistive load needs a power above zero"] :
                          prm[:kind] == "inductive" && prm[:Q] <= 0 ?
                          ["an inductive load needs a reactive power above zero; use a Capacitor Bank for a negative one"] :
                          String[],
        ports = prm -> (
            [acport();
             prm[:kind] == "power" ?
             [port(:scale; label = "load factor", optional = true, default = 1.0)] : Port[];
             acin()],
            [ACP; ACQ; ACI; acout()]),
        traits = Dict{Symbol, Any}(:conductance =>
            prm -> prm[:kind] == "resistive" ? prm[:P] / prm[:V]^2 : nothing),
        runtime = prm -> (z = prm[:kind] == "inductive" ? loadimpedance(prm) : (0.0, 1.0);
            [:G => [prm[:P] / prm[:V]^2], :R => [z[1]],
                :L => [z[2]], :P => [prm[:P]], :Q => [prm[:Q]]]),
        nx = b -> b.prm[:kind] == "inductive" ? 2 : 0, xnom = b -> b.prm[:kind] ==
                                                                   "inductive" ?
                                                                   [10.0, 10.0] : Float64[],
        x0 = b -> b.prm[:kind] == "inductive" ?
                  (z = loadimpedance(b.prm);
            i = get(b.prm, :ac_v0, 0.0im) / (z[1] + im * get(b.prm, :ac_f0, 0.0) * z[2]);
            [real(i), imag(i)]) : Float64[],
        out = function (b, q)
            v, i, kind = pair(b, :ac_v), pair(b, :ac_i; of = y), b.prm[:kind]
            q === :p && return Any[activepower(v, i)]
            q === :q && return Any[reactivepower(v, i)]
            q === :i && return Any[rmsvalue(i)]
            kind == "resistive" && return Any[:($(p(b, :G)) * $(v[k])) for k in 1:2]
            kind == "inductive" && return Any[x(b, 1), x(b, 2)]
            k = :($(u(b, :scale)) / (1.5 * max($(sq(v[1])) + $(sq(v[2])), 1.0)))
            return Any[
                :($k * ($(p(b, :P)) * $(v[1]) + $(p(b, :Q)) * $(v[2]))), :($k *
                                                                           ($(p(b, :P)) *
                                                                            $(v[2]) -
                                                                            $(p(b, :Q)) *
                                                                            $(v[1])))]
        end,
        deriv = b -> b.prm[:kind] == "inductive" ?
                     rlderiv(
            pair(b, :ac_v), (x(b, 1), x(b, 2)), p(b, :R), p(b, :L), u(b, :ac_f)) : Any[],
        meters = b -> [Meter("served",
            :served,
            b.prm[:kind] == "inductive" ?
            :(1.5 * $(p(b, :R)) * ($(sq(x(b, 1))) + $(sq(x(b, 2))))) : y(b, :p))],
        stores = b -> b.prm[:kind] == "inductive" ?
                      Pair{String, Any}["magnetic" => :(0.75 * $(p(b, :L)) * ($(sq(x(b, 1))) + $(sq(x(
            b, 2)))))] : Pair{String, Any}[],
        equations = b -> b.prm[:kind] == "resistive" ? ["i = P/V²·v"] :
                         b.prm[:kind] == "inductive" ?
                         ["L·di/dt = v − (R + jωL)·i", "R + jωL = V²/(P − jQ)"] :
                         ["i = ⅔·(P − jQ)/v*"]))
    register_block!(BlockDef(; type = "ac.capacitor",
        title = "Capacitor Bank",
        category = cat,
        shape = "terminal",
        symbol = "acbank",
        doc = "Capacitors that supply reactive power, for example to an induction machine. At the end of a line they hold the voltage. Directly on a stiff grid their charging current after a voltage step is left out.",
        params = [
            param(:Q, 5e3; label = "Reactive power supplied", unit = "var",
                min = 1e-6, doc = "At rated voltage and frequency"),
            RATEDV,
            RATEDF],
        ports = prm -> (
            [acport(); port(:ac_d; hidden = true, optional = true, width = 2); acin()],
            [ACQ; ACI; acout()]), traits = Dict{Symbol, Any}(:capacitance =>
            bankcapacitance),
        runtime = prm -> [:C => [bankcapacitance(prm)]],
        out = function (b, q)
            v, i = pair(b, :ac_v), pair(b, :ac_i; of = y)
            q === :q && return Any[reactivepower(v, i)]
            q === :i && return Any[rmsvalue(i)]
            c = p(b, :C)
            return get(b.prm, :held, true) ?
                   Any[:(-$c * $(u(b, :ac_f)) * $(v[2])), :($c * $(u(b, :ac_f)) *
                                                            $(v[1]))] :
                   Any[:($c * $(u(b, :ac_d, k))) for k in 1:2]
        end,
        equations = b -> ["i = C·dv/dt + jωC·v", "C = Q/(ω·V²)"]))
    register_block!(BlockDef(; type = "ac.converter",
        title = "Grid Converter",
        category = cat,
        shape = "device",
        symbol = "converter",
        role = :device,
        traits = Dict{Symbol, Any}(:kind => :drive),
        doc = "Joins a DC bus to a three-phase grid. It follows an active and a reactive power reference with a current controller, in both directions, so it can be a rectifier, a solar inverter or a charger that feeds back.",
        params = [param(:S, 20e3; label = "Rated power", unit = "VA", min = 1e-3),
            param(:V, 400.0; label = "Rated line voltage", unit = "V", min = 1e-3,
                doc = "Sets the current limit together with the rated power."),
            param(:eta, 0.97; label = "Efficiency", min = 0.01, max = 1.0),
            param(:tau, 0.002; label = "Current response time", unit = "s", min = 1e-6)],
        ports = prm -> (
            [BUSPORT; port(:pref; label = "power into bus", unit = "W");
             port(:qref; label = "reactive power", unit = "var", optional = true,
                 doc = "Taken from the grid; negative supplies it."); VBUS; CMD; acin()],
            [acport(); POUT;
             port(:pac; label = "power from grid", unit = "W", probe = true);
             port(:q; label = "reactive power from grid", unit = "var", probe = true); ACI;
             port(:loss; label = "losses", unit = "W", probe = true); MEAS; acout()]),
        runtime = prm -> [:Imax => [sqrt(2) * prm[:S] / (sqrt(3) * prm[:V])],
            :eta => [prm[:eta]], :tau => [prm[:tau]]], nx = b -> 2, xnom = b -> fill(
            sqrt(2) * b.prm[:S] / (sqrt(3) * b.prm[:V]), 2),
        out = function (b, q)
            v, i = pair(b, :ac_v), (x(b, 1), x(b, 2))
            q === :ac_i && return Any[i...]
            q === :pac && return Any[activepower(v, i)]
            q === :q && return Any[reactivepower(v, i)]
            q === :i && return Any[rmsvalue(i)]
            q === :p &&
                return Any[:($(tobus)($(y(b, :pac)), $(p(b, :eta)), $(p(b, :eta))))]
            q === :loss && return Any[:($(y(b, :pac)) - $(y(b, :p)))]
            return Any[q === :m_p ? y(b, :p) : 0.0]
        end,
        deriv = function (b)
            v = pair(b, :ac_v)
            k = :(1.5 * max($(sq(v[1])) + $(sq(v[2])), 1.0))
            P, Q = :($(todevice)($(u(b, :pref)), $(p(b, :eta)), $(p(b, :eta)))),
            u(b, :qref)
            a, c = :(($P * $(v[1]) + $Q * $(v[2])) / $k),
            :(($P * $(v[2]) - $Q * $(v[1])) / $k)
            return Any[
                :(($(limited)($a, $c, $(p(b, :Imax))) - $(x(b, 1))) / $(p(b, :tau))), :(($(limited)(
                    $c, $a, $(p(b, :Imax))) - $(x(b, 2))) / $(p(b, :tau)))]
        end,
        meters = b -> [Meter("converter loss", :loss, y(b, :loss))], equations = b -> [
            "i* = ⅔·(P* − jQ*)/v*, with |i*| ≤ I_max", "τ·di/dt = i* − i",
            "P_bus = η·P_ac when charging the bus, P_ac/η when feeding back"]))
end
"The component `a` of a vector (a, c) shortened to a length of at most `top`."
@inline limited(a, c, top) = (r = sqrt(a * a + c * c); r > top ? a * top / r : a)
