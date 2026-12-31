# The electrical library on the canvas. `lib/ElectricalBlocks` is a package of plain functions that
# any simulator can call. This file makes a `BlockDef` of each of its signal blocks, from what the
# block says about itself. No block is written twice, and a new one of the package appears by itself.
#
# In a compiled model, a library block is not an expression. The generated code hands its inputs
# to the functions of the package, together with its parts of the state vectors. Everything it
# remembers is in those vectors, so a run can be saved, continued and repeated.

import ElectricalBlocks
const EB = ElectricalBlocks

"`BridgeModulator` is the block `library.bridge_modulator`."
function librarytype(T)
    s = replace(String(nameof(T)), r"([A-Z]+)([A-Z][a-z])" => s"\1_\2")
    return "library." * lowercase(replace(s, r"([a-z\d])([A-Z])" => s"\1_\2"))
end
islibrary(dd::BlockDef) = dd.library !== nothing

# Groups of the package that would be mixed up with groups of our own.
const PART_GROUPS = Dict("Sources" => "Sources with terminals", "Measurements" => "Meters",
    "Storage" => "Storage with terminals", "Loads" => "Loads and impedances",
    "Logic" => "Logic circuits")
const LIBRARY_GROUPS = Dict("Machines" => "Machines with signals",
    "Control" => "Machine control", "Circuits" => "Circuits as blocks",
    "Storage" => "Storage with signals", "Loads" => "Loads with signals")

plainwords(name) = replace(String(name), '_' => ' ')

# ---------------------------------------------------------------- settings

const LIBRARY_KINDS = Dict(
    :number => :real, :whole => :int, :flag => :bool, :choice => :enum,
    :text => :string, :names => :names, :numbers => :vector, :table => :matrix)
"A number without an upper end. A model file cannot hold infinity, so 0 stands for it."
endless(s) = s.kind === :number && s.default == Inf
function libraryparam(s)
    e = endless(s)
    return ParamSpec(; name = Symbol(s.name), label = uppercasefirst(plainwords(s.name)),
        kind = LIBRARY_KINDS[s.kind], default = e ? 0.0 : s.default, unit = s.unit,
        min = e ? 0.0 : s.smallest == -floatmax() ? -Inf : s.smallest,
        max = s.largest >= floatmax() ? Inf : s.largest, options = s.options,
        doc = e ? s.help * ". 0 for no limit" : s.help)
end
libraryvalue(s, v) = endless(s) && v == 0 ? Inf : v

const BUILT = Symbol("#block")          # not a possible name of a setting
"The block of the package with these parameters. It is made once and kept beside them."
function libraryblock(::Type{T}, prm) where {T}
    return get!(prm, BUILT) do
        EB.build(T, [s.name => libraryvalue(s, prm[Symbol(s.name)]) for s in EB.settings(T)])
    end
end
"The same for a drawing: settings that contradict each other are reported by `validate`."
function drawnblock(::Type{T}, prm) where {T}
    try
        return libraryblock(T, prm)
    catch e
        e isa EB.Refusal || rethrow()
        return T()
    end
end
function libraryproblems(::Type{T}, prm) where {T}
    try
        libraryblock(T, prm)
        return String[]
    catch e
        e isa EB.Refusal || rethrow()
        return [sprint(showerror, e)]
    end
end

# ---------------------------------------------------------------- the definition

"""
Inputs and outputs as ports of our own. In the package an input and an output may have the same
name. Here a wire names only a port, so such an output is called `name_out`.
"""
function libraryports(b)
    ins, outs = signalports(EB.inports(b), EB.outports(b))
    # added to an operating point: without a wire they are zero
    EB.about(EB.blocktype(b)).group in ("Exciters", "Governors") && (ins = map(ins) do q
        q.name in DEVIATIONS ? again(q; optional = true) : q
    end)
    return ins, outs
