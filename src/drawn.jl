# Circuits that are drawn: the parts that hang together by wires become one block of the electrical library. What
# happens inside is the business of the package. This file collects the parts, gives each a name, hands over the joints
# and says which signal of the canvas belongs to which input and output of the whole.
#
# The older circuit elements, such as `electrical.resistor`, can stand in the same circuit. An island that has only
# those is still calculated by the linear solver in flatten.jl.

"An older circuit element as a block for the package."
struct DrawnElement <: EB.TerminalBlock
    kind::Symbol
    value::Float64
    start::Float64
end
function DrawnElement(i::Inst)
    kind = i.def.traits[:element]
    name = get(Dict(:resistor => :R, :capacitor => :C, :inductor => :L), kind, nothing)
    return DrawnElement(kind, name === nothing ? 0.0 : i.prm[name], get(i.prm, :x0, 0.0))
end
EB.terminals(::DrawnElement) = ["p", "n"]
function EB.inports(b::DrawnElement)
    b.kind === :vsource && return [EB.Port("u"; unit = "V")]
    b.kind === :isource && return [EB.Port("u"; unit = "A"), EB.Port("zero")]
    return b.kind in (:voltmeter, :ammeter) ? [EB.Port("zero")] : EB.Port[]
end
# Nothing is wired to an input "zero": it is always zero. A current source of zero ampere looks at a voltage, and a
# voltage source of zero volt at a current.
function EB.steady(b::DrawnElement)
    b.kind === :isource ? [2] : b.kind in (:voltmeter, :ammeter) ? [1] : Int[]
end
function EB.parts(b::DrawnElement)
    C = EB.Circuits
    b.kind === :resistor && return [C.resistor("", 1, 2, b.value)]
    b.kind === :capacitor && return [C.capacitor("", 1, 2, b.value; x0 = b.start)]
    b.kind === :inductor && return [C.inductor("", 1, 2, b.value; x0 = b.start)]
    b.kind in (:vsource, :ammeter) && return [C.source("", 1, 2; input = 1)]
    b.kind === :voltmeter && return [C.currentsource("", 1, 2; input = 1)]
    # the current comes out of the + pin, and voltage and current are counted as in every other element
    return [
        C.currentsource("drive", 2, 3; input = 1), C.source("current", 1, 3; input = 2),
        C.currentsource("voltage", 1, 2; input = 2)]
end
function EB.measures(b::DrawnElement)
    b.kind === :isource && return ["v" => (3, :v), "i" => (2, :i)]
    return ["v" => (1, :v), "i" => (1, :i)]
end
function EB.about(::Type{DrawnElement})
    EB.About("Element"; group = "Circuits", help = "An element.", source = "")
end

"The whole circuit, made by the compiler."
const DRAWN = BlockDef(
    type = "core.drawn_circuit", title = "Circuit", category = "Internal",
    library = prm -> prm[:block],
    ports = prm -> prm[:ports],
    runtime = prm -> Pair{Symbol, Vector{Float64}}[],
    nx = b -> length(EB.initial_continuous(b.prm[:block])),
    x0 = b -> EB.initial_continuous(b.prm[:block]),
    nd = b -> length(EB.initial_discrete(b.prm[:block])),
    d0 = b -> EB.initial_discrete(b.prm[:block]),
    maxstep = b -> EB.largest_step(b.prm[:block]),
    meters = b -> [Meter("supplied", :input, :($(unitsym(b)).flows[1])),
        Meter("losses", :loss, :($(unitsym(b)).flows[2])),
        Meter("passed through", :passed, :($(unitsym(b)).flows[4]))],
    stores = b -> Pair{String, Any}["stored" => :($(unitsym(b)).flows[3])])

"The names of its states: a voltage or a current of a part, then what the valves and the parts remember."
function drawnstates(b::Inst)
    q, shown = b.prm[:block], b.prm[:shown]
    own = [readable(p.name, shown) * (p.kind === :C ? " voltage" : " current")
           for p in q.network.parts if p.kind in (:C, :L)]
    return [own; ["$(b.name), memory $k" for k in 1:(b.nx - length(own))]]
end
"A text of the package with the names on the canvas in place of those that the package was given."
function readable(text, shown)
    return replace(text, r"[A-Za-z]\w*" => w -> get(shown, w, w))
