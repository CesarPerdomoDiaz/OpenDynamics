# Microgrids toolbox: averaged devices on a DC bus. Positive power is injected into the bus.
# Every device returns its bus power `p` and four measurements used by a supervisor:
#   m_p    power now (loads and generators: the power they would exchange if not shed or curtailed)
#   m_dis  how much more it could inject (storage, grid) or how much of it may be shed (loads)
#   m_ch   how much it could absorb (storage, grid) or how much may be curtailed (generators)
#   m_e    usable stored energy in joules
# The supervisor answers with one command per device: a bus power for storage and grid, a shed power
# for loads, a curtailed power for generators.

const KWH = 3.6e6
const BUSPORT = port(:bus; label = "", kind = :power, doc = "DC bus terminal")
const VBUS = port(:vbus; hidden = true, unit = "V")
const CMD = port(:cmd; hidden = true, optional = true)
const MEAS = [
    port(:m_p; hidden = true, unit = "W"), port(:m_dis; hidden = true, unit = "W"),
    port(:m_ch; hidden = true, unit = "W"), port(:m_e; hidden = true, unit = "J")]
const POUT = port(:p; label = "bus power", unit = "W",
    doc = "Power injected into the bus; negative while absorbing.")
command(b) = get(b.prm, :supervised, false) ? u(b, :cmd) : u(b, :u)
@inline pos(v) = v > 0 ? v : zero(v)
@inline neg(v) = v < 0 ? -v : zero(v)
@inline safediv(a, b) = b > 1e-9 ? a / b : zero(a)
# Bus side to device side of a converter with one efficiency per direction, and back.
@inline todevice(p, ηd, ηc) = p >= 0 ? p / ηd : p * ηc
@inline tobus(p, ηd, ηc) = p >= 0 ? p * ηd : p / ηc

# ---------------------------------------------------------------- bus
register_block!(BlockDef(;
    type = "microgrid.bus", title = "DC Bus", category = "Microgrid",
    shape = "bus", symbol = "bus", role = :bus,
    doc = "A named DC bus with finite capacitance. Draw a wire from any device's power terminal to the bar. The run stops, with an explanation, if the voltage leaves the protection limits.",
    params = [param(:C, 0.02; label = "Capacitance", unit = "F", min = 1e-9),
        param(:V0, 400.0; label = "Initial voltage", unit = "V", min = 1e-3),
        param(:Vnom, 400.0; label = "Nominal voltage", unit = "V", min = 1e-3),
        param(:Vmin,
            200.0;
            label = "Undervoltage trip",
            unit = "V",
            min = 1e-3,
            doc = "The run stops here, before a constant-power load makes the equations singular."), param(
            :Vmax, 500.0; label = "Overvoltage trip", unit = "V", min = 1e-3),
        param(:low, 0.97; label = "Reporting band, low", unit = "1", min = 0.0,
            doc = "Per unit of nominal. Used only to report the time spent outside."), param(
            :high, 1.04; label = "Reporting band, high", unit = "1", min = 0.0)],
    ports = prm -> ([BUSPORT, port(:p; hidden = true, width = 0, unit = "W")],
        [port(:v; label = "voltage", unit = "V"),
            port(:net; label = "net power", unit = "W", probe = true)]),
    validate = prm -> prm[:Vmin] < prm[:V0] < prm[:Vmax] ?
                      (prm[:low] < prm[:high] ? String[] :
                       ["the reporting band is empty"]) :
                      ["the initial voltage must lie between the trip limits"],
    nx = b -> 1, x0 = b -> [b.prm[:V0]], xnom = b -> [b.prm[:Vnom]],
    out = (b, q) -> Any[q === :v ? x(b) :
                        addall([u(b, :p, i) for i in 1:length(b.src[:p])])],
    deriv = b -> Any[:($(y(b, :net)) / ($(p(b, :C)) * $(x(b))))],
    guards = b -> [
        Guard(; expr = :($(x(b)) - $(p(b, :Vmin))),
            dir = -1,
            kind = :stop,
            label = "bus voltage fell to the undervoltage trip: the sources could not supply the demand"),
        Guard(; expr = :($(x(b)) - $(p(b, :Vmax))),
            dir = 1,
            kind = :stop,
            label = "bus voltage rose to the overvoltage trip: the surplus could not be absorbed"),
        Guard(; expr = :($(x(b)) - $(p(b, :low)) * $(p(b, :Vnom))),
            label = "crossed the lower edge of the reporting band"), Guard(;
            expr = :($(x(b)) - $(p(b, :high)) * $(p(b, :Vnom))),
            label = "crossed the upper edge of the reporting band")],
    meters = b -> [Meter("time outside band",
        :info,
        :(ifelse(
            ($(x(b)) < $(p(b, :low)) * $(p(b, :Vnom))) |
            ($(x(b)) > $(p(b, :high)) * $(p(b, :Vnom))),
            1.0,
            0.0)))],
    stores = b -> Pair{String, Any}["bus capacitance" => :(0.5 * $(p(b, :C)) * $(x(b)) * $(x(b)))],
    equations = b -> ["C·V·dV/dt = Σ P_branch", "E_bus = ½·C·V²"]))

# ---------------------------------------------------------------- loads and generators
const PROFILEPARAM = param(
    :profile, Dict("t" => [0.0], "v" => [1000.0]); kind = :profile, unit = "W",
    label = "Power", doc = "Interval data are held between timestamps.")
const SOURCEPARAM = param(
    :source, "profile"; kind = :enum, options = ["profile", "signal"],
    label = "Power from", structural = true)
const SCALE = param(:scale, 1.0; label = "Scale", min = 0.0,
    doc = "Multiplies the power. Two copies at 0.5 equal one at 1.")
function proftabs(b)
    b.prm[:source] == "profile" ?
    [b.prm[:profile].t, b.prm[:profile].v, [b.prm[:profile].period]] : Vector{Float64}[]
