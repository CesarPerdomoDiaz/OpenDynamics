# A circuit put together by names, and the network that is calculated.

"""
    Circuit()

An empty circuit. [`place!`](@ref) puts blocks with terminals into it, [`join!`](@ref) and
[`ground!`](@ref) connect them, and [`CircuitBlock`](@ref) makes one signal block of it.
"""
mutable struct Circuit
    names::Vector{String}
    blocks::Vector{TerminalBlock}
    nets::Vector{Vector{String}}      # terminals that are joined, "name.terminal"
    ground::Vector{String}            # terminals at the reference
end
Circuit() = Circuit(String[], TerminalBlock[], Vector{String}[], String[])
function Base.copy(c::Circuit)
    Circuit(copy(c.names), copy(c.blocks), copy.(c.nets), copy(c.ground))
end
function Base.show(io::IO, c::Circuit)
    print(io, "Circuit(", length(c.names), " blocks, ", length(c.nets), " joints)")
end

fault(text, hint = "") = throw(Refusal(:value, text, hint, Int[]))

"A letter, then letters, digits and _. Such names can become names of inputs and outputs."
validname(n) = occursin(r"^[A-Za-z]\w*$", n)

"""
    place!(circuit, name, block)

Put a block with terminals into the circuit. The name begins with a letter and may hold letters,
digits and `_`.
"""
function place!(c::Circuit, name::AbstractString, b::TerminalBlock)
    validname(name) ||
        fault("\"$name\" cannot be the name of a block in a circuit.",
            "Begin with a letter, then use letters, digits and _.")
    name in c.names && fault("The circuit already has a block called $name.")
    push!(c.names, name)
    push!(c.blocks, b)
    return c
end

"""
The terminals that a text names: one, or several with one letter each. "line.abc1" stands for
line.a1, line.b1 and line.c1, in this order.
"""
function named(c, t)
    name, terminal = splitname(t)
    i = findfirst(==(name), c.names)
    i === nothing && fault("There is no block called \"$name\" in the circuit.",
        "It has " * (isempty(c.names) ? "none" : join(c.names, ", ")) * ".")
    ends = terminals(c.blocks[i])
    terminal in ends && return [String(t)]
    m = match(r"^([A-Za-z]{2,})(\d*)$", terminal)
    if m !== nothing
        each = [q * m[2] for q in m[1]]
        allunique(each) && issubset(each, ends) && return ["$name.$q" for q in each]
    end
    fault("$name has no terminal \"$terminal\".", "It has " * join(ends, ", ") * ".")
end
"\"coil.a\" as (\"coil\", \"a\")"
function splitname(t)
    i = findlast('.', t)
    i === nothing && fault("\"$t\" should have the form name.terminal or name.quantity.")
    return t[1:prevind(t, i)], t[nextind(t, i):end]
end

"""
    join!(circuit, terminals...)

Join terminals with a wire, each written as `"name.terminal"`. Later joints extend earlier ones.

Several wires at once: `join!(c, "grid.abc", "line.abc1")` joins a to a1, b to b1 and c to c1.
With `"line.acb1"` two phases change places. A single terminal among them is joined to all, so
`join!(c, "load.abc", "earthing.p")` makes a star.
"""
function join!(c::Circuit, ts::AbstractString...)
    length(ts) >= 2 || fault("A joint needs at least two terminals.")
    lists = [named(c, t) for t in ts]
    n = maximum(length, lists)
    k = findfirst(q -> length(q) != n && length(q) != 1, lists)
    k === nothing || fault("$(join(ts, " and ")) cannot be joined.",
        "One of them stands for $n terminals, another for $(length(lists[k])).")
    foreach(k -> wire!(c, [length(q) == 1 ? q[1] : q[k] for q in lists]), 1:n)
    return c
end
function wire!(c, ts)
    net = unique(ts)
    touched = [any(in(net), old) for old in c.nets]
    for old in c.nets[touched]
        union!(net, old)
    end
    known = filter(t -> kindof(c, t) !== :any, net)
    k = findfirst(t -> kindof(c, t) !== kindof(c, known[1]), known)
    k === nothing || fault("$(known[1]) and $(known[k]) cannot be joined.",
        "The first is $(WORDS[kindof(c, known[1])]), the second is $(WORDS[kindof(c, known[k])]).")
    deleteat!(c.nets, touched)
    push!(c.nets, net)
    return nothing
end
const WORDS = Dict(:electric => "an electric terminal", :magnetic => "a magnetic one",
    :heat => "one for heat", :rotation => "a shaft", :translation => "one that moves in a line")
"What the terminal \"name.terminal\" carries."
function kindof(c, t)
    name, terminal = splitname(t)
    b = c.blocks[findfirst(==(name), c.names)]
    return kinds(b)[findfirst(==(terminal), terminals(b))]
