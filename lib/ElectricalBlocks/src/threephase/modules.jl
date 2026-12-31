# Converters of many modules in series, each with a capacitor of its own.
#
# Valve by valve, a converter with 96 modules has some hundred valves, and each new position of
# them would need matrices of its own. That is not necessary, because within a module everything
# is known: a gate that is on decides which way the current takes, and where both gates of a leg
# are off, the direction of the current does. So a whole arm is a voltage for a current in each
# direction. In the circuit it consists of two diodes with a source behind each:
#
#   current from p to n:  the capacitors that it passes, those of legs without a gate included
#   current from n to p:  the capacitors that it passes, without those of legs without a gate
#
# While every leg has a gate on, both voltages are the same, and the direction does not matter. Then a
# contact beside the first diode is closed and one behind the second is open, so the arm is a plain
# source. Otherwise the circuit would look for a new position of the diodes at every zero of a current:
# with twelve arms that are thousands of combinations of signs, each with matrices of its own.
#
# With ideal valves this is no approximation. If all gates are off, the arm blocks between the
# two voltages, as the diodes of the modules do. With resistances one detail is left out: near an
# empty capacitor two diodes of a leg share the current, and here one takes all of it at zero volts.

const HALF_OR_FULL = Setting("module_type", :choice, "half bridge";
    options = ["half bridge", "full bridge"],
    help = "Half bridge: two valves, the module gives the voltage of its capacitor or nothing. Full bridge: four valves, it can also give the voltage with the other sign and block a fault on the direct side")
const MODULES = Setting("modules", :whole, 4; smallest = 1, largest = 1000,
    help = "Modules in each arm")
const MODULE_VALUES = [
    Setting("capacitance", :number, 5e-3; unit = "F", help = "Capacitor of a module",
        POSITIVE...),
    Setting("start_voltage", :number, 200.0; unit = "V",
        help = "Voltage of each capacitor at the start", NONNEGATIVE...),
    Setting("forward_voltage", :number, 0.0; unit = "V",
        help = "Voltage from which valves and diodes conduct. Both have the same",
        NONNEGATIVE...),
    Setting("short_resistance", :number, 0.01; unit = "Ω",
        help = "Resistance of a leg whose two gates are on at once. It empties the capacitor of the module",
        POSITIVE...)]
const ARM_VALUES = [
    Setting("resistance", :number, 0.0; unit = "Ω",
        help = "Resistance of a valve or a diode while it conducts, the same for both, may be 0",
        NONNEGATIVE...),
    Setting("arm_inductance", :number, 2e-3; unit = "H", help = "Coil in each arm",
        POSITIVE...),
    Setting("arm_resistance", :number, 0.01; unit = "Ω",
        help = "Resistance of that coil, may be 0", NONNEGATIVE...)]

"""
The modules of one or more arms: from the gates and the current of each arm follow its two
voltages and the charge of all capacitors.
"""
struct ModuleStates <: SignalBlock
    arms::Int
    modules::Int
    module_type::String
    capacitance::Float64
    start_voltage::Float64
    forward_voltage::Float64
    short_resistance::Float64
end
function settings(::Type{<:ModuleStates})
    [Setting(
         "arms", :whole, 1; smallest = 1, largest = 6, help = "Arms, one after the other");
     MODULES; HALF_OR_FULL; MODULE_VALUES]
end
const LIU = "M. Liu, Z. Li, X. Yang, A Universal Mathematical Model of Modular Multilevel Converter with Half-Bridge, Energies 13 (2020) 4464, equations 1 and 2 for modules with one gate on. Legs without a gate follow from the direction in which their diodes conduct"
function about(::Type{<:ModuleStates})
    About("Modules in series"; group = "Converters",
        help = "The voltages of arms made of modules in series, and the voltages of their capacitors.",
        source = LIU, symbol = "modules")
end
legs_of(b::ModuleStates) = b.module_type == "half bridge" ? 1 : 2
capacitors(b::ModuleStates) = b.arms * b.modules
function module_gates(arms, modules, module_type)
    n = arms * modules * (module_type == "half bridge" ? 2 : 4)
    return gates(n,
        "Arm by arm, module by module, leg by leg, upper valve before lower valve. On above one half")
end
function inports(b::ModuleStates)
    [module_gates(b.arms, b.modules, b.module_type),
        Port("arm_current"; size = (b.arms,), unit = "A",
            help = "Current of each arm, from its end at the upper rail to the other")]
end
function outports(b::ModuleStates)
    [
        Port("voltage_down"; size = (b.arms,), unit = "V",
            help = "Voltage of each arm for a current downwards, without coil and resistance"),
        Port("voltage_up"; size = (b.arms,), unit = "V",
            help = "Voltage of each arm for a current upwards, without coil and resistance"),
        Port("driven"; size = (b.arms,),
            help = "1 for an arm whose voltage does not depend on the direction of its current, because all its legs have a gate on"),
        Port("left_to_diodes"; size = (b.arms,), help = "1 for the other arms"),
        Port("capacitor_voltage"; size = (capacitors(b),), unit = "V",
            help = "Voltages of all capacitors, arm by arm")]
