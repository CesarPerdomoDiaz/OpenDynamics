# A load whose powers are signals.
#
# Active and reactive power belong to sines, so the load has to know the phasor of its voltage. For
# each branch a filter finds it: two states, x1 in phase with the voltage and x2 a quarter of a period
# behind it. The current follows from them. It is therefore never decided by the voltage at the same
# instant, and it changes with the voltage within about a period, as the current of a controlled load.
#
# A current source needs another path beside it where the grid has a coil. This is a capacitor
# with a resistor. What they take at the rated frequency is part of the demand, not added to it.

const DEMAND_SETTINGS = [
    Setting("kind", :choice, "constant power";
        options = ["constant power", "constant current", "constant impedance"],
        help = "How the power changes with the voltage: not at all, in proportion, or with its square. The inputs give the power at rated voltage"),
    Setting("powers", :choice, "together"; options = ["together", "one by one"],
        help = "One number for all three branches together, which they share equally, or one for each branch"),
    Setting("filter_gain", :number, 1.4;
        help = "Width of the filter that finds amplitude and phase of the voltage: a smaller value suppresses harmonics better and reacts later",
        POSITIVE...),
    Setting("filter_capacitance", :number, 1e-6; unit = "F",
        help = "Capacitor in each branch, beside the current. Where the grid has a coil, the current needs this path. 0 leaves it out",
        NONNEGATIVE...),
    Setting("filter_resistance", :number, 30.0; unit = "Ω",
        help = "Resistor in series with this capacitor. It damps the oscillation with the coil of the grid",
        POSITIVE...)]

"""
The currents of three branches that take given powers.
"""
struct BranchDemand <: SignalBlock
    kind::String
    powers::String
    filter_gain::Float64
    filter_capacitance::Float64
    filter_resistance::Float64
    branch_voltage::Float64
    lowest_branch_voltage::Float64
    frequency::Float64
end
function settings(::Type{<:BranchDemand})
    [DEMAND_SETTINGS;
     Setting("branch_voltage", :number, 230.0; unit = "V",
         help = "Rated voltage of a branch, RMS value",
         POSITIVE...);
     Setting("lowest_branch_voltage", :number, 115.0; unit = "V",
         help = "Below this voltage a branch is an impedance, RMS value", POSITIVE...);
     RATED_FREQUENCY]
end
const DEMAND_SOURCE = "$GRAINGER: complex power. Filter: M. Ciobotaru, R. Teodorescu, F. Blaabjerg, A new single-phase PLL structure based on second order generalized integrator, PESC 2006. Low voltage: a straight line from the lowest voltage to zero, after EPRI, OpenDSS documentation, Load Models That Nearly Always Converge"
function about(::Type{<:BranchDemand})
    About("Demand of three branches"; group = "Loads and impedances",
        help = "The currents that belong to given powers.", source = DEMAND_SOURCE,
        symbol = "three_phase_variable_load")
end
one_by_one(b) = b.powers == "one by one"
function demand_ports(b)
    size_, of = one_by_one(b) ? ((3,), "each branch") : ((), "all three branches together")
    return [
        Port("active_power"; size = size_, unit = "W",
            help = "Active power that $of should take at rated voltage. Below 0 it gives"),
        Port("reactive_power"; size = size_, unit = "var",
            help = "Reactive power that $of should take at rated voltage, positive if the current lags")]
end
function inports(b::BranchDemand)
    [demand_ports(b);
     Port("branch_voltage"; size = (3,), unit = "V", help = "Voltages of the branches")]
end
function outports(::BranchDemand)
    [
        Port("demand_current"; size = (3,), unit = "A",
            help = "Currents of the branches without those of the filters"),
        Port("rms_voltage"; size = (3,), unit = "V", help = "RMS values that the load sees at its branches")]
end
feedthrough(::BranchDemand) = [true, true, false]
initial_continuous(::BranchDemand) = zeros(6)
"What a branch should take at rated voltage."
wanted(b, u, k) = one_by_one(b) ? (u[1][k], u[2][k]) : (u[1][] / 3, u[2][] / 3)
"Square of the RMS voltage of a branch."
squared(x, k) = (x[2k - 1]^2 + x[2k]^2) / 2
"One over the square of the voltage at which the current would belong to the power. Below the lowest voltage it stays."
function strength(b, x, k)
    b.kind == "constant impedance" && return 1 / b.branch_voltage^2 + zero(x[1])
    V2 = max(squared(x, k), b.lowest_branch_voltage^2)
    return b.kind == "constant power" ? 1 / V2 : 1 / (b.branch_voltage * sqrt(V2))
