# A plunger that is pulled into a coil. Its reluctance changes with the position, which no part of
# the network can do. So a behaviour keeps the flux and the position as states. The current and the
# force follow from both at once, and drive two sources. Nothing waits for itself.
#
# To the circuit the coil is then a source of current. A diode or switch that opens would leave it
# without a path. The iron resistance beside the turns gives one, as the eddy currents of a real core.

const SOLENOID_SOURCE = "J. L. Kirtley Jr., class notes 1 of 6.685: Electromagnetic Forces, section 3.1.1, MIT OpenCourseWare: L = µ0·area·turns²/(gap + rest of the gap), force from the energy at constant flux"
const PLUNGER_SETTINGS = [
    Setting("turns", :number, 1000.0; help = "Turns of the coil", POSITIVE...),
    Setting("area", :number, 1e-4; unit = "m²", help = "Area of the gap that closes",
        POSITIVE...),
    Setting("closed_gap", :number, 2e-4; unit = "m",
        help = "What is left of the gap when the plunger is home. The reluctance of iron and side gaps counts here as a length of air",
        POSITIVE...),
    Setting("start_gap", :number, 5e-3; unit = "m",
        help = "How far the plunger is from home at the start", NONNEGATIVE...)]

"Flux, current and force of a coil with a plunger."
struct PlungerField <: SignalBlock
    turns::Float64
    area::Float64
    closed_gap::Float64
    start_gap::Float64
end
settings(::Type{<:PlungerField}) = PLUNGER_SETTINGS
function about(::Type{<:PlungerField})
    About("Field of a solenoid"; group = "Actuators",
        help = "Flux, current and force of a coil with a plunger.", source = SOLENOID_SOURCE)
end
function inports(::PlungerField)
    [Port("induced_voltage"; unit = "V", help = "Voltage of the turns"),
        Port("speed"; unit = "m/s", help = "Speed of the plunger, positive out of the coil")]
end
function outports(::PlungerField)
    [Port("coil_current"; unit = "A", help = "Current of the turns that makes the flux"),
        Port("force"; unit = "N", help = "Force on the plunger. It pulls inwards, so it is below 0"),
        Port("gap"; unit = "m", help = "How far the plunger is from home"),
        Port("flux"; unit = "V*s", help = "Flux through the plunger")]
end
feedthrough(::PlungerField) = [false, false]
# States: the flux and the gap.
initial_continuous(b::PlungerField) = [0.0, b.start_gap]
gap_reluctance(b::PlungerField, x) = (b.closed_gap + x[2]) / (VACUUM * b.area)
function outputs!(y, b::PlungerField, x, z, u, t)
    y[1][] = gap_reluctance(b, x) * x[1] / b.turns
    y[2][] = -x[1]^2 / (2 * VACUUM * b.area)
    y[3][], y[4][] = x[2], x[1]
    return nothing
end
function derivatives!(dx, b::PlungerField, x, z, u, t)
    dx[1], dx[2] = u[1][] / b.turns, u[2][]
    return nothing
end
condition_count(::PlungerField) = 1
conditions!(on, b::PlungerField, x, z, u, t) = (on[1] = x[2] <= -b.closed_gap / 2; nothing)
function event!(x, b::PlungerField, k, on, z, u, t)
    x[2] <= -b.closed_gap / 2 && throw(Refusal(:value,
        "The plunger has gone beyond its closed position at t = $(round(t; sigdigits = 6)) s.",
        "Put a stop beside it that holds it at the gap 0.", Int[]))
    return nothing
end
function balance(b::PlungerField, x, z, u, t)
    R = gap_reluctance(b, x)
    force = -x[1]^2 / (2 * VACUUM * b.area)
    supplied = u[1][] * R * x[1] / b.turns - force * u[2][]
    return (; supplied, lost = zero(supplied), stored = R * x[1]^2 / 2)
end

"""
A coil that pulls a plunger.
"""
struct Solenoid <: TerminalBlock
    resistance::Float64
    iron_resistance::Float64
    turns::Float64
    area::Float64
    closed_gap::Float64
    start_gap::Float64
end
function settings(::Type{<:Solenoid})
    [Setting("resistance", :number, 10.0; unit = "Ω", help = "Resistance of the wire",
         NONNEGATIVE...);
     Setting("iron_resistance", :number, 1000.0; unit = "Ω",
         help = "Resistance beside the turns that stands for eddy currents in the iron. It also gives the current a path when a switch opens. 0 for none; then there has to be a path outside at any time",
         NONNEGATIVE...);
     PLUNGER_SETTINGS]
end
function about(::Type{<:Solenoid})
    About("Solenoid"; group = "Actuators",
        help = "A coil that pulls its plunger home, whatever the direction of the current. The rod needs a mass, mostly a spring that pushes it out again, and a stop at the gap 0. Saturation is left out, so the force is too large near home at high currents.",
        source = SOLENOID_SOURCE, symbol = "solenoid")
end
terminals(::Solenoid) = ["p", "n", "rod"]
kinds(::Solenoid) = [:electric, :electric, :translation]
function behaviour(b::Solenoid)
    PlungerField(b.turns, b.area, b.closed_gap, b.start_gap)
end
function parts(b::Solenoid)
    q = Assembly(b)
    from = ammeter!(q, "input", 1)
    voltmeter!(q, "speed", 3, 0)
    if b.resistance > 0
        m = node!(q)
        add!(q, Circuits.resistor("resistance", from, m, b.resistance))
        from = m
    end
    add!(q, Circuits.currentsource("turns", from, 2; input = 1))
    add!(q, Circuits.currentsource("pull", 0, 3; input = 2))
    b.iron_resistance > 0 && add!(q, Circuits.resistor("iron", from, 2, b.iron_resistance))
    return q.list
end
function measures(b::Solenoid)
    ["current" => (1, :i, "Current from p to n"),
        "speed" => (2, :velocity, "Speed of the rod, positive outwards"),
        "induced_voltage" => (b.resistance > 0 ? 4 : 3, :v,
            "Voltage of the turns, without that of the resistance")]
end
