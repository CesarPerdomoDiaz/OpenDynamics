# One set of operations with several entry points: the command line, the MCP server and the editor's shared
# session all call these. Each takes a dictionary and returns one. Files are read and written only inside the
# workspace, and nothing here can reach the network or run code found in a model.

mutable struct Service
    workspace::String
    readonly::Bool
    runs::Dict{String, RunResult}
    order::Vector{String}
    counter::Int
    anywhere::Bool              # a person at the command line may name any file; an agent stays in its workspace
    studio::Any                 # connection to an open editor, or nothing
    lock::ReentrantLock
end
function Service(workspace = pwd(); readonly = false, anywhere = false)
    Service(abspath(workspace), readonly, Dict{String, RunResult}(),
        String[], 0, anywhere, nothing, ReentrantLock())
end

struct Tool
    name::String
    title::String
    doc::String
    schema::Dict{String, Any}
    writes::Bool
    run::Function               # (service, arguments) -> Dict
end

# short forms for JSON schemas
function prop(type, doc; kw...)
    merge(Dict{String, Any}("type" => type, "description" => doc),
        Dict{String, Any}(String(k) => v for (k, v) in kw))
end
function object(props, required = String[])
    Dict{String, Any}("type" => "object", "properties" => Dict{String, Any}(props),
        "required" => collect(String, required), "additionalProperties" => false)
end
const MODELARG = "model" => prop("string",
    "Path of a model file (.od.json) in the workspace, or \"studio\" for the diagram open in a paired editor.")
const EXPERIMENTARG = "experiment" => Dict{String, Any}(
    "description" => "The checks to use: an experiment object, or the path of an experiment file. Leave it out to use the checks stored in the model.",
    "type" => ["object", "string"])

revisionof(m::Model) = first(digest(canonical(todict(m))), 12)

function insidews(s::Service, rel)
    p = normpath(isabspath(rel) ? String(rel) : joinpath(s.workspace, rel))
    s.anywhere && return p
    root = normpath(s.workspace)
    (p == root || startswith(p,
        endswith(root, Base.Filesystem.path_separator) ? root :
        root * Base.Filesystem.path_separator)) ||
        fail("outside-workspace", "$rel lies outside the workspace $root.")
    # a link inside the workspace must not lead out of it
    q = p
    while !ispath(q) && dirname(q) != q
        q = dirname(q)
    end
    rp, rr = realpath(q), realpath(root)
    (rp == rr || startswith(rp, endswith(rr, Base.Filesystem.path_separator) ? rr :
                    rr * Base.Filesystem.path_separator)) ||
        fail("outside-workspace", "$rel leads outside the workspace.")
    return p
end
modelpath(s, rel) = insidews(s, endswith(rel, ".json") ? rel : rel * ".od.json")
function getmodel(s::Service, a)
    name = string(get(a, "model", ""))
    isempty(name) && fail("missing-argument", "Name the model.")
    name == "studio" && return studiomodel(s)
    p = modelpath(s, name)
    isfile(p) || fail("missing-file",
        "There is no model $name.";
        hint = (l = modelfiles(s);
            isempty(l) ?
            "The workspace contains no models yet. edit_model with \"create\": true makes one." :
            "Models: $(join(first(l, 12), ", ")).$(startswith(didyoumean(name, l), "Did") ? " " * didyoumean(name, l) : "")"))
    return loadmodel(p)
end
function modelfiles(s)
    sort!([replace(relpath(joinpath(r, f), s.workspace), '\\' => '/')
           for (r, _, fs) in walkdir(s.workspace; onerror = e -> nothing)
           for f in fs if endswith(f, ".od.json")])
end
function getexperiment(s::Service, a, m)
    e = get(a, "experiment", nothing)
    e isa AbstractDict && return parseexperiment(e)
    e isa AbstractString && return loadexperiment(insidews(s, e))
    return something(modelchecks(m), Some(nothing)) === nothing ?
           fail("no-checks",
        "The model stores no checks and none were given.";
        hint = "Give \"experiment\": {\"checks\": [...]}, or store checks with the edit {\"op\": \"checks\", \"set\": {...}}. The guide topic \"checks\" lists the kinds.") :
           modelchecks(m)
end
function diagnosticsof(ds)
    [filter(
         p -> !(p.second isa Union{AbstractString, AbstractVector} &&
                isempty(p.second)), todict(d)) for d in ds]
end

function keeprun!(s::Service, r)
    lock(s.lock) do
        s.counter += 1
        id = "run-$(s.counter)"
        s.runs[id] = r
        push!(s.order, id)
        length(s.order) > 20 && delete!(s.runs, popfirst!(s.order))
        return id
    end
end
function getrun(s::Service, id)
    lock(() -> get(s.runs, string(id), nothing), s.lock) |>
    r -> r === nothing ?
         fail("unknown-run", "There is no run \"$id\".";
        hint = "The last 20 runs are kept: $(join(s.order, ", ")).") : r
