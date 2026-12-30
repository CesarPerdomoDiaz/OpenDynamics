# Rotating parts. Terminals named `a` face the machine, `b` the load. Positive torque accelerates positive rotation.

const TORQUE = "N·m"
sq(e) = :($e * $e)
# Friction that opposes motion and passes smoothly through standstill.
drag(size, speed, width) = :($size * $(tanh)($speed / $width))

let cat = "Rotation"
    register_block!(BlockDef(; type = "shaft.inertia",
        title = "Inertia",
        category = cat,
        shape = "physical",
        symbol = "flywheel",
        doc = "A rotating mass such as a flywheel or a rotor. Parts wired to the same shaft turn together, and their inertias add up.",
        params = [param(:J, 0.1; label = "Inertia", unit = "kg·m²", min = 1e-12),
            param(:b, 0.0; label = "Viscous friction", unit = "N·m·s/rad", min = 0.0),
            param(:w0, 0.0; label = "Initial speed", unit = "rad/s")],
        ports = prm -> ([shaftport(:shaft); shaftin()],
            [port(:w; label = "speed", unit = "rad/s", probe = true); shaftout()]), traits = Dict{
            Symbol, Any}(:inertia => prm -> prm[:J], :speed0 => prm -> prm[:w0]),
        out = (b, q) -> Any[q === :w ? u(b, :shaft_w) :
                            :(-$(p(b, :b)) * $(u(b, :shaft_w)))], meters = b -> [Meter(
            "friction", :loss, :($(p(b, :b)) * $(sq(u(b, :shaft_w)))))],
        equations = b -> ["J·dω/dt = Σ torque − b·ω"]))
    register_block!(BlockDef(; type = "shaft.gear",
        title = "Gear",
        category = cat,
        shape = "physical",
        symbol = "gear",
        doc = "A rigid gear without play. Side b turns `ratio` times slower than side a and carries `ratio` times the torque, less friction. Friction is given at side a.",
        params = [param(:ratio, 9.0; label = "Ratio a : b", min = 1e-6),
            param(:b, 0.0; label = "Viscous friction at a", unit = "N·m·s/rad", min = 0.0),
            param(:drag, 0.0; label = "Constant drag at a", unit = TORQUE, min = 0.0),
            param(:J, 0.0; label = "Inertia at a", unit = "kg·m²", min = 0.0)],
        ports = prm -> ([shaftport(:a; label = "a"); shaftin(:a); shaftin(:b)],
            [shaftport(:b; label = "b");
             port(:loss; label = "losses", unit = "W", probe = true); shaftout(:a);
             shaftout(:b)]), traits = Dict{Symbol, Any}(
            :gear => prm -> prm[:ratio], :inertia => prm -> prm[:J]),
        out = (b, q) -> Any[q === :b_t ? 0.0 :
                            q === :a_t ?
                            :(-$(p(b, :b)) * $(u(b, :a_w)) -
                              $(drag(p(b, :drag), u(b, :a_w), 1.0))) :
                            :(-$(y(b, :a_t)) * $(u(b, :a_w)))],
        meters = b -> [Meter("gear loss", :loss, y(b, :loss))], equations = b -> [
            "ω_b = ω_a / ratio", "τ_b = ratio·(τ_a − b·ω_a − drag)"]))
    register_block!(BlockDef(; type = "shaft.flexible",
        title = "Flexible Shaft",
        category = cat,
        shape = "physical",
        symbol = "spring",
        doc = "A spring and damper between two shafts, for torsional vibration. Each side needs its own inertia.",
        params = [param(:k, 1000.0; label = "Stiffness", unit = "N·m/rad", min = 1e-9),
            param(:d, 1.0; label = "Damping", unit = "N·m·s/rad", min = 0.0)],
        ports = prm -> ([shaftport(:a; label = "a"); shaftin(:a); shaftin(:b)],
            [shaftport(:b; label = "b");
             port(:torque; label = "torque", unit = TORQUE, probe = true);
             port(:twist; label = "twist", unit = "rad", probe = true); shaftout(:a);
             shaftout(:b)]),
        nx = b -> 1, xnom = b -> [0.01],
        out = (b, q) -> Any[q === :twist ? x(b) :
                            q === :torque ?
                            :($(p(b, :k)) * $(x(b)) +
                              $(p(b, :d)) * ($(u(b, :a_w)) - $(u(b, :b_w)))) :
                            q === :a_t ? :(-$(y(b, :torque))) : y(b, :torque)],
        deriv = b -> Any[:($(u(b, :a_w)) - $(u(b, :b_w)))], meters = b -> [Meter(
            "damping", :loss, :($(p(b, :d)) * $(sq(:($(u(b, :a_w)) - $(u(b, :b_w)))))))],
        stores = b -> Pair{String, Any}["spring" => :(0.5 * $(p(b, :k)) * $(sq(x(b))))],
        equations = b -> ["dφ/dt = ω_a − ω_b", "τ = k·φ + d·(ω_a − ω_b)"]))
    register_block!(BlockDef(; type = "shaft.torque",
        title = "Torque Source",
        category = cat,
        shape = "physical",
        symbol = "torque",
        doc = "Puts a torque given by a signal on the shaft. A negative value brakes positive rotation.",
        ports = prm -> ([port(:tau; label = "torque", unit = TORQUE); shaftin()],
            [shaftport(:shaft); port(:p; label = "power", unit = "W", probe = true);
             shaftout()]),
        out = (b, q) -> Any[q === :shaft_t ? u(b, :tau) :
                            :($(u(b, :tau)) * $(u(b, :shaft_w)))], meters = b -> [
            Meter("driving work", :input, :($(pos)($(y(b, :p))))),
            Meter("braking work", :served, :($(neg)($(y(b, :p)))))],
        equations = b -> ["τ = u"]))
    register_block!(BlockDef(; type = "shaft.load",
        title = "Mechanical Load",
        category = cat,
        shape = "physical",
        symbol = "fan",
        doc = "A torque that opposes rotation: constant like a hoist, proportional to speed, or growing with its square like a fan or pump.",
        params = [
            param(:kind, "fan"; kind = :enum, options = ["fan", "constant", "viscous"],
                label = "Behaviour", structural = true),
            param(:T, 10.0; label = "Torque at rated speed", unit = TORQUE, min = 0.0),
            param(:wn, 150.0; label = "Rated speed", unit = "rad/s", min = 1e-6)],
        ports = prm -> (
            [shaftport(:shaft);
             port(:scale; label = "load factor", optional = true, default = 1.0);
             shaftin()],
            [port(:p; label = "power", unit = "W", probe = true); shaftout()]),
        out = function (b, q)
            r = :($(u(b, :shaft_w)) / $(p(b, :wn)))
            q === :p && return Any[:(-$(y(b, :shaft_t)) * $(u(b, :shaft_w)))]
            return Any[:(-$(u(b, :scale)) * $(p(b, :T)) *
                         $(b.prm[:kind] == "fan" ? :($r * abs($r)) :
                           b.prm[:kind] == "viscous" ? r : :($(tanh)(100 * $r))))]
        end,
        meters = b -> [Meter("work done", :served, y(b, :p))], equations = b -> [b.prm[:kind] ==
                                                                                 "fan" ?
                                                                                 "τ = −T·(ω/ω_n)²" :
                                                                                 b.prm[:kind] ==
                                                                                 "viscous" ?
                                                                                 "τ = −T·ω/ω_n" :
                                                                                 "τ = −T·tanh(100·ω/ω_n)"]))
    register_block!(BlockDef(;
        type = "shaft.sensor", title = "Speed Sensor", category = cat, shape = "physical",
        symbol = "gauge", doc = "Reads the speed of a shaft without loading it.",
        ports = prm -> ([shaftport(:shaft); shaftin()],
            [port(:w; label = "speed", unit = "rad/s"); shaftout()]), out = (
            b, q) -> Any[q === :w ? u(b, :shaft_w) : 0.0], equations = b -> ["y = ω"]))
    # Power coefficient after Heier, Wind Energy Conversion Systems, with the constants most often used in simulation studies.
    register_block!(BlockDef(; type = "shaft.wind_turbine",
        title = "Wind Turbine",
        category = cat,
        shape = "physical",
        symbol = "turbine",
        doc = "A rotor in the wind. Its efficiency depends on the ratio of blade-tip speed to wind speed and on the blade angle, and peaks at 0.48 for a ratio of 8.1. Connect a gear to reach the speed of a generator.",
        params = [param(:R, 10.0; label = "Blade length", unit = "m", min = 1e-3),
            param(:rho, 1.225; label = "Air density", unit = "kg/m³", min = 0.0),
            param(:J, 5000.0; label = "Inertia", unit = "kg·m²", min = 1e-9),
            param(:w0, 0.0; label = "Initial speed", unit = "rad/s")],
        ports = prm -> (
            [port(:wind; label = "wind speed", unit = "m/s");
             port(:pitch; label = "blade angle", unit = "deg", optional = true); shaftin()],
            [shaftport(:shaft);
             port(:p; label = "mechanical power", unit = "W", probe = true);
             port(:cp; label = "power coefficient", unit = "1", probe = true);
             port(:tip; label = "tip-speed ratio", unit = "1", probe = true); shaftout()]),
        traits = Dict{Symbol, Any}(:inertia => prm -> prm[:J], :speed0 => prm -> prm[:w0]),
        out = function (b, q)
            w = u(b, :shaft_w)
            q === :tip && return Any[:($(p(b, :R)) * $w / max($(u(b, :wind)), 0.1))]
            q === :cp && return Any[:($(heiercp)($(y(b, :tip)), $(u(b, :pitch))))]
            q === :p && return Any[:($(y(b, :shaft_t)) * $w)]
            return Any[:($(0.5pi) * $(p(b, :rho)) * $(p(b, :R)) * $(p(b, :R)) *
                         $(p(b, :R)) * $(sq(:(max($(u(b, :wind)), 0.0)))) * $(y(b, :cp)) /
                         max($(y(b, :tip)), 0.5))]
        end,
        meters = b -> [Meter("wind", :input, y(b, :p))], equations = b -> [
            "λ = R·ω / v_wind", "P = ½·ρ·π·R²·v³·c_p(λ, β)",
            "c_p = 0.5176·(116/λ_i − 0.4β − 5)·e^(−21/λ_i) + 0.0068λ"]))
end
@inline function heiercp(tip, pitch)
    k = 1 / (max(tip, 0.01) + 0.08pitch) - 0.035 / (pitch^3 + 1)
    return 0.5176 * (116k - 0.4pitch - 5) * exp(-21k) + 0.0068tip
end