end
const DEVIATIONS = (:reference, :stabiliser, :load_reference, :load_setting)
"A port with some of its properties changed."
again(q::Port; new...) = Port(; (f => getfield(q, f) for f in fieldnames(Port))..., new...)
function signalports(ins, outs, taken = Set{String}(); probe = false)
    taken = union(taken, (q.name for q in ins))
    make(q, name, probe) = Port(; name = Symbol(name), label = plainwords(q.name),
        width = prod(q.size), unit = q.unit, doc = q.help, probe)
    return [make(q, q.name, false) for q in ins],
    [make(q, q.name in taken ? q.name * "_out" : q.name, probe) for q in outs]
end

"Does the block handle power? The package answers with its balance."
function handlespower(b)
    u = arrays(b, EB.inports(b))
    foreach(v -> fill!(v, 1.0), u)
    x, z = EB.initial_continuous(b), EB.initial_discrete(b)
    return EB.balance(b, x, z, u, 0.0) !== nothing
end
"Does this type say when its next change comes?"
function knowsedges(b)
    which(EB.next_edge, typeof.((b, Float64[], Float64[], (), 0.0))) !=
    which(EB.next_edge, Tuple{EB.SignalBlock, Any, Any, Any, Any})
end

function librarydef(::Type{T}) where {T}
    a, params = EB.about(T), libraryparam.(EB.settings(T))
    # The list of all blocks needs the ports with the default settings. They are found once, when the program is
    # installed. Otherwise the start would wait until Julia has compiled something for each of the blocks.
    standard = libraryports(T())
    isstandard(prm) = all(q -> isequal(get(prm, q.name, nothing), q.default), params)
    of(b::Inst) = libraryblock(T, b.prm)
    flow(b, i) = :($(unitsym(b)).flows[$i])
    return BlockDef(; type = librarytype(T), title = a.title,
        category = get(LIBRARY_GROUPS, a.group, a.group), doc = a.help, symbol = a.symbol,
        params,
        ports = prm -> isstandard(prm) ? copy.(standard) : libraryports(drawnblock(T, prm)),
        validate = prm -> libraryproblems(T, prm),
        library = prm -> libraryblock(T, prm),
        runtime = prm -> Pair{Symbol, Vector{Float64}}[],     # its numbers are in the block itself
        clock = prm -> (period = EB.sample_time(drawnblock(T, prm));
            period === nothing ? nothing : (period, 0)),
        nx = b -> length(EB.initial_continuous(of(b))),
        x0 = b -> EB.initial_continuous(of(b)),
        nd = b -> length(EB.initial_discrete(of(b))),
        d0 = b -> EB.initial_discrete(of(b)),
        maxstep = b -> EB.largest_step(of(b)),
        meters = b -> handlespower(of(b)) ?
                      [
            Meter("supplied", :input, flow(b, 1)), Meter("losses", :loss, flow(b, 2))] :
                      Meter[],
        stores = b -> handlespower(of(b)) ? Pair{String, Any}["stored" => flow(b, 3)] :
                      Pair{String, Any}[],
        equations = b -> ["From: " * a.source])
end

# ---------------------------------------------------------------- blocks with terminals

"What a terminal carries, in our words. A wire joins two of the same kind; an open end fits to all."
const PIN_KINDS = Dict(:electric => :electrical, :heat => :heat, :rotation => :rotation,
    :translation => :translation, :magnetic => :magnetic, :any => :any)
const CIRCUIT_KINDS = (values(PIN_KINDS)..., :phases)
"\"abc1\" for the terminals a1, b1 and c1, for every side that has all three phases."
function bundles(ends)
    sides = unique(q[2:end] for q in ends if occursin(r"^a\d*$", q))
    return ["abc" * k for k in sides if all(p -> p * k in ends, ("a", "b", "c"))]
end
"The three terminals of a pin such as `:abc1`."
function phasesof(pin::Symbol)
    k = String(pin)[4:end]
    return Symbol("a", k), Symbol("b", k), Symbol("c", k)
