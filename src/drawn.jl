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

"Older shaft parts that turn together, in a circuit of the package: an inertia, their torque and a pin for each joint."
struct DrawnShaft <: EB.TerminalBlock
    inertia::Float64
    start::Float64
    speeds::Vector{Float64}        # of each pin, per speed of the first
end
EB.terminals(b::DrawnShaft) = ["s$k" for k in eachindex(b.speeds)]
EB.kinds(b::DrawnShaft) = fill(:rotation, length(b.speeds))
# Nothing is wired to the input "zero". A source without torque looks at the speed.
EB.inports(::DrawnShaft) = [EB.Port("torque"; unit = "N*m"), EB.Port("zero")]
EB.steady(::DrawnShaft) = [2]
function EB.parts(b::DrawnShaft)
    C = EB.Circuits
    list = [
        C.currentsource("speed", 1, 0; input = 2), C.currentsource("torque", 0, 1; input = 1)]
    b.inertia > 0 && push!(list, C.capacitor("", 1, 0, b.inertia; x0 = b.start))
    foreach(k -> push!(list, C.transformer("gear$k", 1, 0, k, 0, 1 / b.speeds[k])), 2:length(b.speeds))
    return list
end
EB.measures(::DrawnShaft) = ["speed" => (1, :speed)]
function EB.about(::Type{DrawnShaft})
    EB.About("Shaft"; group = "Motion", help = "A shaft.", source = "")
end

const JOINED = BlockDef(
    type = "core.joined_shaft", title = "Shaft", category = "Internal", role = :part,
    ports = prm -> (
        [[port(Symbol("s", k); kind = :rotation) for k in eachindex(prm[:speeds])];
         port(:torque; hidden = true, unit = "N·m")],
        [port(:speed; hidden = true, unit = "rad/s")]),
    library = prm -> DrawnShaft(prm[:J], prm[:w0], prm[:speeds]))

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
    # what the older parts of a shaft do is no supply from outside: they count their own work
    meters = b -> [
        Meter("supplied", :input,
            addall(Any[:($(unitsym(b)).flows[1]);
                       Any[:(-$(u(b, torque)) * $(y(b, speed)))
                           for (torque, speed) in b.prm[:turned]]])),
        Meter("losses", :loss, :($(unitsym(b)).flows[2])),
        Meter("passed through", :passed, :($(unitsym(b)).flows[4]))],
    stores = b -> Pair{String, Any}["stored" => :($(unitsym(b)).flows[3])])

"What capacitors and coils stand for, by the kind of the terminals."
const STATES = Dict(
    :electric => (" voltage", " current"), :rotation => (" speed", " torque"),
    :translation => (" speed", " force"), :heat => (" temperature", " heat flow"))
"The names of its states: a voltage or a current of a part, then what the valves and the parts remember."
function drawnstates(b::Inst)
    q, shown = b.prm[:block], b.prm[:shown]
    carries = b.prm[:carries]
    function what(p)
        across, along = get(STATES, get(carries, first(split(p.name, '.')), :any), (
            " across", " through"))
        return p.kind === :C ? across : along
    end
    own = [readable(p.name, shown) * what(p) for p in q.network.parts if p.kind in (:C, :L)]
    return [own; ["$(b.name), memory $k" for k in 1:(b.nx - length(own))]]
end
"A text of the package with the names on the canvas in place of those that the package was given."
function readable(text, shown)
    return replace(text, r"[A-Za-z]\w*" => w -> get(shown, w, w))
end

