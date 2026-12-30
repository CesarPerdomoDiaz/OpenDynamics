# Road vehicles. The wheel does not slip, so the vehicle is an inertia m·r² on its axle.

# Speeds of the European urban cycle ECE-15 and its extra-urban part, as straight lines between corners [s, km/h].
# The pauses for changing gear are left out, so these are for comparing designs and not for certification.
const URBAN = [(0, 0), (11, 0), (15, 15), (23, 15), (28, 0), (49, 0), (61, 32), (85, 32),
    (96, 0), (117, 0), (143, 50), (155, 50), (163, 35), (176, 35), (188, 0), (195, 0)]
const EXTRAURBAN = [(0, 0), (20, 0), (61, 70), (111, 70), (119, 50), (188, 50),
    (201, 70), (251, 70), (286, 100), (316, 100), (336, 120),
    (346, 120), (362, 80), (370, 50), (380, 0), (400, 0)]
function cyclepoints(name)
    parts = name == "urban" ? [URBAN] :
            name == "extra-urban" ? [EXTRAURBAN] : [URBAN, URBAN, URBAN, URBAN, EXTRAURBAN]
    t, v, t0 = Float64[], Float64[], 0.0
    for part in parts
        for (a, k) in part[(isempty(t) ? 1 : 2):end]
            push!(t, t0 + a)
            push!(v, k / 3.6)
        end
        t0 = t[end]
    end
    return t, v
end
function cycleprofile(prm)
    ((t, v) = cyclepoints(prm[:cycle]);
        Profile(t, v .* prm[:scale]; interp = :linear, period = prm[:repeat] ? t[end] :
                                                                0.0))
end

