# Logic and time: blocks that react to a signal that goes on or off.
#
# A signal is on above one half. Each block remembers which signals it has seen on. An event is
# due if a signal has changed since then, or if a time has come that was fixed at an earlier
# event. That holds until the event has been handled, so an event that is reported twice does
# nothing the second time, and a timer cannot be missed.

abstract type TriggeredBlock <: SignalBlock end

# What a type has to say: which inputs it watches; what happens at the start, when signals are
# seen for the first time, and when signal i goes on or off.
function watched end
begin!(x, ::TriggeredBlock, u, t) = nothing
function changed! end
"The time that was fixed at an earlier event, or infinity."
expires(::TriggeredBlock, x) = Inf
"What happens when that time has come."
expire!(x, ::TriggeredBlock, u, t) = nothing

# The first states say for each watched input whether it was on: -1 at the start, when nothing has
# been seen yet. The discrete state is the time of the start.
"The states of a type, after those of the watched inputs."
own(::TriggeredBlock) = Float64[]
initial_continuous(b::TriggeredBlock) = [fill(-1.0, length(watched(b))); own(b)]
initial_discrete(::TriggeredBlock) = [0.0]
start!(x, z, ::TriggeredBlock, u, t) = (z[1] = t; nothing)
feedthrough(b::TriggeredBlock) = fill(false, length(inports(b)))
is_on(v) = v[1] > 0.5
seen(x, i) = x[i] > 0.5
condition_count(::TriggeredBlock) = 1
function conditions!(on, b::TriggeredBlock, x, z, u, t)
    on[1] = t > z[1] && (t >= expires(b, x) || x[1] < -0.5 || news(b, x, u))
    return nothing
end
"Has a watched input changed?"
function news(b, x, u)
    for (i, k) in enumerate(watched(b))
        is_on(u[k]) == seen(x, i) || return true
    end
    return false
end
next_edge(b::TriggeredBlock, x, z, u, t) = max(expires(b, x), nextfloat(z[1]))
function event!(x, b::TriggeredBlock, k, on, z, u, t)
    t > z[1] || return nothing
    if x[1] < -0.5
        for (i, k) in enumerate(watched(b))
            x[i] = is_on(u[k])
        end
        begin!(x, b, u, t)
    end
    t >= expires(b, x) && expire!(x, b, u, t)
    for (i, k) in enumerate(watched(b))
        now = is_on(u[k])
        now == seen(x, i) && continue
        x[i] = now
        changed!(x, b, i, now, u, t)
    end
    return nothing
end
const FIRST_SEEN = "What is on at the start does not count as going on."

# ---------------------------------------------------------------- memory

"Keeps a signal from the moment at which a trigger comes."
struct SampleAndHold <: TriggeredBlock
    channels::Int
    mode::String
    initial::Float64
end
function settings(::Type{<:SampleAndHold})
    [channels("Signals that are kept together"),
        Setting("mode", :choice, "at the edge"; options = ["at the edge", "while on"],
            help = "At the edge: the value at which the trigger goes on is kept until the next time. While on: the output follows the signal, and keeps the last value when the trigger goes off"),
        Setting("initial", :number, 0.0; help = "The output before the first trigger")]
end
function about(::Type{<:SampleAndHold})
    About("Sample and hold"; group = "Logic and time",
        help = "Keeps the value that a signal has when the trigger comes. With \"at the edge\", what is on at the start does not count. For samples at regular times take a sampled block.",
        source = "Definition", symbol = "sample_and_hold")
end
function inports(b::SampleAndHold)
    [channel_port("signal", b.channels, "What is kept"),
        Port("trigger"; help = "Above one half it is on")]
end
outports(b::SampleAndHold) = [channel_port("held", b.channels, "The value that was kept")]
follows(b::SampleAndHold) = b.mode == "while on"
feedthrough(b::SampleAndHold) = [follows(b), false]
watched(::SampleAndHold) = (2,)
own(b::SampleAndHold) = fill(b.initial, b.channels)
function keep!(x, b::SampleAndHold, u)
    for i in 1:(b.channels)
        x[1 + i] = u[1][i]
    end
    return nothing
end
changed!(x, b::SampleAndHold, i, now, u, t) = now != follows(b) ? keep!(x, b, u) : nothing
function outputs!(y, b::SampleAndHold, x, z, u, t)
    through = follows(b) && seen(x, 1)
    for i in 1:(b.channels)
        y[1][i] = through ? u[1][i] : x[1 + i]
    end
    return nothing
end

"A memory for one yes or no."
struct SetResetFlipFlop <: SignalBlock
    priority::String
    initial::Bool
end
function settings(::Type{<:SetResetFlipFlop})
    [
        Setting("priority", :choice, "reset"; options = ["set", "reset"],
            help = "Which input wins if both are on"),
        Setting("initial", :flag, false; help = "The output at the start")]
end
function about(::Type{<:SetResetFlipFlop})
    About("Set-reset flip-flop"; group = "Logic and time",
        help = "Goes on when \"set\" is on, off when \"reset\" is on, and otherwise stays as it is. An input that is on at the start counts.",
        source = "Truth table of the set-reset latch", symbol = "flip_flop")
