# Settings of a block: what an editor shows and what a file stores. And the catalogue of all
# blocks.

"""
    Setting(name, kind, default; unit, help, smallest, largest, options)

`name` is also the name of the field in the block. Kinds: `:number`, `:whole` (a whole number),
`:flag`, `:choice` (one of the `options`), `:text`, `:names` (a list of texts), `:numbers` (a
list) and `:table` (a matrix). Numbers, also in lists and tables, lie between `smallest` and
`largest`, both allowed.
"""
struct Setting
    name::String
    kind::Symbol
    default::Union{
        Float64, Int, Bool, String, Vector{String}, Vector{Float64}, Matrix{Float64}}
    unit::String
    help::String
    smallest::Float64
    largest::Float64
    options::Vector{String}
end
function Setting(name, kind, default; unit = "", help = "", smallest = -floatmax(),
        largest = floatmax(), options = String[])
    return Setting(name, kind, default, unit, help, smallest, largest, options)
end
"Every number above zero."
const POSITIVE = (; smallest = floatmin())
"Every number from zero on."
const NONNEGATIVE = (; smallest = 0.0)
"Every number from zero to one."
const FRACTION = (; smallest = 0.0, largest = 1.0)

"""
What an editor says about a type of block. `help` is one or two sentences, `source` names where
its equations come from, and `symbol` is the name of a drawing.
"""
struct About
    title::String
    group::String
    help::String
    source::String
    symbol::String
end
About(title; group, help, source, symbol = "") = About(title, group, help, source, symbol)

"The settings of a type of block, a list of [`Setting`](@ref)."
settings(::Type{<:Block}) = Setting[]
settings(b::Block) = settings(typeof(b))
"Title, group, help, source of the equations and symbol of a type of block."
about(b::Block) = about(typeof(b))
"The type of a block without its parameters."
blocktype(b::Block) = Base.typename(typeof(b)).wrapper

"The settings of a block as `name => value`."
function setting_values(b::Block)
    Pair{String, Any}[s.name => getfield(b, Symbol(s.name))
                      for s in settings(b)]
end

isnumber(v) = v isa Real && !(v isa Bool)
within(s, v) = isnumber(v) && s.smallest <= v <= s.largest
function accepts(s::Setting, v)
    s.kind === :number && return within(s, v)
    s.kind === :whole && return within(s, v) && isinteger(v)
    s.kind === :flag && return v isa Bool
    s.kind === :choice && return v isa AbstractString && v in s.options
    s.kind === :text && return v isa AbstractString
    s.kind === :names && return v isa AbstractVector && all(q -> q isa AbstractString, v)
    s.kind === :numbers && return v isa AbstractVector && all(q -> within(s, q), v)
    s.kind === :table && return v isa AbstractMatrix && all(q -> within(s, q), v)
    throw(ArgumentError("setting \"$(s.name)\" is of an unknown kind, $(s.kind)"))
end
function stored(s::Setting, v)
    s.kind === :number && return Float64(v)
    s.kind === :whole && return Int(v)
    s.kind === :flag && return v
    s.kind in (:choice, :text) && return String(v)
    s.kind === :names && return String[q for q in v]
    s.kind === :numbers && return Float64[q for q in v]
    # A file cannot say how many columns a table without rows has. The default can.
    size(v, 1) == 0 && return zeros(0, size(s.default, 2))
    return Matrix{Float64}(v)
end
function limits(s::Setting)
    s.kind === :flag && return "true or false"
    s.kind === :choice && return "one of " * join(s.options, ", ")
    s.kind === :text && return "a text"
    s.kind === :names && return "a list of names"
    low = s.smallest == floatmin() ? "above 0" :
          s.smallest == -floatmax() ? "" : "from $(s.smallest)"
    high = s.largest == floatmax() ? "" : "up to $(s.largest)"
    what = Dict(:number => "a number", :whole => "a whole number",
        :numbers => "a list of numbers", :table => "a table of numbers")[s.kind]
    return strip(what * " " * strip(low * " " * high))
end

"""
    build(T, given)

A block of type `T` from the values of its settings, `name => value`. What is left out has its
default. A wrong name or value is refused with a [`Refusal`](@ref). `T(name = value, ...)` does
the same.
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
    return make(T, (found[s.name] for s in list)...)
end
(T::Type{<:Block})(; given...) = build(T, (String(k) => v for (k, v) in given))
"""
The block with checked values, in the order of its settings. A type needs a method of its own
only if it is not made with `T(values...)`. What two settings demand of each other is checked
there, with [`refuse`](@ref).
"""
make(T::Type{<:Block}, given...) = T(given...)
"Refuse settings that do not fit together."
function refuse(T::Type{<:Block}, text, hint = "")
    throw(Refusal(:value, "$(about(T).title): $text", hint, Int[]))
end

# ---------------------------------------------------------------- the catalogue

const CATALOGUE = Type[]
"Add types of blocks to the catalogue. They become part of what the package exports."
publish!(types::Type{<:Block}...) = (append!(CATALOGUE, types); nothing)
"All types of blocks, library by library."
blocks() = copy(CATALOGUE)
"The library of a type of block: the name of its module."
library(T::Type{<:Block}) = nameof(parentmodule(T))
