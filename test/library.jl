# The same system twice: in the Studio, and in the small simulator with which the package tests its
# own blocks. Both see the same blocks, settings, wires and inputs.
module LibraryRuns
using OpenDynamics
module Host
include(joinpath(@__DIR__, "..", "lib", "ElectricalBlocks", "test", "host.jl"))
end
const EB = OpenDynamics.EB

"""
An input: `bias + amplitude sin(omega t + phase) + slope t`, and `jump` more from the time `at` on. A port with several
values takes a list of them.
"""
Base.@kwdef struct Wave
    bias::Float64 = 0.0
    amplitude::Float64 = 0.0
    omega::Float64 = 0.0
    phase::Float64 = 0.0
    slope::Float64 = 0.0
    jump::Float64 = 0.0
    at::Float64 = 0.0
end
function (w::Wave)(t)
    return w.bias + w.amplitude * sin(w.omega * t + w.phase) + w.slope * t +
           (t >= w.at ? w.jump : 0.0)
end

"""
A part of a test system that is not in the package, such as a plant: a block for the small simulator, a function that
puts the same out of our own blocks, and where its ports are then.
"""
struct Stand
    host::Any
    build!::Function
    ports::Dict{String, String}
end
hosted(b) = b isa Stand ? b.host : b

function settingsof(b)
    Dict(Symbol(s.name) => v == Inf ? 0.0 : v
    for (s, (_, v)) in zip(EB.settings(b), EB.setting_values(b)) if !isequal(v, s.default))
end

"The sources whose sum is `w`, and the terminal with the sum."
function source!(m, name, w)
    add_block!(m, name * "a", "control.sine"; amplitude = w.amplitude, frequency = w.omega,
        phase = w.phase, bias = w.bias)
    parts = [name * "a"]
    w.slope == 0 || (add_block!(m, name * "b", "control.ramp"; slope = w.slope);
        push!(parts, name * "b"))
    w.jump == 0 ||
        (add_block!(m, name * "c", "control.step"; time = w.at, final = w.jump);
            push!(parts, name * "c"))
    length(parts) == 1 && return "$(parts[1]).y"
    add_block!(m, name, "control.sum"; signs = "+"^length(parts))
    foreach(((i, q),) -> connect!(m, "$q.y" => "$name.u$i"), enumerate(parts))
    return "$name.y"
end
"A Studio model of the blocks. `inputs` maps `\"block.port\"` to a wave or to one wave for each value."
function studio(blocks, wires, inputs; name = "Library")
    m, all_ = Model(name), Dict{String, Any}(blocks)
    for (name, b) in blocks
        b isa Stand ? b.build!(m, name) :
        add_block!(m, name, OpenDynamics.librarytype(EB.blocktype(b)); settingsof(b)...)
    end
    function terminal(key)
        name, port = split(key, ".")
        return all_[name] isa Stand ? all_[name].ports[port] : key
    end
    period(b) = b isa EB.SignalBlock ? EB.sample_time(b) : nothing
    for (from, to) in wires
        a, b = (period(all_[split(q, ".")[1]]) for q in (from, to))
        source = terminal(output(blocks, from))
        if a !== nothing && b !== nothing && a != b        # the Studio wants to see where the rate changes
            hold = replace(to, "." => "_") * "_rate"
            add_block!(m, hold, "control.rate_transition"; Ts = Float64(b))
            connect!(m, source => "$hold.u")
            source = "$hold.y"
        end
        connect!(m, source => terminal(to))
    end
    for (key, waves) in inputs
        k = replace(key, "." => "_")
        if waves isa Wave
            connect!(m, source!(m, k, waves) => terminal(key))
        else
            add_block!(m, k, "control.mux"; n = length(waves))
            foreach(i -> connect!(m, source!(m, "$(k)_$i", waves[i]) => "$k.u$i"), eachindex(waves))
            connect!(m, "$k.y" => terminal(key))
        end
    end
    return m
end
"The name the Studio gives an output that is called like an input."
function output(blocks, name)
    b, port = split(name, ".")
    Dict(blocks)[b] isa Stand && return name
    return any(p -> p.name == port, EB.inports(Dict(blocks)[b])) ? name * "_out" : name
end

