# Block contracts. A block is data (parameters, ports, help) plus small functions that return Julia
# expressions for its outputs, derivatives and updates. The compiler assembles those expressions into
# one specialised function per model, so direct feedthrough is read off the equations themselves and
# cannot drift from a hand-written declaration.

Base.@kwdef struct ParamSpec
    name::Symbol
    label::String = String(name)
    kind::Symbol = :real          # :real :int :bool :enum :vector :matrix :string :names :profile :json
    default::Any = 0.0
    unit::String = ""
    min::Float64 = -Inf
    max::Float64 = Inf
    options::Vector{String} = String[]
    doc::String = ""
    structural::Bool = false      # changing it may change generated code
    group::String = ""
end
param(name, default; kw...) = ParamSpec(; name, default, kw...)

"""
A port. `width` 0 means "takes the width of what is connected". A `unit` beginning with `~` ties all
ports of the block sharing that tag to one unit; an empty unit accepts anything. `probe` outputs are
recorded and can be exposed on the canvas, `hidden` inputs are wired by the compiler.
"""
Base.@kwdef struct Port
    name::Symbol
    label::String = String(name)
    kind::Symbol = :signal        # :signal :power :electrical :shaft :ac
    width::Int = 1
    unit::String = ""
    probe::Bool = false
    hidden::Bool = false
    optional::Bool = false
    default::Float64 = 0.0
    doc::String = ""
end
port(name; kw...) = Port(; name, kw...)

"A zero crossing located during integration. `actions` are assignments run when it fires."
Base.@kwdef struct Guard
    expr::Any
    dir::Int = 0                  # +1 rising, -1 falling, 0 both
    kind::Symbol = :kink          # :kink restarts the solver, :reset/:mode change state, :stop ends the run
    actions::Vector{Expr} = Expr[]
    label::String = ""
    priority::Int = 100
end

"A power flow integrated with the solver. `role` places it in the energy ledger."
struct Meter
    name::String
    role::Symbol                  # :input :served :export :loss (boundary flows) or :unserved :curtailed :info
    expr::Any
end

none(b) = Any[]
zero0(b) = 0

Base.@kwdef struct BlockDef
    type::String
    version::Int = 1
    title::String
    category::String
    doc::String = ""
    shape::String = "rect"
    symbol::String = ""
    params::Vector{ParamSpec} = ParamSpec[]
    ports::Function = prm -> (Port[], Port[])
    widths::Function = b -> nothing
    nx::Function = zero0
    x0::Function = b -> zeros(b.nx)
    xnom::Function = b -> ones(b.nx)
    nd::Function = zero0
    d0::Function = b -> zeros(b.nd)
    y0::Function = b -> 0.0
    clock::Function = prm -> nothing
    anyrate::Bool = false
    runtime::Union{Nothing, Function} = nothing
    tabs::Function = b -> Vector{Float64}[]
    idxs::Function = b -> Int[]
    out::Function = (b, port) -> Any[]
    deriv::Function = none
    derivbulk::Union{Nothing, Function} = nothing
    update::Function = none
    sources::Function = none
    breaks::Function = (b, t0, t1) -> Float64[]
    modes::Function = none
    guards::Function = b -> Guard[]
    meters::Function = b -> Meter[]
    stores::Function = b -> Pair{String, Any}[]
    kernel::Union{Nothing, Function} = nothing
    library::Union{Nothing, Function} = nothing      # a block of ElectricalBlocks from its parameters, see library.jl
    maxstep::Function = b -> Inf
    equations::Function = b -> String[]
    validate::Function = prm -> String[]
    role::Symbol = :block         # :block :bus :device :ems :element :ground :subsystem :inport :outport :note
    stamp::Union{Nothing, Function} = nothing
    traits::Dict{Symbol, Any} = Dict{Symbol, Any}()
    origin::String = "OpenDynamics"
end