end
"""
Which terminals stand on the right. One pin of three phases counts like a terminal. Sides are numbered in the package.
Between rails and phases, what the package names first is what goes in: `begins` is its first terminal. Otherwise the
supply is on the left and what is made of it on the right.
"""
function rightside(ends, group, begins)
    three = any(startswith("abc"), ends)
    length(ends) == 1 && return three && group == "Sources" ? ends : String[]
    length(ends) == 2 && !three && return ends[2:2]
    group == "Lines" && !three && return filter(q -> !startswith(q, "a"), ends)
    if three
        phases = filter(startswith("abc"), ends)
        length(phases) > 1 && return filter(q -> !endswith(q, "1"), ends)
        "p" in ends && return begins == "a" ? setdiff(ends, phases) : phases
        return group == "Sources" ? phases : String[]
    end
    # what a controlled source or switch listens to goes in
    "control_p" in ends && return filter(!startswith("control"), ends)
    # the current of a valve goes in on the left, and the light of an optocoupler, too
    "anode" in ends && return "collector" in ends ? ["collector", "emitter"] : ["cathode"]
    any(endswith("2"), ends) && !("a" in ends) && return filter(endswith("2"), ends)
    left = "p" in ends ? ("p", "n") : "in" in ends ? ("in", "n") : ("a",)
    return filter(q -> !(q in left), ends)
end
const PIN_LABELS = Dict("p" => "+", "n" => "−", "control_p" => "c+", "control_n" => "c−",
    "control2_p" => "d+", "control2_n" => "d−")
"The letters that valves have in a circuit diagram. The full name is shown when somebody points at the pin."
const PIN_LETTERS = Dict("anode" => "A", "cathode" => "K", "gate" => "G", "base" => "B",
    "collector" => "C", "emitter" => "E", "drain" => "D", "source" => "S")

function pinlabel(q, ends)
    length(ends) > 2 && any(in(("anode", "collector", "drain")), ends) &&
        haskey(PIN_LETTERS, q) && return PIN_LETTERS[q]
    q == "control" && return "ctrl"
    return "p" in ends ? get(PIN_LABELS, q, plainwords(q)) : plainwords(q)
end

"""
Pins, signals and measured values of a block with terminals. Three phases are one pin; the single ones exist beside it
and are shown on request, like a measured value.
"""
function partports(b, group)
    ends, kinds, sides = EB.terminals(b), Dict(zip(EB.terminals(b), EB.kinds(b))),
    bundles(EB.terminals(b))
    single = Set(String(q) for s in sides for q in phasesof(Symbol(s)))
    pins = [sides; filter(q -> !(q in single), ends)]
    # What a block turns electricity into comes out on the right: a shaft, heat, or the rod of a rack.
    first_ = kinds[ends[1]]
    other = filter(q -> get(kinds, q, first_) !== first_, pins)
    same = filter(q -> !(q in other), pins)
    moves = any(q -> kinds[q] in (:rotation, :translation), other)
    right = [moves ? String[] : rightside(same, group, ends[1]); other]
    pin(q) = q in sides ?
             Port(; name = Symbol(q), label = rstrip("abc " * q[4:end]), kind = :phases,
        doc = "Three phases, a, b and c. The single ones can be shown") :
             Port(; name = Symbol(q), label = pinlabel(q, ends),
        kind = PIN_KINDS[kinds[q]], probe = q in single,
        doc = pinlabel(q, ends) in (plainwords(q), "+", "−") ? "" :
              uppercasefirst(plainwords(q)))
    under(q) = q in sides ? [q; String.(collect(phasesof(Symbol(q))))] : [q]
    side(list) = Port[pin(p) for q in list for p in under(q)]
    values_ = [measured(b, m) for m in EB.measures(b)]
    w = EB.behaviour(b)
    w === nothing || append!(values_, EB.outports(w))
    ins, outs = signalports(EB.outside(b), values_, Set(ends); probe = group !=
                                                                       "Measurements")
    return [side(filter(q -> !(q in right), pins)); ins], [side(right); outs]