"""
Runs both and returns the largest difference of any output at any of `points` instants, relative to the largest value
of that output (at least 1), where it was, and both runs.
"""
function difference(
        blocks, wires, inputs, stop; points = 37, reltol = 1e-10, abstol = 1e-12, more...)
    m = studio(blocks, wires, inputs)
    experiment!(m; tStop = stop, outputInterval = stop / points,
        reltol, abstol, limits = "none", more...)
    r = simulate(m)
    r.status === :success || error("the Studio stopped: $(r.message)")
    waves = [q for (_, w) in inputs for q in (w isa Wave ? [w] : w)]
    fastest = maximum(q -> q.omega, waves; init = 0.0)
    h = Host.simulate([k => hosted(b) for (k, b) in blocks], wires, stop;
        inputs = [k => (w isa Wave ? w : t -> [q(t) for q in w]) for (k, w) in inputs],
        stops = [r.t[2:end]; [q.at for q in waves if q.jump != 0]], reltol, abstol, edges = true,
        maxstep = min(stop / 50, fastest > 0 ? 2pi / fastest / 12 : Inf))
    # what is due at the start happens just after it, and the Studio records the values after that
    at = [findlast(k == 1 ? <=(t + 1e-12) : ==(t), h.t) for (k, t) in enumerate(r.t)]
    worst, place = 0.0, ""
    for (name, b) in blocks, p in EB.outports(hosted(b))

        wanted, n = h.signals["$name.$(p.name)"], prod(p.size)
        key = b isa Stand ? b.ports[p.name] : output(blocks, "$name.$(p.name)")
        largest = max(1.0, maximum(v -> maximum(abs, v), wanted))
        for e in 1:n
            got = r[n == 1 ? key : "$key[$e]"]
            for k in eachindex(r.t)
                d = abs(got[k] - wanted[at[k]][e]) / largest
                d > worst || continue
                worst, place = d,
                "$key[$e] at t = $(r.t[k]): $(got[k]) instead of $(wanted[at[k]][e])"
            end
        end
    end
    return worst, place, r, h
end

# ---------------------------------------------------------------- systems and inputs for the tests

"All signal blocks of the package."
signalblocks() = [T for T in EB.blocks() if T <: EB.SignalBlock]

function three(amplitude; omega = 100pi, more...)
    [Wave(; amplitude, omega, phase = -2pi * k / 3, more...) for k in 0:2]
end
"Inputs that make sense for all ports of a block."
function someinputs(b)
    return ["b.$(p.name)" => get(SPECIAL, (nameof(typeof(b)), p.name), someinput(p))
            for p in EB.inports(b)]
end
# A full battery can only be discharged, and the machines of a network have a voltage.
const DISCHARGE = Wave(bias = -3.0, amplitude = 1.0, omega = 100pi)
const ROTOR = [Wave(bias = v, amplitude = 0.02, omega = 4.0)
               for v in (1.0, 0.1, 0.2, 2.0, 1.5, 0.05)]
const SPECIAL = Dict{Any, Any}(
    (:Battery, "current") => DISCHARGE, (:TableBattery, "current") => DISCHARGE,
    (:SolarArray, "voltage") => Wave(bias = 25.0, amplitude = 10.0, omega = 200.0),
    (:SolarArray, "light") => Wave(bias = 700.0, amplitude = 300.0, omega = 90.0),
    (:SolarArray, "temperature") => Wave(bias = 300.0, amplitude = 20.0, omega = 50.0),
    (:GridNetwork, "machine_1") => ROTOR, (:GridMachineMeter, "rotor") => ROTOR,
    (:GridMachineMeter, "stator") => ROTOR[1:5])
"An input that makes sense for a port, from its unit and name."
function someinput(p)
    n = prod(p.size)
    p.unit == "rad" && p.name == "firing" &&
        return Wave(bias = 1.0, amplitude = 0.3, omega = 40.0)
    p.unit == "rad" && return Wave(bias = 0.3, slope = 100pi)
    if n == 1
        return p.unit == "rad/s" ? Wave(bias = 100.0, amplitude = 10.0, omega = 60.0) :
               p.name == "terminal_voltage" ?
               Wave(bias = 1.0, amplitude = 0.02, omega = 7.0) :
               p.name == "field_current" ? Wave(bias = 2.0, amplitude = 0.1, omega = 5.0) :
               p.name == "field_voltage" ?
               Wave(bias = 20.0, amplitude = 5.0, omega = 50.0) :
               p.name == "supply_voltage" ? Wave(bias = 400.0) :
               p.name == "power" ? Wave(bias = 0.8, amplitude = 0.05, omega = 3.0) :
               p.name in ("drive", "frequency") ?
               Wave(bias = p.name == "drive" ? 1.0 : 50.0) :
               p.name in ("duty", "pulse", "command") ?
               Wave(bias = 0.5, amplitude = 0.4, omega = 1500.0) :
               p.unit == "pu" ? Wave(amplitude = 0.01, omega = 4.0) :
               Wave(bias = 1.3, amplitude = 1.1, omega = 100pi, slope = 8.0)
    end
    size = p.unit == "V" ? 100.0 : p.unit == "A" ? 10.0 : 0.8
    # unequal phases, so that every sequence and harmonic is there and its angle means something
    return [Wave(bias = 0.05size, amplitude = size * (1 - 0.1k),
                omega = 100pi, phase = -2pi * k / 3, slope = k * size)
            for k in 0:(n - 1)]
