# Several changes at one and the same instant. A simulator only calls `event!` when a condition
# has changed since it last looked. A block that has handled one change must not miss the next.

"Changes its output `times` times at the instant t0, one change after the other, and once at t1."
struct Stutter <: SignalBlock
    high::Float64
    times::Int
    t0::Float64
    t1::Float64
end
about(::Type{Stutter}) = TEXTS
outports(::Stutter) = [Port("value")]
EB.initial_continuous(::Stutter) = [0.0]
function outputs!(y, b::Stutter, x, z, u, t)
    (y[1][] = isodd(round(Int, x[1])) ? b.high : 0.0; nothing)
end
EB.condition_count(b::Stutter) = b.times + 1
function EB.conditions!(on, b::Stutter, x, z, u, t)
    for k in eachindex(on)
        on[k] = round(Int, x[1]) == k - 1 && t >= (k > b.times ? b.t1 : b.t0)
    end
    return nothing
end
function EB.event!(x, b::Stutter, k, on, z, u, t)
    on && round(Int, x[1]) == k - 1 && (x[1] = k)
    return nothing
end

@testset "several changes at the same instant" begin
    t0, t1, stop = 1e-3, 3e-3, 5e-3
    missed = 0
    for times in 1:4
        # what counts is the value after the last change at t0, and then the change at t1
        ends = isodd(times) ? [(t0, true), (t1, false)] : [(t1, true)]
        for (on, off_) in ((0.0, 0.0), (2e-4, 1e-4), (1e-4, 2e-4)),
            drives in ("valve", "leg")

            b = GateDriver(; drives, turn_on_delay = on, turn_off_delay = off_, dead_time = 0.0)
            s = simulate(["s" => Stutter(1.0, times, t0, t1), "d" => b],
                ["s.value" => "d.command"], stop)
            port = drives == "leg" ? "d.gates" : "d.gate"
            late(up) = drives == "leg" && up ? max(on, off_) : up ? on : off_
            rises, falls = switchings(s, port, 1)
            wanted = [t + late(up) for (t, up) in ends]
            found = isodd(times) ? [rises[1:min(end, 1)]; falls[1:min(end, 1)]] :
                    rises[max(1, end):end]
            right = length(found) == length(wanted) && maximum(abs, found - wanted) < 1e-12
            # with a delay, what lasts no time does not reach the gate
            on > 0 && (right &= length(rises) == 1)
            missed += !right
        end
        b = inside(RelaySwitch(operate_time = 4e-4, release_time = 3e-4, travel_time = 1e-4))
        s = simulate(["s" => Stutter(0.1, times, t0, t1), "r" => b],
            ["s.value" => "r.current"], stop)
        rises, falls = switchings(s, "r.gates", 1)
        missed += isodd(times) ?
                  !(rises ≈ [t0 + 4e-4] && falls ≈ [t1 + 2e-4]) :
                  !(rises ≈ [t1 + 4e-4] && isempty(falls))
    end
    record("PE43", "gate driver and relay that miss a change, of 28", missed, 0)
end