end
"Conductance and susceptance of the filter at the rated frequency. Its current is ahead of the voltage."
function filter_admittance(b)
    b.filter_capacitance > 0 || return (0.0, 0.0)
    X = 1 / (2pi * b.frequency * b.filter_capacitance)
    return (b.filter_resistance, X) ./ (b.filter_resistance^2 + X^2)
end
function demand_current(b, x, u, k)
    (P, Q), s, (G, B) = wanted(b, u, k), strength(b, x, k), filter_admittance(b)
    return (s * P - G) * x[2k - 1] + (s * Q + B) * x[2k]
end
function outputs!(y, b::BranchDemand, x, z, u, t)
    for k in 1:3
        y[1][k] = demand_current(b, x, u, k)
        y[2][k] = sqrt(squared(x, k))
    end
    return nothing
end
function derivatives!(dx, b::BranchDemand, x, z, u, t)
    w = 2pi * b.frequency
    for k in 1:3
        dx[2k - 1] = w * (b.filter_gain * (u[3][k] - x[2k - 1]) - x[2k])
        dx[2k] = w * x[2k - 1]
    end
    return nothing
end
# The solver stops at the corner of the curve.
condition_count(::BranchDemand) = 3
function conditions!(on, b::BranchDemand, x, z, u, t)
    for k in 1:3
        on[k] = squared(x, k) >= b.lowest_branch_voltage^2
    end
    return nothing
end
function balance(b::BranchDemand, x, z, u, t)
    power = zero(eltype(x)) + zero(eltype(u[3]))
    for k in 1:3
        power += u[3][k] * demand_current(b, x, u, k)
    end
    return (; supplied = power, lost = power, stored = zero(power))
end

"""
A load in star or delta whose active and reactive power are inputs.
"""
struct ThreePhaseVariableLoad <: StarOrDelta
    connection::String
    kind::String
    powers::String
    voltage::Float64
    lowest_voltage::Float64
    frequency::Float64
    filter_gain::Float64
    filter_capacitance::Float64
    filter_resistance::Float64
end
function settings(::Type{<:ThreePhaseVariableLoad})
    [CONNECTION; DEMAND_SETTINGS[1:2]; RATED_VOLTAGE;
     Setting("lowest_voltage", :number, 200.0; unit = "V",
         help = "Below this voltage between two phases, RMS value, a branch with constant power or current becomes the impedance that takes the same there",
         POSITIVE...);
     RATED_FREQUENCY; DEMAND_SETTINGS[3:5]]
end
function about(::Type{<:ThreePhaseVariableLoad})
    About("Three-phase load that follows signals"; group = "Loads and impedances",
        help = "Takes the active and reactive power that its inputs ask for, with constant power, constant current or constant impedance. Each branch of the star or delta looks at its own voltage, so it also fits unequal phases. It reacts within about a period and is meant for the fundamental, not for harmonics. At the start it finds the voltage first and takes little. In a star without neutral, unequal powers move the common point, and the voltages of the branches can differ a lot.",
        source = DEMAND_SOURCE, symbol = "three_phase_variable_load")
end
inports(b::ThreePhaseVariableLoad) = demand_ports(b)
function behaviour(b::ThreePhaseVariableLoad)
    V(v) = branch_voltage(b.connection, v)
    return BranchDemand(b.kind, b.powers, b.filter_gain, b.filter_capacitance,
        b.filter_resistance, V(b.voltage), V(b.lowest_voltage), b.frequency)
end
function fill_branch!(q, b::ThreePhaseVariableLoad, k, from, to)
    given = one_by_one(b) ? 6 : 2             # the powers come first, then the currents
    add!(q, Circuits.currentsource("$(PHASES[k])_demand", from, to; input = given + k))
    b.filter_capacitance > 0 && branch!(q, PHASES[k] * "_filter", from, to, "in series",
        b.filter_resistance, 0.0, b.filter_capacitance)
end