end
function inports(::SetResetFlipFlop)
    [Port("set"; help = "Switches on"), Port("reset"; help = "Switches off")]
end
function outports(::SetResetFlipFlop)
    [Port("on"; help = "1 or 0"), Port("off"; help = "The opposite")]
end
feedthrough(::SetResetFlipFlop) = [false, false]
initial_continuous(b::SetResetFlipFlop) = [Float64(b.initial)]
initial_discrete(::SetResetFlipFlop) = [0.0]
start!(x, z, ::SetResetFlipFlop, u, t) = (z[1] = t; nothing)
function latch(b::SetResetFlipFlop, x, u)
    s, r = is_on(u[1]), is_on(u[2])
    return s && r ? b.priority == "set" : s || (!r && x[1] > 0.5)
end
condition_count(::SetResetFlipFlop) = 1
function conditions!(on, b::SetResetFlipFlop, x, z, u, t)
    on[1] = t > z[1] && latch(b, x, u) != (x[1] > 0.5)
    return nothing
end
function event!(x, b::SetResetFlipFlop, k, on, z, u, t)
    t > z[1] && (x[1] = latch(b, x, u))
    return nothing
end
function outputs!(y, ::SetResetFlipFlop, x, z, u, t)
    y[1][] = x[1] > 0.5
    y[2][] = x[1] <= 0.5
    return nothing
end

"A chain of values that moves on by one place with each pulse."
struct ShiftRegister <: TriggeredBlock
    places::Int
    initial::Float64
end
function settings(::Type{<:ShiftRegister})
    [
        Setting("places", :whole, 8; smallest = 1.0, largest = 1000.0,
            help = "How many values are kept"),
        Setting("initial", :number, 0.0; help = "All values at the start and after a reset")]
end
function about(::Type{<:ShiftRegister})
    About("Shift register"; group = "Logic and time",
        help = "When \"clock\" goes on, every value moves on by one place and the input takes the first. All values can be read at the same time. $FIRST_SEEN While \"reset\" is on, nothing is taken in.",
        source = "Definition", symbol = "shift_register")
end
function inports(::ShiftRegister)
    [Port("value"; help = "What is taken in, any number"),
        Port("clock"; help = "Moves everything on when it goes on"),
        Port("reset"; help = "Sets everything back")]
end
function outports(b::ShiftRegister)
    [Port("values"; size = (b.places,), help = "The newest value first")]
end
watched(::ShiftRegister) = (2, 3)
own(b::ShiftRegister) = fill(b.initial, b.places)
function clear!(x, b::ShiftRegister)
    for i in 1:(b.places)
        x[2 + i] = b.initial
    end
    return nothing
end
begin!(x, b::ShiftRegister, u, t) = clear!(x, b)
function changed!(x, b::ShiftRegister, i, now, u, t)
    now || return nothing
    is_on(u[3]) && return clear!(x, b)
    i == 1 || return nothing
    for j in (b.places):-1:2
        x[2 + j] = x[1 + j]
    end
    x[3] = u[1][]
    return nothing
end
function outputs!(y, b::ShiftRegister, x, z, u, t)
    for i in 1:(b.places)
        y[1][i] = x[2 + i]
    end
    return nothing
end

"Counts how often a signal goes on."
struct Counter <: TriggeredBlock
    first_value::Int
    last_value::Int
    at_the_end::String
end
function settings(::Type{<:Counter})
    [
        Setting("first_value", :whole, 0; smallest = -1e9, largest = 1e9,
            help = "Where it begins, and where a reset leads"),
        Setting("last_value", :whole, 10; smallest = -1e9, largest = 1e9,
            help = "Where it ends. Below the first value it counts down"),
        Setting("at_the_end", :choice, "begin again"; options = ["begin again", "stay"],
            help = "What the next pulse after the last value does")]
end
function about(::Type{<:Counter})
    About("Counter"; group = "Logic and time",
        help = "Counts by one, up or down, each time its input goes on. $FIRST_SEEN While \"reset\" is on, it stays at the first value.",
        source = "Definition", symbol = "counter")
end
function inports(::Counter)
    [
        Port("pulses"; help = "What is counted"), Port("reset"; help = "Back to the first value")]
end
function outports(::Counter)
    [
        Port("value"; help = "The present value"), Port("last"; help = "1 at the last value, else 0")]
end
watched(::Counter) = (1, 2)
own(b::Counter) = [Float64(b.first_value)]
begin!(x, b::Counter, u, t) = (x[3] = b.first_value; nothing)
function changed!(x, b::Counter, i, now, u, t)
    now || return nothing
    if is_on(u[2])
        x[3] = b.first_value
    elseif i == 1
        if round(x[3]) != b.last_value
            x[3] = round(x[3]) + sign(b.last_value - b.first_value)
        elseif b.at_the_end == "begin again"
            x[3] = b.first_value
        end
    end
    return nothing
end
function outputs!(y, b::Counter, x, z, u, t)
    y[1][] = round(x[3])
    y[2][] = round(x[3]) == b.last_value
    return nothing
