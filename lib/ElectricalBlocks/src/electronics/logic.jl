# Logic with terminals. A behaviour reads the voltages of the inputs, decides, and after the delay
# closes a switch from the output to one of the rails.

"""
Something that turns voltages into levels and these into outputs. A type says

- `levels_of(b)`, `outputs_of(b)`: how many there are,
- `level(b, u, k, now)`: the level of input k, which is `now` at present,
- `decide(b, before, levels, target)`: the outputs that follow. `before` are the levels before this
  change and `target` the outputs decided last. Both answers are functions of a number.

States: the levels, the outputs decided last, the outputs as they are, whether a change is on its
way, when it arrives, whether it has begun, and the sign of a [`DueBlock`](@ref). A change that is
taken back before it arrives never reaches the output.
"""
abstract type Logic <: DueBlock end
function levels_of end
function outputs_of end
function level end
function decide end

targets(b, k) = levels_of(b) + k
shown(b, k) = levels_of(b) + outputs_of(b) + k
rest(b, k) = levels_of(b) + 2outputs_of(b) + k        # 1 on its way, 2 when, 3 begun
initial_continuous(b::Logic) = [zeros(rest(b, 3)); 1.0]
initial_discrete(::Logic) = [0.0]
start!(x, z, ::Logic, u, t) = (z[1] = t; nothing)
on_its_way(b, x) = x[rest(b, 1)] > 0.5
arrived(b, x, t) = on_its_way(b, x) && t >= x[rest(b, 2)]
up(x, k) = x[k] > 0.5

function is_due(b::Logic, x, z, u, t)
    t > z[1] || return false
    up(x, rest(b, 3)) && !arrived(b, x, t) || return true
    for k in 1:levels_of(b)
        level(b, u, k, up(x, k)) == up(x, k) || return true
    end
    return false
end
next_edge(b::Logic, x, z, u, t) = on_its_way(b, x) ? x[rest(b, 2)] : oftype(x[1], Inf)
function handle!(x, b::Logic, z, u, t)
    arrived(b, x, t) && arrive!(x, b)
    begun = up(x, rest(b, 3))
    # as whole numbers, one bit for each level and each output
    before = levels = target = now = 0
    for k in 1:levels_of(b)
        before |= up(x, k) << k
        levels |= level(b, u, k, up(x, k)) << k
    end
    for k in 1:outputs_of(b)
        target |= up(x, targets(b, k)) << k
        now |= up(x, shown(b, k)) << k
    end
    begun && levels == before && return nothing
    next = decide(b, before, levels, target)
    for k in 1:levels_of(b)
        x[k] = bit(levels, k)
    end
    for k in 1:outputs_of(b)
        x[targets(b, k)] = bit(next, k)
    end
    if next != target || !begun
        x[rest(b, 1)] = next != now
        x[rest(b, 2)] = t + b.delay
    end
    # at the start as if the inputs had been like this for long
    begun && t < x[rest(b, 2)] || arrive!(x, b)
    x[rest(b, 3)] = 1
    return nothing
end
function arrive!(x, b::Logic)
    for k in 1:outputs_of(b)
        x[shown(b, k)] = x[targets(b, k)]
    end
    x[rest(b, 1)] = 0
    return nothing
end
bit(word, k) = isodd(word >> k)
feedthrough(b::Logic) = fill(false, length(inports(b)))
"Two gates for each output: the switch to the rail p, the switch to the rail n."
function outputs!(y, b::Logic, x, z, u, t)
    for k in 1:outputs_of(b)
        y[1][2k - 1], y[1][2k] = up(x, shown(b, k)), !up(x, shown(b, k))
    end
    return nothing
end
function outports(b::Logic)
    [Port("gates"; size = (2outputs_of(b),),
        help = "For each output: 1 while it is joined to the rail p, 1 while it is joined to the rail n")]
end

# ---------------------------------------------------------------- settings and parts of all logic

const LOGIC_SETTINGS = [
    Setting("high_level", :number, 0.5; FRACTION...,
        help = "Voltage above which an input counts as high, as a part of the supply"),
    Setting("low_level", :number, 0.5; FRACTION...,
        help = "Voltage below which it counts as low. In between it keeps its level: a Schmitt trigger"),
    Setting("delay", :number, 1e-8; unit = "s", NONNEGATIVE...,
        help = "From a change of the inputs to the output. A change that is taken back within this time does not reach the output"),
    Setting("output_resistance", :number, 100.0; unit = "Ω", POSITIVE...,
        help = "Resistance between the output and the rail to which it is joined"),
    Setting("input_capacitance", :number, 1e-11; unit = "F", NONNEGATIVE...,
        help = "Capacitance from each input to the rail n, 0 for none"),
    Setting("input_resistance", :number, 0.0; unit = "Ω", NONNEGATIVE...,
        help = "Resistance from each input to the rail n, 0 for none")]
function check_levels(T, high, low)
    low <= high || refuse(T, "\"low_level\" cannot be above \"high_level\".")
