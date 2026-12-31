# A drawn circuit as text, so that nothing is locked into the drawing: as a circuit file of the electrical library, or as
# a Julia script that builds the same circuit with that package alone.

"One circuit of a diagram: its blocks from the package, their joints, and where its inputs come from."
struct Written
    title::String
    members::Vector{String}                  # blocks on the canvas
    circuit::EB.Circuit
    inputs::Vector{Tuple{String, String, String}}      # name, unit, and the signal wired to it
end

"""
What stands for a part in a file: a block of the package, the names that its terminals have there, and what else its
terminals need: a joint, or an open end.
"""
function inpackage(i::Inst)
    i.def.role === :part && i.def !== JOINED &&
        return i.def.library(i.prm),
        Dict(q => q for q in EB.terminals(i.def.library(i.prm))), ()
    kind = get(i.def.traits, :element, :shaft)
    start = get(i.prm, :x0, 0.0)
    kind === :resistor &&
        return EB.Resistor(i.prm[:R]), Dict("p" => "p", "n" => "n"), ()
    kind === :capacitor &&
        return EB.Capacitor(i.prm[:C], start), Dict("p" => "p", "n" => "n"), ()
    kind === :inductor &&
        return EB.Inductor(i.prm[:L], start), Dict("p" => "a", "n" => "b"), ()
    kind === :vsource && return EB.VoltageSource(false), Dict("p" => "p", "n" => "n"), ()
    # the older source drives its current out of the pin +, that of the package through itself from p to n
    kind === :isource && return EB.CurrentSource(false), Dict("p" => "n", "n" => "p"), ()
    kind === :ammeter &&
        return EB.PowerSensor(), Dict("p" => "a", "n" => "b"), ("b" => "n",)
    kind === :voltmeter &&
        return EB.PowerSensor(), Dict("p" => "a", "n" => "n"), ("b" => "",)
    fail("not-in-package",
        "$(i.name) is made of older shaft parts, which a circuit file cannot hold.";
        block = split(i.path, '#')[end],
        hint = "Use the blocks for shafts of the electrical library instead, or export the whole model as a Julia script.")
end

"All circuits of a model, in the order of their first blocks."
function drawncircuits(m::Model)
    flat = flatten(m)
    wrong = filter(d -> d.severity === :error, flat.diags)
    isempty(wrong) || throw(ModelError(wrong))
    return [written(flat, i) for i in flat.insts if startswith(i.path, "circuit#")]
end
function written(flat, inst)
    parts::Vector{Inst} = inst.def === DRAWN ? [flat.byid[p] for p in inst.prm[:members]] :
                          inst.prm[:parts]
    names, _ = circuitnames(parts)
    # joints as lists of (part, terminal), and which of them are at the reference
    joints = Dict{Any, Vector{Tuple{Int, String}}}()
    if inst.def === DRAWN
        c = inst.prm[:circuit]
        place = Dict(n => k for (k, n) in enumerate(c.names))
        for (k, net) in enumerate([c.nets; [[t] for t in c.ground if !any(in(t), c.nets)]])
            ends = [(place[a], String(b)) for (a, b) in split.(net, '.')]
            append!(get!(joints, any(in(c.ground), net) ? 0 : k, []), ends)
        end
    else
        for (k, (a, b)) in enumerate(inst.prm[:terminals])
            push!(get!(joints, a, []), (k, "p"))
            push!(get!(joints, b, []), (k, "n"))
        end
    end
    c, inputs = EB.Circuit(), Tuple{String, String, String}[]
    spot = Dict{Tuple{Int, String}, String}()
    for (k, i) in enumerate(parts)
        b, terminals, more = inpackage(i)
        n = names[i.path]
        EB.place!(c, n, b)
        for (old, new) in terminals
            spot[(k, old)] = "$n.$new"
        end
        for (q, other) in more
            isempty(other) || (EB.join!(c, "$n.$q", "$n.$other"); continue)
            EB.place!(c, "$(n)_end", EB.OpenEnd())
            EB.join!(c, "$n.$q", "$(n)_end.a")
        end
        for q in EB.outside(b)
            from = get(flat.driver, (i.path, Symbol(i.def.role === :part ? q.name : "u")), nothing)
            push!(inputs, (
                "$(n)_$(q.name)", q.unit, from === nothing ? "" : "$(from[1]).$(from[2])"))
        end
    end
    for (k, ends) in joints
        list = unique(spot[q] for q in ends)
        length(list) > 1 && EB.join!(c, list...)
        k == 0 && EB.ground!(c, list...)
    end
    return Written(inst.name, [i.path for i in parts], c, inputs)
end

"""
    exportcircuit(model; block = "", script = false) -> String

A drawn circuit as a circuit file of the electrical library, or with `script` as a Julia script that builds it with that
package alone. With several circuits, `block` says which one is meant: that with this block in it.
"""
function exportcircuit(m::Model; block = "", script = false)
    list = drawncircuits(m)
    isempty(list) && fail("no-circuit", "There is no circuit in this model.")
    if !isempty(block)
        filter!(w -> block in w.members, list)
        isempty(list) && fail("no-circuit", "\"$block\" is not a part of a circuit."; block)
    end
    length(list) == 1 ||
        fail("several-circuits", "The model has $(length(list)) separate circuits.";
            hint = "Select or name a block of the one you want: " *
                   join([w.members[1] for w in list], ", ") * ".")
    w = list[1]
    io = IOBuffer()
    println(
        io, "# ", oneline(m.name), ": ", oneline(w.title), ", drawn in OpenDynamics Studio")
    if !isempty(w.inputs)
        println(io, "# Its inputs, and what the drawing wires to them:")
        for (name, unit, from) in w.inputs
            println(io, "#   ", name, isempty(unit) ? "" : " [$unit]",
                isempty(from) ? "" : " from $from")
        end
    end
    script ? circuitscript(io, w.circuit) : print(io, EB.circuittext(w.circuit))
    return String(take!(io))
end
function circuitscript(io, c)
    println(io, "using ElectricalBlocks\n\nc = Circuit()")
    # the text of the package has everything in a fixed order
    for line in eachline(IOBuffer(EB.circuittext(c)))
        words = EB.wordsof(line)
        if length(words) > 1 && words[2] == "="
            b = c.blocks[findfirst(==(words[1]), c.names)]
            prm = join(("$k = $(repr(v))" for (k, v) in EB.setting_values(b)), ", ")
            println(io, "place!(c, ", repr(words[1]), ", ", nameof(typeof(b)),
                "(", isempty(prm) ? "" : "; ", prm, "))")
        elseif words[1] in ("join", "ground")
            println(io, words[1], "!(c, ", join(repr.(words[2:end]), ", "), ")")
        end
    end
    println(io, "\n# one block with inputs and outputs, for any simulator")
    println(io, "block = CircuitBlock(c)")
    println(io, "println(block)")
end
