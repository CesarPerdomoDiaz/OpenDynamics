# Batteries and supercapacitors.
#
# Each is a source in series with one resistor, and a behaviour that gets the current and sets the
# source to the inner voltage. The resistor is a part of the circuit for a reason: in the behaviour,
# the voltage would depend at once on the current, and the current on the voltage. Everything that
# remembers, such as resistor-capacitor pairs, is in the behaviour, because its values may change
# with the charge. A battery from tables has no terminals yet, because its resistor changes as well.

const PACK_SETTINGS = [
    Setting("cells_in_series", :whole, 1; help = "Cells in a row, their voltages add up",
        smallest = 1, largest = 1e6),
    Setting("strings", :whole, 1; help = "Equal rows side by side, their currents add up",
        smallest = 1, largest = 1e6)]
const INTO = Port("current"; unit = "A",
    help = "Current into the positive terminal: positive while charging")
const INNER = Port("inner_voltage"; unit = "V", help = "Voltage behind the resistance")

"A battery. Its states are the charge level and the voltage of each resistor-capacitor pair."
abstract type AnyBattery <: SignalBlock end

# What each kind of battery says about one cell: open voltage at a level, its integral over the
# level, and for pair k its resistance, capacitance and the slope of that.
function open_voltage end
function voltage_integral end
function pair end

const LIMITS = [
    Setting("empty_level", :number, 0.05; smallest = 0.0, largest = 0.9,
        help = "Charge level at which the battery counts as empty. Full is 1"),
    Setting("at_limit", :choice, "stop"; options = ["stop", "go on"],
        help = "What happens when the battery is empty or more than full. Stop: the run ends with a message. Go on: the output \"limit\" says so, the charge is counted on, and the open voltage keeps its last value"),
    Setting("start_level", :number, 1.0; help = "Charge level at the start", FRACTION...)]
function check_levels(T, empty, start)
    start >= empty ||
        refuse(T, "\"start_level\" is $start, but at $empty the battery is empty already.")
end

inports(::AnyBattery) = [INTO]
const COUNTED = [
    Port("level"; help = "Charge, as a part of the capacity"),
    Port("limit"; help = "−1 when it is empty, 1 when it is more than full, else 0")]
feedthrough(::AnyBattery) = [false]
initial_continuous(b::AnyBattery) = [b.start_level; zeros(pairs_of(b))]
"Capacity of a cell in ampere-seconds."
charge(b::AnyBattery) = 3600b.capacity
within_limits(b::AnyBattery, s) = clamp(s, b.empty_level, 1.0)
"The voltage of the source for all cells in a row."
function source_voltage(b::AnyBattery, x)
    v = open_voltage(b, within_limits(b, x[1]))
    for k in 1:pairs_of(b)
        v += x[1 + k]
    end
    return b.cells_in_series * v
end
limit_of(b::AnyBattery, s) = s < b.empty_level ? -1 : s > 1 ? 1 : 0
function derivatives!(dx, b::AnyBattery, x, z, u, t)
    i = u[1][] / b.strings
    dx[1] = i / charge(b)
    for k in 1:pairs_of(b)
        R, C = pair(b, k, x[1])
        dx[1 + k] = i / C - x[1 + k] / (R * C)
    end
    return nothing
end
"Changes where the curves have a corner. Nothing happens there, but the solver should not step over it."
corner(::AnyBattery, s) = false
condition_count(::AnyBattery) = 3
function conditions!(on, b::AnyBattery, x, z, u, t)
    on[1], on[2], on[3] = x[1] < b.empty_level, x[1] > 1, corner(b, x[1])
    return nothing
end
function event!(x, b::AnyBattery, k, on, z, u, t)
    on && k < 3 && b.at_limit == "stop" || return nothing
    what = k == 1 ? "empty" : "full"
    throw(Refusal(:value, "The battery is $what at t = $(round(t; sigdigits = 6)) s.",
        "End the $(k == 1 ? "discharge" : "charge") before, choose more capacity, or set \"at_limit\" to \"go on\".",
        Int[]))
