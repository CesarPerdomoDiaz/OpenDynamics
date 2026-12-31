# A source for circuits that begins in the operating point of a load flow.

"Three sines of the same size, one third of a period apart."
struct SinesInside <: SignalBlock
    amplitude::Float64
    angle::Float64                     # rad, of phase a as a cosine
    frequency::Float64
end
function settings(::Type{<:SinesInside})
    [number("amplitude", 1.0, "Peak value of each phase"; unit = "V"),
        number("angle", 0.0, "Angle of phase a at the time 0"; unit = "rad"),
        number("frequency", 50.0, "Frequency"; unit = "Hz", POSITIVE...)]
end
function about(::Type{<:SinesInside})
    About("Three sines"; group = "Sources",
        help = "Three sines of the same size, one third of a period apart.",
        source = "Definition of a balanced three-phase system", symbol = "three_phase_voltage")
end
inports(::SinesInside) = Port[]
function outports(::SinesInside)
    [Port("inner_voltage"; size = (3,), unit = "V", help = "Voltages before the impedance")]
end
feedthrough(::SinesInside) = Bool[]
initial_continuous(::SinesInside) = Float64[]
initial_discrete(::SinesInside) = Float64[]
start!(x, z, ::SinesInside, u, t) = nothing
function outputs!(y, b::SinesInside, x, z, u, t)
    turn = 2pi * b.frequency * t + b.angle
    for k in 1:3
        y[1][k] = b.amplitude * cos(turn - 2pi * (k - 1) / 3)
    end
    return nothing
end
derivatives!(dx, ::SinesInside, x, z, u, t) = nothing
condition_count(::SinesInside) = 0
conditions!(on, ::SinesInside, x, z, u, t) = nothing
event!(x, ::SinesInside, k, on, z, u, t) = nothing

"Three voltages behind an impedance that begin with the power and the voltage of a load flow."
struct LoadFlowSource <: TerminalBlock
    voltage::Float64
    angle::Float64
    active_power::Float64
    reactive_power::Float64
    frequency::Float64
    resistance::Float64
    inductance::Float64
    current::ComplexF64                # out of phase a at the time 0, as an amplitude
    inside::SinesInside
end
function settings(::Type{<:LoadFlowSource})
    [
        Setting("voltage", :number, 10e3; unit = "V",
            help = "Voltage between two phases at the terminals in the load flow, as RMS value", POSITIVE...),
        number("angle",
            0.0,
            "Angle of the voltage of phase a against n in the load flow. At 0, its peak is at the time 0";
            unit = "deg"),
        number("active_power", 1e6, "Active power out of the terminals in the load flow"; unit = "W"),
        number("reactive_power", 0.0, "Reactive power out of the terminals in the load flow"; unit = "var"),
        number("frequency", 50.0, "Frequency"; unit = "Hz", POSITIVE...),
        number("resistance", 0.1, "Resistance of each phase, may be 0";
            unit = "Ω", NONNEGATIVE...),
        number("inductance", 1e-2, "Inductance of each phase, may be 0";
            unit = "H", NONNEGATIVE...)]
end
function about(::Type{<:LoadFlowSource})
    About("Load flow source"; group = "Sources",
        help = "Three sines behind an impedance. Size and angle of the inner voltage follow from the values of a load flow at the terminals, and the currents begin with them. So if the rest of the circuit also begins there, nothing has to settle. Afterwards the inner voltage stays as it is.",
        source = "Power of three equal phases, S = 3 V conj(I), and a voltage behind an impedance",
        symbol = "three_phase_voltage")
end
function make(T::Type{<:LoadFlowSource}, given...)
    p = named(T, given)
    v = p.voltage / ROOT3 * cis(deg2rad(p.angle))
    i = conj(complex(p.active_power, p.reactive_power) / 3v)
    e = v + complex(p.resistance, 2pi * p.frequency * p.inductance) * i
    return T(given..., sqrt(2) * i, SinesInside(sqrt(2) * abs(e), angle(e), p.frequency))
end
behaviour(b::LoadFlowSource) = b.inside
terminals(::LoadFlowSource) = ["a", "b", "c", "n"]
parts(b::LoadFlowSource) = behind_impedance(b, b.resistance, b.inductance, b.current)
"""
Three sources behind an impedance, joined in a star at n. `current` is that of phase a out of the
terminal at the start, and the sources follow the inputs after `input`.
"""
function behind_impedance(b, resistance, inductance, current; input = 0)
    q = Assembly(b)
    foreach(k -> voltmeter!(q, "voltage_$(LETTERS[k])", k, 4), 1:3)
    for k in 1:3
        name = LETTERS[k]
        x = ammeter!(q, "current_$name", k)
        # the coil begins with the current of the load flow, here from the terminal to the source
        i = real(current * cispi(-2 * (k - 1) / 3))
        x = impedance!(q, "inside_$name", x, resistance, inductance; start_current = -i)
        add!(q, Circuits.source("source_$name", x, 4; input = input + k))
    end
    return q.list
end
measures(b::LoadFlowSource) = source_measures(parts(b))
function source_measures(list)
    place(name) = [findfirst(p -> p.name == "$(name)_$q", list) for q in LETTERS[1:3]]
    return [
        "voltage" => (place("voltage"), :v, "Voltages of the terminals a, b, c against n"),
        "current" => (place("current"), :i, "Current into the terminals a, b, c")]
end

"""
    LoadFlowSource(flow, generator; voltage, power, settings...)

The source that stands for one generator of a [`load_flow`](@ref). `voltage` (V, between two phases)
and `power` (VA, of all three) are the base values of the load flow.
"""
function LoadFlowSource(f::LoadFlow, generator; voltage, power, given...)
    v, s = f.voltage[Int(f.generators[generator, 1])], f.generation[generator] * power
    return LoadFlowSource(; voltage = abs(v) * voltage, angle = rad2deg(angle(v)),
        active_power = real(s), reactive_power = imag(s), given...)
end