let cat = "Vehicle"
    register_block!(BlockDef(; type = "ev.cycle",
        title = "Drive Cycle",
        category = cat,
        shape = "source",
        symbol = "cycle",
        doc = "A speed to follow: the European urban cycle (195 s), the extra-urban one (400 s), or four urban and one extra-urban (1180 s). Pauses for changing gear are left out, so it is not for certification. Use a Data Profile for your own.",
        params = [
            param(:cycle, "urban"; kind = :enum,
                options = ["urban", "extra-urban", "combined"], label = "Cycle"),
            param(:scale, 1.0; label = "Speed scale", min = 0.0),
            param(:repeat, false; kind = :bool, label = "Repeat")],
        ports = prm -> (Port[], [port(:v; label = "speed", unit = "m/s")]), runtime = prm -> Pair{
            Symbol, Vector{Float64}}[],
        tabs = b -> (pr = cycleprofile(b.prm); [pr.t, pr.v, [pr.period]]),
        breaks = (b, a, c) -> profilebreaks(cycleprofile(b.prm), a, c),
        out = (b, q) -> Any[:($(linlookup)($(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t))], equations = b -> ["v(t) = straight lines between the corners of the cycle"]))
    register_block!(BlockDef(; type = "ev.vehicle",
        title = "Vehicle Body",
        category = cat,
        shape = "physical",
        symbol = "car",
        doc = "A road vehicle moving straight ahead on its driven axle: air drag, rolling resistance, slope and friction brakes. Wheels do not slip, and weight shift between axles is not included.",
        params = [param(:m, 1600.0; label = "Mass", unit = "kg", min = 1e-3),
            param(:r, 0.32; label = "Wheel radius", unit = "m", min = 1e-3),
            param(:CdA, 0.62; label = "Drag area Cd·A", unit = "m²", min = 0.0),
            param(:Crr, 0.010; label = "Rolling resistance", unit = "1", min = 0.0),
            param(:Jw, 4.0; label = "Inertia of all wheels", unit = "kg·m²", min = 0.0),
            param(:rho, 1.2; label = "Air density", unit = "kg/m³", min = 0.0),
            param(:g, 9.81; label = "Gravity", unit = "m/s²", min = 0.0),
            param(:v0, 0.0; label = "Initial speed", unit = "m/s")],
        ports = prm -> (
            [shaftport(); port(:brake; label = "brake force", unit = "N", optional = true);
             port(:slope; label = "slope", unit = "1", optional = true,
                 doc = "Height gained per distance along the road, e.g. 0.05");
             port(:wind; label = "headwind", unit = "m/s", optional = true); shaftin()],
            [port(:v; label = "speed", unit = "m/s");
             port(:x; label = "distance", unit = "m", probe = true);
             port(:height; label = "height", unit = "m", probe = true);
             port(:air; label = "air drag", unit = "N", probe = true);
             port(:roll; label = "rolling resistance", unit = "N", probe = true);
             port(:resist; label = "total resistance", unit = "N",
                 probe = true, doc = "Drag, rolling, brakes and slope");
             port(:friction; label = "brake force applied", unit = "N", probe = true);
             shaftout()]),
        traits = Dict{Symbol, Any}(:inertia => prm -> prm[:m] * prm[:r]^2 + prm[:Jw],
            :speed0 => prm -> prm[:v0] / prm[:r]), nx = b -> 2, xnom = b -> [100.0, 10.0],
        out = function (b, q)
            v = y(b, :v)
            q === :v && return Any[:($(p(b, :r)) * $(u(b, :shaft_w)))]
            q === :x && return Any[x(b, 1)]
            q === :height && return Any[x(b, 2)]
            q === :air &&
                return Any[:(0.5 * $(p(b, :rho)) * $(p(b, :CdA)) * ($v + $(u(b, :wind))) *
                             abs($v + $(u(b, :wind))))]
            q === :roll &&
                return Any[drag(:($(p(b, :Crr)) * $(p(b, :m)) * $(p(b, :g))), v, 0.1)]
            q === :friction && return Any[drag(:(max($(u(b, :brake)), 0.0)), v, 0.1)]
            q === :resist &&
                return Any[:($(y(b, :air)) + $(y(b, :roll)) + $(y(b, :friction)) +
                             $(p(b, :m)) * $(p(b, :g)) * $(u(b, :slope)))]
            return Any[:(-$(p(b, :r)) * $(y(b, :resist)))]
        end,
        deriv = b -> Any[y(b, :v), :($(u(b, :slope)) * $(y(b, :v)))],
        meters = b -> [Meter("air drag", :served, :($(y(b, :air)) * $(y(b, :v)))),
            Meter("rolling resistance", :served, :($(y(b, :roll)) * $(y(b, :v)))),
            Meter("friction brakes", :loss, :($(y(b, :friction)) * $(y(b, :v))))],
        stores = b -> Pair{String, Any}["height" => :($(p(b, :m)) * $(p(b, :g)) * $(x(b, 2)))],
        equations = b -> [
            "(m + J_w/r²)·dv/dt = F_wheels − F_air − F_roll − F_brake − m·g·slope",
            "F_air = ½·ρ·C_dA·(v + v_wind)²", "F_roll = C_rr·m·g"]))
    register_block!(BlockDef(; type = "ev.driver",
        title = "Driver",
        category = cat,
        shape = "rect",
        symbol = "pedals",
        doc = "Follows a speed with the motor and the brakes. Slowing down is left to the motor as far as its torque allows, which returns energy to the battery; the friction brakes do the rest, and take over completely near standstill.",
        params = [
            param(:m, 1600.0; label = "Vehicle mass", unit = "kg", min = 1e-3,
                doc = "An estimate, used to anticipate the force"),
            param(:Kp, 4.0; label = "Reaction", unit = "1/s", min = 0.0,
                doc = "Acceleration asked for per speed error"),
            param(:Ki, 1.0; label = "Correction", min = 0.0,
                doc = "1/s²: removes a lasting error"),
            param(:r, 0.32; label = "Wheel radius", unit = "m", min = 1e-3),
            param(:ratio, 9.0; label = "Gear ratio", min = 1e-6),
            param(:Tmax, 250.0; label = "Largest motor torque", unit = TORQUE, min = 1e-6),
            param(:Tregen, 120.0; label = "Largest braking torque of the motor",
                unit = TORQUE, min = 0.0, doc = "0 turns energy recovery off"), param(
                :vfade, 2.0; label = "Recovery fades out below", unit = "m/s", min = 1e-3),
            param(:Fbrake, 12e3; label = "Largest brake force", unit = "N", min = 1e-3)],
        ports = prm -> (
            [port(:vref; label = "speed wanted", unit = "m/s"),
                port(:v; label = "speed", unit = "m/s")],
            [port(:torque; label = "motor torque", unit = TORQUE),
                port(:brake; label = "brake force", unit = "N"),
                port(:force; label = "force wanted", unit = "N", probe = true)]), nx = b -> 1,
        out = function (b, q)
            k = :($(p(b, :ratio)) / $(p(b, :r)))
            q === :force && return Any[:($(p(b, :m)) *
                         ($(p(b, :Kp)) * ($(u(b, :vref)) - $(u(b, :v))) + $(x(b))))]
            q === :torque && return Any[:($(sat)($(y(b, :force)) / $k,
                -$(p(b, :Tregen)) * $(sat)($(u(b, :v)) / $(p(b, :vfade)), 0.0, 1.0),
                $(p(b, :Tmax))))]
            return Any[:($(sat)($(y(b, :torque)) * $k - $(y(b, :force)), 0.0, $(p(b, :Fbrake))))]
        end,
        deriv = b -> Any[:($(softint)($(y(b, :force)),
            -$(p(b, :Fbrake)) - $(p(b, :Tregen)) * $(p(b, :ratio)) / $(p(b, :r)),
            $(p(b, :Tmax)) * $(p(b, :ratio)) / $(p(b, :r)),
            $(p(b, :Ki)) * ($(u(b, :vref)) - $(u(b, :v)))))],
        equations = b -> ["F = m·(K_p·(v* − v) + ∫K_i·(v* − v))",
            "T = F·r/ratio, between −T_regen and T_max",
            "F_brake = what the motor cannot do of a braking force"]))
    register_block!(BlockDef(; type = "ev.battery",
        title = "Traction Battery",
        category = cat,
        shape = "device",
        symbol = "battery",
        role = :device,
        traits = Dict{Symbol, Any}(:kind => :drive),
        doc = "A battery pack connected directly to the DC bus, as in an electric car: the bus follows the battery voltage. Give the bus a capacitance of a few millifarads and a matching initial voltage. Ageing, temperature and the limits of a battery manager are not included.",
        params = [
            param(:energy, 50.0; label = "Capacity", unit = "kWh", min = 1e-9,
                doc = "Energy between empty and full at open circuit"),
            param(:soc0, 0.8; label = "Initial state of charge", min = 0.0, max = 1.0),
            param(:ocv, [300.0, 340.0, 352.0, 362.0, 378.0, 400.0]; kind = :vector,
                unit = "V", min = 1e-3, label = "Open-circuit voltage",
                doc = "At equally spaced states of charge from empty to full"),
            param(:R, 0.06; label = "Resistance", unit = "Ω", min = 1e-9)],
        ports = prm -> ([BUSPORT; VBUS; CMD],
            [port(:soc; label = "state of charge", unit = "1");
             port(:i; label = "current", unit = "A", probe = true,
                 doc = "Positive while discharging"); POUT;
             port(:used; label = "energy used", unit = "J", probe = true,
                 doc = "Net energy taken from the cells since the start");
             port(:loss; label = "losses", unit = "W", probe = true); MEAS]),
        runtime = prm -> [:q => [charge(prm)], :R => [prm[:R]],
            :e0 => [charge(prm) * ocvarea(prm[:ocv], running(prm[:ocv]), prm[:soc0])]], tabs = celltabs, nx = b -> 1, x0 = b -> [b.prm[:soc0]],
        out = function (b, q)
            q === :soc && return Any[x(b)]
            q === :i && return Any[:(($(ocv)($(tab(b, 1)), $(x(b))) - $(u(b, :vbus))) /
                         $(p(b, :R)))]
            q === :p && return Any[:($(u(b, :vbus)) * $(y(b, :i)))]
            q === :used && return Any[:($(p(b, :e0)) - $(cellarea(b, x(b))))]
            q === :loss && return Any[:($(p(b, :R)) * $(sq(y(b, :i))))]
            return Any[q === :m_p ? y(b, :p) : 0.0]
        end,
        deriv = b -> Any[:(-$(y(b, :i)) / $(p(b, :q)))],
        guards = b -> [Guard(; expr = x(b), dir = -1, kind = :stop, label = "the battery is empty")],
        meters = b -> [Meter("battery loss", :loss, y(b, :loss))], stores = b -> Pair{
            String, Any}["stored" => cellarea(b, x(b))],
        equations = b -> ["i = (OCV(z) − V_bus)/R", "dz/dt = −i/Q"]))
end