end

# ---------------------------------------------------------------- the operations

"Block types that were probably meant: by spelling, else by the words in the name."
function likelyblocks(type)
    s = didyoumean(type, keys(REGISTRY))
    isempty(s) && (s = didyoumean(split(string(type), '.')[end], keys(REGISTRY)))
    isempty(s) || return s
    found = findblocks(nothing,
        Dict{String, Any}("query" =>
            replace(split(string(type), '.')[end], r"[_\W]+" => " ")))["blocks"]
    return isempty(found) ? "Search the library with find_blocks." :
           "Perhaps $(join((q["type"] for q in first(found, 3)), ", "))."
end
function describeblock(type)
    dd = blockdef(type)
    dd === nothing &&
        fail("unknown-block", "There is no block type \"$type\"."; hint = likelyblocks(type))
    ins, outs = dd.ports(defaultparams(dd))
    f(q) = filter(p -> p.second != "" && p.second !== nothing && p.second !== false,
        Dict{String, Any}("name" => String(q.name),
            "label" => q.label == String(q.name) ? "" : q.label,
            "unit" =>
                startswith(q.unit, "~") ? "same as the other ports marked with it" : q.unit,
            "kind" => q.kind === :signal ? "" : String(q.kind),
            "values" => q.width > 1 ? q.width : nothing,
            "optional" => q.optional,
            "internal" => q.probe,
            "doc" => q.doc))
    prms = [filter(
                p -> p.first == "default" ||
                     !(p.second === nothing || p.second == "" || p.second == String[]),
                Dict{String, Any}("name" => String(q.name), "label" => q.label,
                    "default" => jsonable(q.default), "unit" => q.unit,
                    "kind" => String(q.kind), "options" => q.options,
                    "min" => finite(q.min), "max" => finite(q.max), "doc" => q.doc))
            for q in dd.params]
    eq = try
        dd.equations(Inst("b", dd.title, dd, defaultparams(dd)))
    catch
        String[]
    end
    return Dict{String, Any}(
        "type" => dd.type, "title" => dd.title, "category" => dd.category,
        "doc" => dd.doc, "inputs" => f.([q for q in ins if !q.hidden]),
        "outputs" => f.([q for q in outs if !q.hidden]),
        "parameters" => prms, "equations" => eq, "provider" => dd.origin,
        "example" => Dict{String, Any}("op" => "add_block",
            "id" => replace(split(dd.type, '.')[end], r"[^A-Za-z0-9_]" => "_"),
            "type" => dd.type,
            "params" => Dict{String, Any}(String(q.name) => jsonable(q.default)
            for q in first(
                [q
                 for q in dd.params
                 if q.kind in (:real, :vector, :string, :enum) &&
                    !occursin('\n', string(q.default))], 2))))
end
function findblocks(s, a)
    haskey(a, "type") && return describeblock(string(a["type"]))
    words = split(lowercase(string(get(a, "query", ""))))
    score(dd) = sum(
        (occursin(w, lowercase(dd.type * " " * dd.title)) ? 3 :
         occursin(w, lowercase(dd.category)) ? 2 : occursin(w, lowercase(dd.doc)) ? 1 : 0
        for w in words);
        init = 0)
    list = sort!(collect(values(REGISTRY)); by = dd -> (-score(dd), dd.category, dd.type))
    isempty(words) || (list = first([dd for dd in list if score(dd) > 0], 12))
    names(ps) = join((String(q.name) for q in ps if !q.hidden && !q.probe), ", ")
    rows = [(io = dd.ports(defaultparams(dd));
                Dict{String, Any}("type" => dd.type, "title" => dd.title,
                    "category" => dd.category, "inputs" => names(io[1]),
                    "outputs" => names(io[2]), "doc" => first(split(dd.doc, ". "))))
            for dd in list]
    return Dict{String, Any}("blocks" => rows,
        "count" => length(rows),
        "next" => "Call find_blocks with \"type\" for parameters, equations and an example.")
end

function readmodel_(s, a)
    m = getmodel(s, a)
    get(a, "format", "outline") == "json" &&
        return Dict{String, Any}("revision" => revisionof(m), "model" => todict(m))
    ds = check(m)
    return Dict{String, Any}("revision" => revisionof(m),
        "outline" =>
            outline(m; focus = string(get(a, "focus", "")), depth = Int(get(a, "depth", 1))),
        "problems" => diagnosticsof(ds),
        "ready" => !haserrors(ds))
end

