# A small simulator for tests. It knows nothing of a block but the functions in
# src/interface.jl, and it works as real ones do: steps as long as the tolerance allows,
# conditions looked at only at the end of a step, the moment of a change found by halving, one
# call of `event!` for each condition that changed, repeated until nothing changes.

using ElectricalBlocks
const EB = ElectricalBlocks

struct Unit
    name::String
    block::Any
    y::Tuple
    u::Tuple
    x::UnitRange{Int}
    on::UnitRange{Int}
    z::Vector{Float64}
    period::Union{Nothing, Rational{Int}}
    energy::Int           # number of an extra state for the balance, 0 without one
end
mutable struct Host
    const units::Vector{Unit}
    const calls::Vector{Unit}                 # in the order of calculation, some more than once
    const given::Vector{Pair{Any, Any}}       # array of an input => its function of time
    const states::Int
    const was::Vector{Bool}
    last::Float64                             # just before a jump, blocks see an earlier time
end

"""
What a run gives: the times `t`, and `r["a.out"]`, a vector of values or, for a port with
several, a matrix with one column for each time. `last(r, "a.out")` is the value at the end.
`energy["a"]` is the error of the balance of block a, relative to the energy that passed.
"""
struct Result
    t::Vector{Float64}
    signals::Dict{String, Vector{Any}}
    x::Dict{String, Vector{Float64}}
    energy::Dict{String, Float64}
    events::Int
    steps::Int
end
function Base.getindex(r::Result, name)
    r.signals[name][1] isa Real ? Float64[v for v in r.signals[name]] :
    reduce(hcat, r.signals[name])
end
Base.last(r::Result, name) = r.signals[name][end]

function assemble(blocks, wires, inputs)
    arrays = Dict(name => Tuple(zeros(p.size) for p in EB.outports(b))
    for (name, b) in blocks)
    function output(s)
        name, port = split(s, ".")
        b = Dict(blocks)[name]
        i = findfirst(p -> p.name == port, EB.outports(b))
        i === nothing && error("$name has no output \"$port\"")
        return arrays[name][i]
    end
    from, given = Dict(last(w) => first(w) for w in wires), Pair{Any, Any}[]
    functions = Dict(first(q) => last(q) for q in inputs)
    units = Unit[]
    nx = non = 0
    for (name, b) in blocks
        u = map(EB.inports(b)) do p
            key = "$name.$(p.name)"
            if haskey(from, key)
                a = output(from[key])
                size(a) == p.size || error("$(from[key]) and $key differ in size")
                return a
            end
            haskey(functions, key) || error("nothing is connected to $key")
            a = zeros(p.size)
            push!(given, a => functions[key])
            return a
        end
        x, n = EB.initial_continuous(b), EB.condition_count(b)
        z = copy(EB.initial_discrete(b))
        handles = EB.balance(b, x, z, Tuple(ones(size(v)) for v in u), 0.0) !== nothing
        push!(units,
            Unit(name, b, arrays[name], Tuple(u), (nx + 1):(nx + length(x)),
                (non + 1):(non + n), z, EB.sample_time(b), handles ? nx + length(x) + 1 : 0))
        nx += length(x) + (handles ? 2 : 0)
        non += n
    end
    return Host(units, ordered(units, from), given, nx, fill(false, non), Inf)
end
"""
The order in which the blocks are asked for their outputs. A block is asked a second time if one of
its outputs is needed before all of its inputs are known, see `dependence`.
"""
function ordered(units, from)
    calls, known, left = Unit[], Set{String}(), copy(units)
    tables = Dict(q.name => EB.dependence(q.block) for q in units)
    outputs(q) = ["$(q.name).$(p.name)" for p in EB.outports(q.block)]
    function found(q)            # the outputs for which every input is known
        sources = [get(from, "$(q.name).$(p.name)", nothing) for p in EB.inports(q.block)]
        waits = [s !== nothing && !(s in known) for s in sources]
        return [s
                for (k, s) in enumerate(outputs(q)) if !any(tables[q.name][k, :] .& waits)]
    end
    while !isempty(left)
        whole = filter(q -> length(found(q)) == length(q.y), left)
        if isempty(whole)
            k = findfirst(q -> !issubset(found(q), known), left)
            k === nothing && error("some blocks depend on each other at once: " *
                  join((q.name for q in left), ", "))
            push!(calls, left[k])
            union!(known, found(left[k]))
        else
            append!(calls, whole)
            foreach(q -> union!(known, outputs(q)), whole)
            filter!(q -> !(q in whole), left)
        end
    end
    return calls
