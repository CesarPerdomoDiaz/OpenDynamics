# Logic and timers against lists of what has to happen, worked out from the times alone.

"Times without a pattern at which a signal changes, at least `apart` from each other."
function moments(seed, n, stop, apart)
    list, t = Float64[], 0.0
    for k in 1:n
        t += apart + (stop / n - apart) * (1 + sin(1.3k * seed + seed^2)) * 0.9
        t < stop && push!(list, t)
    end
    return list
end
"A signal that is off at first and changes at these times."
flipping(times) = t -> Float64(isodd(searchsortedlast(times, t)))
rising(times) = times[1:2:end]
falling(times) = times[2:2:end]
"Every value away from the changes themselves."
function disagreements(r, name, wanted, changes)
    s = r[name]
    s = s isa Vector ? reshape(s, 1, :) : s
    return count(
        k -> all(q -> abs(q - r.t[k]) > 1e-12, changes) &&
             !(s[:, k] ≈ wanted(r.t[k])), eachindex(r.t))
end

@testset "counting and keeping" begin
    stop, wrong, compared = 1.0, 0, 0
    for seed in 1:3
        clock, reset, other = moments(seed, 40, stop, 1e-4),
        moments(seed + 10, 6, stop, 1e-3), moments(seed + 20, 25, stop, 1e-3)
        all_ = sort([clock; reset; other])
        held_down(t) = flipping(reset)(t) > 0.5
        value(t) = 10sin(20t) + t
        "What a machine has done that is told of every change in turn."
        function replay(t, state, onclock, onreset)
            for q in all_
                q <= t || break
                q in rising(reset) ? (state = onreset(state)) :
                q in rising(clock) && !held_down(q) && (state = onclock(state, q))
            end
            return state
        end
        up(n) = n == 4 ? 0 : n + 1
        down(n) = max(n - 1, -3)
        blocks = ["up" => Counter(last_value = 4),
            "down" => Counter(first_value = 2, last_value = -3, at_the_end = "stay"),
            "shift" => ShiftRegister(places = 3, initial = -1.0), "hold" =>
                SampleAndHold(initial = 7.0),
            "track" => SampleAndHold(mode = "while on", initial = 7.0),
            "set" => SetResetFlipFlop(priority = "set"), "reset" =>
                SetResetFlipFlop(initial = true)]
        inputs = Any["up.pulses" => flipping(clock), "up.reset" => flipping(reset),
            "down.pulses" => flipping(clock), "down.reset" => flipping(reset),
            "shift.clock" => flipping(clock), "shift.reset" => flipping(reset), "shift.value" => value,
            "hold.trigger" => flipping(clock), "hold.signal" => value,
            "track.trigger" => flipping(clock), "track.signal" => value]
        for name in ("set", "reset")
            append!(inputs, [
                "$name.set" => flipping(other), "$name.reset" => flipping(reset)])
        end
        r = simulate(blocks, [], stop; inputs, stops = all_, maxstep = 2e-3)
        compared += count(t -> all(q -> abs(q - t) > 1e-12, all_), r.t)
        wrong += disagreements(r, "up.value", t -> [replay(t, 0, (n, q) -> up(n), n -> 0)], all_)
        wrong += disagreements(
            r, "up.last", t -> [replay(t, 0, (n, q) -> up(n), n -> 0) ==
                                4], all_)
        wrong += disagreements(r, "down.value", t -> [replay(t, 2, (n, q) -> down(n), n -> 2)], all_)
        wrong += disagreements(r, "shift.values",
            t -> replay(t, [-1.0, -1, -1], (v, q) -> [value(q); v[1:2]], v -> [
                -1.0, -1, -1]), all_)
        wrong += disagreements(r, "hold.held",
            t -> (k = searchsortedlast(rising(clock), t);
                [k == 0 ? 7.0 : value(clock[2k - 1])]), all_)
        wrong += disagreements(r, "track.held",
            t -> (k = searchsortedlast(clock, t);
                [k == 0 ? 7.0 : isodd(k) ? value(t) : value(clock[k])]), all_)
        for (name, first_, wins) in (("set", 0.0, 1.0), ("reset", 1.0, 0.0))
            function memory_(t)
                state = first_
                for q in all_
                    q <= t || break
                    s, c = flipping(other)(q), flipping(reset)(q)
                    state = s + c == 2 ? wins : s + c == 0 ? state : s
                end
                return [state]
            end
            wrong += disagreements(r, "$name.on", memory_, all_)
        end
    end
    record("SC33", "counters, registers, latches, holds: wrong values", wrong, 0)
    @test compared > 1000                    # moments between the changes
end