function editmodel(s, a)
    name = string(a["model"])
    name == "studio" &&
        fail("needs-review", "The diagram in the editor belongs to the person using it.";
            hint = "Use propose_change; they see the change with its evidence and decide.")
    s.readonly && get(a, "dry_run", false) != true &&
        fail("read-only", "This session may not change files.";
            hint = "Set \"dry_run\": true to see what the edits would do.")
    p = modelpath(s, name)
    old = if isfile(p)
        loadmodel(p)
    elseif get(a, "create", false) == true
        q = Model(replace(basename(p), ".od.json" => ""))
        q.basedir = dirname(p)
        q
    else
        getmodel(s, a)
    end
    if haskey(a, "base_revision") && isfile(p) && a["base_revision"] != revisionof(old)
        fail("changed-meanwhile",
            "$name is now at revision $(revisionof(old)), not $(a["base_revision"]).";
            hint = "Read the model again and repeat the edits on the new revision.")
    end
    m = applyedits(old, a["edits"])
    ds = check(m)
    changes = comparemodels(old, m)
    dry = get(a, "dry_run", false) == true
    dry || (mkpath(dirname(p)); savemodel(p, m))
    return Dict{String, Any}(
        "saved" => !dry, "model" => replace(relpath(p, s.workspace), '\\' => '/'),
        "revision" => revisionof(m),
        "changes" => [c["text"] for c in changes if !c["cosmetic"]],
        "problems" => diagnosticsof(ds),
        "ready" => !haserrors(ds), "layout" => layoutfaults(m),
        "next" =>
            haserrors(ds) ? "Fix the problems, then verify." :
            modelchecks(m) === nothing ?
            "The model can run. State what it must do as checks, and call verify: a run that finishes proves little." :
            "Call verify.")
end

function summarise(r::RunResult, names)
    return [begin
                v = r[n]
                k = signalindex(r, n)
                i, j = argmin(v), argmax(v)
                Dict{String, Any}(
                    "signal" => n, "unit" => r.signals[k].unit, "start" => finite(v[1]),
                    "end" => finite(v[end]), "min" => finite(v[i]),
                    "tmin" => r.t[i], "max" => finite(v[j]), "tmax" => r.t[j])
            end
            for n in names]
end
loadflow_(s, a) = checkedflow(getmodel(s, a))
"The load flow, or the reason why there is none."
function checkedflow(m::Model)
    wrong = filter(d -> d.severity === :error, check(m))
    isempty(wrong) || throw(ModelError(wrong))
    f = loadflow(m)
    f === nothing && fail("no-grid", "The model has no drawn grid.";
        hint = "Use the blocks grid.bus, grid.line and the others whose type begins with grid.")
    return f
end
function simulate_(s, a)
    m = withparams(getmodel(s, a), asdict(get(a, "set", nothing)))
    r = simulate(m; (Symbol(k) => v
    for (k, v) in checksettings(get(a, "settings", nothing)))...)
    id = keeprun!(s, r)
    asked = String.(get(a, "signals", String[]))
    for q in asked
        haskey(r, q) || fail("unknown-signal",
            "There is no signal \"$q\".";
            hint = (h = didyoumean(q, keys(r.index));
                isempty(h) ?
                "Signals: $(join(first(sort!(collect(keys(r.index))), 30), ", "))." : h))
    end
    names = isempty(asked) ? first([q.name for q in r.signals if !q.probe], 24) : asked
    d = Dict{String, Any}("run" => id,
        "status" => String(r.status),
        "message" => r.message,
        "signals" => summarise(r, names),
        "events" =>
            [Dict{String, Any}("t" => q.t, "block" => q.block, "message" => q.message)
             for q in first(r.events, 12)],
        "eventCount" => length(r.events),
        "revision" => first(mathdigest(m), 12), "warnings" => r.warnings,
        "samples" => length(r.t),
        "note" => "Extremes are read from recorded samples. A finished run is no evidence that the model is right; use verify for limits.")
    isempty(r.ledger) || (
        d["energy"] = Dict{String, Any}(k => r.ledger[k]
        for k in ("input", "served", "export", "loss", "storedChange",
            "unserved", "curtailed", "relativeResidual"));
        d["energy"]["flows"] = Dict{String, Any}(string(q["block"], ".", q["name"]) =>
                                                     q["energy"]
        for q in r.ledger["flows"] if q["role"] != "info"); d["energy"]["unit"] = "J")
    length(r.signals) > length(names) && isempty(asked) &&
        (d["moreSignals"] = [q.name for q in r.signals if !(q.name in names)])
    return d
end

function readsignal(s, a)
    r = getrun(s, a["run"])
    names = String.(a["signals"] isa AbstractString ? [a["signals"]] : a["signals"])
    for q in names
        haskey(r, q) ||
            fail("unknown-signal", "Run $(a["run"]) has no signal \"$q\"."; hint = didyoumean(q, keys(r.index)))
    end
    lo, hi = Float64(get(a, "from", r.t[1])), Float64(get(a, "to", r.t[end]))
    n = clamp(Int(get(a, "points", 40)), 2, 500)
    d = Worker.decimate(r, [signalindex(r, q) for q in names], lo, hi, n)
    f(v) = round(v; sigdigits = 6)
    return Dict{String, Any}("t" => f.(d["t"]),
        "values" => Dict{String, Any}(names[k] => f.(d["v"][k]) for k in eachindex(names)),
        "units" => Dict{String, Any}(q => r.signals[signalindex(r, q)].unit for q in names),
        "complete" => d["full"],
        "events" =>
            [Dict{String, Any}("t" => q.t, "block" => q.block, "message" => q.message)
             for q in first([q for q in r.events if lo <= q.t <= hi], 20)])
