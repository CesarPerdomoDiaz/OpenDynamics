# What all libraries stand on: the check for blocks, the small simulator, and pulses with edges
# that are known in advance. Everything is compared with exact solutions written by hand.
using ElectricalBlocks, Test
import ElectricalBlocks: inports, outports, feedthrough, dependence, sample_time,
                         initial_continuous,
                         initial_discrete, start!, outputs!, derivatives!, update!,
                         condition_count, conditions!, event!, balance, settings, about,
                         sample, memory
using ElectricalBlocks: SignalBlock, SampledBlock, Port, Setting, About, Refusal, sampling,
                        DELAY, clarke, unclarke, park, unpark, wrap

include("../record.jl")
include("../host.jl")

# ---------------------------------------------------------------- blocks for the tests

const TEXTS = About("Test"; group = "Tests", help = "Only for a test.", source = "None")

"A coil with a resistance: L di/dt = v - R i."
struct Coil <: SignalBlock
    inductance::Float64
    resistance::Float64
end
about(::Type{<:Coil}) = TEXTS
function settings(::Type{<:Coil})
    [Setting("inductance", :number, 1e-3; help = "In henry"),
        Setting("resistance", :number, 2.0; help = "In ohm")]
end
inports(::Coil) = [Port("voltage")]
outports(::Coil) = [Port("current")]
feedthrough(::Coil) = [false]
initial_continuous(::Coil) = [0.0]
outputs!(y, ::Coil, x, z, u, t) = (y[1][] = x[1]; nothing)
function derivatives!(dx, b::Coil, x, z, u, t)
    (dx[1] = (u[1][] - b.resistance * x[1]) / b.inductance; nothing)
end
function balance(b::Coil, x, z, u, t)
    (; supplied = u[1][] * x[1], lost = b.resistance * x[1]^2,
        stored = b.inductance * x[1]^2 / 2)
end

"The input times a number."
struct Scale <: SignalBlock
    gain::Float64
end
about(::Type{<:Scale}) = TEXTS
settings(::Type{<:Scale}) = [Setting("gain", :number, 1.0; help = "Factor")]
inports(::Scale) = [Port("in")]
outports(::Scale) = [Port("out")]
outputs!(y, b::Scale, x, z, u, t) = (y[1][] = b.gain * u[1][]; nothing)

"A sampled controller: duty = offset - gain * input."
struct Sampled <: SignalBlock
    period::Rational{Int}
    offset::Float64
    gain::Float64
end
about(::Type{<:Sampled}) = TEXTS
function settings(::Type{<:Sampled})
    [Setting("period", :number, 1e-3; help = "h"),
        Setting("offset", :number, 0.0; help = "h"),
        Setting("gain", :number, 1.0; help = "h")]
end
Sampled(period::Float64, offset, gain) = Sampled(rationalize(Int, period), offset, gain)
inports(::Sampled) = [Port("in")]
outports(::Sampled) = [Port("out")]
sample_time(b::Sampled) = b.period
outputs!(y, b::Sampled, x, z, u, t) = (y[1][] = b.offset - b.gain * u[1][]; nothing)

"The coil after a pulse of the voltage V from `from` to `to`, in a period that lasts T."
function period(b::Coil, i, V, from, to, T)
    q, end_ = b.resistance / b.inductance, V / b.resistance
    i *= exp(-q * from)
    i = end_ + (i - end_) * exp(-q * (to - from))
    return i * exp(-q * (T - to))
end
function edges_of(r, name)
    [r.t[k] for k in 2:length(r.t) if (r[name][k] > 0.5) != (r[name][k - 1] > 0.5)]
end

# ---------------------------------------------------------------- tests