end
feedthrough(::ModuleStates) = [false, true]

# States: the voltages of the capacitors, then for each leg which gates are on: 1 for the upper
# one, 2 for the lower one, 3 for both. The last one changes its sign with every event that was
# handled. The discrete state is the time of the start.
function initial_continuous(b::ModuleStates)
    n = capacitors(b)
    return [fill(b.start_voltage, n); zeros(n * legs_of(b)); 1.0]
end
initial_discrete(::ModuleStates) = [0.0]
start!(x, z, ::ModuleStates, u, t) = (z[1] = t; nothing)
leg_state(b, x, m, l) = tally(x[capacitors(b) + (m - 1) * legs_of(b) + l])
function wanted_state(b, u, m, l)
    k = 2((m - 1) * legs_of(b) + l)
    return (u[1][k - 1] > 0.5) + 2(u[1][k] > 0.5)
end

"""
Voltage from the middle of a leg to the lower end of its capacitor, for a current `i` into the
middle. `inwards` is the direction that counts for a leg without a gate.
"""
function leg_voltage(b, state, v, i, inwards)
    state == 1 && return v
    state == 2 && return zero(v)
    state == 0 && return inwards ? v : zero(v)
    # both valves are on, half the resistance each
    return v / 2 + i * b.short_resistance / 4
end
"What a leg adds to the current of the capacitor."
function leg_charge(b, state, v, i)
    state == 1 && return i
    state == 2 && return zero(i)
    state == 0 && return max(i, zero(i))
    return i / 2 - v / b.short_resistance
end
"Voltage of module m for a current i downwards or upwards."
function module_voltage(b, x, m, i, down)
    v = leg_voltage(b, leg_state(b, x, m, 1), x[m], i, down)
    legs_of(b) == 2 && (v -= leg_voltage(b, leg_state(b, x, m, 2), x[m], -i, !down))
    return v
end
"""
Current into the capacitor of module m. At zero volts the diodes of its legs take over a current
that would charge it the wrong way.
"""
function charging(b, x, m, i)
    c = leg_charge(b, leg_state(b, x, m, 1), x[m], i)
    legs_of(b) == 2 && (c += leg_charge(b, leg_state(b, x, m, 2), x[m], -i))
    return x[m] <= 0 && c < 0 ? zero(c) : c
end
modules_of(b, k) = ((k - 1) * b.modules + 1):(k * b.modules)
drops(b) = b.modules * legs_of(b) * b.forward_voltage
"Is the voltage of arm k the same for both directions of its current?"
function driven(b, x, k)
    b.forward_voltage == 0 || return false
    for m in modules_of(b, k), l in 1:legs_of(b)

        leg_state(b, x, m, l) == 0 && return false
    end
    return true
end

function outputs!(y, b::ModuleStates, x, z, u, t)
    for k in 1:(b.arms)
        i = u[2][k]
        down = up = zero(i) + zero(eltype(x))
        for m in modules_of(b, k)
            down += module_voltage(b, x, m, i, true)
            up += module_voltage(b, x, m, i, false)
        end
        y[1][k], y[2][k] = down + drops(b), up - drops(b)
        y[3][k] = driven(b, x, k)
        y[4][k] = 1 - y[3][k]
    end
    for m in 1:capacitors(b)
        y[5][m] = x[m]
    end
    return nothing
end
function derivatives!(dx, b::ModuleStates, x, z, u, t)
    fill!(dx, 0)
    for k in 1:(b.arms), m in modules_of(b, k)

        dx[m] = charging(b, x, m, u[2][k]) / b.capacitance
    end
    return nothing
end
"Has a gate changed, or has a capacitor run empty?"
function something_due(b, x, u)
    for m in 1:capacitors(b)
        x[m] < 0 && return true
        for l in 1:legs_of(b)
            leg_state(b, x, m, l) == wanted_state(b, u, m, l) || return true
        end
    end
    return false
end
# Two conditions that take turns. If gates change twice at the same instant, the simulator sees
# the second change too, because then the other condition holds.
condition_count(::ModuleStates) = 2
function conditions!(on, b::ModuleStates, x, z, u, t)
    due = t > z[1] && something_due(b, x, u)
    on[1], on[2] = due && x[end] > 0, due && x[end] < 0
    return nothing
end
function event!(x, b::ModuleStates, k, on, z, u, t)
    t > z[1] && something_due(b, x, u) || return nothing
    for m in 1:capacitors(b)
        x[m] < 0 && (x[m] = 0)
        for l in 1:legs_of(b)
            x[capacitors(b) + (m - 1) * legs_of(b) + l] = wanted_state(b, u, m, l)
        end
    end
    x[end] = -x[end]
    return nothing
end
function balance(b::ModuleStates, x, z, u, t)
    supplied = lost = stored = zero(eltype(x)) + zero(eltype(u[2]))
    for k in 1:(b.arms)
        i = u[2][k]
        lost += drops(b) * abs(i)
        supplied += drops(b) * abs(i)
        for m in modules_of(b, k)
            supplied += module_voltage(b, x, m, i, i > 0) * i
            stored += b.capacitance * x[m]^2 / 2
            for l in 1:legs_of(b)
                leg_state(b, x, m, l) == 3 &&
                    (lost += x[m]^2 / b.short_resistance + i^2 * b.short_resistance / 4)
            end
        end
    end
    return (; supplied, lost, stored)