end

function compactchecks(r)
    f(c) = filter(
        p -> !(p.second === nothing || p.second == "" || p.second == [] ||
               p.first in ("relativeMargin", "title") ||
               (p.first == "set" && isempty(p.second))),
        c)
    q = merge(r, Dict{String, Any}("checks" => f.(r["checks"])))
    haskey(q, "detail") &&
        (q["detail"] = [merge(s, Dict{String, Any}("checks" => f.(s["checks"])))
                        for s in q["detail"]])
    delete!(q, "versions")
    delete!(q, "seconds")
    delete!(q, "format")
    delete!(q, "formatVersion")
    return q
end
function verify_(s, a)
    m = getmodel(s, a)
    r = compactchecks(verify(m, getexperiment(s, a, m); detail = get(a, "detail", false) ==
                                                                 true))
    r["next"] = r["status"] == "passed" ?
                "Call check_strength once: it tells whether these checks would notice typical mistakes." :
                r["status"] == "failed" ?
                "Call explain_check for a failed check to see which parameters move it, or simulate with the counterexample's \"set\" and read_signal around its time." :
                r["status"] == "inconclusive" ?
                "The margin is too small to decide. Change the design, not the check." :
                "Fix what is invalid first; nothing was shown."
    return r
end
function strength_(s, a)
    m = getmodel(s, a)
    r = strength(m, getexperiment(s, a, m))
    r["missed"] = [Dict{String, Any}(
                       "mistake" => q["mistake"], "changesMost" => q["changed"]["signal"],
                       "at" => q["changed"]["at"], "from" => finite2(q["changed"]["from"]),
                       "to" => finite2(q["changed"]["to"])) for q in first(r["missed"], 15)]
    delete!(r, "caughtList")
    return r
end
finite2(x) = x isa Real && isfinite(x) ? round(x; sigdigits = 5) : nothing
function explain_(s, a)
    m = getmodel(s, a)
    r = explaincheck(m, getexperiment(s, a, m), string(a["check"]))
    r["check"] = only(compactchecks(Dict{String, Any}("checks" => [r["check"]]))["checks"])
    return r
end
function sweep_(s, a)
    m = getmodel(s, a)
    e = getexperiment(s, a, m)
    r = sweep(m, e, a["over"])
    f(x) = x === nothing ? nothing : round(x; sigdigits = 5)
    ids = [c["id"] for c in r["checks"]]
    rows = [Dict{String, Any}("set" => q["set"],
                "status" => q["status"],
                "measured" => Dict{String, Any}(ids[i] => f(q["measured"][i])
                for i in eachindex(ids)),
                "failed" =>
                    [ids[i] for i in eachindex(ids) if q["statuses"][i] != "passed"])
            for q in r["rows"]]
    n = Int(get(a, "rows", 60))
    order = sortperm(rows; by = q -> length(q["failed"]), alg = MergeSort)
    return Dict{String, Any}("count" => r["count"], "passing" => r["passing"],
        "rows" => length(rows) <= n ? rows : rows[order[1:n]],
        "omitted" => max(0, length(rows) - n))
end
function limits_(s, a)
    m = getmodel(s, a)
    e = getexperiment(s, a, m)
    length(a["over"]) == 1 || fail("bad-argument",
        "find_limits searches in one parameter at a time.";
        hint = "For example \"over\": {\"load.final\": [0, 5000]}. Use tune for several.")
    k, range = first(a["over"])
    range isa AbstractVector ||
        fail("bad-argument", "Give the range of $k as [lowest, highest].")
    r = findlimits(m, e, String(k), range; points = Int(get(a, "points", 17)))
    r["next"] = r["status"] == "none-pass" ?
                "Read which check fails at the closest value. Try another range, or explain_check." :
                r["status"] == "all-pass" ? "Widen the range to find a limit." :
                "The model is unchanged. A value at its limit has no reserve."
    return r
end
"Measured data: a CSV file in the workspace, or numbers given in place."
function getdata(s, a)
    d = a["data"]
    d isa AbstractDict && return inlinerecording(asdict(d))
    p = insidews(s, d)
    isfile(p) || fail("missing-file",
        "There is no file $d.";
        hint = "Give the path of a CSV file, or the data as {\"t\": [...], \"columns\": {\"name\": [...]}}.")
    filesize(p) <= 64 * 2^20 || fail("bad-data", "Data files above 64 MiB are refused.")
    return readrecording(read(p, String))
