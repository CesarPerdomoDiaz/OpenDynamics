# The numerical worker: one long-lived Julia process that owns models in flight and recorded runs.
# Protocol v1: one JSON object per line. Requests {id, method, params}; replies {id, result} or
# {id, error}; unsolicited {event, ...}. Every run result carries the run ID and model revision.
# It is part of the package so that its first answers are compiled at install time.
module Worker
using ..OpenDynamics, JSON
using Base.Threads: Atomic, @spawn
const OD = OpenDynamics
const REALOUT = Ref{IO}(devnull)      # set by main()
const PROTOCOL = 1
const OUTLOCK = ReentrantLock()

function emit(x)
    line = JSON.json(x; allownan = true, nan = "null", inf = "1e999", ninf = "-1e999")
    lock(OUTLOCK) do
        write(REALOUT[], line, '\n')
        flush(REALOUT[])
    end
end

const RUNS = Dict{String, OD.RunResult}()
const RUNORDER = String[]
const CANCEL = Dict{String, Atomic{Bool}}()
const STATE = ReentrantLock()
const MAXRUNS = 24
# Folders are looked up when needed: a packaged copy may have been moved since it was compiled.
home() = get(ENV, "OPENDYNAMICS_HOME", joinpath(homedir(), "OpenDynamics"))
examples() = joinpath(pkgdir(OD), "examples")

"Path of the start script: next to the depot in a packaged copy, else in the folder bin."
function launcher()
    name = Sys.iswindows() ? "opendynamics.cmd" : "opendynamics"
    packed = normpath(joinpath(pkgdir(OD), "..", "..", "..", name))
    return isfile(packed) ? packed : joinpath(pkgdir(OD), "bin", name)
end

keeprun(id, r) = lock(STATE) do
    RUNS[id] = r
    push!(RUNORDER, id)
    while length(RUNORDER) > MAXRUNS
        delete!(RUNS, popfirst!(RUNORDER))
    end
end
getrun(id) = lock(() -> get(RUNS, id, nothing), STATE)
function needrun(id)
    something(getrun(id), Some(nothing)) === nothing ?
    OD.fail("unknown-run", "That run is no longer in memory. Run the model again.") :
    getrun(id)
end

# ---------------------------------------------------------------- files

function inside(path, dir)
    (p = normpath(abspath(path));
        d = normpath(abspath(dir));
        p == d || startswith(p, endswith(d, Base.Filesystem.path_separator) ? d :
                      d * Base.Filesystem.path_separator))
end
function userpath(rel)
    p = isabspath(rel) ? normpath(rel) : normpath(joinpath(home(), rel))
    (inside(p, home()) || inside(p, examples())) ||
        OD.fail("path", "Files are read and written only inside $(home()).")
    return p
end
modelname(rel) = endswith(rel, ".od.json") ? rel : rel * ".od.json"

function openfile(params)
    path = params["source"] == "example" ? normpath(joinpath(examples(), params["path"])) :
           userpath(params["path"])
    inside(path, params["source"] == "example" ? examples() : home()) ||
        OD.fail("path", "Not a project file.")
    m = loadmodel(path)
    return Dict("model" => OD.todict(m), "path" => params["path"], "source" =>
        params["source"])
end
function listfiles()
    scan(dir) = isdir(dir) ?
                [relpath(joinpath(r, f), dir) for (r, _, fs) in walkdir(dir)
                 for f in fs if endswith(f, ".od.json")] : String[]
    title(dir, f) =
        try
            d = JSON.parsefile(joinpath(dir, f); dicttype = Dict{String, Any})
            (string(get(d, "name", f)), string(get(d, "description", "")))
        catch
            (f, "This file cannot be read.")
        end
    info(dir) = [begin
                     t = title(dir, f)
                     Dict("path" => replace(f, '\\' => '/'), "name" => t[1],
                         "description" => t[2], "modified" => mtime(joinpath(dir, f)))
                 end
                 for f in sort!(scan(dir))]
    return Dict("home" => home(), "models" => info(home()), "examples" => info(examples()))
end

readmodel(params) = (m = OD.modelfromdict(params["model"]); m.basedir = basedir(params); m)
function basedir(params)
    src = get(params, "file", nothing)
    src isa AbstractDict || return home()
    dir = src["source"] == "example" ? examples() : home()
    return dirname(joinpath(dir, string(src["path"])))
end

# ---------------------------------------------------------------- runs