end
const LOGIC_INPUTS = "Voltage of each input from the rail n"
"The level of a voltage between the thresholds, which are parts of the supply."
function level(b::Logic, u, k, now)
    v, supply = u[1][k], u[2][]
    return now ? !(v < b.low_level * supply) : v > b.high_level * supply
end

"The inputs of logic at the nodes 1 to m. Returns the parts that measure their voltages."
function inputs!(q, b, m, n)
    return map(1:m) do k
        b.input_resistance > 0 &&
            add!(q, Circuits.resistor("leak$k", k, n, b.input_resistance))
        b.input_capacitance > 0 ?
        add!(q, Circuits.capacitor("store$k", k, n, b.input_capacitance)) :
        voltmeter!(q, "input$k", k, n)
    end
end
"The two switches of an output. Their gates are the numbers `gate` and `gate` + 1."
function output!(q, b, name, out, p, n, gate)
    x = ammeter_to!(q, "current" * name, out)
    add!(q, Circuits.switch("up" * name, p, x; gate, r = b.output_resistance))
    add!(q, Circuits.switch("down" * name, x, n; gate = gate + 1, r = b.output_resistance))
end

"What a gate decides."
struct GateLogic <: Logic
    operation::String
    inputs::Int
    high_level::Float64
    low_level::Float64
    delay::Float64
    function GateLogic(operation, inputs, high, low, delay)
        operation in ("NOT", "buffer") && inputs > 1 &&
            refuse(LogicGate, "\"$operation\" has one input, not $inputs.")
        check_levels(LogicGate, high, low)
        return new(operation, inputs, high, low, delay)
    end
end
function inports(b::GateLogic)
    [Port("inputs"; size = (b.inputs,), unit = "V", help = LOGIC_INPUTS),
        Port("supply"; unit = "V", help = "Voltage from p to n")]
end
levels_of(b::GateLogic) = b.inputs
outputs_of(::GateLogic) = 1
function decide(b::GateLogic, before, levels, target)
    n, f = count_ones(levels), b.operation
    high = f in ("AND", "NAND") ? n == b.inputs :
           f in ("OR", "NOR", "NOT", "buffer") ? n > 0 : isodd(n)
    return (high ⊻ (f in ("NAND", "NOR", "XNOR", "NOT"))) << 1
end

"""
A logic gate, an inverter or a buffer.
"""
struct LogicGate <: Enclosed
    output_resistance::Float64
    input_capacitance::Float64
    input_resistance::Float64
    inside::GateLogic
end
function settings(::Type{<:LogicGate})
    [
        Setting("operation", :choice, "NAND";
            options = ["AND", "NAND", "OR", "NOR", "XOR", "XNOR", "NOT", "buffer"],
            help = "When the output is high. XOR: for an odd number of high inputs"),
        Setting("inputs", :whole, 2; help = "Number of inputs, 1 for NOT and buffer",
            smallest = 1, largest = 8), LOGIC_SETTINGS...]
end
function about(::Type{<:LogicGate})
    About("Logic gate"; group = "Logic",
        help = "A gate with voltages at its terminals. Its inputs are compared with parts of the supply between p and n, and its output is joined to one of the rails through a resistance. With two different levels an inverter or a buffer is a Schmitt trigger.",
        source = "onsemi, AND9983: CMOS inverters with a threshold at half of the supply and a propagation delay, Schmitt triggers with two thresholds",
        symbol = "logic_gate")
end
terminals(b::LogicGate) = [["in$k" for k in 1:(b.inside.inputs)]; "out"; "p"; "n"]
function parts(b::LogicGate)
    q, m = Assembly(b), b.inside.inputs
    voltmeter!(q, "supply", m + 2, m + 3)
    inputs!(q, b, m, m + 3)
    output!(q, b, "", m + 1, m + 2, m + 3, 1)
    return q.list
end
"The parts that measure the voltages of m inputs."
function input_parts(b, m)
    [at(b, (b.input_capacitance > 0 ? "store" : "input") * "$k") for k in 1:m]
end
function measures(b::LogicGate)
    ["inputs" => (input_parts(b, b.inside.inputs), :v, LOGIC_INPUTS),
        "supply" => (1, :v, "Voltage from p to n"),
        "current" => (at(b, "current"), :i, "Current out of the terminal out")]
end

"What a latch or a flip-flop decides. Its outputs are Q and its opposite."
struct MemoryLogic <: Logic
    kind::String
    high_level::Float64
    low_level::Float64
    delay::Float64
    function MemoryLogic(kind, high, low, delay)
        check_levels(LogicMemory, high, low)
        return new(kind, high, low, delay)
    end
end
function inports(::MemoryLogic)
    [Port("inputs"; size = (2,), unit = "V", help = LOGIC_INPUTS),
        Port("supply"; unit = "V", help = "Voltage from p to n")]
end
levels_of(::MemoryLogic) = 2
outputs_of(::MemoryLogic) = 2
function decide(b::MemoryLogic, before, levels, target)
    one, two = bit(levels, 1), bit(levels, 2)
    set, reset = 1 << 1, 1 << 2                    # Q alone, and its opposite alone
    if b.kind == "SR latch"
        one && two && return 0
        one || two || return target == 0 ? reset : target
        return one ? set : reset
    elseif b.kind == "D latch"
        return two ? (one ? set : reset) : target == 0 ? reset : target
    end
    # the edge of the clock takes what stood at the input just before
    two && !bit(before, 2) || return target == 0 ? reset : target
    return bit(before, 1) ? set : reset