end
function checksettings(a)
    for k in keys(asdict(a))
        k in SETTINGS ||
            fail("bad-setting", "There is no run setting \"$k\"."; hint = didyoumean(k, SETTINGS))
    end
    return asdict(a)
end
function fit_(s, a)
    m, d = getmodel(s, a), getdata(s, a)
    r = fitdata(m, d, a["parameters"]; signals = get(a, "signals", Dict{String, Any}()),
        noise = get(a, "noise", Dict{String, Any}()),
        set = get(a, "set", Dict{String, Any}()),
        settings = checksettings(get(a, "settings", Dict{String, Any}())),
        each = get(a, "each", false) == true, seed = Int(get(a, "seed", 1)))
    haskey(r, "ranking") &&
        (r["ranking"] = [filter(
                             p -> !(p.second === nothing || p.second === false ||
                                    p.second == ""), q) for q in r["ranking"]])
    r["next"] = r["status"] == "fitted" ?
                "The model is unchanged. Apply \"edits\" to use these values, then verify. If you can, test the fitted model on a recording it has not seen." :
                r["status"] == "undetermined" ?
                "Do not use values the data do not determine. Read the notes." :
                r["status"] == "unexplained" ?
                "Something in the model or in the match of columns and signals differs from reality in another way. Look at the columns that are not explained before using the values." :
                "Read the message."
    return r
end
function tune_(s, a)
    m = getmodel(s, a)
    e = getexperiment(s, a, m)
    haskey(a, "tunable") &&
        (e = parseexperiment(merge(e, Dict{String, Any}("tunable" => a["tunable"]))))
    haskey(a, "objective") &&
        (e = parseexperiment(merge(e, Dict{String, Any}("objective" => a["objective"]))))
    r = tune(m, e; evaluations = clamp(Int(get(a, "evaluations", 400)), 20, 20_000),
        seed = Int(get(a, "seed", 1)))
    q = Dict{String, Any}(k => r[k]
    for k in ("status", "set", "start", "objective", "valueBefore", "valueAfter", "evaluations", "notes"))
    q["checks"] = [Dict{String, Any}("id" => c["id"], "status" => c["status"], "message" =>
                       c["message"]) for c in r["after"]["checks"]]
    r["holdout"] === nothing || (q["holdout"] = Dict{String, Any}(
        "status" => r["holdout"]["status"], "summary" => r["holdout"]["summary"]))
    q["edits"] = [Dict{String, Any}("op" => "set", "param" => k, "value" =>
                      round(v; sigdigits = 4))
                  for (k, v) in sort!(collect(r["set"]); by = first)]
    q["next"] = r["status"] == "no-solution" ?
                "Read the notes. Widen the ranges and search again before you call the demands impossible." :
                "The model is unchanged. Apply \"edits\" if you want these values, then verify again: they are rounded."
    return q
end
function compare_(s, a)
    haskey(a, "runs") || haskey(a, "models") ||
        fail("missing-argument", "compare needs \"models\" (two paths) or \"runs\" (two run ids).")
    length(get(a, "runs", get(a, "models", []))) == 2 ||
        fail("bad-argument", "compare takes exactly two.")
    if haskey(a, "runs")
        x, y = getrun(s, a["runs"][1]), getrun(s, a["runs"][2])
        rows = Dict{String, Any}[]
        for q in x.signals
            haskey(y, q.name) || continue
            u, v = x[q.name], y[q.name]
            ts = range(max(x.t[1], y.t[1]), min(x.t[end], y.t[end]); length = 1000)
            d, k = findmax(abs(sampleat(x.t, u, t) - sampleat(y.t, v, t)) for t in ts)
            push!(rows,
                Dict{String, Any}(
                    "signal" => q.name, "largestDifference" => d, "at" => ts[k],
                    "relative" => d / max(maximum(abs, u), 1e-12),
                    "endDifference" => v[end] - u[end]))
        end
        sort!(rows; by = q -> -q["relative"])
        return Dict{String, Any}("signals" => first(rows, 20), "equal" =>
            all(q -> q["relative"] < 1e-9, rows))
    end
    x, y = getmodel(s, Dict("model" => a["models"][1])),
    getmodel(s, Dict("model" => a["models"][2]))
    c = comparemodels(x, y)
    return Dict{String, Any}("changes" => [q["text"] for q in c if !q["cosmetic"]],
        "cosmetic" => count(q -> q["cosmetic"], c),
        "edits" => editsof(filter(q -> !q["cosmetic"], c)),
        "equal" => all(q -> q["cosmetic"], c))
