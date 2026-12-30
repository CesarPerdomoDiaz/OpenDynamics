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
    taken = Set(q.name for q in EB.inports(b))
    make(q, name) = Port(; name = Symbol(name), label = plainwords(q.name),
        width = prod(q.size), unit = q.unit, doc = q.help)
    return [make(q, q.name) for q in EB.inports(b)],
    [make(q, q.name in taken ? q.name * "_out" : q.name) for q in EB.outports(b)]
end

"Does the block handle power? The package answers with its balance."
function handlespower(b)
    u = Tuple(ones(q.size) for q in EB.inports(b))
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

# ---------------------------------------------------------------- one block in one run

"""
A library block in a run: the block and room for what goes in and out. Every run has its own,
so runs side by side do not disturb each other.
"""
struct LibraryUnit{B, U, Y}
    name::String
    block::B
    u::U
    y::Y
    on::Vector{Bool}
    next::Vector{Float64}          # the next discrete state, until all blocks have found theirs
    flows::Vector{Float64}         # power supplied and lost, energy stored
    x0::Vector{Float64}
    z0::Vector{Float64}
end
function LibraryUnit(b::Inst)
    q = b.def.library(b.prm)
    x, z = EB.initial_continuous(q), EB.initial_discrete(q)
    return LibraryUnit(b.name, q, Tuple(zeros(p.size) for p in EB.inports(q)),
        Tuple(zeros(p.size) for p in EB.outports(q)), fill(false, EB.condition_count(q)),
        copy(z), zeros(3), x, z)
end
unitsym(b::Inst) = Symbol("w", b.unit)

"A block refused to go on, for a reason that the user can read."
struct UnitRefusal <: Exception
    name::String
    refusal::EB.Refusal
end
Base.showerror(io::IO, e::UnitRefusal) = (print(io, e.name, ": "); showerror(io, e.refusal))
@noinline explained(w, e) = e isa EB.Refusal ? throw(UnitRefusal(w.name, e)) : rethrow()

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
    return nothing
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
    T <: EB.SignalBlock && register_block!(librarydef(T))
end
