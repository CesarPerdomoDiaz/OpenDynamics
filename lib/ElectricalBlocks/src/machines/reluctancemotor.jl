# The switched reluctance machine with terminals and a shaft, and its bridge.
#
# The inductance of a phase turns with the rotor and saturates, which no part of the network can do.
# So the flux linkages are states of the behaviour. The currents follow from them and from the
# angle, and drive a source for each phase. Nothing waits for itself.
#
# To the circuit a phase is then a source of current. While all valves block, that current needs a
# path. The iron resistance beside the turns gives one, as the eddy currents of a real core do. It is a
# part of the model: it takes current whenever the flux changes, and its heat is in the balance.
import ..ElectricalBlocks: setting_values
using ..Assemblies: ammeter!, ammeter_to!, voltmeter!, valve!, diode!, check_valve, gates,
                    BRIDGE_SETTINGS

"The two ends of every phase: a1, a2, b1, b2 and so on."
phase_ends(n) = [string(c, k) for c in 'a':('a' + n - 1) for k in 1:2]

"Flux linkages, currents and torque of all phases, without the resistance of the windings."
struct ReluctanceRotor <: SignalBlock
    machine::SwitchedReluctanceMachine
    initial_angle::Float64
end
settings(::Type{ReluctanceRotor}) = [settings(SwitchedReluctanceMachine); ROTOR_SETTINGS[4]]
function make(T::Type{ReluctanceRotor}, given...)
    return T(SwitchedReluctanceMachine(given[1:(end - 1)]...), given[end])
end
function setting_values(b::ReluctanceRotor)
    return Pair{String, Any}[setting_values(b.machine); "initial_angle" => b.initial_angle]
end
about(::Type{ReluctanceRotor}) = about(SwitchedReluctanceMachine)
function inports(b::ReluctanceRotor)
    [SHAFT_SPEED,
        Port("induced_voltage"; size = (b.machine.phases,), unit = "V",
            help = "Voltages of the turns")]
end
function outports(b::ReluctanceRotor)
    n = b.machine.phases
    [
        Port("magnetising_current"; size = (n,), unit = "A",
            help = "Currents of the turns that make the flux"),
        ROTOR_TORQUE, ROTOR_ANGLE,
        Port("flux"; size = (n,), unit = "V*s", help = "Flux linkage of each phase")]
end
feedthrough(::ReluctanceRotor) = [false, false]
# States: the flux linkages and the angle of the shaft.
initial_continuous(b::ReluctanceRotor) = [zeros(b.machine.phases); b.initial_angle]
function phase_now(b::ReluctanceRotor, x, k)
    m = b.machine
    return phase_state(m, x[k], phase_angle(m.rotor_poles, m.phases, k, x[m.phases + 1]))
end
function outputs!(y, b::ReluctanceRotor, x, z, u, t)
    n, torque = b.machine.phases, zero(x[1])
    for k in 1:n
        i, _, turn = phase_now(b, x, k)
        y[1][k], y[4][k] = i, x[k]
        torque += b.machine.rotor_poles * turn
    end
    y[2][], y[3][] = torque, x[n + 1]
    return nothing
end
function derivatives!(dx, b::ReluctanceRotor, x, z, u, t)
    n = b.machine.phases
    for k in 1:n
        dx[k] = u[2][k]
    end
    dx[n + 1] = u[1][]
    return nothing
end
function balance(b::ReluctanceRotor, x, z, u, t)
    supplied = stored = zero(x[1])
    for k in 1:(b.machine.phases)
        i, coenergy, turn = phase_now(b, x, k)
        supplied += u[2][k] * i - b.machine.rotor_poles * turn * u[1][]
        stored += x[k] * i - coenergy
    end
    return (; supplied, lost = zero(supplied), stored)
end

"A switched reluctance machine with terminals and a shaft. Both ends of each phase are terminals."
struct SwitchedReluctanceMotor <: Motor
    phases::Int
    rotor_poles::Int
    resistance::Float64
    flux_from::String
    aligned_inductance::Float64
    unaligned_inductance::Float64
    saturation_flux::Float64
    table_current::Vector{Float64}
    table_angle::Vector{Float64}
    table_flux::Matrix{Float64}
    iron_resistance::Float64
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:SwitchedReluctanceMotor})
    [settings(SwitchedReluctanceMachine);
     Setting("iron_resistance", :number, 2000.0; unit = "Ω", NONNEGATIVE...,
         help = "Resistance beside the turns of each phase that stands for eddy currents in the iron. It also gives the current a path while all valves block. 0 for none; then there has to be a path outside at any time");
     ROTOR_SETTINGS]