end

# ---------------------------------------------------------------- one arm, one leg, three legs

"A converter that consists of arms made of modules."
abstract type Modular <: TerminalBlock end
# What a type has to say: between which nodes its arms lie, and the names of the arms.
function arms_of end
function arm_names end

function behaviour(b::Modular)
    ModuleStates(length(arm_names(b)), b.modules, b.module_type,
        b.capacitance, b.start_voltage, b.forward_voltage, b.short_resistance)
end
inports(b::Modular) = [module_gates(length(arm_names(b)), b.modules, b.module_type)]
modular_settings() = [MODULES; HALF_OR_FULL; MODULE_VALUES; ARM_VALUES]
function parts(b::Modular)
    q, w, names = Assembly(b), behaviour(b), arm_names(b)
    A, given = length(names), prod(inports(w)[1].size)
    R = b.arm_resistance + b.modules * legs_of(w) * b.resistance
    for (k, (from, to)) in enumerate(arms_of(b))
        name = names[k]
        x, down, up, behind = node!(q), node!(q), node!(q), node!(q)
        add!(q, Circuits.switch("$(name)_driven", from, down; gate = given + 2A + k))
        add!(q, Circuits.diode("$(name)_down", from, down))
        add!(q, Circuits.source("$(name)_voltage_down", down, x; input = given + k))
        add!(q, Circuits.diode("$(name)_up", behind, from))
        add!(q, Circuits.switch("$(name)_left", up, behind; gate = given + 3A + k))
        add!(q, Circuits.source("$(name)_voltage_up", up, x; input = given + A + k))
        voltmeter!(q, "$(name)_modules", from, x)
        impedance!(q, "$(name)_coil", x, R, b.arm_inductance; to)
    end
    return q.list
end
function modular_measures(b::Modular)
    list = parts(b)
    find(ending) = [findfirst(p -> p.name == name * ending, list)::Int
                    for name in arm_names(b)]
    order = join(arm_names(b), ", ")
    return [
        "arm_current" => (find("_coil"), :i,
            "Currents of the arms from the upper to the lower end: $order"),
        "arm_voltage" => (find("_modules"), :v,
            "Voltages of the modules of each arm together, without its coil: $order")]
end
measures(b::Modular) = modular_measures(b)
const MODULE_HELP = "The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller."

"""
Modules in series with a coil.
"""
struct ModularArm <: Modular
    modules::Int
    module_type::String
    capacitance::Float64
    start_voltage::Float64
    forward_voltage::Float64
    short_resistance::Float64
    resistance::Float64
    arm_inductance::Float64
    arm_resistance::Float64
end
settings(::Type{<:ModularArm}) = modular_settings()
function about(::Type{<:ModularArm})
    About("Arm of modules"; group = "Converters",
        help = "Modules in series from p to n, each with a capacitor and two or four valves, and a coil. $MODULE_HELP",
        source = LIU, symbol = "modular_arm")
end
terminals(::ModularArm) = ["p", "n"]
arms_of(::ModularArm) = [(1, 2)]
arm_names(::ModularArm) = ["arm"]

"""
Two arms of modules with a phase between them.
"""
struct ModularLeg <: Modular
    modules::Int
    module_type::String
    capacitance::Float64
    start_voltage::Float64
    forward_voltage::Float64
    short_resistance::Float64
    resistance::Float64
    arm_inductance::Float64
    arm_resistance::Float64
end
settings(::Type{<:ModularLeg}) = modular_settings()
function about(::Type{<:ModularLeg})
    About("Leg of modules"; group = "Converters",
        help = "An arm of modules from p to the phase a, and one from a to n. The gates of the upper arm come first. $MODULE_HELP",
        source = LIU, symbol = "modular_leg")
end
terminals(::ModularLeg) = ["p", "n", "a"]
arms_of(::ModularLeg) = [(1, 3), (3, 2)]
arm_names(::ModularLeg) = ["upper", "lower"]

"""
A converter for three phases with six arms of modules.
"""
struct ModularConverter <: Modular
    modules::Int
    module_type::String
    capacitance::Float64
    start_voltage::Float64
    forward_voltage::Float64
    short_resistance::Float64
    resistance::Float64
    arm_inductance::Float64
    arm_resistance::Float64
end
settings(::Type{<:ModularConverter}) = modular_settings()
function about(::Type{<:ModularConverter})
    About("Modular multilevel converter"; group = "Converters",
        help = "Three legs of modules between p and n, with the phases a, b, c. The arms are in the order upper a, lower a, upper b, and so on. $MODULE_HELP",
        source = LIU, symbol = "modular_converter")
end
terminals(::ModularConverter) = ["p", "n", "a", "b", "c"]
arms_of(::ModularConverter) = [q for k in 3:5 for q in ((1, k), (k, 2))]
function arm_names(::ModularConverter)
    ["$(side)_$p" for p in PHASES for side in ("upper", "lower")]
end
