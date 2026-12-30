# The versioned model document. This is the only model representation in the project: the editor,
# the Julia API and the command line all load and save it through this file.

const FORMAT_NAME = "opendynamics-model"
const FORMAT_VERSION = 2

mutable struct Wire
    id::String
    from::Tuple{String, String}
    to::Tuple{String, String}
    extra::Dict{String, Any}
end

mutable struct Graph
    blocks::Dict{String, Any}     # String => Block
    wires::Dict{String, Wire}
end
Graph() = Graph(Dict{String, Any}(), Dict{String, Wire}())

mutable struct Block
    id::String
    type::String
    version::Int
    name::String
    params::Dict{String, Any}
    graph::Union{Nothing, Graph}
    extra::Dict{String, Any}      # anything this release does not understand, preserved on save
end

"""
    Model(name)

An editable model. Add blocks with [`add_block!`](@ref), wire them with [`connect!`](@ref) and run
it with [`simulate`](@ref).
"""
mutable struct Model
    id::String
    name::String
    description::String
    graph::Graph
    layout::Dict{String, Any}
    experiment::Dict{String, Any}
    extra::Dict{String, Any}
    basedir::String              # directory used to resolve relative profile paths; never saved
end

function default_experiment()
    Dict{String, Any}("tStart" => 0, "tStop" => 10, "solver" => "tsit5", "reltol" => 1e-8,
        "abstol" => 1e-10, "outputInterval" => 0.01, "seed" => 1, "mode" => "dynamic")
end

function Model(name::AbstractString = "Untitled"; id = slug(name))
    Model(id, name, "", Graph(), Dict{String, Any}(),
        default_experiment(), Dict{String, Any}(), pwd())
end

function slug(s)
    (r = strip(replace(lowercase(String(s)), r"[^a-z0-9]+" => "-"), '-');
        isempty(r) ? "model" : String(r))
end

# ---------------------------------------------------------------- building models from Julia

"""
    add_block!(model, id, type; name, at, params...)

Add a block. `id` is the persistent identifier used in wires, traces and diagnostics. Parameters are
given as keywords in the block's declared unit, or as `(value, "unit")`.
"""
function add_block!(m::Model, id::AbstractString, type::AbstractString;
        within::AbstractString = "", name = nothing, at = nothing, params...)
    within, id = nestedid(within, id)
    name = something(name, id)
    g = graphat(m, within)
    occursin(r"^[A-Za-z0-9_\-]+$", id) ||
        throw(ArgumentError("block id \"$id\" may only contain letters, digits, _ and -"))
    haskey(g.blocks, id) && throw(ArgumentError("block id \"$id\" already exists"))
    prm = Dict{String, Any}(String(k) => paramvalue(v) for (k, v) in params)
    b = Block(id, type, blockversion(type), String(name), prm,
        type == "core.subsystem" ? Graph() : nothing, Dict{String, Any}())
    g.blocks[id] = b
    at === nothing ||
        (m.layout[joinpathid(within, id)] = Dict{String, Any}("x" => at[1], "y" => at[2]))
    return b
end
# "sub/gain" names block "gain" inside subsystem "sub".
function nestedid(within, id)
    (i = findlast('/', id);
        i === nothing ? (String(within), String(id)) :
        (joinpathid(within, id[1:prevind(id, i)]), String(id[nextind(id, i):end])))
end
function paramvalue(v::Tuple{Real, AbstractString})
    Dict{String, Any}("value" => v[1], "unit" => String(v[2]))
end
paramvalue(v::AbstractMatrix) = [collect(Any, r) for r in eachrow(v)]
paramvalue(v::AbstractVector) = collect(Any, v)
paramvalue(v::AbstractDict) = Dict{String, Any}(String(k) => paramvalue(x) for (k, x) in v)
paramvalue(v::Symbol) = String(v)
paramvalue(v) = v

joinpathid(a, b) = isempty(a) ? String(b) : string(a, "/", b)

function graphat(m::Model, path::AbstractString)
    g = m.graph
    for id in split(path, '/'; keepempty = false)
        b = get(g.blocks, String(id), nothing)
        (b isa Block && b.graph !== nothing) ||
            throw(ArgumentError("no subsystem at \"$path\""))
        g = b.graph
    end
    return g