end
function balance(b::AnyBattery, x, z, u, t)
    i = u[1][] / b.strings
    s = within_limits(b, x[1])
    e = open_voltage(b, s)
    v, lost = e, zero(e)
    stored = charge(b) * (voltage_integral(b, s) + e * (x[1] - s))
    for k in 1:pairs_of(b)
        R, C, slope = pair(b, k, x[1])
        v += x[1 + k]
        # a capacitor that shrinks or grows with the level takes a little work of its own
        lost += x[1 + k]^2 * (1 / R - slope * i / charge(b) / 2)
        stored += C * x[1 + k]^2 / 2
    end
    cells = b.cells_in_series * b.strings
    return (; supplied = cells * v * i, lost = cells * lost, stored = cells * stored)
end

"The charge of a battery and the voltages of its resistor-capacitor pairs."
struct BatteryCharge <: AnyBattery
    capacity::Float64
    full_voltage::Float64
    fall::Float64
    extra_voltage::Float64
    extra_rate::Float64
    resistance::Float64
    pair_resistances::Vector{Float64}
    pair_capacitances::Vector{Float64}
    empty_level::Float64
    at_limit::String
    start_level::Float64
    cells_in_series::Int
    strings::Int
    function BatteryCharge(
            capacity, E, fall, A, rate, R, Rs, Cs, empty, at_limit, start, more...)
        length(Rs) == length(Cs) <= 3 ||
            refuse(Battery,
                "\"pair_resistances\" and \"pair_capacitances\" need the same number of values, 0 to 3.")
        empty > 0 || refuse(Battery,
            "\"empty_level\" has to be above 0, because the formula has no end there.")
        check_levels(Battery, empty, start)
        return new(capacity, E, fall, A, rate, R, Rs, Cs, empty, at_limit, start, more...)
    end
end
function outports(::BatteryCharge)
    return [INNER; COUNTED]
end
function outputs!(y, b::BatteryCharge, x, z, u, t)
    y[1][], y[2][], y[3][] = source_voltage(b, x), x[1], limit_of(b, x[1])
    return nothing
end

"""
A battery whose open voltage follows a formula, with resistor-capacitor pairs for its slow
changes.
"""
struct Battery <: Enclosed
    inside::BatteryCharge
end
terminals(::Battery) = ["p", "n"]
function parts(b::Battery)
    q = b.inside
    return cell_parts(q.resistance * q.cells_in_series / q.strings)
end
measures(::Battery) = CELL_MEASURES
function settings(::Type{<:Battery})
    [Setting("capacity", :number, 5.0; unit = "A·h", help = "Charge of a full cell",
         POSITIVE...);
     Setting("full_voltage", :number, 3.7; unit = "V",
         help = "Open voltage of a full cell without the extra voltage");
     Setting("fall", :number, 0.02; unit = "V",
         help = "How the open voltage falls: by this times (1 − s) / s at the charge level s",
         NONNEGATIVE...);
     Setting("extra_voltage", :number, 0.4; unit = "V",
         help = "Extra voltage of a full cell that fades at the beginning of the discharge",
         NONNEGATIVE...);
     Setting("extra_rate", :number, 5.0;
         help = "How fast it fades: it falls to 5 % after 3 / rate of the capacity",
         NONNEGATIVE...);
     Setting("resistance", :number, 0.02; unit = "Ω",
         help = "Resistance of a cell, may be 0", NONNEGATIVE...);
     Setting("pair_resistances", :numbers, [0.01]; unit = "Ω",
         help = "Resistor of each resistor-capacitor pair of a cell, 0 to 3 of them",
         POSITIVE...);
     Setting("pair_capacitances", :numbers, [2000.0]; unit = "F",
         help = "Capacitor of each pair", POSITIVE...);
     LIMITS; PACK_SETTINGS]
end
function about(::Type{<:Battery})
    About("Battery"; group = "Storage",
        help = "A battery whose open voltage follows a formula: it falls fast at first, then slowly, and fast again near the end. Temperature, ageing and self-discharge are left out.",
        source = "O. Tremblay, L.-A. Dessaint, Experimental Validation of a Battery Dynamic Model for EV Applications, World Electric Vehicle Journal 3 (2009): open voltage of equation 1. N. Tian and others, arXiv:2003.06504: resistor-capacitor pairs, equations 1 and 2",
        symbol = "battery")