end

"""
    drawcircuit!(flat, parts, grounds, nets, nodeof)

One island with at least one block of the electrical library. `nets` are lists of pins, `nodeof` the number of the net of
each pin.
"""
function drawcircuit!(flat::Flat, parts, grounds, nets, nodeof)
    refuse!(text, hint, insts; code = "circuit", port = "") = push!(flat.diags,
        Diagnostic(:error, code, text; block = insts[1].path, port,
            related = [i.path for i in insts[2:end]], hint))
    openpins!(flat, parts, nets, nodeof) && return nothing
    names, shown = Dict{String, String}(), Dict{String, String}()
    for i in parts
        q = replace(i.path, r"\W" => "_")
        q = occursin(r"^[A-Za-z]", q) ? q : "b" * q
        while haskey(shown, q)
            q *= "_"
        end
        names[i.path], shown[q] = q, i.name
    end
    c, spoken = EB.Circuit(), Dict(names[i.path] => i for i in parts)
    grounded = Set(nodeof[(g.path, :p)] for g in grounds)
    circuit = try
        for i in parts
            EB.place!(c, names[i.path], i.def.role === :part ? i.def.library(i.prm) :
                                        DrawnElement(i))
        end
        for (k, net) in enumerate(nets)
            ends = ["$(names[p]).$q" for (p, q) in net if haskey(names, p)]
            isempty(ends) && continue
            length(ends) > 1 && EB.join!(c, ends...)
            k in grounded && EB.ground!(c, ends...)
        end
        EB.CircuitBlock(c)
    catch e
        e isa EB.Refusal || rethrow()
        said = [spoken[w.match]
                for w in eachmatch(r"[A-Za-z]\w*", e.reason) if haskey(spoken, w.match)]
        refuse!(readable(e.reason, shown), readable(e.hint, shown), unique([said; parts]))
        return nothing
    end
    ins, outs = libraryports(circuit)
    inst = Inst("circuit#" * parts[1].path, "Circuit ($(parts[1].name))", DRAWN,
        Dict{Symbol, Any}(
            :block => circuit, :shown => shown, :members => [i.path for i in parts],
            :ports => (ins,
                [port(q.name; label = q.label, unit = normunit(q.unit),
                     width = q.width, probe = true, doc = q.doc)
                 for q in outs])))
    push!(flat.insts, inst)
    flat.byid[inst.path] = inst
    flat.names[inst.path] = inst.name
    # inputs of the whole follow the order of the parts, outputs too
    n = m = 0
    for (i, b) in zip(parts, c.blocks)
        for q in EB.outside(b)
            n += 1
            r = get(flat.driver, (i.path, Symbol(q.name)), nothing)
            r === nothing || (flat.driver[(inst.path, ins[n].name)] = r)
        end
        for q in filter(q -> q.kind === :signal, i.outs)
            m += 1
            flat.alias[(i.path, q.name)] = (inst.path, outs[m].name)
        end
    end
    m == length(outs) ||
        error("the parts of $(inst.name) show $m values and the circuit $(length(outs))")
    return nothing
end

"Report pins without a partner, three phases as one."
function openpins!(flat, parts, nets, nodeof)
    joints = Set(i.path for i in values(flat.byid) if i.def.role === :joint)
    lonely(p, q) = count(r -> !(r[1] in joints), nets[nodeof[(p, q)]]) == 1
    found = false
    for i in parts
        left = [q
                for q in (i.ins..., i.outs...)
                if q.kind in CIRCUIT_KINDS && q.kind !== :phases && lonely(i.path, q.name)]
        names = [q.name for q in left]
        for q in (i.ins..., i.outs...)
            q.kind === :phases && issubset(phasesof(q.name), names) || continue
            filter!(r -> !(r.name in phasesof(q.name)), left)
            pushfirst!(left, q)
        end
        for q in left
            found = true
            push!(flat.diags,
                Diagnostic(
                    :error, "open-pin", "$(i.name): pin \"$(q.label)\" is not connected.";
                    block = i.path, port = String(q.name),
                    hint = q.kind === :phases ?
                           "Connect it, or show the single phases and put an Open End on each." :
                           "Connect it, or put an Open End there if it is meant to stay open."))
        end
    end
    return found
end