@testset "edges that are known in advance" begin
    f, worst, missed = 10e3, 0.0, 0
    for alignment in ("centre", "start", "end"), phase in (0.0, 0.3),
        edges in (false, true),
        duty in (k -> 0.5 + 0.45sin(k), k -> isodd(k) ? 1e-3 : 0.999, k -> (
            0.0, 1.0, 0.25)[mod1(k, 3)])
        b = PulseWidthModulator(; frequency = f, phase, alignment)
        T, starts = 1 / f, [(k + phase) / f for k in -1:40]
        # a duty cycle that changes in the middle of each period, which must not matter
        given(t) = duty(floor(Int, t * f - phase + 0.5))
        r = simulate(["pwm" => b], [], 39.9T; inputs = ["pwm.duty" => given],
            stops = [(k + phase + 0.5) / f for k in 0:39], edges, start = 0.2T)
        # by hand: pulses, joined where one ends as the next begins
        pulses = Vector{Float64}[]
        for (k, s) in zip(-1:40, starts)
            # the run starts within a period, whose duty cycle is read there
            d = s < 0.2T ? given(0.2T) : duty(k)
            d == 0 && continue
            a = s +
                (alignment == "centre" ? (1 - d) / 2 : alignment == "start" ? 0.0 : 1 - d) *
                T
            !isempty(pulses) && a - pulses[end][2] < 1e-9T ? (pulses[end][2] = a + d * T) :
            push!(pulses, [a, a + d * T])
        end
        wanted = filter(t -> 0.2T + 1e-12 < t < 39.9T, reduce(vcat, pulses))
        found = filter(t -> t > 0.2T + 1e-12, edges_of(r, "pwm.gate"))
        missed += length(found) != length(wanted)
        length(found) == length(wanted) &&
            (worst = max(worst, maximum(abs, found - wanted)))
    end
    record("BA01", "pulse patterns with a missing or additional edge, of 36", missed, 0)
    record("BA01", "  largest error of an edge in seconds", worst, 1e-12)
end

@testset "pulses into a coil" begin
    coil, V, f, N, i = Coil(1e-3, 2.0), 48.0, 20e3, 200, 0.0
    duty(k) = 0.5 + 0.4sin(0.1k)
    for k in 0:(N - 1)
        i = period(coil, i, V, (1 - duty(k)) / 2f, (1 + duty(k)) / 2f, 1 / f)
    end
    worst = energy = 0.0
    for edges in (false, true)
        r = simulate(
            [
                "pwm" => PulseWidthModulator(frequency = f), "supply" => Scale(V), "coil" =>
                    coil],
            ["pwm.gate" => "supply.in", "supply.out" => "coil.voltage"], N / f; edges,
            inputs = ["pwm.duty" => t -> duty(round(t * f))], stops = [(k + 0.5) / f
                                                                       for k in 0:(N - 1)])
        worst = max(worst, abs(last(r, "coil.current") - i) / i)
        energy = max(energy, r.energy["coil"])
    end
    record("BA02", "coil after 200 pulses against the exact solution", worst, 1e-9)
    record("BA02", "  its energy balance", energy, 1e-9)
end