end
function make(T::Type{<:SwitchedReluctanceMotor}, given...)
    b = T(given...)
    signal_form(b)                                # refuses a table that no machine can have
    return b
end
"The same machine with voltages and currents as signals."
function signal_form(b::SwitchedReluctanceMotor)
    SwitchedReluctanceMachine(b.phases, b.rotor_poles, b.resistance, b.flux_from,
        b.aligned_inductance, b.unaligned_inductance, b.saturation_flux, b.table_current,
        b.table_angle, b.table_flux)
end
function about(::Type{<:SwitchedReluctanceMotor})
    About("Switched reluctance motor"; group = "Motors",
        help = "A motor for circuits with teeth on stator and rotor, whose phases are fed one after the other. Its flux saturates and comes from a formula or a table. A resistance beside the turns stands for the loss in the iron. The phases do not influence each other.",
        source = about(SwitchedReluctanceMachine).source, symbol = "switched_reluctance")
end
terminals(b::SwitchedReluctanceMotor) = [phase_ends(b.phases); "shaft"]
function assembly(b::SwitchedReluctanceMotor)
    q = Assembly(b)
    for k in 1:(b.phases)
        from, to = ammeter!(q, "winding$k", 2k - 1), 2k
        if b.resistance > 0
            m = node!(q)
            add!(q, Circuits.resistor("resistance$k", from, m, b.resistance))
            from = m
        end
        add!(q, Circuits.currentsource("turns$k", from, to; input = k))
        b.iron_resistance > 0 &&
            add!(q, Circuits.resistor("iron$k", from, to, b.iron_resistance))
    end
    return rotor!(q, b, b.phases + 1)
end
function measures(b::SwitchedReluctanceMotor)
    of(name) = [at(b, "$name$k") for k in 1:(b.phases)]
    [
        "winding_current" => (of("winding"), :i,
            "Currents of the phases, from their first to their second end, with that of the iron"),
        "induced_voltage" => (of("turns"), :v,
            "Voltages of the turns, without that of the resistance"),
        speed_of(b)]
end
behaviour(b::SwitchedReluctanceMotor) = ReluctanceRotor(signal_form(b), b.initial_angle)

"An asymmetric half bridge for each phase of a switched reluctance motor, all at one supply."
struct ReluctanceBridge <: TerminalBlock
    phases::Int
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
end
settings(::Type{<:ReluctanceBridge}) = [RELUCTANCE_PHASES; BRIDGE_SETTINGS]
function make(T::Type{<:ReluctanceBridge}, given...)
    b = T(given...)
    check_valve(T, b.valve, b.forward_voltage)
    return b
end
function about(::Type{<:ReluctanceBridge})
    About("Reluctance bridge"; group = "Bridges",
        help = "Two valves and two diodes for each phase of a switched reluctance motor. The current of a phase keeps its direction. With both valves the phase gets the supply voltage, with one of them none, and with neither the current goes back to the supply. It takes the gates as the reluctance controllers give them.",
        source = "$MASIC, on asymmetric half bridges", symbol = "asymmetric_bridge")
end
terminals(b::ReluctanceBridge) = ["p"; "n"; phase_ends(b.phases)]
function inports(b::ReluctanceBridge)
    [gates(2b.phases,
        "Phase by phase: the valve from p to its first end, the valve from its second end to n. On above one half")]
end
function assembly(b::ReluctanceBridge)
    q = Assembly(b)
    for k in 1:(b.phases)
        first_, second = 2k + 1, 2k + 2
        voltmeter!(q, "voltage$k", first_, second)
        a = ammeter_to!(q, "current$k", first_)
        valve!(q, b, "upper$k", 1, a, 2k - 1)
        valve!(q, b, "lower$k", second, 2, 2k)
        diode!(q, b, "lower_return$k", 2, a)
        diode!(q, b, "upper_return$k", second, 1)
    end
    return q
end
parts(b::ReluctanceBridge) = assembly(b).list
function measures(b::ReluctanceBridge)
    of(name) = [at(b, "$name$k") for k in 1:(b.phases)]
    [
        "voltage" =>
            (of("voltage"), :v, "Voltage of each phase, from its first to its second end"),
        "current" => (of("current"), :i, "Current of each phase, out of its first end")]
end