end
function measured(b, (name, (which, quantity, help...)))
    _, unit, what = EB.QUANTITIES[quantity]
    ends = EB.terminals(b)
    return EB.Port(name; size = which isa Integer ? () : size(which), unit,
        help = isempty(help) ?
               length(ends) == 2 ? "$what from $(ends[1]) to $(ends[2])" : what : help[1])
end
function partshape(pins)
    ins, outs = pins
    n(ps) = count(q -> q.kind !== :signal && !q.probe, ps)
    signals = count(q -> q.kind === :signal, ins)
    three = any(q -> q.kind === :phases, (ins..., outs...))
    n(ins) == 1 && n(outs) <= 1 && signals <= 2 && !three && return "element"
    n(outs) == 0 && signals <= 1 && return "terminal"      # several inputs need room for their names
    return "physical"
end

function partdef(::Type{T}) where {T}
    a, params = EB.about(T), libraryparam.(EB.settings(T))
    standard = partports(T(), a.group)
    isstandard(prm) = all(q -> isequal(get(prm, q.name, nothing), q.default), params)
    return BlockDef(; type = librarytype(T), title = a.title, role = :part,
        category = get(PART_GROUPS, a.group, a.group), doc = a.help, symbol = a.symbol,
        shape = partshape(standard), params,
        ports = prm -> isstandard(prm) ? copy.(standard) :
                       partports(drawnblock(T, prm), a.group),
        validate = prm -> libraryproblems(T, prm),
        library = prm -> libraryblock(T, prm),
        runtime = prm -> Pair{Symbol, Vector{Float64}}[],
        equations = b -> ["From: " * a.source])
end

# ---------------------------------------------------------------- one block in one run

"""
A library block in a run: the block and room for what goes in and out. Every run has its own,
so runs side by side do not disturb each other.
"""
struct LibraryUnit{B, U, Y}
    name::String
    path::String
    shown::Dict{String, String}    # for a circuit: what its parts are called on the canvas
    block::B
    u::U
    y::Y
    on::Vector{Bool}
    next::Vector{Float64}          # the next discrete state, until all blocks have found theirs
    flows::Vector{Float64}         # power supplied and lost, energy stored, and for a circuit what passes through
    x0::Vector{Float64}
    z0::Vector{Float64}
end
function LibraryUnit(b::Inst)
    q = b.def.library(b.prm)
    x, z = EB.initial_continuous(q), EB.initial_discrete(q)
    return LibraryUnit(b.name, madeafter(b.path),
        get(b.prm, :shown, Dict{String, String}()), q, arrays(q, EB.inports(q)),
        arrays(q, EB.outports(q)), fill(false, EB.condition_count(q)),
        copy(z), zeros(4), x, z)
end
"Room for what goes through the ports, one array for each."
arrays(_, ports) = Tuple(zeros(p.size) for p in ports)
"""
A circuit may have hundreds of measured values. A tuple of so many arrays would be a type of its own for every circuit,
and Julia would compile everything again. So a circuit gets one list of numbers and says where each port begins.
"""
function arrays(::EB.CircuitBlock, ports)
    last_ = cumsum(Int[prod(p.size) for p in ports])
    return EB.Slots(zeros(isempty(last_) ? 0 : last_[end]),
        UnitRange{Int}[(b - prod(p.size) + 1):b for (p, b) in zip(ports, last_)])
end
unitsym(b::Inst) = Symbol("w", b.unit)

"A block refused to go on, for a reason that the user can read."
struct UnitRefusal <: Exception
    name::String
    path::String
    refusal::EB.Refusal