end
function listmodels(s, a)
    Dict{String, Any}("workspace" => s.workspace,
        "models" => [(m = try
                 loadmodel(joinpath(s.workspace, f))
             catch
                 nothing
             end;
             m === nothing ? Dict{String, Any}("path" => f, "unreadable" => true) :
             Dict{String, Any}("path" => f,
                 "name" => m.name,
                 "description" => m.description,
                 "blocks" => length(m.graph.blocks),
                 "checks" =>
                     length(get(asdict(get(m.extra, "checks", nothing)), "checks", []))))
         for f in first(modelfiles(s), 200)],
        "experiments" => sort!([replace(relpath(joinpath(r, f), s.workspace), '\\' => '/')
               for (r, _, fs) in walkdir(s.workspace; onerror = e -> nothing)
               for f in fs if endswith(f, ".od-exp.json")]))
end

# ---------------------------------------------------------------- the diagram open in an editor

function studiocall(s::Service, method, params)
    s.studio === nothing ?
    fail("no-studio",
        "No editor has invited an agent.";
        hint = "Ask the person to choose Agent › Invite an agent in OpenDynamics Studio. Files in the workspace can be used without it.") :
    s.studio(method, params)
end
function studiomodel(s)
    d = studiocall(s, "shared.read", Dict{String, Any}())
    m = modelfromdict(d["model"])
    return m
end
function proposechange(s, a)
    s.readonly && fail("read-only", "This session may not propose changes.")
    return studiocall(s,
        "shared.propose",
        Dict{String, Any}("edits" => a["edits"], "intent" => a["intent"],
            "base" => get(a, "base_revision", nothing),
            "experiment" => get(a, "experiment", nothing),
            "author" => get(a, "author", "agent")))
end

const EDITSCHEMA = Dict{String, Any}("type" => "array",
    "minItems" => 1,
    "description" => "Edits, applied in order, all or none. The guide topic \"edits\" lists the fields of each.",
    "items" => Dict{String, Any}("type" => "object",
        "required" => ["op"],
        "properties" => Dict{String, Any}(
            "op" => Dict{String, Any}("enum" => [q.op for q in EDITS]), "id" =>
                prop("string", "block id"),
            "type" => prop("string", "block type"),
            "name" => prop("string", "name shown on the diagram"),
            "params" => prop("object", "parameters of a new block"),
            "param" => prop("string", "block.parameter"),
            "value" =>
                Dict{String, Any}("description" => "new value; {\"value\": 20, \"unit\": \"ms\"} converts"), "from" =>
                prop("string", "block.port"),
            "to" => prop("string", "block.port"),
            "replace" => prop("boolean", "replace the wire already there"),
            "at" => prop("array", "[x, y]"),
            "set" =>
                Dict{String, Any}("description" => "run settings, or the experiment to store"),
            "description" => prop("string", "text"))))