"A block instance inside a flattened model, with its slots in the numerical state."
mutable struct Inst
    idx::Int
    path::String
    name::String
    def::BlockDef
    prm::Dict{Symbol, Any}
    ins::Vector{Port}
    outs::Vector{Port}
    inw::Dict{Symbol, Int}
    outw::Dict{Symbol, Int}
    src::Dict{Symbol, Vector{Int}}     # signal index per input element, 0 when unconnected
    sig::Dict{Symbol, Int}             # offset of each output port in the signal vector
    poff::Dict{Symbol, Tuple{Int, Int}}
    nx::Int
    xoff::Int
    nd::Int
    doff::Int
    hoff::Dict{Symbol, Int}            # held output slots
    soff::Int
    moff::Int
    taboff::Int
    ioff::Int
    clock::Int
    kernel::Int
    unit::Int                          # number among the blocks of the electrical library
    woff::Int                          # where it remembers which of its conditions held
end
function Inst(path, name, def, prm)
    (io = def.ports(prm);
        Inst(0, path, name, def, prm, io[1], io[2], Dict(), Dict(), Dict(), Dict(), Dict(),
            0, 0, 0, 0, Dict(), 0, 0, 0, 0, 0, 0, 0, 0))
end

"The block on the canvas after which the compiler has named something that it made, such as `shaft#gear` or `shaft#gear@b`."
madeafter(path) = String(first(split(last(split(path, '#')), '@')))

# Accessors used inside block definitions. They return expressions, not values.
sigsym(k::Int) = Symbol("s", k)
function u(b::Inst, p::Symbol, i::Int = 1)
    v = b.src[p]
    k = length(v) == 1 ? v[1] : v[i]
    return k == 0 ? b.ins[findfirst(q -> q.name === p, b.ins)].default : sigsym(k)
end
y(b::Inst, p::Symbol, i::Int = 1) = sigsym(b.sig[p] + i)
x(b::Inst, i::Int = 1) = :(x[$(b.xoff + i)])
d(b::Inst, i::Int = 1) = :(z[$(b.doff + i)])
s(b::Inst, i::Int = 1) = :(z[$(b.soff + i)])
md(b::Inst, i::Int = 1) = :(z[$(b.moff + i)])
tab(b::Inst, i::Int = 1) = :(R.tabs[$(b.taboff + i)])
function p(b::Inst, name::Symbol, i::Int = 1)
    off, n = b.poff[name]
    return :(p[$(off + (n == 1 ? 1 : i))])
end
np(b::Inst, name::Symbol) = b.poff[name][2]
width(b::Inst, p::Symbol) = haskey(b.inw, p) ? b.inw[p] : b.outw[p]
wmax(b::Inst) = maximum(values(b.inw); init = 1)

function addall(terms)
    isempty(terms) ? 0.0 :
    length(terms) == 1 ? terms[1] : foldl((a, c) -> :($a + $c), terms)
end

# Small numerical helpers referenced by generated code.
@inline sat(v, lo, hi) = v > hi ? hi : (v < lo ? lo : v)
@inline deadzone(v, lo, hi) = v > hi ? v - hi : (v < lo ? v - lo : zero(v))
@inline limitedrate(u, x, lo, hi) = (x >= hi && u > 0) || (x <= lo && u < 0) ? zero(u) : u
@inline condint(v, lo, hi, e) = (v > hi && e > 0) || (v < lo && e < 0) ? zero(e) : e
# The continuous form of `condint`. A hard switch has no ordinary solution when the frozen integral lets v
# fall back inside and the running integral pushes it out again: v then slides along the limit. A thin band
# just outside the limit gives that motion a smooth equation. Inside the limits integration is untouched.
@inline function softint(v, lo, hi, rate)
    over = rate > 0 ? v - hi : lo - v
    band = 1e-3 * (hi - lo)
    return over <= 0 ? rate : over >= band ? zero(rate) : rate * (1 - over / band)
