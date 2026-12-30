# Sources described by what drives them: a PV array by sunlight and temperature, a generator set by its rating.

"A definition like another one, with some fields replaced."
function variant(dd::BlockDef; kw...)
    BlockDef(; (f => getfield(dd, f) for f in fieldnames(BlockDef) if !haskey(kw, f))..., kw...)
end

# ---------------------------------------------------------------- photovoltaic module, single-diode model

struct Module1
    Iph::Float64
    I0::Float64
    a::Float64
    Rs::Float64
end
"""
    fitmodule(Voc, Isc, Vmp, Imp)

Single-diode model with series resistance that passes through the three data-sheet points, with its maximum
power at (Vmp, Imp). Returns nothing when no such curve exists.
"""
function fitmodule(Voc, Isc, Vmp, Imp)
    # E is the diode current at maximum power; the slope condition there gives Rs = Vmp/Imp − a/E
    I0(a) = Isc / expm1(Voc / a)
    f(a) = (E = Isc - Imp + I0(a); 2Vmp - Imp * a / E - a * log(E / I0(a)))
    lo, hi = Voc / 200, Voc / 2
    f(lo) * f(hi) < 0 || return nothing
    for _ in 1:200
        c = (lo + hi) / 2
        f(lo) * f(c) <= 0 ? (hi = c) : (lo = c)
    end
    a = (lo + hi) / 2
    Rs = Vmp / Imp - a / (Isc - Imp + I0(a))
    return Rs < 0 ? nothing : Module1(Isc, I0(a), a, Rs)
end
"The module at irradiance `G` in W/m² and cell temperature `T` in °C. `α` and `β` are relative to Isc and Voc."
function moduleat(m::Module1, Voc, G, T, α, β)
    dT = T - 25
    a = m.a * (T + 273.15) / 298.15
    Isc = m.Iph * (1 + α * dT)
    return Module1(Isc * G / 1000, Isc / expm1(Voc * (1 + β * dT) / a), a, m.Rs)
end
modulecurrent(m, vd) = m.Iph - m.I0 * expm1(vd / m.a)
"Voltage, current and power at the maximum power point, found on the curve itself."
function maxpower(m::Module1)
    m.Iph <= 0 && return 0.0, 0.0, 0.0
    P(vd) = (i = modulecurrent(m, vd); (vd - i * m.Rs) * i)
    lo, hi = 0.0, m.a * log1p(m.Iph / m.I0)
    r = (sqrt(5) - 1) / 2
    for _ in 1:90
        c, d_ = hi - r * (hi - lo), lo + r * (hi - lo)
        P(c) > P(d_) ? (hi = d_) : (lo = c)
    end
    vd = (lo + hi) / 2
    i = modulecurrent(m, vd)
    return vd - i * m.Rs, i, P(vd)
end

"Power of an array over time from its irradiance and air temperature. The cells are warmer than the air in proportion to the sunlight."
function arraypower(prm)
    m = fitmodule(prm[:Voc], prm[:Isc], prm[:Vmp], prm[:Imp])
    m === nothing && return nothing
    g, ta = prm[:irradiance], prm[:ambient]
    ts = sort!(unique!([g.t; g.period == ta.period || ta.period == 0 ? ta.t : Float64[]]))
    ts = [t for t in ts if t >= g.t[1] && (g.period == 0 || t < g.t[1] + g.period)]
    n = prm[:series] * prm[:strings] * prm[:efficiency]
    pw = [begin
              G = max(0.0, value(g, t))
              Tair = value(ta, t)
              n * maxpower(moduleat(m, prm[:Voc], G, Tair + G * (prm[:NOCT] - 20) / 800,
                  prm[:alpha], prm[:beta]))[3]
          end
          for t in ts]
    return Profile(
        ts, pw; interp = g.interp, period = g.period, source = g.source, unit = "W")
end