const TOOLS = [
    Tool("guide",
        "Guide",
        "How to work with OpenDynamics. Read \"start\" once before anything else. Topics: start, edits, checks, search, data, energy, shell, blocks, units, studio, limits.",
        object(["topic" => prop("string",
            "the topic";
            enum = ["start", "edits", "checks", "search", "data", "energy",
                "shell", "blocks", "units", "studio", "limits"])]),
        false,
        (s, a) -> Dict{String, Any}("text" => guidetext(string(get(a, "topic", "start"))))),
    Tool("find_blocks",
        "Find blocks",
        "Search the block library, or describe one block type in full: ports, parameters with units and defaults, equations and an example.",
        object([
            "query" => prop("string", "words to look for; leave out to list everything"),
            "type" =>
                prop("string", "describe this block type in full, for example control.discrete_pid")]),
        false,
        findblocks),
    Tool("list_models", "List models",
        "List the models and experiment files in the workspace.",
        object([]), false, listmodels),
    Tool("read_model",
        "Read a model",
        "Show a model as a short text: blocks with the parameters that differ from the defaults, wires, checks and problems. `focus` limits a large model to one block and its neighbours.",
        object(
            [MODELARG,
                "focus" => prop("string", "a block id"),
                "depth" =>
                    prop("integer", "how many wires away from the focus"; minimum = 0),
                "format" =>
                    prop("string", "outline, or json for the complete document"; enum = [
                        "outline", "json"])],
            ["model"]),
        false,
        readmodel_),
    Tool("edit_model",
        "Edit a model file",
        "Apply edits to a model file, all or none, and report what changed and any problems. Blocks without a position are placed automatically. The previous version is kept as a .bak file.",
        object(
            [MODELARG,
                "edits" => EDITSCHEMA,
                "create" => prop("boolean", "make the file if it does not exist"),
                "base_revision" =>
                    prop("string", "refuse if the model is no longer at this revision"),
                "dry_run" => prop("boolean", "show the outcome without saving")],
            ["model", "edits"]),
        true,
        editmodel),
    Tool("load_flow",
        "Load flow",
        "The voltages at the start in a drawn grid with phasors (blocks grid.*), and the power of lines, transformers, machines and stiff grids in MW and Mvar. It is found again after every change; a run begins from it.",
        object([MODELARG], ["model"]),
        false,
        loadflow_),
    Tool("simulate",
        "Simulate",
        "Run a model and summarise its signals. `set` replaces parameters and `settings` run settings for this run only.",
        object(
            [MODELARG,
                "set" => prop("object", "for example {\"pi.Kp\": 0.5}"),
                "settings" => prop("object", "for example {\"tStop\": 20}"),
                "signals" =>
                    prop("array", "signals to report, written block.port"; items = Dict("type" => "string"))],
            ["model"]),
        false,
        simulate_),
    Tool("read_signal",
        "Read a signal",
        "Values of signals from an earlier run in a time window, with the events in it.",
        object(
            ["run" => prop("string", "run id returned by simulate"),
                "signals" =>
                    prop("array", "signal names"; items = Dict("type" => "string")),
                "from" => prop("number", "s"),
                "to" => prop("number", "s"),
                "points" =>
                    prop("integer", "at most this many points, 40 unless stated"; minimum = 2, maximum = 500)],
            ["run", "signals"]),
        false,
        readsignal),
    Tool("verify",
        "Verify",
        "Judge a model against checks in every scenario. Each verdict is passed, failed, inconclusive or invalid, with the measured value, its margin and its numerical uncertainty, and the worst scenario as a counterexample.",
        object(
            [
                MODELARG, EXPERIMENTARG, "detail" =>
                    prop("boolean", "report every scenario")], ["model"]),
        false,
        verify_),
    Tool("check_strength",
        "Check the checks",
        "Make typical mistakes in a passing model one at a time (reversed signs, missing limits, unit slips, slow sampling) and report which ones the checks do not notice.",
        object([MODELARG, EXPERIMENTARG], ["model"]),
        false,
        strength_),
    Tool("explain_check",
        "Explain a check",
        "Show which parameters move the measured value of a check, by how much, and in which direction they help.",
        object([MODELARG, EXPERIMENTARG, "check" => prop("string", "id of the check")], [
            "model", "check"]),
        false,
        explain_),
    Tool("sweep",
        "Sweep",
        "Evaluate the checks over a grid of parameter values.",
        object(
            [MODELARG,
                EXPERIMENTARG,
                "over" =>
                    prop("object", "parameters with lists of values, for example {\"pi.Kp\": [0.1, 0.2, 0.5]}"),
                "rows" => prop("integer", "rows to return, best first; 60 unless stated")],
            ["model", "over"]),
        false,
        sweep_),
    Tool("find_limits",
        "Find limits",
        "Where in a range of one parameter does every check pass in every scenario? Returns the permitted values with their exact limits, and which check fails beyond each limit. Use it for the largest load or the smallest component that still meets the demands.",
        object(
            [MODELARG,
                EXPERIMENTARG,
                "over" =>
                    prop("object", "one parameter with its range, for example {\"load.final\": [0, 5000]}"),
                "points" => prop("integer",
                    "values tried before the limits are narrowed down; 17 unless stated";
                    minimum = 3,
                    maximum = 1000)],
            ["model", "over"]),
        false,
        limits_),
    Tool("fit",
        "Fit to data",
        "Find parameter values with which the model reproduces measured data, with 95 % intervals, and judge whether the data determine them and whether the model explains the data. With \"each\" the parameters are fitted one at a time and ranked: which single change explains the data? Does not change the model.",
        object(
            [MODELARG,
                "data" => Dict{String, Any}("type" => ["string", "object"],
                    "description" => "path of a CSV file (first line: names, first column: time in s), or {\"t\": [...], \"columns\": {\"speed\": [...]}}"), "parameters" =>
                    Dict{String, Any}("type" => ["object", "array"],
                        "description" => "ranges, for example {\"motor.J\": [0.001, 0.1]}, or a list of names, each searched from a fifth to five times its value"),
                "signals" => prop("object",
                    "which signal or formula each column shows, for example {\"speed\": \"motor.w\"}; not needed for columns named like a signal"), "noise" =>
                    prop("object",
                        "standard deviation of the noise of every column, if known, for example {\"speed\": 0.2}"),
                "each" => prop("boolean", "fit one parameter at a time and rank them"),
                "set" => prop("object", "parameters as they were during the measurement"), "settings" =>
                    prop("object", "run settings for this fit"),
                "seed" => prop("integer", "1 unless stated")],
            ["model", "data", "parameters"]),
        false,
        fit_),
    Tool("tune",
        "Tune",
        "Search permitted parameter ranges for values that pass every check in every scenario and make one check best. Judged afresh, also on variations kept back from the search. Does not change the model.",
        object(
            [MODELARG,
                EXPERIMENTARG,
                "tunable" => prop("object", "ranges, for example {\"pi.Kp\": [0.01, 10]}"),
                "objective" => prop("object",
                    "{\"minimize\": check id} or {\"maximize\": check id}; without it the smallest margin is made as large as possible"),
                "evaluations" => prop("integer", "400 unless stated"),
                "seed" => prop("integer", "1 unless stated")],
            ["model"]),
        false,
        tune_),
    Tool("compare",
        "Compare",
        "What differs between two model files, or between two runs.",
        object([
            "models" => prop("array", "two model paths"; items = Dict("type" => "string"),
                minItems = 2, maxItems = 2),
            "runs" => prop("array", "two run ids"; items = Dict("type" => "string"),
                minItems = 2, maxItems = 2)]),
        false,
        compare_),
    Tool("propose_change",
        "Propose a change to the open diagram",
        "Offer edits to the person working in a paired editor. They see the change on the diagram next to checks before and after it, and accept or reject it. Nothing changes until they do.",
        object(
            ["edits" => EDITSCHEMA,
                "intent" =>
                    prop("string", "one or two sentences: what the change is for and what supports it"),
                "base_revision" =>
                    prop("string", "revision returned by read_model with model \"studio\""),
                EXPERIMENTARG,
                "author" => prop("string", "who proposes it")],
            ["edits", "intent"]),
        true,
        proposechange),
    Tool("proposal_status", "Status of proposals",
        "Whether proposals were accepted or rejected, with the reviewer's note.",
        object([]), false,
        (s, a) -> studiocall(s, "shared.proposals", Dict{String, Any}()))]
