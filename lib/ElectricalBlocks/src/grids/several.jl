# Many equal machines with round rotor in one block.

"One number of a list, read and written like a single value."
struct Place{V}
    list::V
    k::Int
end
Base.@propagate_inbounds Base.getindex(p::Place) = p.list[p.k]
Base.@propagate_inbounds Base.setindex!(p::Place, v) = (p.list[p.k] = v)

"Several machines with round rotor that have the same values, each with its own operating point."
struct RoundRotorMachines <: SignalBlock
    count::Int
    d_reactance::Float64
    q_reactance::Float64
    d_transient_reactance::Float64
    q_transient_reactance::Float64
    subtransient_reactance::Float64
    leakage_reactance::Float64
    d_transient_time::Float64
    q_transient_time::Float64
    d_subtransient_time::Float64
    q_subtransient_time::Float64
    saturation::String
    factor_10::Float64
    factor_12::Float64
    stator_resistance::Float64
    inertia::Float64
    damping::Float64
    frequency::Float64
    mechanical_input::String
    voltage_with_speed::Bool
    start_voltage::Vector{Float64}
    start_angle::Vector{Float64}
    start_active_power::Vector{Float64}
    start_reactive_power::Vector{Float64}
    machines::Vector{RoundRotorMachine}
end
function settings(::Type{<:RoundRotorMachines})
    one = settings(RoundRotorMachine)
    each(s) = Setting(s.name, :numbers, [s.default]; unit = s.unit, smallest = s.smallest,
        help = "$(s.help). One number for all machines, or one for each")
    return [Setting("count", :whole, 3; help = "Number of machines",
                smallest = 1, largest = 1000);
            [startswith(s.name, "start_") ? each(s) : s for s in one]]
end
function about(::Type{<:RoundRotorMachines})
    About("Several machines with round rotor"; group = "Machines for grids",
        help = "Equal machines with round rotor in one block, with lists instead of single signals. Each has its own operating point and its own place in the network. What one of them does is described at the block \"Machine with round rotor\".",
        source = "$DYNAMICS; $GRIDKIT", symbol = "synchronous_machine")
end
function make(T::Type{<:RoundRotorMachines}, given...)
    p = named(T, given)
    names = [s.name for s in settings(T)[2:end]]
    for name in names
        startswith(name, "start_") && !(length(p[Symbol(name)]) in (1, p.count)) &&
            refuse(T, "\"$name\" needs one number or $(p.count), not $(length(p[Symbol(name)])).")
    end
    pick(v, k) = v isa Vector ? v[length(v) == 1 ? 1 : k] : v
    return T(given...,
        [RoundRotorMachine(; (Symbol(n) => pick(p[Symbol(n)], k) for n in names)...)
         for k in 1:(p.count)])
end
function inports(b::RoundRotorMachines)
    n = (b.count,)
    return [[Port("stator_$k"; size = stator_port().size, unit = "pu",
                 help = "Of machine $k. $(stator_port().help)") for k in 1:(b.count)];
            Port("field_voltage"; size = n, unit = "pu", help = "From the exciter of each machine");
            Port("mechanical"; size = n, unit = "pu", help = "Power or torque of each turbine")]
end
function outports(b::RoundRotorMachines)
    return [[Port("rotor_$k"; size = rotor_port().size, unit = "pu",
                 help = "Of machine $k. $(rotor_port().help)") for k in 1:(b.count)];
            Port("speed"; size = (b.count,), unit = "pu",
                help = "Speed of each machine less the rated speed")]
end
feedthrough(b::RoundRotorMachines) = fill(false, b.count + 2)
const ROTOR_STATES = 6
function initial_continuous(b::RoundRotorMachines)
    return reduce(vcat, (initial_continuous(m) for m in b.machines))
end
initial_discrete(::RoundRotorMachines) = Float64[]
start!(x, z, ::RoundRotorMachines, u, t) = nothing
own(k) = (ROTOR_STATES * (k - 1) + 1):(ROTOR_STATES * k)
function outputs!(y, b::RoundRotorMachines, x, z, u, t)
    for (k, m) in enumerate(b.machines)
        q = view(x, own(k))
        show_rotor!(
            (y[k], Place(y[b.count + 1], k)), m, q, behind(m, q)..., fieldcurrent(m, q)...)
    end
    return nothing
end
function derivatives!(dx, b::RoundRotorMachines, x, z, u, t)
    n = b.count
    for (k, m) in enumerate(b.machines)
        derivatives!(view(dx, own(k)), m, view(x, own(k)), z,
            (u[k], Place(u[n + 1], k), Place(u[n + 2], k)), t)
    end
    return nothing
end
condition_count(::RoundRotorMachines) = 0
conditions!(on, ::RoundRotorMachines, x, z, u, t) = nothing
event!(x, ::RoundRotorMachines, k, on, z, u, t) = nothing