"Reduce to about `n` points per signal while keeping the extremes of every bucket."
function decimate(r, ks, a, b, n)
    ns = OD.nsig(r)
    i1, i2 = max(1, searchsortedlast(r.t, a)), min(length(r.t), searchsortedfirst(r.t, b))
    m = i2 - i1 + 1
    if m <= n
        return Dict("t" => r.t[i1:i2],
            "v" => [Float64[r.data[(j - 1) * ns + k] for j in i1:i2] for k in ks],
            "full" => true)
    end
    nb = max(1, n ÷ 2)
    t, v = Vector{Float64}(undef, 2nb), [Vector{Float64}(undef, 2nb) for _ in ks]
    for q in 1:nb
        lo, hi = i1 + (q - 1) * m ÷ nb, i1 + q * m ÷ nb - 1
        t[2q - 1], t[2q] = r.t[lo], r.t[hi]
        for (c, k) in enumerate(ks)
            jmin = jmax = lo
            for j in lo:hi
                x = r.data[(j - 1) * ns + k]
                x < r.data[(jmin - 1) * ns + k] && (jmin = j)
                x > r.data[(jmax - 1) * ns + k] && (jmax = j)
            end
            f, s = minmax(jmin, jmax)
            v[c][2q - 1], v[c][2q] = r.data[(f - 1) * ns + k], r.data[(s - 1) * ns + k]
        end
    end
    return Dict("t" => t, "v" => v, "full" => false)
end

function summary(id, rev, r)
    return Dict("runId" => id, "revision" => rev, "status" => String(r.status),
        "message" => r.message, "samples" => length(r.t),
        "signals" => [Dict("name" => q.name, "label" => q.label, "path" => q.path,
             "port" => q.port, "unit" => q.unit, "probe" => q.probe,
             "discrete" => q.discrete, "clock" => q.clock) for q in r.signals],
        "events" =>
            [Dict("t" => e.t, "kind" => e.kind, "block" => e.block, "message" => e.message)
             for e in first(r.events, 500)], "eventCount" => length(r.events),
        "ledger" => r.ledger, "warnings" => r.warnings,
        "meta" => r.meta,
        "aliases" =>
            Dict(n => r.signals[k].name for (n, k) in r.index if r.signals[k].name != n))
end

function run(params)
    id, rev = string(params["runId"]), get(params, "revision", 0)
    flag = Atomic{Bool}(false)
    lock(() -> CANCEL[id] = flag, STATE)
    try
        m = readmodel(params)
        emit(Dict("event" => "phase", "runId" => id, "phase" => "compiling"))
        started = Ref(false)
        OD.prepare(m, what -> emit(Dict("event" => "phase", "runId" => id, "phase" =>
            what)))
        r = Base.invokelatest() do
            if get(m.experiment, "mode", "dynamic") == "dispatch"
                simulate(m; cancel = flag)
            else
                cm = compile(m)
                emit(Dict("event" => "phase", "runId" => id, "phase" => "running",
                    "compileSeconds" => cm.timing["native"], "cacheHit" => cm.cachehit))
                started[] = true
                simulate(cm;
                    cancel = flag,
                    progress = (frac, t, d, ns) -> emit(Dict(
                        "event" => "progress", "runId" => id, "fraction" => frac)))
            end
        end
        keeprun(id, r)
        return summary(id, rev, r)
    finally
        lock(() -> delete!(CANCEL, id), STATE)
    end
end

function analyse(params)
    m = readmodel(params)
    at = params["at"]
    at = at isa Real ? at : Symbol(at)
    l = linearize(
        m, params["input"], params["output"]; at, openloop = get(params, "openloop", false))
    OD.needcontrol()
    return Base.invokelatest(OD.analysis, l; frequencies = get(params, "frequencies", nothing))
end

function design(params)
    mat(k) = OD.convertparam(OD.param(Symbol(k), 0.0; kind = :matrix), params[k], "", "")
    r = params["kind"] == "observer" ?
        OD.observergain(mat("A"), mat("C"), mat("Q"), mat("R")) :
        lqr(mat("A"), mat("B"), mat("Q"), mat("R"))
    K = params["kind"] == "observer" ? r.L : r.K
    return Dict("K" => OD.jsonable(K), "residual" => r.residual,
        "poles" => [[real(q), imag(q)] for q in r.poles])
end

# ---------------------------------------------------------------- the diagram shared with an agent