end
pairs_of(b::BatteryCharge) = length(b.pair_resistances)
function open_voltage(b::BatteryCharge, s)
    b.full_voltage - b.fall * (1 - s) / s + b.extra_voltage * exp(-b.extra_rate * (1 - s))
end
"From the empty level on, so that an empty battery holds nothing."
function voltage_integral(b::BatteryCharge, s)
    whole(s) = b.full_voltage * s - b.fall * (log(s) - s) +
               (b.extra_rate > 0 ?
                b.extra_voltage / b.extra_rate * exp(-b.extra_rate * (1 - s)) :
                b.extra_voltage * s)
    return whole(s) - whole(b.empty_level)
end
pair(b::BatteryCharge, k, s) = (b.pair_resistances[k], b.pair_capacitances[k], 0.0)

# Straight lines through points. Before the first and after the last point the value stays.
"The points around s: the number of the first and how far s is on the way to the next one."
function between_points(levels, s)
    n = length(levels)
    s <= levels[1] && return 1, zero(s)
    s >= levels[n] && return n - 1, one(s)
    k = 1
    while s >= levels[k + 1]
        k += 1
    end
    return k, (s - levels[k]) / (levels[k + 1] - levels[k])
end
function value_at(levels, table, column, s)
    k, share = between_points(levels, s)
    return table[k, column] + share * (table[k + 1, column] - table[k, column])
end
function slope_at(levels, table, column, s)
    levels[1] < s < levels[end] || return 0.0
    k, _ = between_points(levels, s)
    return (table[k + 1, column] - table[k, column]) / (levels[k + 1] - levels[k])
end

"""
A battery with all its values in tables over the charge level.
"""
struct TableBattery <: AnyBattery
    capacity::Float64
    levels::Vector{Float64}
    voltages::Vector{Float64}
    resistances::Vector{Float64}
    pair_resistances::Matrix{Float64}
    pair_capacitances::Matrix{Float64}
    empty_level::Float64
    at_limit::String
    start_level::Float64
    cells_in_series::Int
    strings::Int
    function TableBattery(
            capacity, levels, voltages, R, Rs, Cs, empty, at_limit, start, more...)
        T, n = TableBattery, length(levels)
        n >= 2 && issorted(levels) && allunique(levels) ||
            refuse(T, "\"levels\" needs at least two numbers, each one larger than the one before.")
        length(voltages) == length(R) == n ||
            refuse(T, "\"voltages\" and \"resistances\" need one number for each of the $n levels.")
        size(Rs) == size(Cs) && size(Rs, 1) == n && size(Rs, 2) <= 3 ||
            refuse(T,
                "\"pair_resistances\" and \"pair_capacitances\" need one row for each of the $n levels and one column for each pair, 0 to 3.")
        check_levels(T, empty, start)
        return new(capacity, levels, voltages, R, Rs, Cs, empty, at_limit, start, more...)
    end
end
function settings(::Type{<:TableBattery})
    [Setting("capacity", :number, 5.0; unit = "A·h", help = "Charge of a full cell",
         POSITIVE...);
     Setting("levels", :numbers, [0.0, 0.1, 0.5, 0.9, 1.0];
         help = "Charge levels of the tables, in rising order", FRACTION...);
     Setting("voltages", :numbers, [3.0, 3.4, 3.7, 4.0, 4.2]; unit = "V",
         help = "Open voltage of a cell at each level");
     Setting("resistances", :numbers, [0.04, 0.03, 0.02, 0.02, 0.02]; unit = "Ω",
         help = "Resistance of a cell at each level, handed on to the output \"resistance\"",
         NONNEGATIVE...);
     Setting("pair_resistances", :table, [0.03; 0.02; 0.01; 0.01; 0.01;;]; unit = "Ω",
         help = "Resistor of each resistor-capacitor pair: a row for each level, a column for each pair, 0 to 3 of them",
         POSITIVE...);
     Setting("pair_capacitances", :table, [1000.0; 1500.0; 2000.0; 2000.0; 2000.0;;];
         unit = "F", help = "Capacitor of each pair, in the same way", POSITIVE...);
     LIMITS; PACK_SETTINGS]
