# The gate driver against intervals worked out by hand from a whole list of commands.

"""
The intervals in which a gate is on. First every change that lasts for less than `shortest` is
taken out of the list. Then each beginning is late by `on` and each end by `off`.
"""
function gate_intervals(changes, on, off, shortest)
    list = copy(changes)
    while (k = findfirst(<(shortest), diff(list))) !== nothing
        deleteat!(list, k:(k + 1))
    end
    isodd(length(list)) && push!(list, Inf)
    out = Vector{Float64}[]
    for k in 1:2:length(list)
        a, b = list[k] + on, list[k + 1] + off
        b <= a && continue
        !isempty(out) && a <= out[end][2] ? (out[end][2] = b) : push!(out, [a, b])
    end
    return out
end
"Rises and falls of element k of a signal."
function switchings(s, name, k)
    v = s[name] isa Vector ? s[name] : s[name][k, :]
    # what is on from the beginning is no edge
    ks = [q for q in 2:length(v) if (v[q] > 0.5) != (v[q - 1] > 0.5) && s.t[q] > 1e-12]
    return [s.t[q] for q in ks if v[q] > 0.5], [s.t[q] for q in ks if v[q] < 0.5]
end
"The largest distance of the edges from the ends of the intervals, within the run."
function edge_error(s, name, k, wanted, stop)
    return maximum(zip(switchings(s, name, k), (
        first.(wanted), last.(wanted)))) do (found, list)
        list = filter(t -> 0 < t < stop, list)
        length(list) == length(found) ? maximum(abs, found - list; init = 0.0) : Inf
    end
end

@testset "edges of the gate driver" begin
    # Pulses and gaps from 0.05 to 3 µs without a pattern
    lengths = [1e-6 * (0.05 + 2.95 * mod(k * (sqrt(5) - 1) / 2, 1)^2) for k in 1:120]
    changes = cumsum(lengths)
    stop = changes[end] + 5e-6
    command(t) = Float64(isodd(searchsortedlast(changes, t)))
    worst = 0.0
    for (on, off_, dead, shortest) in ((0.0, 0.0, 0.0, 0.0), (0.0, 0.0, 0.4e-6, 0.0),
            (0.7e-6, 0.3e-6, 0.0, 0.0), (0.3e-6, 0.8e-6, 0.0, 0.25e-6),
            (0.5e-6, 0.5e-6, 0.4e-6, 0.5e-6), (0.6e-6, 0.9e-6, 0.2e-6, 0.4e-6)),
        edges in (false, true), drives in ("valve", "leg")
        b = GateDriver(; drives, turn_on_delay = on, turn_off_delay = off_,
            dead_time = drives == "valve" ? 0.0 : dead, shortest_pulse = shortest)
        s = simulate(["d" => b], [], stop; edges, stops = changes,
            inputs = ["d.command" => command])
        if drives == "valve"
            worst = max(worst, edge_error(
                s, "d.gate", 1, gate_intervals(changes, on, off_, shortest), stop))
            continue
        end
        late = max(on, off_ + dead)         # and the lower valve, on before the first command
        upper = gate_intervals(changes, late, off_, shortest)
        lower = gate_intervals([-1.0; changes], late, off_, shortest)
        worst = max(worst, edge_error(s, "d.gates", 1, upper, stop),
            edge_error(s, "d.gates", 2, lower, stop))
        g = s["d.gates"]
        @test !any(g[1, :] .+ g[2, :] .> 1.5)
    end
    record("PE21", "edges of the gate driver, s", worst, 1e-12)
    # from the start with the command on
    s = simulate(["d" => GateDriver()], [], 1e-6; inputs = ["d.command" => t -> 1.0])
    @test last(s, "d.gates") == [1.0, 0.0] &&
          s["d.gates"][:, findlast(<(1e-12), s.t)] == [1.0, 0.0]
    e = try
        simulate(
            ["d" => GateDriver(turn_on_delay = 1e-3, turn_off_delay = 1e-3)], [], 1e-3;
            stops = changes, inputs = ["d.command" => command])
    catch e
        e
    end
    @test e isa Refusal && occursin("shortest_pulse", e.hint)
end
