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
    line = JSON.json(x; allownan=true, nan="null", inf="1e999", ninf="-1e999")
    lock(OUTLOCK) do
        write(REALOUT[], line, '\n')
        flush(REALOUT[])
    end
end

const RUNS = Dict{String,OD.RunResult}()
const RUNORDER = String[]
const CANCEL = Dict{String,Atomic{Bool}}()
const STATE = ReentrantLock()
const MAXRUNS = 24
# Folders are looked up when needed: a packaged copy may have been moved since it was compiled.
home() = get(ENV, "OPENDYNAMICS_HOME", joinpath(homedir(), "OpenDynamics"))
examples() = joinpath(pkgdir(OD), "examples")

keeprun(id, r) = lock(STATE) do
    RUNS[id] = r
    push!(RUNORDER, id)
    while length(RUNORDER) > MAXRUNS
        delete!(RUNS, popfirst!(RUNORDER))
    end
end
getrun(id) = lock(() -> get(RUNS, id, nothing), STATE)
needrun(id) = something(getrun(id), Some(nothing)) === nothing ? OD.fail("unknown-run", "That run is no longer in memory. Run the model again.") : getrun(id)

# ---------------------------------------------------------------- files

inside(path, dir) = (p = normpath(abspath(path)); d = normpath(abspath(dir)); p == d || startswith(p, endswith(d, Base.Filesystem.path_separator) ? d : d * Base.Filesystem.path_separator))
function userpath(rel)
    p = isabspath(rel) ? normpath(rel) : normpath(joinpath(home(), rel))
    (inside(p, home()) || inside(p, examples())) || OD.fail("path", "Files are read and written only inside $(home()).")
    return p
end
modelname(rel) = endswith(rel, ".od.json") ? rel : rel * ".od.json"

function openfile(params)
    path = params["source"] == "example" ? normpath(joinpath(examples(), params["path"])) : userpath(params["path"])
    inside(path, params["source"] == "example" ? examples() : home()) || OD.fail("path", "Not a project file.")
    m = loadmodel(path)
    return Dict("model" => OD.todict(m), "path" => params["path"], "source" => params["source"])
end
function listfiles()
    scan(dir) = isdir(dir) ? [relpath(joinpath(r, f), dir) for (r, _, fs) in walkdir(dir) for f in fs if endswith(f, ".od.json")] : String[]
    title(dir, f) = try
        d = JSON.parsefile(joinpath(dir, f); dicttype=Dict{String,Any})
        (string(get(d, "name", f)), string(get(d, "description", "")))
    catch
        (f, "This file cannot be read.")
    end
    info(dir) = [begin
        t = title(dir, f)
        Dict("path" => replace(f, '\\' => '/'), "name" => t[1], "description" => t[2], "modified" => mtime(joinpath(dir, f)))
    end for f in sort!(scan(dir))]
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
        return Dict("t" => r.t[i1:i2], "v" => [Float64[r.data[(j-1)*ns+k] for j in i1:i2] for k in ks], "full" => true)
    end
    nb = max(1, n ÷ 2)
    t, v = Vector{Float64}(undef, 2nb), [Vector{Float64}(undef, 2nb) for _ in ks]
    for q in 1:nb
        lo, hi = i1 + (q - 1) * m ÷ nb, i1 + q * m ÷ nb - 1
        t[2q-1], t[2q] = r.t[lo], r.t[hi]
        for (c, k) in enumerate(ks)
            jmin = jmax = lo
            for j in lo:hi
                x = r.data[(j-1)*ns+k]
                x < r.data[(jmin-1)*ns+k] && (jmin = j)
                x > r.data[(jmax-1)*ns+k] && (jmax = j)
            end
            f, s = minmax(jmin, jmax)
            v[c][2q-1], v[c][2q] = r.data[(f-1)*ns+k], r.data[(s-1)*ns+k]
        end
    end
    return Dict("t" => t, "v" => v, "full" => false)