# The editor owns the diagram. While an agent is invited the editor sends every version of it here; the agent
# reads that copy and offers proposals. Only the editor can accept one.
mutable struct Proposal
    id::String
    author::String
    intent::String
    base::OD.Model
    proposed::OD.Model
    changes::Vector{Dict{String, Any}}
    before::Any
    after::Any
    status::String             # open accepted rejected
    note::String
end
const SHARED = Ref{Any}(nothing)                       # (model, revision, name, selected)
const VERSIONS_SEEN = Dict{String, OD.Model}()          # by revision, so that a proposal on an older version can be carried over
const SEEN_ORDER = String[]
const PROPOSALS = Dict{String, Proposal}()
const PROPOSAL_ORDER = String[]

function share(q)
    get(q, "on", true) == true || return lock(STATE) do
        SHARED[] = nothing
        empty!(VERSIONS_SEEN)
        empty!(SEEN_ORDER)
        empty!(PROPOSALS)
        empty!(PROPOSAL_ORDER)
        Dict{String, Any}("shared" => false)
    end
    m = readmodel(q)
    rev = OD.revisionof(m)
    lock(STATE) do
        SHARED[] = (; model = m, revision = rev, selected = get(q, "selected", String[]))
        if !haskey(VERSIONS_SEEN, rev)
            VERSIONS_SEEN[rev] = m
            push!(SEEN_ORDER, rev)
            length(SEEN_ORDER) > 50 && delete!(VERSIONS_SEEN, popfirst!(SEEN_ORDER))
        end
    end
    return Dict{String, Any}("shared" => true, "revision" => rev)
end
function sharednow()
    something(lock(() -> SHARED[], STATE), Some(nothing)) === nothing ?
    OD.fail("no-studio", "The person has not shared a diagram.") :
    lock(() -> SHARED[], STATE)
end
function sharedread(q)
    (s = sharednow();
        Dict{String, Any}("model" => OD.todict(s.model), "revision" => s.revision, "selected" =>
            s.selected))
end

function judged(m, e)
    e === nothing ? nothing :
    try
        OD.verify(m, e)
    catch err
        err isa ModelError || rethrow()
        Dict{String, Any}(
            "status" => "invalid", "summary" => first(err.diagnostics).message,
            "checks" => Any[], "counterexample" => nothing)
    end
end

function propose(q)
    s = sharednow()
    base = s.model
    if q["base"] !== nothing && q["base"] != s.revision
        base = lock(() -> get(VERSIONS_SEEN, q["base"], nothing), STATE)
        base === nothing && OD.fail("unknown-revision",
            "Revision $(q["base"]) was never shared in this session.";
            hint = "Read the model \"studio\" again; it is now at $(s.revision).")
    end
    mine = OD.applyedits(base, q["edits"])
    target, conflicts = base === s.model ? (mine, []) : OD.rebase(base, s.model, mine)
    isempty(conflicts) || OD.fail("conflict",
        "The person changed the same thing meanwhile: $(join(unique(string(c["theirs"], " ", c["message"]) for c in conflicts), " "))";
        hint = "Read the model \"studio\" again and decide whether your change still makes sense.")
    changes = OD.comparemodels(s.model, target)
    isempty(changes) && OD.fail("no-change", "These edits change nothing.")
    ds = OD.check(target)
    OD.haserrors(ds) && !OD.haserrors(OD.check(s.model)) &&
        OD.fail("breaks-model",
            "With these edits the model could not run: $(first(d.message for d in ds if d.severity === :error))";
            hint = first(d.hint for d in ds if d.severity === :error))
    # Judge both with the person's checks. A proposal that also changes the checks is judged by the old ones too.
    old = OD.modelchecks(s.model)
    e = old !== nothing ? old :
        q["experiment"] isa AbstractDict ? OD.parseexperiment(q["experiment"]) :
        OD.modelchecks(target)
    before, after = judged(s.model, e), judged(target, e)
    p = lock(STATE) do
        id = "p$(length(PROPOSAL_ORDER) + 1)"
        PROPOSALS[id] = Proposal(
            id, first(string(q["author"]), 60), first(string(q["intent"]), 2000),
            s.model, target, changes, before, after, "open", "")
        push!(PROPOSAL_ORDER, id)
        PROPOSALS[id]
    end
    emit(Dict("event" => "proposal", "proposal" => proposaldict(p)))
    slim(r) = r === nothing ? nothing :
              Dict{String, Any}("status" => r["status"],
        "summary" => r["summary"],
        "checks" =>
            [Dict{String, Any}("id" => c["id"], "status" => c["status"], "message" =>
                 c["message"]) for c in r["checks"]])
    return Dict{String, Any}("proposal" => p.id,
        "status" => "open",
        "changes" => [c["text"] for c in changes if !c["cosmetic"]],
        "before" => slim(before),
        "after" => slim(after),
        "checksFrom" =>
            old !== nothing ? "the person's model" :
            e === nothing ?
            "nowhere: no checks exist, so the proposal carries no evidence" :
            "your proposal",
        "next" => "The person decides. Ask proposal_status later; do not propose the same thing again meanwhile.")