end
function about(::Type{<:TableBattery})
    About("Battery from tables"; group = "Storage",
        help = "A battery whose open voltage, resistance and resistor-capacitor pairs are given at some charge levels, with straight lines in between. Temperature, ageing and self-discharge are left out. In a circuit it is a voltage source in series with a resistor, both given by its outputs.",
        source = "N. Tian and others, One-Shot Parameter Identification of the Thevenin's Model for Batteries, arXiv:2003.06504, equations 1 and 2",
        symbol = "battery")
end
pairs_of(b::TableBattery) = size(b.pair_resistances, 2)
corner(b::TableBattery, s) = isodd(count(<=(s), b.levels))
open_voltage(b::TableBattery, s) = value_at(b.levels, b.voltages, 1, s)
function voltage_integral(b::TableBattery, s)
    v, l = b.voltages, b.levels
    s <= l[1] && return v[1] * (s - l[1])
    sum_ = zero(s)
    for k in 1:(length(l) - 1)
        top = min(s, l[k + 1])
        top > l[k] && (sum_ += (v[k] + value_at(l, v, 1, top)) / 2 * (top - l[k]))
    end
    return sum_ + v[end] * max(s - l[end], 0)
end
function outports(::TableBattery)
    return [Port("voltage"; unit = "V",
                help = "Voltage behind the resistance, for a voltage source in the circuit");
            Port("resistance"; unit = "Ω",
                help = "Resistance in series with that source. Its voltage and its heat are not part of this block");
            COUNTED]
end
function outputs!(y, b::TableBattery, x, z, u, t)
    cell = value_at(b.levels, b.resistances, 1, x[1])
    y[1][], y[2][] = source_voltage(b, x), cell * b.cells_in_series / b.strings
    y[3][], y[4][] = x[1], limit_of(b, x[1])
    return nothing
end
function pair(b::TableBattery, k, s)
    return value_at(b.levels, b.pair_resistances, k, s),
    value_at(b.levels, b.pair_capacitances, k, s),
    slope_at(b.levels, b.pair_capacitances, k, s)
end

"The voltages in the branches of a supercapacitor."
struct BranchVoltages <: SignalBlock
    capacitance::Float64
    capacitance_slope::Float64
    resistance::Float64
    slow_resistances::Vector{Float64}
    slow_capacitances::Vector{Float64}
    leakage_resistance::Float64
    start_voltage::Float64
    highest_voltage::Float64
    cells_in_series::Int
    strings::Int
    function BranchVoltages(C, slope, R, Rs, Cs, more...)
        length(Rs) == length(Cs) <= 2 ||
            refuse(Supercapacitor,
                "\"slow_resistances\" and \"slow_capacitances\" need the same number of values, 0 to 2.")
        return new(C, slope, R, Rs, Cs, more...)
    end
end
inports(::BranchVoltages) = [INTO]
function outports(::BranchVoltages)
    [INNER,
        Port("limit"; help = "1 above the highest voltage, −1 below zero, else 0")]
end
feedthrough(::BranchVoltages) = [false]
function initial_continuous(b::BranchVoltages)
    fill(b.start_voltage, 1 + length(b.slow_resistances))
end
branch_resistance(b, k) = k == 1 ? b.resistance : b.slow_resistances[k - 1]
leakage(b::BranchVoltages) = b.leakage_resistance > 0 ? 1 / b.leakage_resistance : 0.0
"The resistance of a cell between its terminals, and its voltage without a current."
function seen(b::BranchVoltages, x)
    conductance, sum_ = leakage(b), zero(x[1])
    for k in eachindex(x)
        conductance += 1 / branch_resistance(b, k)
        sum_ += x[k] / branch_resistance(b, k)
    end
    return 1 / conductance, sum_ / conductance