end

"""
    connect!(model, "source.port" => "target.port"; within="")

Connect an output to an input, or two physical terminals.
"""
function connect!(m::Model, w::Pair; within::AbstractString = "", id = nothing)
    a, b = splitport(w.first), splitport(w.second)
    (wa, ia), (wb, ib) = nestedid(within, a[1]), nestedid(within, b[1])
    wa == wb ||
        throw(ArgumentError("a wire stays inside one diagram; $(w.first) and $(w.second) are at different levels. Connect through the ports of the subsystem."))
    within, a, b = wa, (ia, a[2]), (ib, b[2])
    g = graphat(m, within)
    for (blk, _) in (a, b)
        haskey(g.blocks, blk) || throw(ArgumentError("no block \"$blk\" in this diagram"))
    end
    wid = id === nothing ? string(a[1], "-", a[2], "--", b[1], "-", b[2]) : String(id)
    g.wires[wid] = Wire(wid, a, b, Dict{String, Any}())
    return wid
end
function splitport(s)
    (p = split(String(s), '.');
        length(p) == 2 ||
            throw(ArgumentError("write a port as \"block.port\", got \"$s\""));
        (String(p[1]), String(p[2])))
end

"Set a parameter, for example `setparam!(m, \"gain.K\", 4)`. Nested blocks use `sub/gain.K`."
function setparam!(m::Model, key::AbstractString, v)
    path, name = splitport(key)
    blockat(m, path).params[name] = paramvalue(v)
    return m
end
function blockat(m::Model, path::AbstractString)
    parts = split(path, '/')
    g = graphat(m, join(parts[1:(end - 1)], "/"))
    b = get(g.blocks, String(parts[end]), nothing)
    b === nothing && throw(ArgumentError("no block \"$path\""))
    return b::Block
end

function removeblock!(m::Model, id::AbstractString; within = "")
    within, id = nestedid(within, id)
    g = graphat(m, within)
    delete!(g.blocks, id)
    filter!(p -> p.second.from[1] != id && p.second.to[1] != id, g.wires)
    full = joinpathid(within, id)
    filter!(q -> q.first != full && !startswith(q.first, full * "/"), m.layout)
    return m
end

"Set run options, for example `experiment!(m; tStop=5, outputInterval=0.01)`."
function experiment!(m::Model; kw...)
    for (k, v) in kw
        m.experiment[String(k)] = paramvalue(v)
    end
    return m
end

# ---------------------------------------------------------------- reading

function asdict(x)
    x isa AbstractDict ? Dict{String, Any}(String(k) => v for (k, v) in x) :
    Dict{String, Any}()
end

function parsejson(s::AbstractString)
    try
        return JSON.parse(s; dicttype = Dict{String, Any})
    catch e
        fail("malformed-file",
            "The file is not valid JSON: $(first(sprint(showerror, e), 200))";
            hint = "The original file was not modified. Restore the .bak copy next to it if you have one.")
    end
end

"""
    loadmodel(path)

Read a model document, migrating older formats in memory. The file on disk is never changed.
"""
function loadmodel(path::AbstractString)
    isfile(path) || fail("missing-file", "No such file: $path")
    filesize(path) > 64 * 2^20 &&
        fail("file-too-large", "Model files above 64 MiB are refused.")
    m = parsemodel(read(path, String))
    m.basedir = dirname(abspath(path))
    return m
end

parsemodel(s::AbstractString) = modelfromdict(parsejson(s))

function modelfromdict(doc)
    doc isa AbstractDict || fail("malformed-file", "The document root must be an object.")
    d = asdict(doc)
    get(d, "format", nothing) == FORMAT_NAME ||
        fail("wrong-format", "This is not an OpenDynamics model (missing \"format\": \"$FORMAT_NAME\").")
    v = get(d, "formatVersion", nothing)
    v isa Integer || fail("wrong-format", "The document has no integer formatVersion.")
    v > FORMAT_VERSION && fail("newer-format",
        "The model was saved by a newer release (format $v; this release reads up to $FORMAT_VERSION).";
        hint = "Update OpenDynamics Studio, or export the model from the newer release in an older format.")
    d = migrate(deepcopy(d), Int(v))
    known = ("format", "formatVersion", "id", "name", "description",
        "blocks", "wires", "layout", "experiment")
    m = Model(string(get(d, "id", "model")), string(get(d, "name", "Untitled")),
        string(get(d, "description", "")),
        graphfromdict(d, ""), asdict(get(d, "layout", nothing)),
        merge(default_experiment(), asdict(get(d, "experiment", nothing))),
        Dict{String, Any}(k => x for (k, x) in d if !(k in known)), pwd())
    return m
