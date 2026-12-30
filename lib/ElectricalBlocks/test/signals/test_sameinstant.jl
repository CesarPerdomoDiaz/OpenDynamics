# Events at the same instant. A block whose input changes again while its own event is being
# handled must not stay behind.

"A value that goes through a list at one instant, by one event after the other."
struct Stutter <: SignalBlock
    time::Float64
    values::Vector{Float64}
end
about(::Type{<:Stutter}) = TEXTS
outports(::Stutter) = [Port("out")]
initial_continuous(::Stutter) = [1.0]
outputs!(y, b::Stutter, x, z, u, t) = (y[1][] = b.values[round(Int, x[1])]; nothing)
condition_count(b::Stutter) = length(b.values) - 1
function conditions!(on, b::Stutter, x, z, u, t)
    foreach(k -> on[k] = t >= b.time && round(Int, x[1]) >= k, eachindex(on))
    return nothing
end
function event!(x, b::Stutter, k, on, z, u, t)
    on && round(Int, x[1]) == k && (x[1] = k + 1)
    return nothing
end

"Three signals of 0 or 1 that follow each other: one value, and its opposite."
struct Chain <: SignalBlock end
about(::Type{<:Chain}) = TEXTS
inports(::Chain) = [Port("plus"), Port("minus"), Port("more")]
outports(::Chain) = [Port("out"), Port("off")]
function outputs!(y, ::Chain, x, z, u, t)
    y[1][] = u[1][] - u[2][] + u[3][]
    y[2][] = 1 - y[1][]
    return nothing
end
"One signal as a list of one."
struct Alone <: SignalBlock end
about(::Type{<:Alone}) = TEXTS
inports(::Alone) = [Port("in")]
outports(::Alone) = [Port("out"; size = (1,))]
outputs!(y, ::Alone, x, z, u, t) = (y[1][1] = u[1][]; nothing)

@testset "several events at the same instant" begin
    # The input goes 0, 1, 0, 1 at t = 1 ms, and to 0 and 1 again later.
    at = 1e-3
    pulses = ["stutter" => Stutter(at, [0.0, 1.0, 0.0, 1.0]),
        "later" => Stutter(3at, [0.0, 1.0]), "last" => Stutter(4at, [0.0, 1.0])]
    blocks = [pulses; "in" => Chain(); "count" => Counter();
              "shift" => ShiftRegister(places = 5);
              "hold" => SampleAndHold(); "set" => SetResetFlipFlop();
              "pulse" => Monostable(duration = at / 2, prolong = true);
              "late" => OnOffDelay(on_delay = at / 4, off_delay = at / 4);
              "reset" => SetResetFlipFlop()]
    wires = ["stutter.out" => "in.plus", "later.out" => "in.minus", "last.out" => "in.more"]
    append!(wires,
        ["in.out" => q
         for q in ("count.pulses", "shift.clock", "hold.trigger", "set.set",
            "pulse.trigger", "late.signal", "reset.reset")])
    push!(wires, "in.off" => "set.reset", "in.off" => "reset.set")
    r = simulate(blocks, wires, 5at; maxstep = at / 7,
        inputs = ["count.reset" => t -> 0.0, "shift.reset" => t -> 0.0,
            "shift.value" => t -> 2.0, "hold.signal" => t -> 1 + t])
    value(name, t) = r[name][findfirst(>(t), r.t)]
    wrong = 0
    # after the first instant, between the later changes, and at the end
    for (t, n, on) in ((1.1at, 2, 1), (3.1at, 2, 0), (4.1at, 3, 1))
        wrong += value("count.value", t) != n
        wrong += value("set.on", t) != on
        wrong += value("reset.on", t) != 1 - on
    end
    wrong += count(==(2.0), last(r, "shift.values")) != 3
    wrong += abs(last(r, "hold.held") - 1 - 4at) > 1e-12
    wrong += distance(edges_of(r, "pulse.pulse")[1].falls, [1.5at, 4.5at]) > 1e-12
    wrong += distance(edges_of(r, "late.late")[1].rises, [1.25at, 4.25at]) > 1e-12
    record("SC47", "logic after three changes of its input at one instant: wrong answers", wrong, 0)
    # A modulator with natural sampling and thyristor pulses, whose inputs jump there and back
    f, worst = 200.0, 0.0
    for (values, rise, fall) in (([-0.5, 0.5, -0.5], 0.375, 0.625), (
        [-0.5, 0.5, -0.5, 0.5], 0.2, 0.875))
        b = BridgeModulator(phases = 1, frequency = f, sampling = "natural")
        r = simulate(["a" => Stutter(at, values), "list" => Alone(), "m" => b],
            ["a.out" => "list.in", "list.out" => "m.reference"], 4.9at)
        found = edges_of(r, "m.gates")[1]
        worst = max(worst, distance(found.rises, [rise / f]), distance(found.falls, [fall /
                                                                                     f]))
    end
    r = simulate(
        ["a" => Stutter(at, [2.0, 1.0, 0.0]), "p" => ThyristorPulses(double = false)],
        ["a.out" => "p.firing"], 0.05;
        inputs = ["p.angle" => t -> GRID * t])
    wanted = [(n - 1 / 6) / 50 for n in 1:2]            # phase a, fired at once from then on
    worst = max(worst, distance(filter(>(2at), edges_of(r, "p.gates")[1].rises), wanted))
    record("SC47", "  modulator and thyristor pulses likewise: largest error of an edge in s", worst, 1e-12)
end
