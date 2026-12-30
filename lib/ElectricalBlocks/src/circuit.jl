# A circuit put together by names, and the network that is calculated.

"""
    Circuit()

An empty circuit. [`add!`](@ref) puts blocks with terminals into it, [`join!`](@ref) and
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

"Letters, digits and signs, but nothing that separates words in a circuit file."
validname(n) = !isempty(n) && !any(q -> isspace(q) || iscntrl(q) || q in ".=#\"\\", n)

"""
    add!(circuit, name, block)

Put a block with terminals into the circuit. The name may hold letters, digits and signs, but no
space, dot, `=`, `#`, quote or backslash.
"""
function add!(c::Circuit, name::AbstractString, b::TerminalBlock)
    validname(name) || fault("\"$name\" cannot be the name of a block in a circuit.",
        "Use letters, digits and signs, but no space, dot, equals sign, number sign, quote or backslash.")
    name in c.names && fault("The circuit already has a block called $name.")
    push!(c.names, name)
    push!(c.blocks, b)
    return c
end

function checkterminal(c, t)
    name, terminal = splitname(t)
    i = findfirst(==(name), c.names)
    i === nothing && fault("There is no block called \"$name\" in the circuit.",
        "It has " * (isempty(c.names) ? "none" : join(c.names, ", ")) * ".")
    terminal in terminals(c.blocks[i]) || fault("$name has no terminal \"$terminal\".",
        "It has " * join(terminals(c.blocks[i]), ", ") * ".")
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
"""
function join!(c::Circuit, ts::AbstractString...)
    length(ts) >= 2 || fault("A joint needs at least two terminals.")
    foreach(t -> checkterminal(c, t), ts)
    net = unique(String[ts...])
    touched = [any(in(net), old) for old in c.nets]
    for old in c.nets[touched]
        union!(net, old)
    end
    deleteat!(c.nets, touched)
    push!(c.nets, net)
    return c
end
"""
    ground!(circuit, terminals...)

Connect terminals to the reference, whose potential is zero.
"""
function ground!(c::Circuit, ts::AbstractString...)
    foreach(t -> checkterminal(c, t), ts)
    union!(c.ground, ts)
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

"""
The network of a circuit, and the inputs that its sources (first list) and gates (second list)
have in `inports` of the circuit.
"""
function network(c::Circuit)
    isempty(c.names) && fault("The circuit is empty.")
    node, n = nodes(c)
    list, sources, gates, offset = Part[], Int[], Int[], 0
    coupled, constant = Pair{Tuple{String, String}, Float64}[], Int[]
    for (name, b) in zip(c.names, c.blocks)
        ends, own = terminals(b), parts(b)
        place(k) = k <= length(ends) ? node["$name.$(ends[k])"] : n + k - length(ends)
        called(p) = isempty(p.name) ? name : "$name.$(p.name)"
        for p in own
            k = 0
            if p.kind in (:V, :I)
                push!(sources, offset + p.k)
                k = length(sources)
                p.k in steady(b) && push!(constant, k)
            elseif p.kind in (:S, :H)
                k = findfirst(==(offset + p.k), gates)      # several valves may share a gate
                k === nothing && (push!(gates, offset + p.k); k = length(gates))
            end
            two = p.kind === :T ? (place(p.c), place(p.d)) : (0, 0)
            push!(list,
                Part(called(p), p.kind, place(p.a), place(p.b), p.val; vf = p.vf, k,
                    c = two[1], d = two[2], x0 = p.x0))
        end
        for ((i, j), M) in couplings(b)
            push!(coupled, (called(own[i]), called(own[j])) => M)
        end
        n += max(0, maximum(p -> max(p.a, p.b, p.c, p.d), own; init = 0) - length(ends))
        offset += length(inports(b))
    end
    return Network(list; coupled, steady = constant), sources, gates
end

"The inputs of the whole circuit: those of its blocks, in the order in which these were added."
function inports(c::Circuit)
    return [Port("$name.$(p.name)", p.size, p.unit, p.help)
            for (name, b) in zip(c.names, c.blocks) for p in inports(b)]
end
"Everything that can be measured in a circuit."
function measures(c::Circuit)
    return ["$name.$m" for (name, b) in zip(c.names, c.blocks) for (m, _) in measures(b)]
end