end
function proposaldict(p)
    Dict{String, Any}("id" => p.id, "author" => p.author, "intent" => p.intent,
        "status" => p.status, "note" => p.note, "changes" => p.changes,
        "before" => p.before, "after" => p.after, "model" => OD.todict(p.proposed))
end

"The model the editor should show if the chosen changes of a proposal are accepted on its present diagram. Nothing is stored here."
function applyproposal(q)
    p = lock(() -> get(PROPOSALS, q["id"], nothing), STATE)
    p === nothing && OD.fail("unknown-proposal", "That proposal no longer exists.")
    now = readmodel(q)
    chosen = get(q, "changes", nothing)
    part = chosen === nothing ? p.proposed :
           OD.applyedits(p.base, OD.editsof([c for c in p.changes if c["key"] in chosen]); place = false)
    m, conflicts = OD.revisionof(now) == OD.revisionof(p.base) ? (part, []) :
                   OD.rebase(p.base, now, part)
    isempty(conflicts) || return Dict{String, Any}("conflicts" => conflicts)
    e = OD.modelchecks(p.base) === nothing ? OD.modelchecks(m) : OD.modelchecks(p.base)
    # part of a proposal, or a proposal on a diagram that has moved on, has not been judged yet
    fresh = chosen !== nothing || OD.mathdigest(m) != OD.mathdigest(p.proposed)
    return Dict{String, Any}("model" => OD.todict(m), "conflicts" => [],
        "verification" => fresh ? judged(m, e) : p.after, "reverified" => fresh)
end
function decideproposal(q)
    q["decision"] in ("accepted", "rejected") ||
        OD.fail("bad-decision", "Decide accepted or rejected.")
    return lock(STATE) do
        p = get(PROPOSALS, q["id"], nothing)
        p === nothing && OD.fail("unknown-proposal", "That proposal no longer exists.")
        p.status = q["decision"]
        p.note = first(string(get(q, "note", "")), 1000)
        Dict{String, Any}("id" => p.id, "status" => p.status)
    end
end
function sharedproposals(q)
    lock(STATE) do
        Dict{String, Any}("proposals" => [Dict{String, Any}(
             "id" => p.id, "status" => p.status, "note" => p.note, "intent" => p.intent,
             "changes" => [c["text"] for c in p.changes if !c["cosmetic"]])
         for p in (PROPOSALS[k] for k in PROPOSAL_ORDER)])
    end
end

# ---------------------------------------------------------------- longer jobs with progress

"Run a job that reports progress under an id and can be cancelled like a run."
function job(f, q)
    id = string(get(q, "jobId", "job"))
    flag = Atomic{Bool}(false)
    lock(() -> CANCEL[id] = flag, STATE)
    last = Ref(0.0)
    try
        return f(flag,
            x -> (time() - last[] > 0.1 && (last[] = time();
                emit(Dict("event" => "progress", "runId" => id, "fraction" => x)))))
    finally
        lock(() -> delete!(CANCEL, id), STATE)
    end
end
function checksof(q, m)
    get(q, "experiment", nothing) isa AbstractDict ? OD.parseexperiment(q["experiment"]) :
    something(OD.modelchecks(m), OD.parseexperiment(Dict{String, Any}()))
end