end

"Tells when a signal has changed since the last sample."
struct ChangeDetector <: SampledBlock
    direction::String
    threshold::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:ChangeDetector})
    [
        Setting("direction", :choice, "any"; options = ["any", "up", "down"],
            help = "Which changes count"),
        Setting("threshold", :number, 0.0; NONNEGATIVE...,
            help = "Only a change by more than this counts"),
        sampling(10e3)]
end
function about(::Type{<:ChangeDetector})
    About("Change detector"; group = "Logic and time",
        help = "Compares a signal with its value one sample before. The output is 1 for the one sample at which it has changed. At the first sample there is nothing to compare, so the output is 0.",
        source = "Definition", symbol = "change")
end
inports(::ChangeDetector) = [Port("signal"; help = "What is watched")]
function outports(::ChangeDetector)
    [Port("changed"; help = "1 if the signal has changed, else 0"),
        Port("change"; help = "By how much since the last sample")]
end
memory(::ChangeDetector) = [0.0, 0.0]        # the last value, and whether there is one
function sample(b::ChangeDetector, z, u)
    v = u[1][]
    change = z[2] > 0.5 ? v - z[1] : zero(v)
    counts = b.direction == "up" ? change > b.threshold :
             b.direction == "down" ? -change > b.threshold : abs(change) > b.threshold
    return (v, 1.0), (Float64(counts), change)
end

# ---------------------------------------------------------------- time

"A pulse of fixed length."
struct Monostable <: TriggeredBlock
    duration::Float64
    edge::String
    prolong::Bool
end
function settings(::Type{<:Monostable})
    [
        Setting("duration", :number, 1e-3; unit = "s",
            help = "Length of the pulse", POSITIVE...),
        Setting("edge", :choice, "going on"; options = ["going on", "going off", "both"],
            help = "What starts a pulse"),
        Setting("prolong", :flag, false;
            help = "A new start during a pulse makes it last the full time from then on. Otherwise it is ignored")]
end
function about(::Type{<:Monostable})
    About("Monostable flip-flop"; group = "Logic and time",
        help = "Gives a pulse of fixed length each time its input goes on, or off. $FIRST_SEEN The end of the pulse is known in advance, so it is exact.",
        source = "Definition", symbol = "monostable")
end
inports(::Monostable) = [Port("trigger"; help = "What starts a pulse")]
outports(::Monostable) = [Port("pulse"; help = "1 while the pulse lasts, else 0")]
watched(::Monostable) = (1,)
own(::Monostable) = [0.0, 0.0]              # is the pulse on, and until when
expires(::Monostable, x) = x[2] > 0.5 ? x[3] : oftype(x[3], Inf)
expire!(x, ::Monostable, u, t) = (x[2] = 0; nothing)
function changed!(x, b::Monostable, i, now, u, t)
    b.edge == "both" || now == (b.edge == "going on") || return nothing
    x[2] > 0.5 && !b.prolong && return nothing
    x[2], x[3] = 1, t + b.duration
    return nothing
end
outputs!(y, ::Monostable, x, z, u, t) = (y[1][] = x[2] > 0.5; nothing)

"Passes on a signal that has been on, or off, for long enough."
struct OnOffDelay <: TriggeredBlock
    on_delay::Float64
    off_delay::Float64
end
function settings(::Type{<:OnOffDelay})
    [
        Setting("on_delay", :number, 1e-3; unit = "s", NONNEGATIVE...,
            help = "How long the input has to be on before the output goes on"),
        Setting("off_delay", :number, 1e-3; unit = "s", NONNEGATIVE...,
            help = "How long the input has to be off before the output goes off")]
end
function about(::Type{<:OnOffDelay})
    About("On-off delay"; group = "Logic and time",
        help = "The output goes on when the input has been on without a break for the first time, and off when it has been off for the second. Shorter pulses and gaps are left out. The output begins with 0; an input that is on at the start counts as going on then.",
        source = "Definition", symbol = "on_off_delay")
end
inports(::OnOffDelay) = [Port("signal"; help = "What is passed on")]
outports(::OnOffDelay) = [Port("late"; help = "1 or 0")]
watched(::OnOffDelay) = (1,)
own(::OnOffDelay) = [0.0, 0.0, 0.0]         # output; does it wait to change, and until when
expires(::OnOffDelay, x) = x[3] > 0.5 ? x[4] : oftype(x[4], Inf)
expire!(x, ::OnOffDelay, u, t) = (x[2] = 1 - round(x[2]); x[3] = 0; nothing)
begin!(x, b::OnOffDelay, u, t) = seen(x, 1) ? changed!(x, b, 1, true, u, t) : nothing
function changed!(x, b::OnOffDelay, i, now, u, t)
    if now == (x[2] > 0.5)
        x[3] = 0                             # back before the time had come
        return nothing
    end
    x[3], x[4] = 1, t + (now ? b.on_delay : b.off_delay)
    t >= x[4] && expire!(x, b, u, t)
    return nothing
end
outputs!(y, ::OnOffDelay, x, z, u, t) = (y[1][] = x[2] > 0.5; nothing)