end
function outputs!(y, b::BranchVoltages, x, z, u, t)
    v = seen(b, x)[2]
    y[1][] = b.cells_in_series * v
    y[2][] = v > b.highest_voltage ? 1 : v < 0 ? -1 : 0
    return nothing
end
function derivatives!(dx, b::BranchVoltages, x, z, u, t)
    R, v = seen(b, x)
    v += R * u[1][] / b.strings
    dx[1] = (v - x[1]) / b.resistance /
            (b.capacitance + b.capacitance_slope * max(x[1], 0))
    for k in 2:length(x)
        dx[k] = (v - x[k]) / (b.slow_resistances[k - 1] * b.slow_capacitances[k - 1])
    end
    return nothing
end
# There is nothing to do at a limit, but the solver should stop where the output jumps.
condition_count(::BranchVoltages) = 2
function conditions!(on, b::BranchVoltages, x, z, u, t)
    v = seen(b, x)[2]
    on[1], on[2] = v > b.highest_voltage, v < 0
    return nothing
end
function balance(b::BranchVoltages, x, z, u, t)
    _, v = seen(b, x)
    lost = v^2 * leakage(b)
    stored = b.capacitance * x[1]^2 / 2 + b.capacitance_slope * max(x[1], 0)^3 / 3
    for k in eachindex(x)
        lost += (v - x[k])^2 / branch_resistance(b, k)
        k > 1 && (stored += b.slow_capacitances[k - 1] * x[k]^2 / 2)
    end
    cells = b.cells_in_series * b.strings
    return (; supplied = b.cells_in_series * v * u[1][], lost = cells * lost,
        stored = cells * stored)
end

"""
A supercapacitor with up to three branches: one that answers at once and whose capacitance grows
with its voltage, and slow ones.
"""
struct Supercapacitor <: Enclosed
    inside::BranchVoltages
end
function settings(::Type{<:Supercapacitor})
    [Setting("capacitance", :number, 100.0; unit = "F",
         help = "Capacitance of an empty cell in the fast branch", POSITIVE...);
     Setting("capacitance_slope", :number, 20.0; unit = "F/V",
         help = "How much this capacitance grows with its voltage", NONNEGATIVE...);
     Setting("resistance", :number, 0.01; unit = "Ω",
         help = "Resistor of the fast branch", POSITIVE...);
     Setting("slow_resistances", :numbers, [1.0, 10.0]; unit = "Ω",
         help = "Resistor of each slow branch, 0 to 2 of them", POSITIVE...);
     Setting("slow_capacitances", :numbers, [10.0, 20.0]; unit = "F",
         help = "Capacitor of each slow branch", POSITIVE...);
     Setting("leakage_resistance", :number, 0.0; unit = "Ω",
         help = "Resistor across a cell through which it loses its charge, 0 for none",
         NONNEGATIVE...);
     Setting("start_voltage", :number, 0.0; unit = "V",
         help = "Voltage of all capacitors of a cell at the start", NONNEGATIVE...);
     Setting("highest_voltage", :number, 3.0; unit = "V",
         help = "Voltage that a cell should not exceed. The output \"limit\" tells when it does",
         POSITIVE...);
     PACK_SETTINGS]
end
function about(::Type{<:Supercapacitor})
    About("Supercapacitor"; group = "Storage",
        help = "A double-layer capacitor whose charge moves on into slow branches, so its voltage changes after the current has ended.",
        source = "M. Zucca and others, Extensive Validation of the Three-Branch Model in Simulating the Static and the Dynamic Behavior of EDLC Supercapacitors, Energies 19 (2026) 1221, equations 2 to 9",
        symbol = "supercapacitor")
end
terminals(::Supercapacitor) = ["p", "n"]
"The branches in parallel are one source with one resistor, that of all of them together."
function parts(b::Supercapacitor)
    q = b.inside
    R = seen(q, initial_continuous(q))[1]
    return cell_parts(R * q.cells_in_series / q.strings)
end
measures(::Supercapacitor) = CELL_MEASURES