end

"""
One machine on a stiff grid for small swings, with the six constants of P. Kundur, Power System Stability and Control,
section 12.3.
"""
struct SmallMachine <: EB.SignalBlock end
const SIX, INERTIA, OPEN, DAMPING, TURN = (0.8, 0.9, 0.35, 1.4, -0.1, 0.4), 3.5, 7.0, 1.0,
100pi
function EB.inports(::SmallMachine)
    [EB.Port("field_voltage"; unit = "pu"), EB.Port("power"; unit = "pu")]
end
function EB.outports(::SmallMachine)
    [EB.Port("speed"), EB.Port("terminal_voltage"), EB.Port("angle")]
end
EB.feedthrough(::SmallMachine) = [false, false]
EB.initial_continuous(::SmallMachine) = zeros(3)          # angle, speed, flux of the field
function EB.outputs!(y, ::SmallMachine, x, z, u, t)
    y[1][], y[2][], y[3][] = x[2], 1.0 + SIX[5] * x[1] + SIX[6] * x[3], x[1]
    return nothing
end
function EB.derivatives!(dx, ::SmallMachine, x, z, u, t)
    k1, k2, k3, k4, _, _ = SIX
    dx[1] = TURN * x[2]
    dx[2] = (u[2][] - 0.8 - k1 * x[1] - k2 * x[3] - DAMPING * x[2]) / (2INERTIA)
    dx[3] = (u[1][] - 2.0 - x[3] / k3 - k4 * x[1]) / OPEN
    return nothing
end
"The same as a linear system with the inputs field voltage, power and one."
function buildmachine!(m, name)
    k1, k2, k3, k4, k5, k6 = SIX
    add_block!(m, "one", "control.constant")
    add_block!(m, "inputs", "control.mux"; n = 3)
    add_block!(m, name, "control.state_space";
        A = [0 TURN 0; -k1/2INERTIA -DAMPING/2INERTIA -k2/2INERTIA;
             -k4/OPEN 0 -1/(k3 * OPEN)],
        B = [0 0 0; 0 1/2INERTIA -0.8/2INERTIA; 1/OPEN 0 -2/OPEN],
        C = [0.0 1 0; k5 0 k6; 1 0 0], D = [0.0 0 0; 0 0 1; 0 0 0])
    add_block!(m, "outputs", "control.demux"; sizes = [1, 1, 1])
    connect!(m, "one.y" => "inputs.u3")
    connect!(m, "inputs.y" => "$name.u")
    connect!(m, "$name.y" => "outputs.u")
end
const SMALL = Stand(SmallMachine(), buildmachine!,
    Dict("field_voltage" => "inputs.u1", "power" => "inputs.u2", "speed" => "outputs.y1",
        "terminal_voltage" => "outputs.y2", "angle" => "outputs.y3"))
function plant(; exciter = (;), stabiliser = (;))
    parts = ["machine" => SMALL,
        "exciter" => EB.DCExciter(;
            gain = 60.0, time = 0.03, exciter_time = 0.3, feedback_gain = 0.02,
            feedback_time = 0.6, filter_time = 0.02, exciter...),
        "stabiliser" =>
            EB.SpeedStabiliser(; gain = 8.0, lead_1 = 0.25, lag_1 = 0.03, lead_2 = 0.25,
                lag_2 = 0.03, stabiliser...),
        "governor" => EB.SteamGovernor()]
    wires = ["exciter.field_voltage" => "machine.field_voltage",
        "governor.power" => "machine.power",
        "machine.speed" => "stabiliser.in", "machine.speed" => "governor.speed",
        "stabiliser.signal" => "exciter.stabiliser", "machine.terminal_voltage" => "exciter.terminal_voltage"]
    return parts, wires
end
end