end

function summary(id, rev, r)
    return Dict("runId" => id, "revision" => rev, "status" => String(r.status), "message" => r.message, "samples" => length(r.t),
        "signals" => [Dict("name" => q.name, "label" => q.label, "path" => q.path, "port" => q.port, "unit" => q.unit, "probe" => q.probe, "discrete" => q.discrete, "clock" => q.clock) for q in r.signals],
        "events" => [Dict("t" => e.t, "kind" => e.kind, "block" => e.block, "message" => e.message) for e in first(r.events, 500)], "eventCount" => length(r.events),
        "ledger" => r.ledger, "warnings" => r.warnings, "meta" => r.meta)
end

function run(params)
    id, rev = string(params["runId"]), get(params, "revision", 0)
    flag = Atomic{Bool}(false)
    lock(() -> CANCEL[id] = flag, STATE)
    try
        m = readmodel(params)
        emit(Dict("event" => "phase", "runId" => id, "phase" => "compiling"))
        started = Ref(false)
        OD.prepare(m, what -> emit(Dict("event" => "phase", "runId" => id, "phase" => what)))
        r = Base.invokelatest() do
            if get(m.experiment, "mode", "dynamic") == "dispatch"
                simulate(m; cancel=flag)
            else
                cm = compile(m)
                emit(Dict("event" => "phase", "runId" => id, "phase" => "running", "compileSeconds" => cm.timing["native"], "cacheHit" => cm.cachehit))
                started[] = true
                simulate(cm; cancel=flag, progress=(frac, t, d, ns) -> emit(Dict("event" => "progress", "runId" => id, "fraction" => frac)))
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
    l = linearize(m, params["input"], params["output"]; at, openloop=get(params, "openloop", false))
    OD.needcontrol()
    return Base.invokelatest(OD.analysis, l; frequencies=get(params, "frequencies", nothing))
end

function design(params)
    mat(k) = OD.convertparam(OD.param(Symbol(k), 0.0; kind=:matrix), params[k], "", "")
    r = params["kind"] == "observer" ? OD.observergain(mat("A"), mat("C"), mat("Q"), mat("R")) : lqr(mat("A"), mat("B"), mat("Q"), mat("R"))
    K = params["kind"] == "observer" ? r.L : r.K
    return Dict("K" => OD.jsonable(K), "residual" => r.residual, "poles" => [[real(q), imag(q)] for q in r.poles])
end