const METHODS = Dict{String, Function}(
    "share" => share, "shared.read" => sharedread, "shared.propose" => propose,
    "shared.proposals" => sharedproposals,
    "proposal.apply" => applyproposal, "proposal.decide" => decideproposal,
    "verify" =>
        q -> (m = readmodel(q);
            job((c, f) -> OD.verify(m, checksof(q, m); cancel = c, progress = f), q)),
    "strength" =>
        q -> (m = readmodel(q);
            job((c, f) -> OD.strength(m, checksof(q, m); cancel = c, progress = f), q)),
    "explain" =>
        q -> (m = readmodel(q); OD.explaincheck(m, checksof(q, m), string(q["check"]))),
    "sweep" =>
        q -> (m = readmodel(q);
            job((c, f) -> OD.sweep(m, checksof(q, m), q["over"]; cancel = c, progress = f), q)),
    "tune" =>
        q -> (m = readmodel(q);
            job(
                (c, f) -> OD.tune(
                    m, checksof(q, m); evaluations = Int(get(q, "evaluations", 400)),
                    seed = Int(get(q, "seed", 1)), cancel = c, progress = f),
                q)),
    "limits" =>
        q -> (m = readmodel(q);
            job(
                (c, f) -> OD.findlimits(m, checksof(q, m), string(q["parameter"]),
                    q["range"]; cancel = c, progress = f),
                q)),
    "recording" => function (q)
        r = OD.readrecording(q["text"])
        Dict{String, Any}("from" => r.t[1],
            "to" => r.t[end],
            "columns" =>
                [Dict{String, Any}("name" => r.names[k], "unit" => r.units[k],
                     "points" => count(isfinite, r.cols[k]))
                 for k in eachindex(r.names)])
    end,
    "fit" =>
        q -> (m = readmodel(q);
            job(
                (c, f) -> OD.fitdata(m, q["data"], q["ranges"]; signals = q["signals"],
                    noise = get(q, "noise", Dict{String, Any}()),
                    each = get(q, "each", false) == true,
                    traces = true, cancel = c, progress = f),
                q)),
    "checkkinds" =>
        q -> [Dict{String, Any}("kind" => String(k.kind), "needs" => k.needs,
                  "optional" => k.optional, "doc" => k.doc) for k in OD.CHECKKINDS],
    "scalars" =>
        q -> (m = readmodel(q);
            [Dict{String, Any}("name" => k, "value" => OD.paramat(m, k))
             for k in OD.scalarparams(m)]),
    "diff" =>
        q -> (a = OD.modelfromdict(q["a"]);
            b = OD.modelfromdict(q["b"]); OD.comparemodels(a, b)),
    "arrange" => q -> Dict("model" => OD.todict(OD.arrange!(readmodel(q)))),
    "protect" => q -> OD.protectdigests(readmodel(q), String.(q["blocks"])),
    "hello" =>
        q -> Dict("protocol" => PROTOCOL, "versions" => OD.versions(), "home" => home(),
            "solvers" => OD.SOLVERS, "plugins" => OD.pluginreport(),
            "launcher" => launcher(), "threads" => Threads.nthreads(), "pid" => getpid()),
    "catalog" => q -> OD.catalog(),
    "check" => function (q)
        m = readmodel(q)
        Dict(
            "revision" => get(q, "revision", 0), "diagnostics" => OD.todict.(check(m)),
            "terminals" => OD.terminals(m), "equations" => OD.explain(m), "flow" => OD.loadflow(m))
    end,
    "run" => run,
    "cancel" =>
        q -> (
            lock(() -> haskey(CANCEL, q["runId"]) && (CANCEL[q["runId"]][] = true), STATE);
            true),
    "trace" => function (q)
        r = needrun(q["runId"])
        ks = [OD.signalindex(r, s) for s in q["signals"] if haskey(r, s)]
        names = [s for s in q["signals"] if haskey(r, s)]
        isempty(r.t) && return Dict("runId" => q["runId"], "signals" => names,
            "t" => [], "v" => [[] for _ in ks], "full" => true)
        merge(Dict{String, Any}("runId" => q["runId"], "signals" => names),
            decimate(r, ks, Float64(something(get(q, "t0", nothing), r.t[1])),
                Float64(something(get(q, "t1", nothing), r.t[end])),
                Int(get(q, "points", 2000))))
    end,
    "csv" =>
        q -> sprint(io -> OD.writecsv(io, needrun(q["runId"]); signals = get(q, "signals", nothing))),
    "julia" => q -> OD.exportjulia(readmodel(q)),
    "circuit" => function (q)
        m, block = readmodel(q), string(get(q, "block", ""))
        # the block that happens to be selected says which circuit is meant, if it is in one
        any(w -> block in w.members, OD.drawncircuits(m)) || (block = "")
        OD.exportcircuit(m; block, script = get(q, "script", false) == true)
    end,
    "code" => q -> OD.readablecode(compile(readmodel(q); native = false)),
    "analyse" => analyse, "design" => design,
    "report" => q -> OD.microgridreport(needrun(q["runId"])),
    "profile" => function (q)
        kw = Dict{Symbol, Any}(Symbol(k) => v
        for (k, v) in get(q, "options", Dict()) if v !== nothing && v != "")
        pr = OD.readprofile(q["text"]; kw...)
        Dict("t" => pr.t, "v" => pr.v, "unit" => pr.unit,
            "interp" => String(pr.interp), "notes" => pr.notes)
    end,
    "files" => q -> listfiles(),
    "open" => openfile,
    "parse" => q -> Dict("model" => OD.todict(OD.parsemodel(q["text"]))),
    "save" => function (q)
        rel = modelname(string(q["path"]))
        p = userpath(rel)
        inside(p, examples()) &&
            OD.fail("path", "Examples are read-only. Save a copy under another name.")
        isfile(p) && get(q, "overwrite", false) != true &&
            OD.fail("exists", "$rel already exists.")
        savemodel(p, OD.modelfromdict(q["model"]))
        Dict("path" => rel, "digest" => OD.mathdigest(OD.modelfromdict(q["model"])))
    end,
    "text" => q -> OD.canonical(OD.todict(OD.modelfromdict(q["model"]))),
    "bundle" =>
        q -> OD.writebundle(userpath(string(q["path"])), readmodel(q), getrun(get(q, "runId", ""))),
    "crash" =>
        q -> get(ENV, "OPENDYNAMICS_TEST", "") == "1" ? ccall(:_exit, Cvoid, (Cint,), 3) :
             OD.fail("forbidden", "Only available in tests."))