end
function profsources(b)
    b.prm[:source] == "profile" && b.prm[:profile].interp === :zoh ?
    Any[:($(zohlookup)($(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t))] : Any[]
end
function rawpower(b)
    :($(p(b, :scale)) * $(b.prm[:source] == "signal" ? u(b, :u) :
        b.prm[:profile].interp === :zoh ? s(b) :
        :($(linlookup)($(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t))))
end
function sourceport(prm)
    prm[:source] == "signal" ? [port(:u; label = "power", unit = "W")] : Port[]
end
function profbreaks(b, a, c)
    b.prm[:source] == "profile" ? profilebreaks(b.prm[:profile], a, c) : Float64[]
end

register_block!(BlockDef(;
    type = "microgrid.load", title = "Load", category = "Power devices", shape = "device",
    symbol = "load", role = :device, traits = Dict{Symbol, Any}(:kind => :load),
    doc = "Consumes a power profile, a signal, or the power of a resistance. Below the current-limit voltage a power load draws constant current instead, and the difference is reported as unserved.",
    params = [
        param(:behaviour, "power"; kind = :enum, options = ["power", "resistance"],
            label = "Behaviour", structural = true),
        SOURCEPARAM,
        PROFILEPARAM,
        SCALE,
        param(:R, 160.0; label = "Resistance", unit = "Ω", min = 1e-6),
        param(:sheddable, 1.0; label = "Sheddable fraction", min = 0.0, max = 1.0,
            doc = "The share of demand a supervisor may refuse to serve."), param(
            :priority, 1; kind = :int, min = 1, max = 9, label = "Shedding order",
            doc = "Loads with a higher number are shed first."),
        param(:Vlow, 300.0; label = "Current-limit voltage", unit = "V", min = 1e-3)],
    ports = prm -> (
        [BUSPORT; prm[:behaviour] == "power" ? sourceport(prm) : Port[]; VBUS; CMD],
        [POUT; port(:demand; label = "demand", unit = "W", probe = true);
         port(:unserved; label = "unserved power", unit = "W", probe = true); MEAS]),
    runtime = prm -> [:scale => [prm[:scale]], :R => [prm[:R]],
        :sheddable => [prm[:sheddable]], :Vlow => [prm[:Vlow]]],
    tabs = b -> b.prm[:behaviour] == "power" ? proftabs(b) : Vector{Float64}[], sources = b -> b.prm[:behaviour] ==
                                                                                               "power" ?
                                                                                               profsources(b) :
                                                                                               Any[],
    breaks = (b, a, c) -> b.prm[:behaviour] == "power" ? profbreaks(b, a, c) : Float64[],
    out = function (b, q)
        v, dem = u(b, :vbus), y(b, :demand)
        shed = get(b.prm, :supervised, false) ?
               :($(sat)($(u(b, :cmd)), 0.0, $(p(b, :sheddable)) * $dem)) : 0.0
        res = b.prm[:behaviour] == "resistance"
        q === :demand && return Any[res ? :($(p(b, :scale)) * $v * $v / $(p(b, :R))) :
                   :($(pos)($(rawpower(b))))]
        q === :p && return Any[res ? :(-($dem - $shed)) :
                   :(-($dem - $shed) * $(sat)($v / $(p(b, :Vlow)), 0.0, 1.0))]
        q === :unserved && return Any[:($dem + $(y(b, :p)))]
        q === :m_p && return Any[:(-$dem)]
        q === :m_dis && return Any[:($(p(b, :sheddable)) * $dem)]
        return Any[0.0]
    end,
    meters = b -> [Meter("served", :served, :(-$(y(b, :p)))),
        Meter("unserved", :unserved, y(b, :unserved))],
    equations = b -> b.prm[:behaviour] == "resistance" ? ["P = −V²/R"] :
                     ["P = −(P_demand − P_shed)·min(1, V/V_low)"]))

function generatorblock(type, title, symbol, doc, signed, default)
    register_block!(BlockDef(;
        type, title, category = "Power devices", shape = "device", symbol,
        role = :device, traits = Dict{Symbol, Any}(:kind => :generator), doc,
        params = [SOURCEPARAM,
            param(:profile, default; kind = :profile, unit = "W", label = "Power"),
            SCALE, param(:curtailable, true; kind = :bool, label = "Can be curtailed"),
            param(:Vlow, 300.0; label = "Current-limit voltage", unit = "V", min = 1e-3)],
        ports = prm -> ([BUSPORT; sourceport(prm); VBUS; CMD],
            [POUT; port(:available; label = "available power", unit = "W", probe = true);
             port(:curtailed; label = "curtailed power", unit = "W", probe = true); MEAS]),
        runtime = prm -> [:scale => [prm[:scale]],
            :curtailable => [prm[:curtailable] ? 1.0 : 0.0], :Vlow => [prm[:Vlow]]],
        tabs = proftabs, sources = profsources, breaks = profbreaks,
        validate = prm -> signed || prm[:source] == "signal" ||
                          all(>=(0), prm[:profile].v) ? String[] :
                          ["the profile has negative values; use a Signed Generator"],
        out = function (b, q)
            av = y(b, :available)
            q === :available &&
                return Any[signed ? rawpower(b) : :($(pos)($(rawpower(b))))]
            q === :curtailed && return Any[get(b.prm, :supervised, false) ?
                       :($(sat)($(u(b, :cmd)), 0.0, $(p(b, :curtailable)) * $(pos)($av))) : 0.0]
            q === :p && return Any[signed ?
                       :($(pos)($av) - $(y(b, :curtailed)) -
                         $(neg)($av) * $(sat)($(u(b, :vbus)) / $(p(b, :Vlow)), 0.0, 1.0)) :
                       :($av - $(y(b, :curtailed)))]
            q === :m_p && return Any[av]
            q === :m_ch && return Any[:($(p(b, :curtailable)) * $(pos)($av))]
            return Any[0.0]
        end,
        meters = b -> [Meter("generation", :input, :($(pos)($(y(b, :p)))));
                       signed ?
                       [Meter("motoring", :served, :($(neg)($(y(b, :p))))),
                           Meter("motoring not served", :unserved,
                               :($(neg)($(y(b, :available))) - $(neg)($(y(b, :p)))))] :
                       Meter[];
                       Meter("curtailed", :curtailed, y(b, :curtailed))],
        equations = b -> signed ?
                         [
            "P = P_available − P_curtailed", "negative intervals draw power from the bus"] :
                         ["P = P_available − P_curtailed"]))
end
generatorblock("microgrid.pv",
    "PV Generator",
    "solar",
    "Injects an available-power profile. A supervisor may curtail it when the surplus has nowhere to go.",
    false,
    Dict("t" => [0.0], "v" => [2000.0]))
generatorblock("microgrid.generator",
    "Signed Generator",
    "generator",
    "A generator whose profile may turn negative, for example a wind system that motors during part of its cycle. Generation may be curtailed; motoring power is drawn from the bus.",
    true,
    Dict("t" => [0.0, 15.0, 45.0, 65.0, 85.0], "v" => [0.0, 6000.0, 0.0, -2000.0, 0.0], "period" =>
        100.0))

register_block!(BlockDef(; type = "microgrid.grid", title = "Grid Connection",
    category = "Power devices", shape = "device", symbol = "grid",
    role = :device, traits = Dict{Symbol, Any}(:kind => :grid),
    doc = "Imports or exports the commanded power within its limits, with a first-order response. Set the availability profile to 0 to island the microgrid.",
    params = [param(:importmax, 5000.0; label = "Import limit", unit = "W", min = 0.0),
        param(:exportmax, 5000.0; label = "Export limit", unit = "W", min = 0.0),
        param(:available, Dict("t" => [0.0], "v" => [1.0]); kind = :profile,
            label = "Availability", doc = "1 connected, 0 islanded."),
        param(:tau, 0.02; label = "Response time", unit = "s", min = 1e-6), param(
            :price, Dict("t" => [0.0], "v" => [0.2]);
            kind = :profile, label = "Import price per kWh"),
        param(:feedin, Dict("t" => [0.0], "v" => [0.05]); kind = :profile, label = "Export price per kWh")],
    ports = prm -> (
        [BUSPORT, port(:u; label = "command", unit = "W", optional = true), VBUS, CMD],
        [POUT; MEAS]), runtime = prm -> [:importmax => [prm[:importmax]],
        :exportmax => [prm[:exportmax]], :tau => [prm[:tau]]],
    tabs = b -> [b.prm[:available].t, b.prm[:available].v, [b.prm[:available].period]], sources = b -> Any[:($(zohlookup)(
        $(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t) > 0.5 ? 1.0 : 0.0)],
    breaks = (b, a, c) -> profilebreaks(b.prm[:available], a, c), nx = b -> 1, xnom = b -> [max(
        1.0, b.prm[:importmax], b.prm[:exportmax])],
    out = (b, q) -> Any[q === :p || q === :m_p ? :($(s(b)) * $(x(b))) :
                        q === :m_dis ? :($(s(b)) * $(p(b, :importmax))) :
                        q === :m_ch ? :($(s(b)) * $(p(b, :exportmax))) : 0.0],
    deriv = b -> Any[:(($(s(b)) *
                        $(sat)($(command(b)), -$(p(b, :exportmax)), $(p(b, :importmax))) -
                        $(x(b))) / $(p(b, :tau)))],
    meters = b -> [Meter("import", :input, :($(pos)($(y(b, :p))))),
        Meter("export", :export, :($(neg)($(y(b, :p)))))],
    equations = b -> ["τ·dP/dt = clamp(P*, −P_export, P_import) − P"]))

# ---------------------------------------------------------------- storage behind an averaged converter
const CONVERTER = [
    param(:Pmax, 5000.0; label = "Power rating", unit = "W", min = 1e-3,
        group = "Converter", doc = "On the bus side, both directions."),
    param(:Imax, 25.0; label = "Device current limit",
        unit = "A", min = 1e-6, group = "Converter"),
    param(:Ibus, 25.0; label = "Bus current limit",
        unit = "A", min = 1e-6, group = "Converter"), param(
        :etad, 0.96; label = "Efficiency, discharging",
        min = 0.01, max = 1.0, group = "Converter"),
    param(:etac, 0.96; label = "Efficiency, charging",
        min = 0.01, max = 1.0, group = "Converter"),
    param(:tau, 0.005; label = "Current response time",
        unit = "s", min = 1e-6, group = "Converter")]
function withdefaults(specs; kw...)
    [haskey(kw, q.name) ?
     ParamSpec(; (f => getfield(q, f) for f in fieldnames(ParamSpec) if f !== :default)...,
         default = kw[q.name]) : q for q in specs]
end
converterparams(prm) = [k => [prm[k]] for k in (:Pmax, :Imax, :Ibus, :etad, :etac, :tau)]
const TAPER = param(:taper,
    0.01;
    label = "Taper near limits",
    min = 1e-4,
    max = 0.5,
    doc = "Fraction of the operating range over which permitted power falls to zero, so that a limit is approached and never crossed.")

# Limits and current set-point shared by the packaged branches and the separate converter block.
# `v` device terminal voltage, `kd`/`kc` permission to discharge and charge between 0 and 1.
function maxdischarge(b, v, kd)
    :($kd *
      min($(p(b, :Pmax)), $(p(b, :Ibus)) * $(u(b, :vbus)), $(p(b, :etad)) * $(p(b, :Imax)) *
                                                           $v))
end
function maxcharge(b, v, kc)
    :($kc * min($(p(b, :Pmax)), $(p(b, :Ibus)) * $(u(b, :vbus)), $(p(b, :Imax)) * $v /
                                                           $(p(b, :etac))))
end
function currentlag(b, v, i)
    :(($(safediv)(
        $(todevice)($(sat)($(command(b)), -$(y(b, :m_ch)), $(y(b, :m_dis))), $(p(b, :etad)), $(p(b, :etac))),
        $v) - $i) / $(p(b, :tau)))
end
buspower(b, v, i) = :($(tobus)($v * $i, $(p(b, :etad)), $(p(b, :etac))))
function branchouts(extra...)
    [POUT; extra...;
     port(:i; label = "device current", unit = "A",
         probe = true, doc = "Positive while discharging.");
     port(:v; label = "device voltage", unit = "V", probe = true);
     port(:loss; label = "losses", unit = "W", probe = true);
     port(:refused;
         label = "refused power",
         unit = "W",
         probe = true,
         doc = "Commanded minus permitted power: the part a rating, a current limit or an energy limit did not allow.");
     MEAS]
end
branchins() = [BUSPORT, port(:u; label = "command", unit = "W", optional = true), VBUS, CMD]
refused(b) = :($(command(b)) - $(sat)($(command(b)), -$(y(b, :m_ch)), $(y(b, :m_dis))))
function branchmeters(b, internal)
    [Meter("converter loss", :loss, :($(y(b, :v)) * $(y(b, :i)) - $(y(b, :p)))),
        Meter("internal loss", :loss, internal),
        Meter("bus throughput", :info, :(abs($(y(b, :p))))),
        Meter("current squared", :info, :($(y(b, :i)) * $(y(b, :i))))]
end

# Open-circuit voltage given at equally spaced states of charge, and its running integral.
@inline function ocv(v::Vector{Float64}, z)
    n = length(v)
    n == 1 && return v[1]
    q = sat(z, 0.0, 1.0) * (n - 1)
    k = min(unsafe_trunc(Int, q), n - 2)
    return @inbounds v[k + 1] + (q - k) * (v[k + 2] - v[k + 1])
end
@inline function ocvarea(v::Vector{Float64}, c::Vector{Float64}, z)
    n = length(v)
    n == 1 && return v[1] * z
    q = sat(z, 0.0, 1.0) * (n - 1)
    k = min(unsafe_trunc(Int, q), n - 2)
    r = q - k
    return @inbounds (c[k + 1] + r * v[k + 1] + 0.5 * r * r * (v[k + 2] - v[k + 1])) /
                     (n - 1)
end
running(v) = [0.0; cumsum([(v[i] + v[i + 1]) / 2 for i in 1:(length(v) - 1)])]
charge(prm) = prm[:energy] * KWH / ocvarea(prm[:ocv], running(prm[:ocv]), 1.0)   # coulombs

const CELLPARAMS = [
    param(:energy, 5.0; label = "Capacity", unit = "kWh", min = 1e-9,
        doc = "Energy between empty and full at open circuit."),
    param(:soc0, 0.6; label = "Initial state of charge", min = 0.0, max = 1.0),
    param(:socmin, 0.1; label = "Lowest state of charge", min = 0.0, max = 1.0),
    param(:socmax, 0.95; label = "Highest state of charge", min = 0.0, max = 1.0), param(
        :ocv, [180.0, 195.0, 200.0, 205.0, 220.0]; kind = :vector,
        min = 1e-3, unit = "V", label = "Open-circuit voltage",
        doc = "At equally spaced states of charge from empty to full."),
    param(:R, 0.1; label = "Series resistance", unit = "Ω", min = 0.0), param(
        :rc, false; kind = :bool,
        label = "Add a polarisation (RC) pair", structural = true),
    param(:R1, 0.05; label = "Polarisation resistance", unit = "Ω", min = 1e-9),
    param(:C1, 600.0; label = "Polarisation capacitance", unit = "F", min = 1e-9),
    TAPER]
function cellrun(prm)
    [:q => [charge(prm)], :socmin => [prm[:socmin]], :socmax => [prm[:socmax]],
        :width => [prm[:taper] * (prm[:socmax] - prm[:socmin])],
        :R => [prm[:R]], :R1 => [prm[:R1]], :C1 => [prm[:C1]]]
end
function cellcheck(prm)
    [prm[:socmin] < prm[:socmax] ? String[] :
     ["the lowest state of charge must be below the highest"];
     prm[:socmin] <= prm[:soc0] <= prm[:socmax] ? String[] :
     ["the initial state of charge lies outside the limits"]]
end
celltabs(b) = [b.prm[:ocv], running(b.prm[:ocv])]
cellarea(b, z) = :($(p(b, :q)) * $(ocvarea)($(tab(b, 1)), $(tab(b, 2)), $z))
function celleq(rc)
    rc ? ["dz/dt = −i/Q", "V = OCV(z) − v₁ − R·i", "C₁·dv₁/dt = i − v₁/R₁"] :
    ["dz/dt = −i/Q", "V = OCV(z) − R·i"]
end
kdis(b, z, lo) = :($(sat)(($z - $lo) / $(p(b, :width)), 0.0, 1.0))
kchg(b, z, hi) = :($(sat)(($hi - $z) / $(p(b, :width)), 0.0, 1.0))
const BRANCHEQ = ["i* = P*_device / V, limited by ratings and by the taper",
    "τ·di/dt = i* − i", "P = η_d·V·i when discharging, V·i/η_c when charging"]

register_block!(BlockDef(;
    type = "microgrid.battery", title = "Battery", category = "Storage",
    shape = "device", symbol = "battery", role = :device,
    traits = Dict{Symbol, Any}(:kind => :storage, :speed => :slow),
    doc = "A battery with open-circuit voltage and series resistance behind an averaged bidirectional converter. Commands beyond a rating or an energy limit are refused, never silently served.",
    params = [CELLPARAMS; CONVERTER], ports = prm -> (
        branchins(), branchouts(port(:soc; label = "state of charge", unit = "1"))),
    runtime = prm -> [cellrun(prm); converterparams(prm)],
    validate = cellcheck,
    tabs = celltabs,
    nx = b -> 2 + b.prm[:rc], x0 = b -> [b.prm[:soc0]; 0.0; zeros(Int(b.prm[:rc]))],
    xnom = b -> [1.0; b.prm[:Imax]; ones(Int(b.prm[:rc]))],
    out = function (b, q)
        z, i = x(b, 1), x(b, 2)
        q === :soc && return Any[z]
        q === :i && return Any[i]
        q === :v && return Any[b.prm[:rc] ?
                   :($(ocv)($(tab(b, 1)), $z) - $(x(b, 3)) - $(p(b, :R)) * $i) :
                   :($(ocv)($(tab(b, 1)), $z) - $(p(b, :R)) * $i)]
        q === :p && return Any[buspower(b, y(b, :v), i)]
        q === :m_p && return Any[y(b, :p)]
        q === :loss && return Any[:($(y(b, :v)) * $i - $(y(b, :p)) + $(cellloss(b, i)))]
        q === :refused && return Any[refused(b)]
        q === :m_dis && return Any[maxdischarge(b, y(b, :v), kdis(b, z, p(b, :socmin)))]
        q === :m_ch && return Any[maxcharge(b, y(b, :v), kchg(b, z, p(b, :socmax)))]
        return Any[:($(cellarea(b, z)) - $(cellarea(b, p(b, :socmin))))]
    end,
    deriv = b -> Any[
        :(-$(x(b, 2)) / $(p(b, :q))), currentlag(b, y(b, :v), x(b, 2)), (b.prm[:rc] ?
                                                                         [:(($(x(b, 2)) - $(x(b, 3)) / $(p(
            b, :R1))) / $(p(b, :C1)))] : [])...],
    meters = b -> branchmeters(b, cellloss(b, x(b, 2))), stores = b -> cellstores(b, x(b, 1), 3),
    equations = b -> [celleq(b.prm[:rc]); BRANCHEQ]))
function cellloss(b, i)
    b.prm[:rc] ? :($(p(b, :R)) * $i * $i + $(x(b, b.nx)) * $(x(b, b.nx)) / $(p(b, :R1))) :
    :($(p(b, :R)) * $i * $i)
end
function cellstores(b, z, k)
    Pair{String, Any}["stored" => cellarea(b, z);
                      (b.prm[:rc] ?
                       ["polarisation" => :(0.5 * $(p(b, :C1)) * $(x(b, k)) * $(x(b, k)))] :
                       [])...]
end

const CAPPARAMS = [param(:C, 50.0; label = "Capacitance", unit = "F", min = 1e-9),
    param(:V0, 100.0; label = "Initial voltage", unit = "V", min = 0.0),
    param(:Vmin, 60.0; label = "Lowest voltage", unit = "V", min = 0.0),
    param(:Vmax, 120.0; label = "Highest voltage", unit = "V", min = 1e-3),
    param(:R, 0.02; label = "Series resistance", unit = "Ω", min = 0.0), param(
        :leak, 0.0; label = "Leakage conductance", unit = "S", min = 0.0), TAPER]
function caprun(prm)
    [:C => [prm[:C]], :Vmin => [prm[:Vmin]], :Vmax => [prm[:Vmax]], :R => [prm[:R]],
        :leak => [prm[:leak]], :width => [prm[:taper] * (prm[:Vmax] - prm[:Vmin])]]
end
function capcheck(prm)
    [prm[:Vmin] < prm[:Vmax] ? String[] : ["the lowest voltage must be below the highest"];
     prm[:Vmin] <= prm[:V0] <= prm[:Vmax] ? String[] :
     ["the initial voltage lies outside the limits"]]
end
caploss(b, v, i) = :($(p(b, :R)) * $i * $i + $(p(b, :leak)) * $v * $v)
const CAPEQ = [
    "C·dV_int/dt = −i − G·V_int", "V = V_int − R·i", "E_usable = ½·C·(V_int² − V_min²)"]

register_block!(BlockDef(; type = "microgrid.supercapacitor", title = "Supercapacitor",
    category = "Storage", shape = "device", symbol = "supercap", role = :device,
    traits = Dict{Symbol, Any}(:kind => :storage, :speed => :fast),
    doc = "A supercapacitor with series resistance and optional leakage behind an averaged bidirectional converter. Stored energy follows from the internal voltage.",
    params = [CAPPARAMS; withdefaults(CONVERTER; Pmax = 6000.0, Imax = 100.0, tau = 0.002)], ports = prm -> (
        branchins(), branchouts(port(:vint; label = "internal voltage", unit = "V"))),
    runtime = prm -> [caprun(prm); converterparams(prm)], validate = capcheck, nx = b -> 2, x0 = b -> [
        b.prm[:V0], 0.0],
    xnom = b -> [b.prm[:Vmax], b.prm[:Imax]],
    out = function (b, q)
        z, i = x(b, 1), x(b, 2)
        q === :vint && return Any[z]
        q === :i && return Any[i]
        q === :v && return Any[:($z - $(p(b, :R)) * $i)]
        q === :p && return Any[buspower(b, y(b, :v), i)]
        q === :m_p && return Any[y(b, :p)]
        q === :loss && return Any[:($(y(b, :v)) * $i - $(y(b, :p)) + $(caploss(b, z, i)))]
        q === :refused && return Any[refused(b)]
        q === :m_dis && return Any[maxdischarge(b, y(b, :v), kdis(b, z, p(b, :Vmin)))]
        q === :m_ch && return Any[maxcharge(b, y(b, :v), kchg(b, z, p(b, :Vmax)))]
        return Any[:(0.5 * $(p(b, :C)) * ($z * $z - $(p(b, :Vmin)) * $(p(b, :Vmin))))]
    end,
    deriv = b -> Any[:((-$(x(b, 2)) - $(p(b, :leak)) * $(x(b, 1))) / $(p(b, :C))), currentlag(
        b, y(b, :v), x(b, 2))],
    meters = b -> branchmeters(b, caploss(b, x(b, 1), x(b, 2))), stores = b -> Pair{
        String, Any}["stored" => :(0.5 * $(p(b, :C)) * $(x(b, 1)) * $(x(b, 1)))],
    equations = b -> [CAPEQ; BRANCHEQ]))

register_block!(BlockDef(;
    type = "microgrid.store", title = "Energy Store", category = "Storage",
    shape = "device", symbol = "store", role = :device,
    traits = Dict{Symbol, Any}(:kind => :storage, :speed => :slow),
    doc = "A store described only by its energy, power rating and one efficiency per direction. It has the same meaning in both fidelity levels.",
    params = [param(:energy, 10.0; label = "Capacity", unit = "kWh", min = 1e-9),
        param(:soc0, 0.5; label = "Initial level", min = 0.0, max = 1.0),
        param(:socmin, 0.0; label = "Lowest level", min = 0.0, max = 1.0),
        param(:socmax, 1.0; label = "Highest level", min = 0.0, max = 1.0),
        param(:Pmax, 5000.0; label = "Power rating", unit = "W", min = 1e-3),
        param(:etad, 0.95; label = "Efficiency, discharging", min = 0.01, max = 1.0), param(
            :etac, 0.95; label = "Efficiency, charging", min = 0.01, max = 1.0),
        param(:tau, 0.01; label = "Response time", unit = "s", min = 1e-6), TAPER],
    ports = prm -> (branchins(),
        [POUT; port(:soc; label = "level", unit = "1");
         port(:loss; label = "losses", unit = "W", probe = true);
         port(:refused; label = "refused power", unit = "W", probe = true); MEAS]), validate = cellcheck,
    runtime = prm -> [
        :cap => [prm[:energy] * KWH], :socmin => [prm[:socmin]], :socmax => [prm[:socmax]],
        :width => [prm[:taper] * (prm[:socmax] - prm[:socmin])],
        (k => [prm[k]] for k in (:Pmax, :etad, :etac, :tau))...],
    nx = b -> 2, x0 = b -> [b.prm[:soc0], 0.0], xnom = b -> [1.0, b.prm[:Pmax]],
    out = function (b, q)
        z, pw = x(b, 1), x(b, 2)
        q === :soc && return Any[z]
        (q === :p || q === :m_p) && return Any[pw]
        q === :loss &&
            return Any[:($(todevice)($pw, $(p(b, :etad)), $(p(b, :etac))) - $pw)]
        q === :refused && return Any[refused(b)]
        q === :m_dis && return Any[:($(p(b, :Pmax)) * $(kdis(b, z, p(b, :socmin))))]
        q === :m_ch && return Any[:($(p(b, :Pmax)) * $(kchg(b, z, p(b, :socmax))))]
        return Any[:($(p(b, :cap)) * ($z - $(p(b, :socmin))))]
    end,
    deriv = b -> Any[
        :(-$(todevice)($(x(b, 2)), $(p(b, :etad)), $(p(b, :etac))) / $(p(b, :cap))), :(($(sat)(
            $(command(b)), -$(y(b, :m_ch)), $(y(b, :m_dis))) - $(x(b, 2))) / $(p(b, :tau)))],
    meters = b -> [Meter("conversion loss", :loss, y(b, :loss)),
        Meter("bus throughput", :info, :(abs($(x(b, 2)))))], stores = b -> Pair{
        String, Any}["stored" => :($(p(b, :cap)) * $(x(b, 1)))],
    equations = b -> [
        "dE/dt = η_c·P_charge − P_discharge/η_d", "P = P_discharge − P_charge"]))

# The same branches taken apart: a converter on the bus and a cell driven by its current.
register_block!(BlockDef(; type = "microgrid.converter", title = "Bidirectional Converter",
    category = "Storage", shape = "device", symbol = "converter", role = :device,
    traits = Dict{Symbol, Any}(:kind => :storage, :speed => :param),
    doc = "An averaged converter between the bus and a storage cell. Wire the cell's outputs to the inputs and the current output to the cell. A Battery or Supercapacitor block is exactly this pair in one block.",
    params = [CONVERTER;
              param(:speed, "slow"; kind = :enum,
                  options = ["slow", "fast"], label = "Acts as",
                  doc = "How a supervisor treats this branch unless told otherwise.")],
    ports = prm -> (
        [BUSPORT; port(:v; label = "cell voltage", unit = "V");
         port(:status;
             label = "cell status",
             width = 3,
             doc = "The status output of a cell block: permission to discharge, permission to charge, usable energy.");
         port(:u; label = "command", unit = "W", optional = true); VBUS; CMD],
        [port(:i; label = "cell current", unit = "A"); POUT;
         port(:loss; label = "losses", unit = "W", probe = true);
         port(:refused; label = "refused power", unit = "W", probe = true); MEAS]),
    runtime = converterparams, nx = b -> 1, xnom = b -> [b.prm[:Imax]],
    out = (b, q) -> Any[q === :i ? x(b) :
                        q === :p ? buspower(b, u(b, :v), x(b)) :
                        q === :m_p ? y(b, :p) :
                        q === :loss ? :($(u(b, :v)) * $(x(b)) - $(y(b, :p))) :
                        q === :refused ? refused(b) :
                        q === :m_dis ? maxdischarge(b, u(b, :v), u(b, :status, 1)) :
                        q === :m_ch ? maxcharge(b, u(b, :v), u(b, :status, 2)) :
                        u(b, :status, 3)],
    deriv = b -> Any[currentlag(b, u(b, :v), x(b))], meters = b -> [
        Meter("converter loss", :loss, y(b, :loss)),
        Meter("bus throughput", :info, :(abs($(y(b, :p))))),
        Meter("current squared", :info, :($(x(b)) * $(x(b))))],
    equations = b -> BRANCHEQ))
const CELLPORTS = [port(:v; label = "voltage", unit = "V"),
    port(:status; label = "status", width = 3,
        doc = "Permission to discharge, permission to charge, usable energy in joules.")]
register_block!(BlockDef(; type = "microgrid.battery_cell",
    title = "Battery Cell",
    category = "Storage",
    symbol = "battery",
    params = CELLPARAMS,
    doc = "Open-circuit voltage and series resistance, driven by a current. Positive current discharges.",
    ports = prm -> ([port(:i; label = "current", unit = "A")],
        [CELLPORTS; port(:soc; label = "state of charge", unit = "1")]), runtime = cellrun, validate = cellcheck, tabs = celltabs,
    nx = b -> 1 + b.prm[:rc], x0 = b -> [b.prm[:soc0]; zeros(Int(b.prm[:rc]))],
    out = (b, q) -> q === :soc ? Any[x(b)] :
                    q === :v ?
                    Any[b.prm[:rc] ?
                        :($(ocv)($(tab(b, 1)), $(x(b))) - $(x(b, 2)) -
                          $(p(b, :R)) * $(u(b, :i))) :
                        :($(ocv)($(tab(b, 1)), $(x(b))) - $(p(b, :R)) * $(u(b, :i)))] :
                    Any[
        kdis(b, x(b), p(b, :socmin)), kchg(b, x(b), p(b, :socmax)), :($(cellarea(b, x(b))) -
                                                                      $(cellarea(b, p(b, :socmin))))],
    deriv = b -> Any[
        :(-$(u(b, :i)) / $(p(b, :q))), (b.prm[:rc] ?
                                        [:(($(u(b, :i)) - $(x(b, 2)) / $(p(b, :R1))) / $(p(b, :C1)))] :
                                        [])...], meters = b -> [Meter(
        "internal loss", :loss, cellloss(b, u(b, :i)))],
    stores = b -> cellstores(b, x(b), 2), equations = b -> celleq(b.prm[:rc])))
register_block!(BlockDef(; type = "microgrid.supercapacitor_cell",
    title = "Supercapacitor Cell",
    category = "Storage",
    symbol = "supercap",
    params = CAPPARAMS,
    doc = "Capacitance, series resistance and optional leakage, driven by a current. Positive current discharges.",
    ports = prm -> ([port(:i; label = "current", unit = "A")],
        [CELLPORTS; port(:vint; label = "internal voltage", unit = "V")]), runtime = caprun, validate = capcheck, nx = b -> 1,
    x0 = b -> [b.prm[:V0]], xnom = b -> [b.prm[:Vmax]],
    out = (b, q) -> q === :vint ? Any[x(b)] :
                    q === :v ? Any[:($(x(b)) - $(p(b, :R)) * $(u(b, :i)))] :
                    Any[
        kdis(b, x(b), p(b, :Vmin)), kchg(b, x(b), p(b, :Vmax)), :(0.5 * $(p(b, :C)) *
                                                                  ($(x(b)) * $(x(b)) -
                                                                   $(p(b, :Vmin)) *
                                                                   $(p(b, :Vmin))))],
    deriv = b -> Any[:((-$(u(b, :i)) - $(p(b, :leak)) * $(x(b))) / $(p(b, :C)))], meters = b -> [
        Meter("internal loss", :loss, caploss(b, x(b), u(b, :i))),
        Meter("delivered", :info, :($(y(b, :v)) * $(u(b, :i))))],
    stores = b -> Pair{String, Any}["stored" => :(0.5 * $(p(b, :C)) * $(x(b)) * $(x(b)))], equations = b -> CAPEQ))

# ---------------------------------------------------------------- reversible drive
register_block!(BlockDef(; type = "microgrid.drive", title = "Reversible Drive",
    category = "Power devices", shape = "device", symbol = "drive",
    role = :device, traits = Dict{Symbol, Any}(:kind => :drive),
    doc = "A permanent-magnet machine and averaged four-quadrant converter on the bus. The current loop follows its reference until the armature voltage reaches the bus voltage. Positive external torque accelerates the shaft; the shaft boundary is either that torque or a prescribed speed.",
    params = [
        param(:boundary, "torque"; kind = :enum, options = ["torque", "speed"],
            label = "Shaft input", structural = true),
        param(:R, 0.5; label = "Armature resistance", unit = "Ω", min = 1e-9),
        param(:L, 0.01; label = "Armature inductance", unit = "H", min = 1e-12),
        param(:J, 0.5; label = "Inertia", unit = "kg·m²", min = 1e-12),
        param(:b, 0.01; label = "Viscous friction", unit = "N·m·s/rad", min = 0.0), param(
            :k, 1.5; label = "Machine constant", unit = "V·s/rad", min = 1e-9),
        param(:etam, 0.95; label = "Converter efficiency, motoring", min = 0.01, max = 1.0),
        param(
            :etag, 0.95; label = "Converter efficiency, generating", min = 0.01, max = 1.0),
        param(:tau, 0.005; label = "Current loop time constant", unit = "s", min = 1e-6), param(
            :Imax, 50.0; label = "Current limit", unit = "A", min = 1e-6),
        param(:w0, 0.0; label = "Initial speed", unit = "rad/s"),
        param(:i0, 0.0; label = "Initial current", unit = "A")],
    ports = prm -> (
        [BUSPORT,
            port(:iref; label = "current reference", unit = "A"),
            prm[:boundary] == "torque" ?
            port(:shaft; label = "external torque", unit = "N·m") :
            port(:shaft; label = "shaft speed", unit = "rad/s"),
            VBUS,
            CMD],
        [port(:w; label = "speed", unit = "rad/s"); port(:i; label = "current", unit = "A");
         POUT; port(:va; label = "armature voltage", unit = "V", probe = true);
         port(:torque; label = "machine torque", unit = "N·m", probe = true);
         port(:loss; label = "losses", unit = "W", probe = true); MEAS]),
    runtime = prm -> [k => [prm[k]]
                      for k in (:R, :L, :J, :b, :k, :etam, :etag, :tau, :Imax)], nx = b -> b.prm[:boundary] ==
                                                                                           "torque" ?
                                                                                           2 :
                                                                                           1,
    x0 = b -> b.prm[:boundary] == "torque" ? [b.prm[:i0], b.prm[:w0]] : [b.prm[:i0]],
    out = function (b, q)
        i, w, v = x(b, 1), y(b, :w), y(b, :va)
        q === :i && return Any[i]
        q === :w && return Any[b.prm[:boundary] == "torque" ? x(b, 2) : u(b, :shaft)]
        q === :va && return Any[:($(sat)(
            $(p(b, :R)) * $i + $(p(b, :k)) * $w +
            $(p(b, :L)) * ($(sat)($(u(b, :iref)), -$(p(b, :Imax)), $(p(b, :Imax))) - $i) /
            $(p(b, :tau)),
            -$(u(b, :vbus)),
            $(u(b, :vbus))))]
        q === :torque && return Any[:($(p(b, :k)) * $i)]
        (q === :p || q === :m_p) &&
            return Any[:(-$(todevice)($v * $i, $(p(b, :etam)), $(p(b, :etag))))]
        q === :loss &&
            return Any[:($(p(b, :R)) * $i * $i + $(p(b, :b)) * $w * $w - $(y(b, :p)) -
                         $v * $i)]
        return Any[0.0]
    end,
    deriv = b -> Any[
        :(($(y(b, :va)) - $(p(b, :R)) * $(x(b, 1)) - $(p(b, :k)) * $(y(b, :w))) /
          $(p(b, :L))), (b.prm[:boundary] == "torque" ?
                         [:(($(p(b, :k)) * $(x(b, 1)) + $(u(b, :shaft)) - $(p(b, :b)) * $(x(b, 2))) / $(p(
            b, :J)))] : [])...],
    meters = function (b)
        i, w = x(b, 1), y(b, :w)
        shaft = b.prm[:boundary] == "torque" ? :($(u(b, :shaft)) * $w) :
                :(($(p(b, :b)) * $w - $(p(b, :k)) * $i) * $w)    # power the shaft brings in
        return [Meter("shaft work in", :input, :($(pos)($shaft))),
            Meter("shaft work out", :served, :($(neg)($shaft))),
            Meter("converter loss", :loss, :(-$(y(b, :p)) - $(y(b, :va)) * $i)),
            Meter("copper and friction loss", :loss, :($(p(b, :R)) * $i * $i +
                                                       $(p(b, :b)) * $w * $w)), Meter(
                "from bus", :info, :(-$(y(b, :p))))]
    end,
    stores = b -> Pair{String, Any}["magnetic" =>
                                        :(0.5 * $(p(b, :L)) * $(x(b, 1)) * $(x(b, 1)));
                                    (b.prm[:boundary] == "torque" ?
                                     ["kinetic" =>
                                        :(0.5 * $(p(b, :J)) * $(x(b, 2)) * $(x(b, 2)))] :
                                     [])...],
    equations = b -> [
        b.prm[:boundary] == "torque" ? "J·dω/dt = k·i + τ_ext − b·ω" :
        "ω prescribed; inertia is outside the boundary",
        "L·di/dt = v − R·i − k·ω, with |v| ≤ V_bus",
        "P = −v·i/η when motoring, −η·v·i when generating"]))

# ---------------------------------------------------------------- supervisor
register_block!(BlockDef(; type = "microgrid.ems", title = "Energy Management",
    category = "Microgrid", shape = "device", symbol = "ems", role = :ems,
    doc = "Reads every device on its bus at each sample and shares out power. A faster continuous regulator holds the bus voltage between samples using the same devices.",
    params = [
        param(:policy, "hybrid"; kind = :enum,
            options = ["rule", "hybrid", "predictive"], label = "Policy"),
        TS,
        OFFSET,
        param(:assignments,
            Dict{String, Any}();
            kind = :json,
            label = "Storage roles",
            doc = "slow: follows filtered demand; fast: takes the rest; manual: left to its own command input."),
        param(:Tf, 20.0; label = "Filter time constant", unit = "s", min = 0.0,
            group = "Hybrid", doc = "Demand slower than this goes to slow storage."), param(
            :Trec, 60.0; label = "Recovery time", unit = "s", min = 1e-3,
            group = "Hybrid", doc = "How quickly slow storage restores the fast store."),
        param(:target, 0.6; label = "Fast store target", min = 0.0, max = 1.0,
            group = "Hybrid", doc = "Fraction of usable energy to return to."),
        param(:Vref, 0.0; label = "Voltage reference", unit = "V", min = 0.0,
            group = "Bus regulator", doc = "0 uses the bus nominal voltage."), param(
            :Kp, 400.0; label = "Proportional gain",
            unit = "W/V", min = 0.0, group = "Bus regulator"),
        param(:Ki, 4000.0; label = "Integral gain",
            unit = "W/(V·s)", min = 0.0, group = "Bus regulator"),
        param(:step, 10.0; label = "Planning interval",
            unit = "s", min = 1e-3, group = "Predictive"), param(
            :horizon, 12; kind = :int, min = 1, max = 500,
            label = "Intervals ahead", group = "Predictive"),
        param(:forecast,
            "periodic";
            kind = :enum,
            options = ["perfect", "periodic", "persistence"],
            label = "Forecast",
            group = "Predictive",
            doc = "perfect reads future profile values and is only an offline bound; periodic repeats what was measured one period ago; persistence holds the last measurement."),
        param(:period, 100.0; label = "Forecast period",
            unit = "s", min = 1e-3, group = "Predictive"), param(
            :terminal, 1.0; label = "Final energy target", min = 0.0, group = "Predictive",
            doc = "Energy at the end of the plan relative to the start of the run."),
        param(:terminalprice, 0.5; label = "Price of missing final energy per kWh",
            min = 0.0, group = "Predictive"),
        param(:cycling, 0.02; label = "Cycling cost per kWh",
            min = 0.0, group = "Predictive"), param(
            :peak, 0.0; label = "Peak power cost per kW", min = 0.0, group = "Predictive",
            doc = "Penalises the highest slow-storage power in the plan."),
        param(:shedprice, 10.0; label = "Cost of shed demand per kWh",
            min = 0.0, group = "Predictive"),
        param(:timelimit, 1.0; label = "Solver time limit",
            unit = "s", min = 1e-3, group = "Predictive")],
    ports = prm -> (n = max(1, length(get(prm, :devices, [1])));
        ([BUSPORT, port(:meas; hidden = true, width = 1 + 4n)],
            [port(:need; label = "power needed", unit = "W", probe = true,
                 doc = "Demand minus generation at the last sample.");
             port(:slow; label = "slow storage target", unit = "W", probe = true);
             port(:fast; label = "fast storage target", unit = "W", probe = true);
             port(:unmet;
                 label = "unmet power",
                 unit = "W",
                 probe = true,
                 doc = "Demand no device can supply (positive) or surplus nothing can absorb (negative).");
             port(:status;
                 label = "status",
                 probe = true,
                 doc = "0 normal, 1 shedding, 2 curtailing, 3 unmet, 4 fallback policy in use.");
             port(:base; hidden = true, width = n); port(:share; hidden = true, width = n);
             port(:lo; hidden = true); port(:hi; hidden = true)])),
    clock = sampled, runtime = prm -> Pair{Symbol, Vector{Float64}}[],
    kernel = (b, env) -> Supervisor(b.prm, env),
    equations = b -> b.prm[:policy] == "rule" ?
                     [
        "needed = demand − generation", "deficit: storage, then grid, then shedding",
        "surplus: storage, then export, then curtailment"] :
                     ["slow = lowpass(needed) + recovery",
        "fast = needed − slow",
        "what one group cannot do moves to the other, then to grid, shedding or curtailment"]))

# Inserted by the compiler next to each supervisor: P_k = base_k + share_k · PI(V_ref − V).
const REGULATOR = BlockDef(; type = "microgrid.regulator", title = "Bus regulator",
    category = "Microgrid", role = :regulator,
    ports = prm -> (n = prm[:n];
        (
            [port(:v; unit = "V"), port(:base; width = n),
                port(:share; width = n), port(:lo), port(:hi)],
            [port(:cmd; width = n, hidden = true),
                port(:preg; label = "regulator power", unit = "W", probe = true)])),
    runtime = prm -> [k => [prm[k]] for k in (:Vref, :Kp, :Ki)], nx = b -> 1, xnom = b -> [1000.0],
    out = (b, q) -> q === :preg ?
                    Any[:($(sat)($(p(b, :Kp)) * ($(p(b, :Vref)) - $(u(b, :v))) + $(x(b)),
        $(u(b, :lo)), $(u(b, :hi))))] :
                    Any[:($(u(b, :base, i)) + $(u(b, :share, i)) * $(y(b, :preg)))
                        for i in 1:b.prm[:n]],
    deriv = b -> Any[:($(p(b, :Ki)) *
                       $(softint)($(p(b, :Kp)) * ($(p(b, :Vref)) - $(u(b, :v))) + $(x(b)),
        $(u(b, :lo)), $(u(b, :hi)), $(p(b, :Vref)) - $(u(b, :v))))],
    equations = b -> ["P_reg = clamp(K_p·e + ∫K_i·e dt, headroom), e = V_ref − V",
        "each device: P* = base + share·P_reg"])