const METHODS = Dict{String,Function}(
    "hello" => q -> Dict("protocol" => PROTOCOL, "versions" => OD.versions(), "home" => home(), "solvers" => OD.SOLVERS, "plugins" => OD.pluginreport(), "threads" => Threads.nthreads(), "pid" => getpid()),
    "catalog" => q -> OD.catalog(),
    "check" => function (q)
        m = readmodel(q)
        Dict("revision" => get(q, "revision", 0), "diagnostics" => OD.todict.(check(m)), "terminals" => OD.terminals(m), "equations" => OD.explain(m))
    end,
    "run" => run,
    "cancel" => q -> (lock(() -> haskey(CANCEL, q["runId"]) && (CANCEL[q["runId"]][] = true), STATE); true),
    "trace" => function (q)
        r = needrun(q["runId"])
        ks = [OD.signalindex(r, s) for s in q["signals"] if haskey(r, s)]
        names = [s for s in q["signals"] if haskey(r, s)]
        isempty(r.t) && return Dict("runId" => q["runId"], "signals" => names, "t" => [], "v" => [[] for _ in ks], "full" => true)
        merge(Dict{String,Any}("runId" => q["runId"], "signals" => names), decimate(r, ks, Float64(something(get(q, "t0", nothing), r.t[1])), Float64(something(get(q, "t1", nothing), r.t[end])), Int(get(q, "points", 2000))))
    end,
    "csv" => q -> sprint(io -> OD.writecsv(io, needrun(q["runId"]); signals=get(q, "signals", nothing))),
    "julia" => q -> OD.exportjulia(readmodel(q)),
    "code" => q -> OD.readablecode(compile(readmodel(q); native=false)),
    "analyse" => analyse, "design" => design,
    "report" => q -> OD.microgridreport(needrun(q["runId"])),
    "profile" => function (q)
        kw = Dict{Symbol,Any}(Symbol(k) => v for (k, v) in get(q, "options", Dict()) if v !== nothing && v != "")
        pr = OD.readprofile(q["text"]; kw...)
        Dict("t" => pr.t, "v" => pr.v, "unit" => pr.unit, "interp" => String(pr.interp), "notes" => pr.notes)
    end,
    "files" => q -> listfiles(),
    "open" => openfile,
    "parse" => q -> Dict("model" => OD.todict(OD.parsemodel(q["text"]))),
    "save" => function (q)
        rel = modelname(string(q["path"]))
        p = userpath(rel)
        inside(p, examples()) && OD.fail("path", "Examples are read-only. Save a copy under another name.")
        isfile(p) && get(q, "overwrite", false) != true && OD.fail("exists", "$rel already exists.")
        savemodel(p, OD.modelfromdict(q["model"]))
        Dict("path" => rel, "digest" => OD.mathdigest(OD.modelfromdict(q["model"])))
    end,
    "text" => q -> OD.canonical(OD.todict(OD.modelfromdict(q["model"]))),
    "bundle" => q -> OD.writebundle(userpath(string(q["path"])), readmodel(q), getrun(get(q, "runId", ""))),
    "crash" => q -> get(ENV, "OPENDYNAMICS_TEST", "") == "1" ? ccall(:_exit, Cvoid, (Cint,), 3) : OD.fail("forbidden", "Only available in tests."))

errordict(e) = e isa ModelError ? Dict("message" => first(e.diagnostics).message, "diagnostics" => OD.todict.(e.diagnostics)) :
               Dict("message" => first(sprint(showerror, e), 600), "diagnostics" => [])

function handle(line)
    q = try
        JSON.parse(line; dicttype=Dict{String,Any})
    catch
        return
    end
    id = get(q, "id", nothing)
    f = get(METHODS, get(q, "method", ""), nothing)
    f === nothing && return emit(Dict("id" => id, "error" => Dict("message" => "Unknown method $(get(q, "method", ""))", "diagnostics" => [])))
    try
        emit(Dict("id" => id, "result" => Base.invokelatest(f, get(q, "params", Dict{String,Any}()))))
    catch e
        e isa ModelError || @error "request failed" method = q["method"] exception = (e, catch_backtrace())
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
    ask(method, params) = handle(JSON.json(Dict("id" => "w-1", "method" => method, "params" => params)))
    file = """{"path":"warm.od.json","source":"home"}"""
    q = """"model":$text,"revision":1,"file":$file"""
    for method in ("hello", "catalog", "files"); ask(method, Dict()); end
    handle("""{"id":"w-2","method":"check","params":{$q}}""")
    handle("""{"id":"w-3","method":"run","params":{$q,"runId":"warm"}}""")
    ask("trace", Dict("runId" => "warm", "signals" => ["plant.y", "ref.y"], "points" => 2000, "t0" => nothing, "t1" => nothing))
    ask("trace", Dict("runId" => "warm", "signals" => ["plant.y"], "points" => 20, "t0" => 0.1, "t1" => 0.9))
    ask("csv", Dict("runId" => "warm"))
    ask("save", Dict("path" => "warm", "model" => model, "overwrite" => true))
    ask("open", Dict("path" => "warm.od.json", "source" => "home"))
    handle("""{"id":"w-4","method":"code","params":{$q}}""")
    handle("""{"id":"w-5","method":"julia","params":{$q}}""")
    empty!(RUNS); empty!(RUNORDER); empty!(CANCEL)
end
end