function errordict(e)
    e isa ModelError ?
    Dict("message" => first(e.diagnostics).message, "diagnostics" =>
        OD.todict.(e.diagnostics)) :
    Dict("message" => first(sprint(showerror, e), 600), "diagnostics" => [])
end

function handle(line)
    q = try
        JSON.parse(line; dicttype = Dict{String, Any})
    catch
        return
    end
    id = get(q, "id", nothing)
    f = get(METHODS, get(q, "method", ""), nothing)
    f === nothing && return emit(Dict("id" => id,
        "error" =>
            Dict("message" => "Unknown method $(get(q, "method", ""))", "diagnostics" =>
                [])))
    try
        emit(Dict("id" => id, "result" =>
            Base.invokelatest(f, get(q, "params", Dict{String, Any}()))))
    catch e
        e isa ModelError ||
            @error "request failed" method=q["method"] exception=(e, catch_backtrace())
        emit(Dict("id" => id, "error" => errordict(e)))
    end
end

function main()
    REALOUT[] = stdout
    redirect_stdout(stderr)           # stray prints must not corrupt the protocol
    mkpath(home())
    OD.loadplugins!()
    emit(Dict("event" => "ready", "protocol" => PROTOCOL))
    for line in eachline(stdin)
        isempty(line) && continue
        @spawn :default handle(line)
    end
end

# Answer the questions of a first session once, while the package is being compiled.
function warmup(model)
    text = JSON.json(model)
    ask(method, params) = handle(JSON.json(Dict("id" => "w-1", "method" => method, "params" =>
        params)))
    file = """{"path":"warm.od.json","source":"home"}"""
    q = """"model":$text,"revision":1,"file":$file"""
    for method in ("hello", "catalog", "files")
        ask(method, Dict())
    end
    handle("""{"id":"w-2","method":"check","params":{$q}}""")
    handle("""{"id":"w-3","method":"run","params":{$q,"runId":"warm"}}""")
    ask("trace",
        Dict("runId" => "warm", "signals" => ["plant.y", "ref.y"],
            "points" => 2000, "t0" => nothing, "t1" => nothing))
    ask("trace", Dict("runId" => "warm", "signals" => ["plant.y"],
        "points" => 20, "t0" => 0.1, "t1" => 0.9))
    ask("csv", Dict("runId" => "warm"))
    ask("save", Dict("path" => "warm", "model" => model, "overwrite" => true))
    ask("open", Dict("path" => "warm.od.json", "source" => "home"))
    handle("""{"id":"w-4","method":"code","params":{$q}}""")
    handle("""{"id":"w-5","method":"julia","params":{$q}}""")
    checks = """{"checks":[{"kind":"final","signal":"plant.y","target":0.6,"tolerance":0.5},{"kind":"settling","signal":"plant.y","target":0.6,"tolerance":0.3,"limit":5},{"kind":"maximum","signal":"abs(ref.y - plant.y)","limit":3},{"kind":"stable"}],"vary":{"plant.K":{"relative":0.1}}}"""
    handle("""{"id":"w-6","method":"verify","params":{$q,"experiment":$checks}}""")
    empty!(RUNS)
    empty!(RUNORDER)
    empty!(CANCEL)
end
end
