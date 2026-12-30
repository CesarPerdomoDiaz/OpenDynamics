# Extension packages. Nothing in a model file can install or load code: a package is used only after
# someone registers it with `plugin add`, which records it in a file outside any project.

function pluginfile()
    get(ENV, "OPENDYNAMICS_PLUGINS", joinpath(homedir(), ".opendynamics", "plugins.json"))
end
const PLUGIN_STATUS = Dict{String, Any}[]
pluginreport() = PLUGIN_STATUS

function readplugins()
    isfile(pluginfile()) ? get(parsejson(read(pluginfile(), String)), "plugins", Any[]) :
    Any[]
end
function writeplugins(list)
    atomicwrite(pluginfile(), canonical(Dict{String, Any}("plugins" => list)))
end

function pluginproject(path)
    f = joinpath(path, "Project.toml")
    isfile(f) || throw(ArgumentError("no Project.toml in $path"))
    t = Base.parsed_toml(f)
    haskey(t, "name") && haskey(t, "uuid") ||
        throw(ArgumentError("$f has no name and uuid"))
    return t
end

"Register a block package from a local folder."
function addplugin(path::AbstractString)
    path = abspath(path)
    t = pluginproject(path)
    list = filter(q -> q["name"] != t["name"], readplugins())
    push!(list,
        Dict{String, Any}("name" => t["name"], "uuid" => t["uuid"], "path" => path,
            "version" => get(t, "version", "0.0.0")))
    writeplugins(list)
    return t["name"]
end
function removeplugin(name::AbstractString)
    list = readplugins()
    keep = filter(q -> q["name"] != name, list)
    length(keep) == length(list) && throw(ArgumentError("no plugin named $name"))
    writeplugins(keep)
    return name
end

"""
    loadplugins!()

Load the registered packages. A failure is reported and leaves the others, and the built-in blocks,
usable. A package states the engine versions it supports in `[opendynamics] api` of its Project.toml.
"""
function loadplugins!()
    for st in PLUGIN_STATUS             # blocks of packages removed since the last call go away
        filter!(kv -> kv.second.origin != st["name"], REGISTRY)
    end
    empty!(PLUGIN_STATUS)
    for q in readplugins()
        st = Dict{String, Any}("name" => q["name"], "path" => q["path"], "ok" => false, "message" => "")
        push!(PLUGIN_STATUS, st)
        try
            isdir(q["path"]) ||
                throw(ArgumentError("the folder $(q["path"]) no longer exists"))
            t = pluginproject(q["path"])
            want = get(get(t, "opendynamics", Dict()), "api", nothing)
            want === nothing &&
                throw(ArgumentError("Project.toml does not state [opendynamics] api"))
            want == API_VERSION ||
                throw(ArgumentError("it was written for block API $want; this release provides $API_VERSION"))
            q["path"] in LOAD_PATH || push!(LOAD_PATH, q["path"])
            mod = Base.require(Base.PkgId(Base.UUID(q["uuid"]), q["name"]))
            PROVIDER[] = q["name"]
            try
                Base.invokelatest(getproperty(mod, :register))
            finally
                PROVIDER[] = ""
            end
            added = sort!([k for (k, dd) in REGISTRY if dd.origin == q["name"]])
            st["ok"], st["blocks"], st["version"] = true, added, get(t, "version", "")
        catch e
            filter!(kv -> kv.second.origin != q["name"], REGISTRY)     # nothing half-registered
            st["message"] = first(sprint(showerror, e), 500)
        end
    end
    return PLUGIN_STATUS
end
const API_VERSION = "1"