end
@inline function csrmul!(dx, x, p, idx, poff, ioff, xoff, n)
    @inbounds for i in 1:n
        acc = 0.0
        for k in idx[ioff + i]:(idx[ioff + i + 1] - 1)
            acc += p[poff + k] * x[xoff + idx[ioff + n + 1 + k]]
        end
        dx[xoff + i] += acc
    end
    return nothing
end

# ---------------------------------------------------------------- registry

const REGISTRY = Dict{String, BlockDef}()
const PROVIDER = Ref("")       # package whose blocks are being registered, set while loading plugins
function withorigin(dd, name)
    BlockDef(; (f => getfield(dd, f) for f in fieldnames(BlockDef) if f !== :origin)..., origin = name)
end

"""
    register_block!(def::BlockDef)

Make a block available to the engine, the palette and the command line. Extension packages call this
from their `__init__`.
"""
function register_block!(def::BlockDef)
    occursin(r"^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$", def.type) ||
        throw(ArgumentError("block type \"$(def.type)\" must look like \"package.block\""))
    isempty(PROVIDER[]) || (def = withorigin(def, PROVIDER[]))
    old = get(REGISTRY, def.type, nothing)
    old !== nothing && old.origin != def.origin &&
        throw(ArgumentError("block type $(def.type) is already provided by $(old.origin)"))
    ins, outs = def.ports(defaultparams(def))
    seen = Set{Symbol}()
    for q in (ins..., outs...)
        q.name in seen &&
            throw(ArgumentError("$(def.type) has two ports named \"$(q.name)\""))
        push!(seen, q.name)
    end
    REGISTRY[def.type] = def
    return def
end
blockdef(t::AbstractString) = get(REGISTRY, String(t), nothing)
blockversion(t) = (dd = blockdef(t); dd === nothing ? 1 : dd.version)

function catalog()
    prms(dd) = [Dict{String, Any}("name" => String(q.name), "label" => q.label,
                    "kind" => String(q.kind), "default" => jsonable(q.default),
                    "unit" => q.unit, "min" => finite(q.min), "max" => finite(q.max),
                    "options" => q.options, "doc" => q.doc, "group" => q.group)
                for q in dd.params]
    return [merge(
                Dict{String, Any}(
                    "type" => dd.type, "version" => dd.version, "title" => dd.title,
                    "category" => dd.category, "doc" => dd.doc,
                    "shape" => dd.shape, "symbol" => dd.symbol, "role" => String(dd.role),
                    "origin" => dd.origin, "params" => prms(dd)),
                portsdict(dd, defaultparams(dd)))
            for dd in sort!(collect(values(REGISTRY)); by = q -> q.type)]
end
"The built-in catalogue as the text of `editor/public/catalog.json`."
catalogtext() = canonical(filter(q -> q["origin"] == "OpenDynamics", catalog()))
finite(v) = isfinite(v) ? v : nothing
jsonable(v::AbstractMatrix) = [collect(r) for r in eachrow(v)]
jsonable(v) = v

function portsdict(dd, prm)
    ins, outs = dd.ports(prm)
    f(q) = Dict{String, Any}("name" => String(q.name), "label" => q.label,
        "kind" => String(q.kind), "width" => q.width,
        "unit" => startswith(q.unit, "~") ? "" : q.unit, "probe" => q.probe, "optional" =>
            q.optional, "doc" => q.doc)
    return Dict{String, Any}("inputs" => [f(q) for q in ins if !q.hidden],
        "outputs" => [f(q) for q in outs if !q.hidden])
end

# ---------------------------------------------------------------- parameters

function defaultparams(dd::BlockDef)
    prm = Dict{Symbol, Any}()
    for q in dd.params
        prm[q.name] = convertparam(q, q.default, "", pwd())
    end
    return prm
end