const TOOLOF = Dict(t.name => t for t in TOOLS)

function argumentlist(t::Tool)
    isempty(t.schema["properties"]) ? "none" :
    join(
        (string(k, k in t.schema["required"] ? "" : "?")
        for k in sort!(collect(keys(t.schema["properties"])); by = k -> (
            !(k in t.schema["required"]), k))),
        ", ")
end

"Check arguments against the schema of a tool, as far as is useful for a clear message."
function checkarguments(t::Tool, a)
    ps = t.schema["properties"]
    for k in keys(a)
        haskey(ps, k) || fail("bad-argument",
            "$(t.name) has no argument \"$k\".";
            hint = (s = didyoumean(k, keys(ps));
                (isempty(s) ? "" : s * " ") * "Arguments: $(argumentlist(t))."))
    end
    for k in t.schema["required"]
        haskey(a, k) ||
            fail("missing-argument", "$(t.name) needs \"$k\": $(get(ps[k], "description", ""))")
    end
    for (k, v) in a
        ty = get(ps[k], "type", nothing)
        ok(q) = q == "string" ? v isa AbstractString :
                q == "object" ? v isa AbstractDict :
                q == "array" ? v isa AbstractVector :
                q == "boolean" ? v isa Bool :
                q == "integer" ? v isa Integer && !(v isa Bool) :
                q == "number" ? v isa Real && !(v isa Bool) : true
        ty === nothing || (ty isa AbstractVector ? any(ok, ty) : ok(ty)) ||
            fail("bad-argument", "$(t.name): \"$k\" must be $(ty isa AbstractVector ? join(ty, " or ") : ty).")
        haskey(ps[k], "enum") && !(v in ps[k]["enum"]) &&
            fail("bad-argument", "$(t.name): \"$k\" must be one of $(join(ps[k]["enum"], ", ")).")
    end
end

"""
    calltool(service, name, arguments) -> (ok, dictionary)

Run an operation. Problems of the request or the model come back as data, never as an exception.
"""
function calltool(s::Service, name::AbstractString, args)
    t = get(TOOLOF, String(name), nothing)
    try
        t === nothing && fail("unknown-tool",
            "There is no operation \"$name\".";
            hint = (s = didyoumean(name, keys(TOOLOF));
                (isempty(s) ? "" : s * " ") *
                "Operations: $(join((t.name for t in TOOLS), ", ")).$(name in ("describe", "blocks") ? " To describe a block type use find_blocks with \"type\"." : "")"))
        a = asdict(args)
        checkarguments(t, a)
        return true, Base.invokelatest(t.run, s, a)::Dict{String, Any}
    catch e
        e isa Union{ModelError, ArgumentError, KeyError} || e isa TaskFailedException ||
            (e isa InterruptException && rethrow())
        return false, failure(e)
    end
end
function failure(e)
    if e isa ModelError
        d = e.diagnostics[findfirst(q -> q.severity === :error, e.diagnostics) |> k -> something(k, 1)]
        out = Dict{String, Any}("code" => d.code, "message" => d.message)
        isempty(d.hint) || (out["hint"] = d.hint)
        isempty(d.block) || (out["block"] = d.block)
        length(e.diagnostics) > 1 && (out["problems"] = diagnosticsof(e.diagnostics))
        return out
    end
    return Dict{String, Any}("code" => e isa ArgumentError ? "bad-argument" : "internal",
        "message" => first(sprint(showerror, e), 500))
end