"""
Names that the package accepts for the parts of a circuit, by their paths, and what these are called on the canvas.
"""
function circuitnames(parts)
    names, shown = Dict{String, String}(), Dict{String, String}()
    for i in parts
        q = replace(i.path, r"\W" => "_")
        q = occursin(r"^[A-Za-z]", q) ? q : "b" * q
        while haskey(shown, q)
            q *= "_"
        end
        names[i.path], shown[q] = q, i.name
    end
    return names, shown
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
    for g in grounds, r in nets[nodeof[(g.path, :p)]]

        pinkind(flat, r) === :heat || continue
        refuse!("$(g.name) at $(flat.names[r[1]]) would hold it at the temperature 0 K.",
            "For a constant temperature, use the block Surroundings.", [g, flat.byid[r[1]]])
        return nothing
    end
    names, shown = circuitnames(parts)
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
        conflict = startshafts!(c, parts)
        if conflict !== nothing
            refuse!(conflict...; code = "speed-conflict")
            return nothing
        end
        EB.CircuitBlock(c)
    catch e
        e isa EB.Refusal || rethrow()
        said = [spoken[w.match]
                for w in eachmatch(r"[A-Za-z]\w*", e.reason) if haskey(spoken, w.match)]
        refuse!(readable(e.reason, shown), readable(e.hint, shown), unique([said; parts]);
            code = isempty(grounds) && e.code === :floating ? "no-reference" : "circuit")
        return nothing
    end
    ins, outs = libraryports(circuit)
    inst = Inst("circuit#" * parts[1].path, "Circuit ($(parts[1].name))", DRAWN,
        Dict{Symbol, Any}(
            :block => circuit, :circuit => c, :shown => shown, :turned =>
                Tuple{Symbol, Symbol}[],
            :carries => Dict(n => allequal(EB.kinds(q)) ? first(EB.kinds(q)) : :any
            for (n, q) in zip(c.names, c.blocks)), :members => [i.path for i in parts],
            :ports => (ins,
                [port(q.name; label = q.label, unit = normunit(q.unit),
                     width = q.width, probe = true, doc = q.doc)
                 for q in outs])))
    push!(flat.insts, inst)
    flat.byid[inst.path] = inst
    flat.names[inst.path] = inst.name
    # inputs of the whole follow the order of the parts, outputs too
    n = m = 0
    turned = inst.prm[:turned]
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
        i.def === JOINED && push!(turned, (ins[n - 1].name, outs[m].name))
    end
    m == length(outs) ||
        error("the parts of $(inst.name) show $m values and the circuit $(length(outs))")
    return nothing
end

"""
The speeds at which older shafts start in a circuit. What turns together has to start together, and the package refuses
a circuit where it does not. Then the older shafts with the start speed 0 leave it to the others, as they do among older
parts. Returns nothing, or what contradicts.
"""
function startshafts!(c, parts)
    shafts = [k for (k, i) in enumerate(parts) if i.def === JOINED]
    isempty(shafts) && return nothing
    given = [c.blocks[k]::DrawnShaft for k in shafts]
    massless!(k, b) = c.blocks[k] = DrawnShaft(0.0, 0.0, b.speeds)
    speeds = startspeeds(c, shafts)
    if speeds === nothing
        free = [b.start == 0 for b in given]
        foreach(massless!, shafts[free], given[free])
        for (k, b) in zip(shafts[.!free], given[.!free])         # which of the others does not fit?
            massless!(k, b)
            w = startspeeds(c, [k])
            c.blocks[k] = b
            w === nothing || isapprox(w[1], b.start; rtol = 1e-3) ||
                return (
                    "$(parts[k].name) starts at $(short(b.start)) rad/s, but what it is wired to starts at $(short(w[1])) rad/s.",
                    "Give both the same start speed. 0 counts as not given for the older parts, but not for those of the electrical library.",
                    [parts[k]])
        end
        speeds = something(startspeeds(c, shafts), [b.start for b in given])
        foreach((k, b, w) -> c.blocks[k] = DrawnShaft(b.inertia, w, b.speeds), shafts, given, speeds)
    end
    for (k, w) in zip(shafts, speeds), (prm, key, factor) in parts[k].prm[:starts]

        prm[key] = w * factor
    end
    return nothing
end
"The speeds of some shafts just after the start, with nothing at the inputs of the circuit, or `nothing` if it is refused."
function startspeeds(c, shafts)
    try
        b = EB.CircuitBlock(c; outputs = ["$(c.names[k]).speed" for k in shafts])
        x, z = EB.initial_continuous(b), EB.initial_discrete(b)
        u, y = arrays(b, EB.inports(b)), arrays(b, EB.outports(b))
        EB.start!(x, z, b, u, 0.0)
        EB.condition_count(b) > 0 && EB.event!(x, b, 1, true, z, u, nextfloat(0.0))
        EB.outputs!(y, b, x, z, u, nextfloat(0.0))
        return [y[k][] for k in eachindex(shafts)]
    catch e
        e isa EB.Refusal || rethrow()
        return nothing
    end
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