end

due(q, tick) = q.period === nothing || tick !== nothing && isinteger(tick / q.period)
function evaluate!(h, x, t, tick = nothing)
    s = min(t, h.last)
    for (a, f) in h.given
        a .= f(s)
    end
    for q in h.calls
        due(q, tick) && EB.outputs!(q.y, q.block, view(x, q.x), q.z, q.u, s)
    end
end
function rates(h, x, t)
    evaluate!(h, x, t)
    s, dx = min(t, h.last), zeros(h.states)
    for q in h.units
        isempty(q.x) || EB.derivatives!(view(dx, q.x), q.block, view(x, q.x), q.z, q.u, s)
        q.energy == 0 && continue
        e = EB.balance(q.block, view(x, q.x), q.z, q.u, s)
        dx[q.energy] = e.supplied - e.lost
        dx[q.energy + 1] = abs(e.supplied) + abs(e.lost)
    end
    return dx
end
function conditions(h, x, t, tick = nothing)
    evaluate!(h, x, t, tick)
    on = fill(false, length(h.was))
    for q in h.units
        isempty(q.on) ||
            EB.conditions!(view(on, q.on), q.block, view(x, q.x), q.z, q.u, min(t, h.last))
    end
    return on
end
function settle!(h, x, t, tick = nothing)
    for _ in 1:10
        on, before = conditions(h, x, t, tick), copy(x)
        for q in h.units, (k, i) in enumerate(q.on)

            on[i] == h.was[i] || EB.event!(view(x, q.x), q.block, k, on[i], q.z, q.u, t)
        end
        h.was .= on
        x == before && return
    end
    error("the events at t = $t do not come to rest")
end

# Dormand and Prince, order 5 with an error estimate of order 4
const STAGES = ((1 / 5,), (3 / 40, 9 / 40), (44 / 45, -56 / 15, 32 / 9),
    (19372 / 6561, -25360 / 2187, 64448 / 6561, -212 / 729),
    (9017 / 3168, -355 / 33, 46732 / 5247, 49 / 176, -5103 / 18656),
    (35 / 384, 0.0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84))
const TIMES = (1 / 5, 3 / 10, 4 / 5, 8 / 9, 1.0, 1.0)
const ERRORS = (71 / 57600, 0.0, -71 / 16695, 71 / 1920, -17253 / 339200, 22 / 525, -1 / 40)
function advance(h, x, t, d)
    isempty(x) && return x, x
    ks, next = [rates(h, x, t)], x
    for (row, c) in zip(STAGES, TIMES)
        next = x + d * sum(a * k for (a, k) in zip(row, ks))
        push!(ks, rates(h, next, t + c * d))
    end
    return next, d * sum(e * k for (e, k) in zip(ERRORS, ks))
end

"""
    simulate(blocks, wires, stop; inputs, stops, start, reltol, abstol, maxstep, edges)

    simulate(["pwm" => PulseWidthModulator(), "coil" => ...], ["pwm.gate" => "coil.voltage"],
        0.01; inputs = ["pwm.duty" => t -> 0.4])

`inputs` are functions of time for what no block delivers. Where one jumps, its time belongs
into `stops`; a step ends there. With `edges` the simulator uses [`next_edge`](@ref), without
it has to find every change by itself. A result has to be the same both ways.
"""
function simulate(
        @nospecialize(blocks), @nospecialize(wires), stop; inputs = [], stops = [],
        start = 0.0, reltol = 1e-9, abstol = 1e-12, maxstep = Inf, edges = false,
        most = 1_000_000)
    # Always the same types. Otherwise Julia would compile the whole simulator again for each
    # list of blocks and each input, which takes longer than the runs.
    return simulate(Pair{String, Any}[first(q) => last(q) for q in blocks],
        Pair{String, String}[first(q) => last(q) for q in wires],
        Pair{String, Any}[first(q) => last(q) for q in inputs], Float64(start),
        Float64(stop), Float64[stops...], Float64(reltol), Float64(abstol),
        Float64(maxstep), edges, most)