end
"""
    ground!(circuit, terminals...)

Connect terminals to the reference, whose potential is zero. As in [`join!`](@ref), `"load.abc"`
stands for all three.
"""
function ground!(c::Circuit, ts::AbstractString...)
    lists = [named(c, t) for t in ts]
    foreach(q -> union!(c.ground, q), lists)
    return c
end

"The number of the node of every terminal, 0 for the reference."
function nodes(c::Circuit)
    node, n = Dict{String, Int}(), 0
    for t in c.ground
        node[t] = 0
    end
    for net in c.nets
        k = any(in(c.ground), net) ? 0 : (n += 1)
        for t in net
            node[t] = k
        end
    end
    for (name, b) in zip(c.names, c.blocks), t in terminals(b)

        haskey(node, "$name.$t") || throw(Refusal(:open,
            "The terminal $name.$t is not connected.",
            "Join it to another terminal, to the reference or to an OpenEnd.", Int[]))
    end
    return node, n
end

"The law of part `k` of a block, as the network calls it."
struct OfBlock{B <: TerminalBlock}
    block::B
    k::Int
end
(q::OfBlock)(v, s) = law(q.block, q.k, v, s)

"""
The network of a circuit, and where its sources and signals (first list) and gates (second list) find their
values: the number of the input of the circuit, and the place in the array of that input. The
number −1 stands for the outputs of all behaviours, one after the other. The last list says for
each block how many parts, inputs and outputs of behaviours come before its own.
"""
function network(c::Circuit)
    isempty(c.names) && fault("The circuit is empty.")
    node, n = nodes(c)
    list, sources, gates, ports = Part[], Tuple{Int, Int}[], Tuple{Int, Int}[], 0
    outs, before = 0, NTuple{3, Int}[]
    coupled, constant = Pair{Tuple{String, String}, Float64}[], Int[]
    for (name, b) in zip(c.names, c.blocks)
        ends, own, inside = terminals(b), parts(b), n
        function spot(k)
            k == 0 && return 0
            return k <= length(ends) ? node["$name.$(ends[k])"] : inside + k - length(ends)
        end
        called(p) = isempty(p.name) ? name : "$name.$(p.name)"
        # the values that the block needs, counted element by element
        push!(before, (length(list), ports, outs))
        w = behaviour(b)
        driven = w === nothing ? 0 : sum(p -> prod(p.size), outports(w); init = 0)
        values = [[(ports + i, e) for (i, p) in enumerate(outside(b))
                   for e in 1:prod(p.size)];
                  [(-1, outs + e) for e in 1:driven]]
        for p in own
            k = 0
            if p.kind in (:V, :I)
                push!(sources, values[p.k])
                k = length(sources)
                p.k in steady(b) && push!(constant, k)
            elseif p.kind in (:S, :H)
                k = findfirst(==(values[p.k]), gates)      # several valves may share a gate
                k === nothing && (push!(gates, values[p.k]); k = length(gates))
            end
            rule = p.law
            if rule !== nothing
                numbers = map(rule.signals) do n
                    push!(sources, values[n])
                    return length(sources)
                end
                rule = Circuits.Law(
                    OfBlock(b, length(list) - before[end][1] + 1), rule.over,
                    numbers, [(before[end][1] + j, quantity)
                              for (j, quantity) in rule.reads])
            end
            two = Circuits.twosided(p) ? (spot(p.c), spot(p.d)) : (0, 0)
            push!(list,
                Part(
                    called(p), p.kind, spot(p.a), spot(p.b), p.val, p.vf, k, two[1], two[2],
                    p.x0, rule))
        end
        for ((i, j), M) in couplings(b)
            push!(coupled, (called(own[i]), called(own[j])) => M)
        end
        n += max(0, maximum(p -> max(p.a, p.b, p.c, p.d), own; init = 0) - length(ends))
        ports += length(outside(b))
        outs += driven
    end
    return Network(list; coupled, steady = constant), sources, gates, before
end

"""
The inputs of the whole circuit: those of its blocks, in the order in which these were placed.
The input "gate" of the block "valve" is called "valve_gate".
"""
function inports(c::Circuit)
    return [Port("$(name)_$(p.name)", p.size, p.unit, p.help)
            for (name, b) in zip(c.names, c.blocks) for p in outside(b)]
end
"Everything that can be measured in a circuit, such as \"load.voltage\"."
function measures(c::Circuit)
    return ["$name.$m" for (name, b) in zip(c.names, c.blocks)
            for m in [first.(measures(b)); told(b)]]
end
"The names of the outputs of its behaviour."
told(b) = (w = behaviour(b); w === nothing ? String[] : [p.name for p in outports(w)])