function resolveparams(dd::BlockDef, b::Block, path::String, basedir::String, diags)
    prm = Dict{Symbol, Any}()
    for q in dd.params
        raw = get(b.params, String(q.name), q.default)
        try
            prm[q.name] = convertparam(q, raw, q.unit, basedir)
        catch e
            msg = e isa ArgumentError ? e.msg :
                  e isa ModelError ? e.diagnostics[1].message : sprint(showerror, e)
            push!(diags,
                Diagnostic(
                    :error, "bad-parameter", "$(b.name): parameter \"$(q.label)\" — $msg";
                    block = path, port = String(q.name)))
            prm[q.name] = convertparam(q, q.default, "", basedir)
        end
    end
    for k in keys(b.params)
        any(q -> String(q.name) == k, dd.params) || push!(diags,
            Diagnostic(:warning, "unknown-parameter",
                "$(b.name): parameter \"$k\" is not known to $(dd.type) v$(dd.version) and is ignored (it is kept in the file)."; block = path))
    end
    try
        for msg in dd.validate(prm)
            push!(diags, Diagnostic(:error, "bad-parameter", "$(b.name): $msg"; block = path))
        end
    catch e
        push!(diags, Diagnostic(:error, "bad-parameter", "$(b.name): $(sprint(showerror, e))"; block = path))
    end
    return prm
end

tofloat(v::Bool) = throw(ArgumentError("expected a number, got $v"))
tofloat(v::Real) = isfinite(v) ? Float64(v) : throw(ArgumentError("must be finite"))
tofloat(v) = throw(ArgumentError("expected a number, got $(repr(v))"))

function convertparam(q::ParamSpec, raw, unit, basedir)
    factor = 1.0
    if raw isa AbstractDict && haskey(raw, "value") &&
       q.kind in (:real, :int, :vector, :matrix)
        factor = unitfactor(string(get(raw, "unit", q.unit)), q.unit)
        raw = raw["value"]
    end
    check(v) = v < q.min ?
               throw(ArgumentError(q.min == floatmin() ? "must be above 0" :
                                   "must be at least $(q.min) $(q.unit)")) :
               v > q.max ? throw(ArgumentError("must be at most $(q.max) $(q.unit)")) : v
    if q.kind === :real
        return check(tofloat(raw) * factor)
    elseif q.kind === :int
        v = tofloat(raw)
        isinteger(v) || throw(ArgumentError("must be a whole number"))
        return Int(check(v))
    elseif q.kind === :bool
        return raw isa Bool ? raw : throw(ArgumentError("must be true or false"))
    elseif q.kind === :enum
        return string(raw) in q.options ? string(raw) :
               throw(ArgumentError("must be one of $(join(q.options, ", "))"))
    elseif q.kind === :vector
        v = raw isa Real ? [tofloat(raw)] :
            raw isa AbstractVector ? Float64[tofloat(e) for e in raw] :
            throw(ArgumentError("expected a list of numbers"))
        return check.(v .* factor)
    elseif q.kind === :matrix
        raw isa Real && return fill(tofloat(raw) * factor, 1, 1)
        raw isa AbstractMatrix && return Float64.(raw) .* factor
        raw isa AbstractVector ||
            throw(ArgumentError("expected a matrix written as a list of rows"))
        isempty(raw) &&
            return zeros(0, q.default isa AbstractMatrix ? size(q.default, 2) : 0)
        rows = [r isa AbstractVector ? Float64[tofloat(e) for e in r] : [tofloat(r)]
                for r in raw]
        all(r -> length(r) == length(rows[1]), rows) ||
            throw(ArgumentError("matrix rows have different lengths"))
        return permutedims(reduce(hcat, rows)) .* factor
    elseif q.kind === :profile
        return resolveprofile(raw, q.unit, basedir)
    elseif q.kind === :string
        return string(raw)
    elseif q.kind === :names
        raw isa AbstractVector && all(e -> e isa AbstractString, raw) ||
            throw(ArgumentError("expected a list of names"))
        return String[e for e in raw]
    else
        return raw
    end
end
