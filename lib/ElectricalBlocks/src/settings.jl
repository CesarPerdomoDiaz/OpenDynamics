# Settings of a block: what an editor shows and what a file stores.

"""
One setting. `kind` is `:number`, `:flag`, `:text` or `:names` (a list of texts). A number lies
between `smallest` and `largest`, both allowed.
"""
struct Setting
    name::String
    kind::Symbol
    default::Union{Float64, Bool, String, Vector{String}}
    unit::String
    help::String
    smallest::Float64
    largest::Float64
end
function Setting(name, kind, default; unit = "", help = "", smallest = -floatmax(),
        largest = floatmax())
    return Setting(name, kind, default, unit, help, smallest, largest)
end
"Every number above zero."
const POSITIVE = (; smallest = floatmin())
"Every number from zero on."
const NONNEGATIVE = (; smallest = 0.0)

"What an editor says about a type of block. `symbol` is the name of a drawing."
struct About
    title::String
    group::String
    help::String
    source::String
    symbol::String
end

const Block = Union{SignalBlock, TerminalBlock}

"Marks the constructor that takes the values in the order of the settings, after they were checked."
struct Checked end

"The settings of a type of block, a list of [`Setting`](@ref)."
settings(::Type{<:Block}) = Setting[]
settings(b::Block) = settings(typeof(b))
"Title, group, help, source of the equations and symbol of a type of block."
about(b::Block) = about(typeof(b))

"The settings of a block as `name => value`."
function settingvalues(b::Block)
    return Pair{String, Any}[s.name => getfield(b, Symbol(s.name)) for s in settings(b)]
end

function accepts(s::Setting, v)
    s.kind === :number &&
        return v isa Real && !(v isa Bool) && s.smallest <= v <= s.largest
    s.kind === :flag && return v isa Bool
    s.kind === :text && return v isa AbstractString
    return v isa AbstractVector && all(q -> q isa AbstractString, v)
end
function stored(s::Setting, v)
    s.kind === :number ? Float64(v) :
    s.kind === :flag ? v :
    s.kind === :text ? String(v) : String[q for q in v]
end
function limits(s::Setting)
    s.kind === :flag && return "true or false"
    s.kind === :text && return "a text"
    s.kind === :names && return "a list of names"
    low = s.smallest == floatmin() ? "above 0" :
          s.smallest == -floatmax() ? "" : "from $(s.smallest)"
    high = s.largest == floatmax() ? "" : "up to $(s.largest)"
    return strip("a number " * strip(low * " " * high))
end

"""
    build(T, values)

A block of type `T` from the values of its settings, `name => value`. What is left out has its
default. A wrong name or value is refused with a [`Refusal`](@ref).
"""
function build(T::Type{<:Block}, given)
    list, what = settings(T), about(T).title
    found = Dict{String, Any}(s.name => s.default for s in list)
    for (name, v) in given
        i = findfirst(s -> s.name == name, list)
        i === nothing && throw(Refusal(:value, "$what has no setting \"$name\".",
            isempty(list) ? "" :
            "It has " * join((s.name for s in list), ", ") * ".", Int[]))
        accepts(list[i], v) || throw(Refusal(:value,
            "$what: \"$name\" is $v, but it has to be $(limits(list[i])).", "", Int[]))
        found[name] = stored(list[i], v)
    end
    return T(Checked(), (found[s.name] for s in list)...)
end