end
function simulate(
        blocks, wires, inputs, start, stop, stops, reltol, abstol, maxstep, edges, most)
    h = assemble(blocks, wires, inputs)
    x, t, events, steps = zeros(h.states), start, 0, 0
    maxstep = minimum(q -> EB.largest_step(q.block), h.units; init = maxstep)
    # A sample at the very start or end counts, although a division may miss it by rounding.
    ticks = sort!(unique!(Rational{Int}[n * q.period
                                        for q in h.units if q.period !== nothing
                                        for n in ceil(Int, start / q.period - 1e-9):floor(
        Int, stop / q.period + 1e-9)]))
    tickat = Dict(clamp(Float64(q), start, stop) => q for q in ticks)
    moments = filter(>(start), sort!(unique!([collect(keys(tickat)); stops; stop])))
    filter!(<=(stop), moments)
    times, signals = Float64[],
    Dict("$(q.name).$(p.name)" => Any[] for q in h.units for p in EB.outports(q.block))
    function record!(x, t, tick = nothing)
        evaluate!(h, x, t, tick)
        push!(times, t)
        for q in h.units, (p, y) in zip(EB.outports(q.block), q.y)

            push!(signals["$(q.name).$(p.name)"], p.size == () ? y[] : copy(y))
        end
    end
    function sample!(x, t, tick)
        tick === nothing && return
        sampled = filter(q -> q.period !== nothing && due(q, tick), h.units)
        next = map(
            q -> (
                z = similar(q.z); EB.update!(z, q.block, view(x, q.x), q.z, q.u, t); z), sampled)
        foreach((q, z) -> copyto!(q.z, z), sampled, next)
    end
    for (a, f) in h.given
        a .= f(t)
    end
    for (k, q) in enumerate(h.calls)
        if findfirst(==(q), h.calls) == k
            x[q.x] = EB.initial_continuous(q.block)
            EB.start!(view(x, q.x), q.z, q.block, q.u, t)
        end
        due(q, get(tickat, t, nothing)) &&
            EB.outputs!(q.y, q.block, view(x, q.x), q.z, q.u, t)
    end
    stored() = Dict(q.name => EB.balance(q.block, view(x, q.x), q.z, q.u, t).stored
    for q in h.units if q.energy > 0)
    h.was .= conditions(h, x, t, get(tickat, t, nothing))
    atstart = stored()
    record!(x, t, get(tickat, t, nothing))
    sample!(x, t, get(tickat, t, nothing))
    d = min(maxstep, 1e-6 * (stop - start))
    for m in moments
        h.last = prevfloat(m)
        while t < m
            (steps += 1) > most && error("more than $most steps at t = $t")
            limit = edge = m
            if edges
                evaluate!(h, x, t)
                for q in h.units
                    e = EB.next_edge(q.block, view(x, q.x), q.z, q.u, t)
                    t < e < limit && (limit = edge = e)
                end
            end
            d = min(d, maxstep)
            whole = t + 1.000001d >= limit
            t1 = whole ? limit : t + d
            x1, e = advance(h, x, t, t1 - t)
            err = maximum(k -> abs(e[k]) / (abstol + reltol * max(abs(x[k]), abs(x1[k]))),
                eachindex(x); init = 0.0)
            if !(err <= 1)
                d = (t1 - t) * (isfinite(err) ? max(0.2, 0.9err^-0.2) : 0.1)
                d > 4eps(t) || error("the step became too small at t = $t")
                continue
            end
            if conditions(h, x1, t1) == h.was
                x, t = x1, t1
                record!(x, t)
            else
                lo, hi = t, t1
                near = prevfloat(t1)
                if edges && t1 == edge && near > t &&
                   conditions(h, advance(h, x, t, near - t)[1], near) == h.was
                    lo = near            # nothing to look for: the change is the known edge
                end
                while true
                    mid = lo + (hi - lo) / 2
                    lo < mid < hi || break
                    conditions(h, advance(h, x, t, mid - t)[1], mid) == h.was ? (lo = mid) :
                    (hi = mid)
                end
                lo > t && record!(advance(h, x, t, lo - t)[1], lo)
                x, t = copy(advance(h, x, t, hi - t)[1]), hi
                settle!(h, x, t)
                record!(x, t)
                events += 1
            end
            d = max(d, t1 - t) * min(5.0, 0.9 * max(err, 1e-10)^-0.2)
        end
        h.last = Inf
        settle!(h, x, m, get(tickat, m, nothing))
        record!(x, m, get(tickat, m, nothing))
        sample!(x, m, get(tickat, m, nothing))
    end
    now = stored()
    energy = Dict(q.name =>
                      abs(now[q.name] - atstart[q.name] - x[q.energy]) /
                      max(x[q.energy + 1], abs(now[q.name]), floatmin())
    for q in h.units if q.energy > 0)
    return Result(
        times, signals, Dict(q.name => x[q.x] for q in h.units), energy, events, steps)
end