@testset "a sampled controller in a closed loop" begin
    # The controller and the pulses begin their periods at the same instant, and the new duty
    # cycle has to count at once.
    coil, V, f, N = Coil(1e-3, 2.0), 48.0, 20e3, 400
    control, i = Sampled(1 // 20000, 0.6, 0.05), 0.0
    for k in 0:(N - 1)
        d = clamp(0.6 - 0.05i, 0, 1)
        i = period(coil, i, V, (1 - d) / 2f, (1 + d) / 2f, 1 / f)
    end
    r = simulate(
        ["coil" => coil, "supply" => Scale(V),
            "pwm" => PulseWidthModulator(frequency = f), "control" => control],
        ["coil.current" => "control.in",
            "control.out" => "pwm.duty", "pwm.gate" => "supply.in",
            "supply.out" => "coil.voltage"], N / f)
    record("BA03", "closed loop, 400 periods against the exact recursion",
        abs(last(r, "coil.current") - i) / i, 1e-9)
    @test_throws "depend on each other at once" simulate(
        ["a" => Scale(1.0), "b" => Scale(1.0)],
        ["a.out" => "b.in", "b.out" => "a.in"], 1.0)
end

"A sampled block with states: the sum of its input and the number of samples."
struct Summing <: SampledBlock
    sampling_frequency::Float64
    calculation_delay::Bool
end
about(::Type{<:Summing}) = TEXTS
settings(::Type{<:Summing}) = [sampling(10.0), DELAY]
inports(::Summing) = [Port("in")]
outports(::Summing) = [Port("sums"; size = (2,)), Port("count")]
memory(::Summing) = [0.0, 0.0]
function sample(::Summing, z, u)
    total, n = z[1] + u[1][], z[2] + 1
    return (total, n), (total, -total, n)
end

@testset "blocks that say what one sample does" begin
    # The input is the time, so the sum after sample n = 0, 1, ... is (0 + 1 + ... + n)/f. A run
    # of 0.3 s at 10 Hz ends with a sample, although 0.3/0.1 is a little less than 3.
    worst = 0.0
    for (f, stop, samples) in ((10.0, 0.3, 3), (10.0, 0.35, 3), (30e3, 0.01, 300)),
        delay in (false, true), start in (0.0, 0.1)
        first_ = round(Int, start * f)
        r = simulate(["s" => Summing(f, delay)], [], start + stop; start,
            inputs = ["s.in" => identity])
        n = first_ .+ (0:(samples - delay))            # with a delay the last sum is not out yet
        worst = max(worst, abs(last(r, "s.sums")[1] - sum(n) / f) / (stop * samples),
            abs(sum(last(r, "s.sums"))), abs(last(r, "s.count") - length(n)))
    end
    record("BA05", "sums of a sampled block, with and without delay", worst, 1e-12)
    @test check(Summing(10.0, false)) && check(Summing(3.3e4, true))
    @test feedthrough(Summing(10.0, true)) == [false] &&
          sample_time(Summing(3e4, false)) == 1 // 30000
end

@testset "several wires at once" begin
    three(positions) = PositionSwitch(; poles = 3, positions)
    function joined(f)
        c = Circuit()
        foreach(q -> place!(c, q, three(2)), ("one", "two"))
        f(c)
        place!(c, "end", OpenEnd())
        return sort(sort.([c.nets; [["ground"; c.ground]]]))
    end
    short = joined(c -> (join!(c, "one.abc1", "two.acb"); join!(c, "one.abc", "two.abc2");
        join!(c, "one.abc2", "two.a1"); ground!(c, "two.bc1")))
    long = joined() do c
        foreach(((p, q),) -> join!(c, p, q),
            ("one.a1" => "two.a", "one.b1" => "two.c",
                "one.c1" => "two.b", "one.a" => "two.a2", "one.b" => "two.b2", "one.c" => "two.c2"))
        join!(c, "one.a2", "one.b2", "one.c2", "two.a1")
        ground!(c, "two.b1", "two.c1")
    end
    @test short == long
    for (joint, words) in (("two.abd", "no terminal \"abd\""), ("two.aab", "no terminal"),
        ("two.bc", "One of them stands for 3 terminals, another for 2"))
        @test_throws words joined(c -> join!(c, "one.abc", joint))
    end
end

"A leg whose output has a text for the user."
struct TestSide <: ElectricalBlocks.TerminalBlock end
about(::Type{<:TestSide}) = TEXTS
ElectricalBlocks.terminals(::TestSide) = ["a", "b"]
ElectricalBlocks.parts(::TestSide) = [ElectricalBlocks.Circuits.resistor("", 1, 2, 5.0)]
function ElectricalBlocks.measures(::TestSide)
    return ["voltage" => (1, :v), "current" => (1, :i, "Current out of the terminal b")]
end

@testset "a text for a measured value" begin
    ElectricalBlocks.publish!(TestSide)
    c = place!(place!(Circuit(), "side", TestSide()), "supply", VoltageSource())
    join!(c, "side.a", "supply.p")
    ground!(c, "side.b", "supply.n")
    @test [p.help
           for p in outports(CircuitBlock(c; outputs = ("side.voltage", "side.current")))] ==
          ["Voltage of side, from the first node to the second",
        "side: Current out of the terminal b"]
    @test check(TestSide())
end

@testset "transforms" begin
    worst = 0.0
    for (a, b, c, angle) in ((1.0, -2.0, 0.5, 0.3), (0.0, 7.0, -7.0, -40.0), (
        3.0, 3.0, 3.0, 2.0))
        alpha, beta, zero_ = clarke(a, b, c)
        d, q = park(alpha, beta, angle)
        worst = max(worst, maximum(abs, unclarke(unpark(d, q, angle)..., zero_) .-
                                        (a, b, c)))
        i = (2.0, 1.0, -4.0)
        id, iq = park(clarke(i...)[1:2]..., angle)
        worst = max(worst, abs(1.5(d * id + q * iq) + 3zero_ * clarke(i...)[3] -
                               sum((a, b, c) .* i)))
        @test -pi <= wrap(angle) < pi &&
              isapprox(sincos(wrap(angle))[1], sin(angle); atol = 1e-13)
    end
    record("BA04", "transforms back to the start, and power in both forms", worst, 1e-13)
    # a balanced set in this order of phases turns forward, and its vector has the same length
    abc(t) = (cos(t), cos(t - 2pi / 3), cos(t + 2pi / 3))
    @test all(isapprox.(park(clarke(abc(0.7)...)[1:2]..., 0.7), (1, 0); atol = 1e-14))
end

# Blocks with one mistake each. The check has to find it and say what it is.
abstract type Wrong <: SignalBlock end
about(::Type{<:Wrong}) = TEXTS
inports(::Wrong) = [Port("in")]
outports(::Wrong) = [Port("out")]
outputs!(y, ::Wrong, x, z, u, t) = (y[1][] = u[1][]; nothing)
struct ReadsTooEarly <: Wrong end
feedthrough(::ReadsTooEarly) = [false]
struct DependsAfterAll <: Wrong end
dependence(::DependsAfterAll) = [false;;]
struct TripsOverNothing <: Wrong end
initial_continuous(::TripsOverNothing) = [1.0]
outputs!(y, ::TripsOverNothing, x, z, u, t) = (y[1][] = Int(round(x[1])); nothing)
struct ForgetsAnOutput <: Wrong end
outputs!(y, ::ForgetsAnOutput, x, z, u, t) = nothing
struct Divides <: Wrong end
outputs!(y, ::Divides, x, z, u, t) = (y[1][] = 1 / u[1][]; nothing)
struct ChangesItsInput <: Wrong end
outputs!(y, ::ChangesItsInput, x, z, u, t) = (y[1][] = u[1][]; u[1][] += 1; nothing)
struct Allocates <: Wrong end
const KEEP = Ref{Vector{Float64}}()
outputs!(y, ::Allocates, x, z, u, t) = (KEEP[] = [u[1][]]; y[1][] = KEEP[][1]; nothing)
struct CountsTwice <: Wrong end
initial_continuous(::CountsTwice) = [0.0]
condition_count(::CountsTwice) = 1
event!(x, ::CountsTwice, k, on, z, u, t) = (x[1] += 1; nothing)
# On or off like its input, by an event.
abstract type Follows <: Wrong end
feedthrough(::Follows) = [false]
initial_continuous(::Follows) = [0.0]
condition_count(::Follows) = 1
outputs!(y, ::Follows, x, z, u, t) = (y[1][] = x[1]; nothing)
follow(x, u) = (u[1][] > 0.5) != (x[1] > 0.5)
event!(x, ::Follows, k, on, z, u, t) = (x[1] = u[1][] > 0.5; nothing)
"An input that is on at the start is never noticed."
struct MissesTheStart <: Follows end
conditions!(on, ::MissesTheStart, x, z, u, t) = (on[1] = follow(x, u); nothing)
"Something can be due before and after another block has changed the input at the same instant."
struct Freezes <: Follows end
initial_discrete(::Freezes) = [0.0]
start!(x, z, ::Freezes, u, t) = (z[1] = t; nothing)
conditions!(on, ::Freezes, x, z, u, t) = (on[1] = t > z[1] && follow(x, u); nothing)
"The same, right: with two conditions that take turns."
struct TakesTurns <: ElectricalBlocks.DueBlock end
about(::Type{TakesTurns}) = TEXTS
inports(::TakesTurns) = [Port("in")]
outports(::TakesTurns) = [Port("out")]
feedthrough(::TakesTurns) = [false]
initial_continuous(::TakesTurns) = [0.0, 1.0]
initial_discrete(::TakesTurns) = [0.0]
start!(x, z, ::TakesTurns, u, t) = (z[1] = t; nothing)
outputs!(y, ::TakesTurns, x, z, u, t) = (y[1][] = x[1]; nothing)
ElectricalBlocks.is_due(::TakesTurns, x, z, u, t) = t > z[1] && follow(x, u)
ElectricalBlocks.handle!(x, ::TakesTurns, z, u, t) = (x[1] = u[1][] > 0.5; nothing)
struct AnswersForNoInput <: Wrong end
feedthrough(::AnswersForNoInput) = Bool[]
struct WithoutHelp <: Wrong
    gain::Float64
end
settings(::Type{<:WithoutHelp}) = [Setting("gain", :number, 1.0)]
struct ForgetsASetting <: Wrong
    gain::Float64
    ForgetsASetting(gain) = new(2gain)
end
settings(::Type{<:ForgetsASetting}) = [Setting("gain", :number, 1.0; help = "Factor")]

@testset "the check finds mistakes" begin
    @test check(Scale(2.0)) && check(Coil(1e-3, 2.0)) && check(Sampled(1 // 10, 1.0, 1.0))
    @test check(TakesTurns())
    for (T, words) in ((ReadsTooEarly, "input \"in\" was read"),
        (DependsAfterAll, "\"out\" changes with the input \"in\""),
        (TripsOverNothing, "states that are no numbers end the run"),
        (ForgetsAnOutput, "the output \"out\" is NaN"),
        (Divides, "the output \"out\" is Inf"), (ChangesItsInput, "changes its arguments"),
        (Allocates, "allocates memory"), (CountsTwice, "do not come to rest"),
        (MissesTheStart, "what its inputs ask for at the start is never done"),
        (Freezes, "something stays due and no condition shows it"),
        (AnswersForNoInput, "answer for each of the 1 inputs"), (
        WithoutHelp, "\"gain\" has no help"),
        (ForgetsASetting, "cannot be built again"))
        @test_throws words check(T())
    end
end

"One setting of each kind."
struct AllKinds <: SignalBlock
    order::Int
    limited::Bool
    shape::String
    label::String
    channels::Vector{String}
    gains::Vector{Float64}
    map::Matrix{Float64}
end
about(::Type{<:AllKinds}) = TEXTS
function settings(::Type{<:AllKinds})
    [Setting("order", :whole, 2; help = "h", smallest = 1.0, largest = 9.0),
        Setting("limited", :flag, true; help = "h"),
        Setting("shape", :choice, "round"; help = "h", options = ["round", "flat"]),
        Setting("label", :text, ""; help = "h"), Setting("channels", :names, ["a"]; help = "h"),
        Setting("gains", :numbers, [1.0, 2.0]; help = "h", smallest = 0.0),
        Setting("map", :table, [1.0 2.0; 3.0 4.0]; help = "h")]
end

@testset "settings of every kind" begin
    @test check(AllKinds())
    @test AllKinds(order = 3.0, gains = [1, 2]).gains == [1.0, 2.0] &&
          AllKinds(order = 3.0).order === 3
    @test size(AllKinds(map = zeros(0, 0)).map) == (0, 2)       # no rows, but still two columns
    for (given, words) in ((:order => 2.5, "a whole number from 1.0 up to 9.0"), (
        :order => 10, "up to 9.0"),
        (:limited => 1, "true or false"), (:shape => "square", "one of round, flat"),
        (:gains => [1.0, -1.0], "a list of numbers from 0.0"), (
        :map => [1.0], "a table of numbers"),
        (:gain => 1, "has no setting \"gain\". It has order, limited"))
        @test_throws words AllKinds(; (given,)...)
    end
end

include("terminals.jl")
include("slopes.jl")