let pv = REGISTRY["microgrid.pv"]
    keepers = [q for q in pv.params if q.name in (:scale, :curtailable, :Vlow)]
    register_block!(variant(
        pv; type = "microgrid.pv_array", title = "PV Array", symbol = "solar",
        doc = "A photovoltaic array at its maximum power point, computed from sunlight and air temperature with a single-diode model fitted to the module's data sheet. The defaults describe a 200 W module of 54 cells.",
        params = vcat(
            [
                param(:irradiance, Dict("t" => [0.0], "v" => [1000.0]);
                    kind = :profile, unit = "W/m²", label = "Irradiance",
                    doc = "On the plane of the modules."),
                param(:ambient, Dict("t" => [0.0], "v" => [25.0]);
                    kind = :profile, unit = "°C", label = "Air temperature"),
                param(:series, 10; kind = :int, min = 1, label = "Modules in series"), param(
                    :strings, 1; kind = :int, min = 1, label = "Parallel strings"),
                param(:efficiency, 0.96; label = "Tracking and converter efficiency",
                    min = 0.01, max = 1.0),
                param(:Voc, 32.9; label = "Open-circuit voltage", unit = "V",
                    min = 1e-3, group = "Module data sheet, 1000 W/m², 25 °C"), param(
                    :Isc, 8.21; label = "Short-circuit current", unit = "A",
                    min = 1e-6, group = "Module data sheet, 1000 W/m², 25 °C"),
                param(:Vmp, 26.3; label = "Voltage at maximum power", unit = "V",
                    min = 1e-3, group = "Module data sheet, 1000 W/m², 25 °C"),
                param(:Imp, 7.61; label = "Current at maximum power", unit = "A",
                    min = 1e-6, group = "Module data sheet, 1000 W/m², 25 °C"), param(
                    :alpha, 3.87e-4; label = "Temperature coefficient of Isc",
                    unit = "1/K", group = "Module data sheet, 1000 W/m², 25 °C"),
                param(:beta, -3.74e-3; label = "Temperature coefficient of Voc",
                    unit = "1/K", group = "Module data sheet, 1000 W/m², 25 °C"),
                param(
                    :NOCT, 47.0; label = "Nominal operating cell temperature", unit = "°C",
                    min = 20.0, group = "Module data sheet, 1000 W/m², 25 °C")],
            keepers),
        ports = prm -> (
            [BUSPORT, VBUS, CMD], pv.ports(Dict{Symbol, Any}(:source => "profile"))[2]),
        validate = function (prm)
            prm[:Vmp] < prm[:Voc] && prm[:Imp] < prm[:Isc] ||
                return ["the maximum power point must lie below the open-circuit voltage and the short-circuit current"]
            pr = arraypower(prm)
            pr === nothing &&
                return ["no diode curve passes through these data-sheet values; check them"]
            # from here on the array is a generator with this power profile, at every level and for every forecast
            prm[:profile], prm[:source] = pr, "profile"
            return String[]
        end,
        equations = b -> [
            "I = I_ph − I₀·(exp((V + I·R_s)/a) − 1), fitted to V_oc, I_sc, V_mp, I_mp",
            "T_cell = T_air + G·(NOCT − 20)/800", "P_available = n_s·n_p·η·max(V·I)"]))
end

let gr = REGISTRY["microgrid.grid"]
    spec(n; kw...) = (q = gr.params[findfirst(q -> q.name === n, gr.params)];
        ParamSpec(;
            (f => getfield(q, f)
            for f in fieldnames(ParamSpec) if !haskey(kw, f))..., kw...))
    register_block!(variant(gr;
        type = "microgrid.genset",
        title = "Dispatchable Generator",
        symbol = "generator",
        doc = "A generator set or fuel cell that delivers the commanded power up to its rating. It cannot absorb power. Start-up, minimum load and wear are not modelled.",
        params = [
            spec(:importmax; label = "Rated power", default = 3000.0,
                doc = "Largest power it can deliver to the bus."),
            spec(:available; label = "Availability", doc = "1 available, 0 out of service."),
            spec(:tau; label = "Response time", default = 0.5),
            spec(:price; label = "Fuel cost per kWh delivered", default = Dict(
                "t" =>
                    [0.0], "v" => [0.35])),
            param(:eta,
                0.35;
                label = "Efficiency",
                min = 0.01,
                max = 1.0,
                doc = "Electrical energy delivered per unit of fuel energy. Used to report the fuel.")],
        validate = prm -> (
            prm[:exportmax] = 0.0; prm[:feedin] = Profile([0.0], [0.0]); String[]),
        runtime = prm -> [:importmax => [prm[:importmax]], :exportmax => [0.0],
            :tau => [prm[:tau]], :eta => [prm[:eta]]],
        meters = b -> [Meter("generation", :input, :($(pos)($(y(b, :p))))),
            Meter("export", :export, :($(neg)($(y(b, :p))))),
            Meter("fuel energy", :info, :($(pos)($(y(b, :p))) / $(p(b, :eta))))],
        equations = b -> ["τ·dP/dt = clamp(P*, 0, P_rated) − P", "fuel = ∫ P/η dt"]))
end