end
Base.showerror(io::IO, e::UnitRefusal) = (print(io, e.name, ": "); showerror(io, e.refusal))
@noinline function explained(w, e)
    e isa EB.Refusal || rethrow()
    throw(UnitRefusal(w.name, w.path,
        EB.Refusal(e.code, readable(e.reason, w.shown), readable(e.hint, w.shown), e.parts)))
end

# Generated code calls these functions. Each is compiled once for a type of block, not once for a
# model. `xo` and `zo` say where the states of the block begin.
xpart(w, x, xo) = view(x, (xo + 1):(xo + length(w.x0)))
zpart(w, z, zo) = view(z, (zo + 1):(zo + length(w.z0)))

@noinline function unitoutputs!(w, x, z, xo, zo, t)
    EB.outputs!(w.y, w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t)
    return nothing
end
@noinline function unitrates!(w, dx, x, z, xo, zo, t)
    EB.derivatives!(xpart(w, dx, xo), w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t)
    return nothing
end
@noinline function unitflows!(w, x, z, xo, zo, t)
    q = EB.balance(w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t)
    w.flows[1], w.flows[2], w.flows[3] = q.supplied, q.lost, q.stored
    w.flows[4] = passing(w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t)
    return nothing
end
passing(::EB.SignalBlock, x, z, u, t) = 0.0
"""
The power that all sources of a circuit exchange with it, given and taken alike. In a circuit that holds supply and load,
`supplied` is their small difference, and an error has to be measured against what really flows.
"""
function passing(b::EB.CircuitBlock, x, z, u, t)
    states, memory = EB.divided(b, x)
    net, q, all_ = b.network, EB.Circuits.position(b.network, memory), 0.0
    s = EB.borrow(b, x, u)
    EB.sense!(s, b, q, x, z, u, t, true)
    for (k, p) in enumerate(net.parts)
        p.kind in (:V, :I) || continue
        volts, amps = EB.Circuits.branch(net, k, states, q, s.sources)
        all_ += abs(volts * amps)
    end
    EB.giveback!(b, s)
    return all_
end
@noinline function unitstart!(w, x, z, xo, zo, t)
    xv, zv = xpart(w, x, xo), zpart(w, z, zo)
    copyto!(xv, w.x0)
    copyto!(zv, w.z0)
    try
        EB.start!(xv, zv, w.block, w.u, t)
    catch e
        explained(w, e)
    end
    return nothing
end
@noinline function unitnext!(w, x, z, xo, zo, t)
    EB.update!(w.next, w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t)
    return nothing
end
@noinline unitcommit!(w, z, zo) = (copyto!(zpart(w, z, zo), w.next); nothing)
"Write which conditions hold into `y`, from place `co` on."
@noinline function unitconditions!(w, y, x, z, xo, zo, co, t)
    try
        EB.conditions!(w.on, w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t)
    catch e
        explained(w, e)
    end
    for i in eachindex(w.on)
        y[co + i] = w.on[i]
    end
    return nothing
end
"One event for each condition that is not as it was. `z` remembers how it was, from `wo` on."
@noinline function unitevents!(w, counts, k, x, z, xo, zo, wo, t)
    xv, zv = xpart(w, x, xo), zpart(w, z, zo)
    try
        for i in eachindex(w.on)
            on = w.on[i]
            on == (z[wo + i] > 0.5) && continue
            EB.event!(xv, w.block, i, on, zv, w.u, t)
            z[wo + i] = on
            on && (counts[k] += 1)
        end
    catch e
        explained(w, e)
    end
    return nothing
end
"The time of its next change after `t`."
@noinline function unitedge(w, x, z, xo, zo, t)
    e = Float64(EB.next_edge(w.block, xpart(w, x, xo), zpart(w, z, zo), w.u, t))
    return e > t ? e : Inf
end

for T in EB.blocks()
    T <: EB.Grids.GridMachine && continue           # they have a pin for a bus as well, see grids.jl
    register_block!(T <: EB.SignalBlock ? librarydef(T) : partdef(T))
end