end

function graphfromdict(d, path)
    g = Graph()
    blocks = get(d, "blocks", Dict{String, Any}())
    wires = get(d, "wires", Dict{String, Any}())
    (blocks isa AbstractDict && wires isa AbstractDict) ||
        fail("malformed-file", "\"blocks\" and \"wires\" must be objects keyed by ID."; block = path)
    for (id, raw) in blocks
        full = joinpathid(path, id)
        occursin(r"^[A-Za-z0-9_\-]{1,120}$", id) || fail("bad-id",
            "Block ID $(repr(first(id, 60))) contains characters that are not allowed.";
            block = path)
        raw isa AbstractDict ||
            fail("malformed-file", "Block $full is not an object."; block = full)
        b = asdict(raw)
        get(b, "type", nothing) isa AbstractString ||
            fail("malformed-file", "Block $full has no type."; block = full)
        ver = get(b, "version", 1)
        known = ("type", "version", "name", "params", "graph")
        g.blocks[id] = Block(id, String(b["type"]), ver isa Integer ? Int(ver) : 1,
            string(get(b, "name", id)), asdict(get(b, "params", nothing)),
            haskey(b, "graph") ? graphfromdict(asdict(b["graph"]), full) :
            (b["type"] == "core.subsystem" ? Graph() : nothing),
            Dict{String, Any}(k => x for (k, x) in b if !(k in known)))
    end
    for (id, raw) in wires
        w = asdict(raw)
        ends = map(("from", "to")) do side
            e = asdict(get(w, side, nothing))
            (get(e, "block", nothing) isa AbstractString &&
             get(e, "port", nothing) isa AbstractString) ||
                fail("malformed-file", "Wire $id has no valid \"$side\" endpoint."; block = path)
            (String(e["block"]), String(e["port"]))
        end
        g.wires[id] = Wire(id, ends[1], ends[2],
            Dict{String, Any}(k => x for (k, x) in w if !(k in ("from", "to"))))
    end
    return g
end

# ---------------------------------------------------------------- migrations

# Format 1 kept wires as an array of "block.port" strings and block positions inside the blocks.
function migrate_1_to_2!(d)
    layout = asdict(get(d, "layout", nothing))
    blocks = asdict(get(d, "blocks", nothing))
    for (id, raw) in blocks
        b = asdict(raw)
        if haskey(b, "x") || haskey(b, "y")
            layout[id] = Dict{String, Any}("x" => pop!(b, "x", 0), "y" => pop!(b, "y", 0))
        end
        blocks[id] = b
    end
    wires = Dict{String, Any}()
    for (i, raw) in enumerate(get(d, "wires", Any[]))
        w = asdict(raw)
        a, b = split(string(get(w, "src", "")), '.'), split(string(get(w, "dst", "")), '.')
        (length(a) == 2 && length(b) == 2) ||
            fail("malformed-file", "Wire $i of this format-1 document has an unreadable endpoint.")
        wires[string(get(w, "id", "w$i"))] = Dict{String, Any}(
            "from" => Dict{String, Any}("block" => String(a[1]), "port" => String(a[2])),
            "to" => Dict{String, Any}("block" => String(b[1]), "port" => String(b[2])))
    end
    ex = asdict(get(d, "experiment", nothing))
    haskey(d, "stopTime") && (ex["tStop"] = pop!(d, "stopTime"))
    d["blocks"], d["wires"], d["layout"], d["experiment"] = blocks, wires, layout, ex
    return d
end

const MIGRATIONS = Dict{Int, Function}(1 => migrate_1_to_2!)

function migrate(d, v::Int)
    while v < FORMAT_VERSION
        haskey(MIGRATIONS, v) ||
            fail("no-migration", "Format version $v is no longer supported.")
        d = MIGRATIONS[v](d)
        v += 1
        d["formatVersion"] = v
    end
    return d
