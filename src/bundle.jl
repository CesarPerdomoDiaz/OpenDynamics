# Project bundles: a plain folder-in-a-file holding a model, its data files and one run's settings.
# The container is JSON with base64 members, so it opens with any tool and never contains programs.

const BUNDLE_FORMAT = "opendynamics-bundle"
const MAX_MEMBER = 64 * 2^20

"Write model, referenced profiles, replay script, licence text and run metadata to `path`."
function writebundle(path::AbstractString, m::Model, run = nothing)
    endswith(path, ".od-bundle") || (path *= ".od-bundle")
    files = Dict{String, Any}("model.od.json" => base64encode(canonical(todict(m))),
        "replay.jl" => base64encode(exportjulia(m)),
        "ATTRIBUTION.txt" =>
            base64encode("Exported from OpenDynamics Studio. Model text: $(isempty(m.description) ? "no description" : m.description)\nData files keep the licence stated by their authors.\n"))
    function go(g)
        for b in values(g.blocks)
            for v in values(b.params)
                v isa AbstractDict && haskey(v, "path") || continue
                rel = String(v["path"])
                resolveprofile(v, "", m.basedir)        # validates the path and digest
                files[replace(rel, '\\' => '/')] = base64encode(read(joinpath(m.basedir, rel)))
            end
            b.graph === nothing || go(b.graph)
        end
    end
    go(m.graph)
    doc = Dict{String, Any}("format" => BUNDLE_FORMAT, "formatVersion" => 1,
        "files" => files, "digest" => mathdigest(m))
    run === nothing ||
        (doc["run"] = Dict{String, Any}("status" => String(run.status), "meta" => run.meta))
    atomicwrite(path, JSON.json(doc))
    return Dict("path" => path, "files" => sort!(collect(keys(files))))
end

"Unpack a bundle into a new folder. Every path and size is checked before anything is written."
function extractbundle(path::AbstractString, dir::AbstractString)
    filesize(path) <= 4MAX_MEMBER || fail("bundle", "The bundle is too large.")
    doc = parsejson(read(path, String))
    (doc isa AbstractDict && get(doc, "format", "") == BUNDLE_FORMAT &&
     get(doc, "formatVersion", 0) == 1) ||
        fail("bundle", "This is not an OpenDynamics bundle.")
    files = get(doc, "files", nothing)
    files isa AbstractDict || fail("bundle", "The bundle lists no files.")
    length(files) <= 1000 || fail("bundle", "The bundle has too many files.")
    ispath(dir) && !isempty(readdir(dir)) &&
        fail("bundle", "The target folder is not empty.")
    out = Pair{String, Vector{UInt8}}[]
    for (rel, b64) in files
        parts = split(rel, '/')
        safe = !isempty(rel) && length(rel) < 200 &&
               !occursin(r"[\\:\x00-\x1f<>|?*\"]", rel) && !startswith(rel, "/") &&
               all(
                   q -> !(q in ("", ".", "..")) && !endswith(q, ".") &&
                        !occursin(r"^(con|prn|aux|nul|com\d|lpt\d)(\.|$)"i, q),
                   parts)
        safe ||
            fail("bundle", "The bundle contains the unsafe path $(repr(first(rel, 80))).")
        (b64 isa AbstractString && sizeof(b64) <= 4 * MAX_MEMBER ÷ 3 + 4) ||
            fail("bundle", "$rel is too large.")
        push!(out, String(rel) => base64decode(b64))
    end
    any(q -> q.first == "model.od.json", out) || fail("bundle", "The bundle has no model.")
    for (rel, data) in out
        f = joinpath(dir, split(rel, '/')...)
        mkpath(dirname(f))
        write(f, data)
    end
    return joinpath(dir, "model.od.json")
end