"The pulses of a timer that starts at these times, as intervals."
function timed(starts, length_, prolong)
    list = Vector{Float64}[]
    for t in starts
        isempty(list) || t >= list[end][2] ? push!(list, [t, t + length_]) :
        prolong && (list[end][2] = t + length_)
    end
    return list
end
"When a signal has been on, and off, for long enough."
function patient(times, stop, on, off)
    rises, falls, state = Float64[], Float64[], false
    for (k, t) in enumerate(times)
        until, now = k < length(times) ? times[k + 1] : Inf, isodd(k)
        now == state && continue
        due = t + (now ? on : off)
        due < until || continue
        push!(now ? rises : falls, due)
        state = now
    end
    return filter(<(stop), rises), filter(<(stop), falls)
end

@testset "timers" begin
    stop = 1.0
    cases = [(seed, edges) for seed in 1:4, edges in (false, true)]
    worst = worst_of(cases) do seed, edges
        times = moments(seed, 60, stop, 1e-5)
        starts = Dict("going on" => rising(times), "going off" => falling(times), "both" =>
            times)
        timers = [("$(first(edge, 7))$prolong$(length(edge))", edge, prolong)
                  for edge in keys(starts) for prolong in (false, true)]
        delays = [("d$k", d...)
                  for (k, d) in enumerate(((0.01, 0.004), (0.0, 0.02), (0.015, 0.0)))]
        name(q) = replace(q, " " => "_")
        blocks = Any[name(n) => Monostable(; duration = 0.017, edge, prolong)
                     for (n, edge, prolong) in timers]
        append!(blocks, [n => OnOffDelay(on_delay = a, off_delay = b)
                         for (n, a, b) in delays])
        inputs = Any["$(name(q[1])).trigger" => flipping(times) for q in timers]
        append!(inputs, ["$(q[1]).signal" => flipping(times) for q in delays])
        r = simulate(blocks, [], stop; inputs, stops = times, edges)
        error_ = 0.0
        for (n, edge, prolong) in timers
            pulses, found = timed(starts[edge], 0.017, prolong),
            edges_of(r, "$(name(n)).pulse")[1]
            error_ = max(error_, distance(found.rises, first.(pulses)),
                distance(found.falls, filter(<(stop), last.(pulses))))
        end
        for (n, on, off) in delays
            (rises, falls), found = patient(times, stop, on, off), edges_of(r, "$n.late")[1]
            error_ = max(error_, distance(found.rises, rises), distance(found.falls, falls))
        end
        return error_
    end
    record("SC34", "pulses of fixed length and delays: largest error of an edge in s", worst, 1e-12)
end

@testset "logic at work with pulses" begin
    # 200 pulses of a thousandth of a period. None may be lost, however long the steps are.
    r = simulate(
        ["pwm" => PulseWidthModulator(frequency = 1e3),
            "count" => Counter(last_value = 1000),
            "long" => Monostable(duration = 0.4e-3), "change" =>
                ChangeDetector(sampling_frequency = 4e3)],
        [
            "pwm.gate" => "count.pulses", "pwm.gate" => "long.trigger", "long.pulse" => "change.signal"], 0.2;
        inputs = ["pwm.duty" => t -> 1e-3, "count.reset" => t -> 0.0], edges = true)
    record(
        "SC35", "short pulses that a counter has lost, of 200", abs(last(r, "count.value") -
                                                                    200), 0)
    # Each long pulse, from 0.4995 to 0.8995 of a period, covers two of four samples.
    seen_ = count(k -> r["change.changed"][k] == 1 && r["change.changed"][k - 1] == 0, 2:length(r.t))
    record(
        "SC35", "  changes that a sampled detector has not seen, of 400", abs(seen_ -
                                                                              400), 0)
    down = ChangeDetector(direction = "down", threshold = 0.5)
    z, list = zeros(2), Float64[]
    for v in (3.0, 3.0, 2.6, 2.0, 5.0, 4.0)
        states, out = ElectricalBlocks.sample(down, z, (fill(v),))
        z .= states
        push!(list, out[1])
    end
    @test list == [0, 0, 0, 1, 0, 1]
    # What is on at the start is no edge, but it counts for a latch and for the delay.
    one_(t) = 1.0
    r = simulate(
        ["c" => Counter(), "f" => SetResetFlipFlop(),
            "m" => Monostable(), "d" => OnOffDelay(on_delay = 0.01)], [], 0.02;
        inputs = ["c.pulses" => one_, "c.reset" => t -> 0.0, "f.set" => one_,
            "f.reset" => t -> 0.0, "m.trigger" => one_, "d.signal" => one_])
    @test last(r, "c.value") == 0 && last(r, "f.on") == 1 && all(==(0), r["m.pulse"]) &&
          abs(edges_of(r, "d.late")[1].rises[1] - 0.01) < 1e-12
end