end

# ---------------------------------------------------------------- writing

function graphtodict(g::Graph)
    blocks = Dict{String, Any}()
    for (id, b) in g.blocks
        d = Dict{String, Any}("type" => b.type, "version" => b.version, "name" => b.name)
        isempty(b.params) || (d["params"] = b.params)
        b.graph === nothing || (d["graph"] = graphtodict(b.graph))
        blocks[id] = merge(b.extra, d)
    end
    wires = Dict{String, Any}(id => merge(w.extra,
                                  Dict{String, Any}(
                                      "from" => Dict("block" => w.from[1], "port" =>
                                          w.from[2]),
                                      "to" =>
                                          Dict("block" => w.to[1], "port" => w.to[2])))
    for (id, w) in g.wires)
    return Dict{String, Any}("blocks" => blocks, "wires" => wires)
end

function todict(m::Model)
    merge(m.extra,
        graphtodict(m.graph),
        Dict{String, Any}("format" => FORMAT_NAME, "formatVersion" => FORMAT_VERSION,
            "id" => m.id, "name" => m.name, "description" => m.description,
            "layout" => m.layout, "experiment" => m.experiment))
end

"Deterministic JSON: sorted keys, shortest round-trip numbers, one item per line."
canonical(x) = sprint(io -> writecanonical(io, x, 0)) * "\n"

isflat(x) = !(x isa AbstractDict) && !(x isa AbstractVector && !isempty(x))
function writecanonical(io, x, ind)
    pad = "  "^(ind + 1)
    if x isa AbstractDict
        isempty(x) && return print(io, "{}")
        ks = sort!(collect(keys(x)); by = String)
        small = length(ks) <= 2 && all(k -> isflat(x[k]), ks) && ind > 0
        print(io, small ? "{ " : "{\n")
        for (i, k) in enumerate(ks)
            small || print(io, pad)
            print(io, JSON.json(String(k)), ": ")
            writecanonical(io, x[k], ind + 1)
            i < length(ks) && print(io, small ? ", " : ",")
            small || print(io, "\n")
        end
        print(io, small ? " }" : "  "^ind * "}")
    elseif x isa AbstractVector || x isa Tuple
        if all(isflat, x)
            print(io, "[")
            for (i, v) in enumerate(x)
                i > 1 && print(io, ", ")
                writecanonical(io, v, ind)
            end
            print(io, "]")
        else
            print(io, "[\n")
            for (i, v) in enumerate(x)
                print(io, pad)
                writecanonical(io, v, ind + 1)
                print(io, i < length(x) ? ",\n" : "\n")
            end
            print(io, "  "^ind, "]")
        end
    elseif x isa Bool || x === nothing
        print(io, x === nothing ? "null" : x)
    elseif x isa AbstractFloat
        isfinite(x) || throw(ArgumentError("model documents cannot contain $x"))
        isinteger(x) && abs(x) < 1e15 ? print(io, Int64(x)) : print(io, Float64(x))
    elseif x isa Integer
        print(io, x)
    else
        print(io, JSON.json(string(x)))
    end
end

"Write `text` so that an interruption leaves either the old or the new file, never a torn one."
function atomicwrite(path::AbstractString, data)
    mkpath(dirname(abspath(path)))
    tmp = string(path, ".tmp-", getpid(), "-", string(rand(UInt32); base = 16))
    try
        open(tmp, "w") do io
            write(io, data)
            flush(io)
        end
        isfile(path) && cp(path, path * ".bak"; force = true)
        mv(tmp, path; force = true)
    finally
        isfile(tmp) && rm(tmp; force = true)
    end
    return path
end

"Save a model atomically, keeping the previous version as `<file>.bak`."
savemodel(path::AbstractString, m::Model) = atomicwrite(path, canonical(todict(m)))

digest(s) = bytes2hex(sha256(s))

"Digest of everything that can affect results. Layout, names and descriptions are excluded."
function mathdigest(m::Model)
    strip!(g) = (for b in values(g["blocks"])
            delete!(b, "name")
            haskey(b, "graph") && strip!(b["graph"])
        end; g)
    return digest(canonical(Dict{String, Any}(
        "graph" => strip!(deepcopy(graphtodict(m.graph))), "experiment" => m.experiment)))
end