end

"""
A latch or a flip-flop.
"""
struct LogicMemory <: Enclosed
    output_resistance::Float64
    input_capacitance::Float64
    input_resistance::Float64
    inside::MemoryLogic
end
function settings(::Type{<:LogicMemory})
    [
        Setting("kind", :choice, "D flip-flop";
            options = ["SR latch", "D latch", "D flip-flop"],
            help = "SR latch: the first input sets, the second resets. D latch: follows the first input while the second is high. D flip-flop: takes the first input when the second rises"),
        LOGIC_SETTINGS...]
end
function about(::Type{<:LogicMemory})
    About("Latch or flip-flop"; group = "Logic",
        help = "Keeps one bit. Its terminals are q and its opposite q_not, and two inputs: s and r, d and enable, or d and clock. It begins at 0. If both inputs of an SR latch are high, both outputs are low, and it is reset if both fall at once.",
        source = "A. Stoytchev, CprE 281 Digital Logic, lecture 25: D Flip-Flops, Iowa State University: latch from NOR gates, gated D latch, flip-flop with a positive edge",
        symbol = "logic_memory")
end
function terminals(b::LogicMemory)
    kind = b.inside.kind
    return [kind == "SR latch" ? ["s", "r"] :
            kind == "D latch" ? ["d", "enable"] : ["d", "clock"];
            "q"; "q_not"; "p"; "n"]
end
function parts(b::LogicMemory)
    q = Assembly(b)
    voltmeter!(q, "supply", 5, 6)
    inputs!(q, b, 2, 6)
    output!(q, b, "_q", 3, 5, 6, 1)
    output!(q, b, "_q_not", 4, 5, 6, 3)
    return q.list
end
function measures(b::LogicMemory)
    ["inputs" => (input_parts(b, 2), :v, LOGIC_INPUTS),
        "supply" => (1, :v, "Voltage from p to n"),
        "current" => (
            [at(b, "current_q"), at(b, "current_q_not")], :i, "Current out of q and q_not")]
end

"What a comparator decides."
struct Decision <: Logic
    threshold::Float64
    hysteresis::Float64
    delay::Float64
end
inports(::Decision) = [Port("difference"; unit = "V", help = "Voltage from in_p to in_n")]
levels_of(::Decision) = 1
outputs_of(::Decision) = 1
function level(b::Decision, u, k, now)
    v = u[1][] - b.threshold
    return now ? !(v < -b.hysteresis / 2) : v > b.hysteresis / 2
end
decide(::Decision, before, levels, target) = levels

"""
A comparator with an output that is joined to one of the rails, or only to the lower one.
"""
struct Comparator <: Enclosed
    output::String
    output_resistance::Float64
    input_resistance::Float64
    inside::Decision
end
function settings(::Type{<:Comparator})
    [
        Setting("threshold", :number, 0.0; unit = "V",
            help = "Voltage from in_p to in_n at which the output changes"),
        Setting("hysteresis", :number, 0.0; unit = "V", NONNEGATIVE...,
            help = "How much higher the voltage for rising is than that for falling"),
        Setting("delay", :number, 1e-7; unit = "s", NONNEGATIVE...,
            help = "From a change of the inputs to the output. A change that is taken back within this time does not reach the output"),
        Setting("output", :choice, "push-pull"; options = ["push-pull", "open collector"],
            help = "Push-pull: joined to p or to n. Open collector: joined to n or to nothing, so it needs a resistor to a supply"),
        Setting("output_resistance", :number, 50.0; unit = "Ω", POSITIVE...,
            help = "Resistance between the output and the rail to which it is joined"),
        Setting("input_resistance", :number, 1e7; unit = "Ω", POSITIVE...,
            help = "Resistance between the inputs")]
end
function about(::Type{<:Comparator})
    About("Comparator"; group = "Logic",
        help = "Its output is high while the voltage from in_p to in_n is above the threshold. In between the two thresholds of a hysteresis it keeps its state.",
        source = "Definition: a decision with two thresholds, a delay and a switch at the output",
        symbol = "comparator")
end
terminals(::Comparator) = ["in_p", "in_n", "out", "p", "n"]
function parts(b::Comparator)
    q = Assembly(b)
    add!(q, Circuits.resistor("input", 1, 2, b.input_resistance))
    b.output == "push-pull" && (output!(q, b, "", 3, 4, 5, 1); return q.list)
    x = ammeter_to!(q, "current", 3)
    add!(q, Circuits.switch("down", x, 5; gate = 2, r = b.output_resistance))
    # the rail p is not used, but it has to be somewhere
    voltmeter!(q, "unused", 4, 5)
    return q.list
end
function measures(b::Comparator)
    ["difference" => (1, :v, "Voltage from in_p to in_n"),
        "current" => (at(b, "current"), :i, "Current out of the terminal out")]
end
