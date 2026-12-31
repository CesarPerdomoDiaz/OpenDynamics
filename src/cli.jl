# The command line. Everything the editor can compute, without the editor. Commands that end in a table of
# operations below are the same ones agents use; `--json` prints their results as one JSON document.

const USAGE = """
opendynamics: draw, run and verify dynamic models

Without arguments the editor opens in your browser.

Run and check
  run <model> [--set block.param=value]... [--stop seconds] [--csv file] [--quiet]
  check <model>                          report problems without running
  verify <model> [experiment] [--detail] judge the model against its checks
  strength <model> [experiment]          would these checks notice typical mistakes?
  explain <model> <check> [experiment]   which parameters move a checked value
  sweep <model> [experiment] --over block.param=1,2,3...
  limits <model> [experiment] --over block.param=low,high
                                         where in this range does every check pass?
  tune <model> [experiment] [--range block.param=low,high]... [--minimize check] [--evaluations n]
  fit <model> <data.csv> --range block.param=low,high... | --free block.param,block.param...
      [--match column=signal]... [--noise column=deviation]... [--each]
                                         find the values that reproduce measured data
  batch <experiment> <folder>            judge every model in a folder, one line each
  lock <model> <experiment> <block>...   write the state of these blocks into the experiment as protected

Read and change
  blocks [words]                         search the block library
  describe <block type>                  ports, parameters, equations
  show <model> [--focus block]           the model as short text
  edit <model> <edits.json | -> [--create] [--dry-run] [--base revision]
  diff <model> <model>                   what changed
  equations <model>                      the generated equations
  loadflow <model>                       voltages and powers of a drawn grid at the start
  arrange <model>                        lay out the diagram

Files and packages
  export <model> <script.jl> [--force]   a Julia script that rebuilds and runs the model
  circuit <model> <file> [--block ID] [--force]   a drawn circuit as a circuit file, or as a script if the file ends in .jl
  migrate <model> <new file>             rewrite an older file in the present format
  bundle <model> <file> | unbundle <file> <new folder>
  opsd <household csv> <new csv> --column name --from 2016-06-01 [--days n]
  plugin add <folder> | remove <name> | list

For agents
  mcp [--workspace folder] [--read-only] a Model Context Protocol server on standard input and output
  call <operation> <json | ->            run one operation; list them with: call
  guide [topic | --all]                  how to work with all this

Add --json to any command of the first two groups for a machine-readable result on standard output.
Exit status: 0 done or passed, 1 the model cannot run or the request failed, 2 wrong usage, 3 a check failed,
4 a check is inconclusive or invalid."""

# Options each command understands. Any other is refused: an ignored --dry-run would write a file.
const OPTIONS = Dict("run" => ["--set", "--stop", "--csv", "--quiet", "--signals"],
    "check" => String[], "verify" => ["--detail"], "strength" => String[],
    "explain" => String[], "sweep" => ["--over"], "limits" => ["--over"],
    "fit" => ["--range", "--free", "--match", "--noise", "--each", "--set", "--seed"],
    "tune" => ["--range", "--minimize", "--maximize", "--evaluations", "--seed"], "batch" =>
        String[], "lock" => String[], "blocks" => String[],
    "describe" => String[], "show" => ["--focus"],
    "loadflow" => String[], "edit" => ["--create", "--dry-run", "--base"], "diff" =>
        String[],
    "equations" =>
        String[], "arrange" => String[],
    "export" => ["--force"], "circuit" => ["--block", "--force"], "migrate" => String[],
    "bundle" => String[], "unbundle" => String[],
    "opsd" => ["--column", "--from", "--days"], "plugin" => String[], "mcp" =>
        ["--workspace", "--read-only"], "call" => String[],
    "guide" => ["--all"], "version" => String[], "help" => String[])
const VERDICTCODE = Dict(
    "passed" => 0, "failed" => 3, "inconclusive" => 4, "invalid" => 4, "cancelled" => 1)

function readarg(x)
    x == "-" ? read(stdin, String) :
    isfile(x) ? read(x, String) : throw(ArgumentError("no such file: $x"))
end
function scalararg(v)
    q = tryparse(Float64, v)
    return q !== nothing ? q :
           v in ("true", "false") ? v == "true" :
           startswith(v, "[") || startswith(v, "{") ? parsejson(String(v)) : String(v)
end
function pairarg(x)
    occursin('=', x) ? split(x, '='; limit = 2) :
    throw(ArgumentError("write it as name=value, for example block.param=value, not \"$x\""))
end
function numbersarg(x)
    [something(tryparse(Float64, q), Some(nothing)) === nothing ?
     throw(ArgumentError("\"$q\" is not a number")) : parse(Float64, q)
     for q in split(x, ',')]
end

"Run the command line interface and return its exit status."
function main(args::Vector{String}; out::IO = stdout, err::IO = stderr)
    isempty(args) && (println(out, USAGE); return 2)
    cmd, rest = args[1], args[2:end]
    json = "--json" in rest
    valued = ("--set", "--stop", "--csv", "--over", "--range", "--minimize", "--maximize",
        "--evaluations", "--seed", "--focus", "--base", "--column", "--from",
        "--days", "--workspace", "--signals", "--free", "--match", "--noise")
    plain, options = String[], Pair{String, String}[]
    try
        i = 1
        while i <= length(rest)
            a = rest[i]
            if a in valued
                i < length(rest) || throw(ArgumentError("$a needs a value"))
                push!(options, a => rest[i + 1])
                i += 1
            elseif startswith(a, "--")
                a in ("--json", "--quiet", "--detail", "--create", "--dry-run",
                    "--force", "--all", "--read-only", "--each", "--help") ||
                    throw(ArgumentError("there is no option $a"))
                push!(options, a => "")
            else
                push!(plain, a)
            end
            i += 1
        end
        known = get(OPTIONS, !haskey(OPTIONS, cmd) && haskey(TOOLOF, cmd) ? "call" : cmd, nothing)
        if known !== nothing
            for (k, _) in options
                k in known || k in ("--json", "--help") ||
                    throw(ArgumentError("$cmd does not know the option $k. $(isempty(known) ? "It has none" : "It knows $(join(known, ", "))").$(k == "--dry-run" ? " For an operation write \"dry_run\": true among its arguments." : "")"))
            end
            any(q -> q.first == "--help", options) && return (println(out, USAGE); 0)
        end
        cmd == "plugin" || loadplugins!()
        return Base.invokelatest(command, cmd, plain, options, json, out, err)
    catch e
        e isa Union{ArgumentError, ModelError} || rethrow()
        if json
            println(out, mcpjson(Dict{String, Any}("ok" => false, "command" => cmd, "error" =>
                failure(e))))
        elseif e isa ArgumentError
            println(err, "opendynamics: ", e.msg)
        else
            showerror(err, e)
            println(err)
        end
        return e isa ArgumentError ? 2 : 1
    end
end

function command(cmd, plain, options, json, out, err)
    has(k) = any(q -> q.first == k, options)
    opt(k) = (i = findlast(q -> q.first == k, options);
        i === nothing ? nothing : options[i].second)
    all_(k) = [q.second for q in options if q.first == k]
    need(n, what = "argument") = length(plain) >= n ||
                                 throw(ArgumentError("missing $what; see opendynamics help"))
    # an operation shared with agents: same result, printed as JSON or as text
    function shared(show_, name, a; code = r -> 0)
        ok, r = calltool(Service(pwd(); anywhere = true), name, a)
        if json
            println(out,
                mcpjson(Dict{String, Any}("ok" => ok, "command" => cmd, (ok ? "result" :
                                                                         "error") => r)))
        elseif ok
            show_(r)
        else
            println(err, "[", r["code"], "] ", r["message"],
                haskey(r, "hint") ? "\n    hint: " * r["hint"] : "")
        end
        return ok ? code(r) : 1
    end
    model(k = 1) = (need(k, "model"); relativemodel(plain[k]))
    expargs(k) = length(plain) >= k ?
                 Dict{String, Any}("experiment" => relativemodel(plain[k])) :
                 Dict{String, Any}()
    checkline(c) = println(out,
        "  ",
        rpad(c["status"], 13),
        rpad(c["id"], 14),
        c["message"],
        get(c, "of", 1) > 1 ?
        "  [$(c["scenario"]); passes in $(c["passedIn"]) of $(c["of"])]" : "")

    if cmd == "run"
        need(1, "model")
        m = loadmodel(modelfile(plain[1]))
        for a in all_("--set")
            k, v = pairarg(a)
            m = withparams(m, Dict{String, Any}(String(k) => scalararg(v)))
        end
        opt("--stop") === nothing || (m.experiment["tStop"] = parse(Float64, opt("--stop")))
        r = simulate(m)
        opt("--csv") === nothing || writecsv(opt("--csv"), r)
        if json
            s = summarise(r,
                opt("--signals") === nothing ? [q.name for q in r.signals if !q.probe] :
                split(opt("--signals"), ','))
            println(out,
                mcpjson(Dict{String, Any}("ok" => r.status === :success,
                    "command" => cmd,
                    "result" => Dict{String, Any}("status" => String(r.status),
                        "message" => r.message, "signals" => s,
                        "events" => length(r.events), "warnings" => r.warnings,
                        "energy" => r.ledger, "meta" => r.meta))))
        elseif !has("--quiet")
            println(out, r)
            isempty(r.message) || println(out, r.message)
            println(out, "compile ",
                round(1e3 * get(r.meta, "compileSeconds", 0.0); digits = 1), " ms, run ",
                round(1e3 * get(r.meta, "runSeconds", 0.0); digits = 1), " ms")
            haskey(r.ledger, "relativeResidual") &&
                println(out, "energy residual ", r.ledger["relativeResidual"])
        end
        return r.status === :success ? 0 : 1
    elseif cmd == "check"
        need(1, "model")
        ds = check(loadmodel(modelfile(plain[1])))
        if json
            println(out,
                mcpjson(Dict{String, Any}("ok" => true,
                    "command" => cmd,
                    "result" => Dict{String, Any}("ready" => !haserrors(ds), "problems" =>
                        diagnosticsof(ds)))))
        else
            foreach(
                q -> (println(out, q, isempty(q.block) ? "" : " (block $(q.block))");
                    isempty(q.hint) || println(out, "    ", q.hint)),
                ds)
            haserrors(ds) || println(out, "ready to run")
        end
        return haserrors(ds) ? 1 : 0
    elseif cmd == "verify"
        return shared("verify",
            merge(Dict{String, Any}("model" => model(), "detail" => has("--detail")), expargs(2)),
            code = r -> VERDICTCODE[r["status"]]) do r
            println(out, r["status"], ": ", r["summary"])
            foreach(checkline, r["checks"])
            c = r["counterexample"]
            c === nothing || isempty(c["set"]) ||
                println(out,
                    "  worst case: ",
                    join(
                        ("$k = $(valuetext(v))"
                        for (k, v) in sort!(collect(c["set"]); by = first)), ", "))
        end
    elseif cmd == "strength"
        return shared(
            "check_strength", merge(Dict{String, Any}("model" => model()), expargs(2)),
            code = r -> r["status"] == "completed" ? 0 : 4) do r
            println(out, r["message"])
            foreach(
                q -> println(out, "  not noticed: ", q["mistake"],
                    "; it changes ", q["changesMost"], " most"),
                r["missed"])
        end
    elseif cmd == "explain"
        need(2, "check id")
        return shared("explain_check",
            merge(Dict{String, Any}("model" => model(), "check" => plain[2]), expargs(3))) do r
            println(out, r["message"])
            foreach(
                q -> println(out, "  ", rpad(q["parameter"], 20), rpad(q["helps"], 10),
                    "5 % moves the margin by ", short(abs(q["marginChange"]))),
                r["influences"])
        end
    elseif cmd == "sweep"
        over = Dict{String, Any}(String(k) => numbersarg(v)
        for (k, v) in pairarg.(all_("--over")))
        return shared("sweep", merge(
            Dict{String, Any}("model" => model(), "over" =>
                over), expargs(2))) do r
            println(out, r["passing"], " of ", r["count"], " combinations pass")
            foreach(
                q -> println(out,
                    "  ",
                    rpad(
                        join(
                            ("$k=$(valuetext(v))"
                            for (k, v) in sort!(collect(q["set"]); by = first)), "  "),
                        34),
                    rpad(q["status"], 13),
                    join(
                        ("$k=$(v === nothing ? "none" : valuetext(v))"
                        for (k, v) in sort!(collect(q["measured"]); by = first)),
                        "  ")),
                r["rows"])
        end
    elseif cmd == "limits"
        over = Dict{String, Any}(String(k) => numbersarg(v)
        for (k, v) in pairarg.(all_("--over")))
        return shared("find_limits",
            merge(Dict{String, Any}("model" => model(), "over" => over), expargs(2)),
            code = r -> r["status"] == "none-pass" ? 3 : 0) do r
            println(out, r["message"])
            foreach(q -> println(out, "  note: ", q), r["notes"])
        end
    elseif cmd == "fit"
        need(2, "model and data file")
        free = String[String(strip(q)) for v in all_("--free")
                      for q in split(v, ',') if !isempty(strip(q))]
        ranges = Dict{String, Any}(String(k) => numbersarg(v)
        for (k, v) in pairarg.(all_("--range")))
        isempty(free) == isempty(ranges) &&
            throw(ArgumentError("say which parameters may change, with --range block.param=low,high or with --free block.param,block.param"))
        a = Dict{String, Any}("model" => model(), "data" => relativemodel(plain[2]),
            "parameters" => isempty(free) ? ranges : free, "each" => has("--each"))
        pairs2(k, f) = Dict{String, Any}(String(strip(x)) => f(v)
        for (x, v) in pairarg.(all_(k)))
        isempty(all_("--match")) ||
            (a["signals"] = pairs2("--match", v -> String(strip(v))))
        isempty(all_("--noise")) ||
            (a["noise"] = pairs2("--noise", v -> only(numbersarg(v))))
        isempty(all_("--set")) || (a["set"] = pairs2("--set", scalararg))
        opt("--seed") === nothing || (a["seed"] = parse(Int, opt("--seed")))
        return shared("fit",
            a,
            code = r -> get(Dict("fitted" => 0, "unexplained" => 3, "undetermined" => 4), r["status"], 1)) do r
            println(out, r["status"], ": ", r["message"])
            for q in get(r, "ranking", [])
                println(out, "  ", rpad(q["parameter"], 24),
                    rpad(plusminus(q["value"], get(q, "uncertainty", nothing)), 26),
                    "misfit ", short(q["misfit"]))
            end
            foreach(
                q -> println(
                    out, "  ", rpad(q["column"], 16), "differs by ", short(q["rms"]),
                    isempty(q["unit"]) ? "" : " " * q["unit"], " RMS",
                    q["rmsBefore"] === nothing ? "" : ", before " * short(q["rmsBefore"]),
                    q["noise"] === nothing ? "" : ", noise " * short(q["noise"])),
                get(r, "columns", []))
            foreach(q -> println(out, "  note: ", q), r["notes"])
        end
    elseif cmd == "tune"
        a = merge(Dict{String, Any}("model" => model()), expargs(2))
        ranges = Dict{String, Any}(String(k) => numbersarg(v)
        for (k, v) in pairarg.(all_("--range")))
        isempty(ranges) || (a["tunable"] = ranges)
        for k in ("minimize", "maximize")
            opt("--$k") === nothing ||
                (a["objective"] = Dict{String, Any}(k => opt("--$k")))
        end
        for k in ("evaluations", "seed")
            opt("--$k") === nothing || (a[k] = parse(Int, opt("--$k")))
        end
        return shared("tune", a, code = r -> r["status"] == "passed" ? 0 : 3) do r
            println(out, r["status"], ": ", r["objective"], " from ",
                short(something(r["valueBefore"], NaN)),
                " to ", short(something(r["valueAfter"], NaN)),
                " after ", r["evaluations"], " evaluations")
            foreach(
                q -> println(out, "  ", q["param"], " = ", valuetext(q["value"]),
                    "   was ", short(r["start"][q["param"]])),
                r["edits"])
            foreach(q -> println(out, "  note: ", q), r["notes"])
        end
    elseif cmd == "batch"
        need(2, "experiment and folder")
        return batch(plain[1], plain[2], json, out)
    elseif cmd == "lock"
        need(3, "model, experiment and blocks")
        e = parsejson(read(plain[2], String))
        parseexperiment(e)
        m = loadmodel(modelfile(plain[1]))
        foreach(b -> blockat(m, b), plain[3:end])
        e["protected"] = protectdigests(m, plain[3:end])
        atomicwrite(plain[2], canonical(e))
        println(out,
            json ?
            mcpjson(Dict{String, Any}("ok" => true, "command" => cmd, "result" =>
                e["protected"])) : "protected: $(join(plain[3:end], ", "))")
        return 0
    elseif cmd == "blocks"
        return shared("find_blocks",
            isempty(plain) ? Dict{String, Any}() :
            Dict{String, Any}("query" => join(plain, " "))) do r
            foreach(q -> println(out, rpad(q["type"], 30), q["title"], ". ", q["doc"]), r["blocks"])
        end
    elseif cmd == "describe"
        need(1, "block type")
        return shared("find_blocks", Dict{String, Any}("type" => plain[1])) do r
            println(out, r["type"], ": ", r["title"], "\n", r["doc"])
            foreach(
                q -> println(out, "  in   ", rpad(q["name"], 8), get(q, "label", ""),
                    haskey(q, "unit") ? " [$(q["unit"])]" : "",
                    haskey(q, "optional") ? "  (may stay open)" : ""),
                r["inputs"])
            foreach(
                q -> println(out, "  out  ", rpad(q["name"], 8), get(q, "label", ""),
                    haskey(q, "unit") ? " [$(q["unit"])]" : ""),
                r["outputs"])
            foreach(
                q -> println(out, "  ", rpad(q["name"], 13),
                    rpad(string(valuetext(q["default"]), " ", get(q, "unit", "")), 16),
                    q["label"],
                    haskey(q, "options") ? ": $(join(q["options"], ", "))" : "",
                    haskey(q, "doc") ? ". $(q["doc"])" : ""),
                r["parameters"])
            foreach(q -> println(out, "  ", q), r["equations"])
        end
    elseif cmd == "show"
        return shared("read_model",
            merge(Dict{String, Any}("model" => model()),
                opt("--focus") === nothing ? Dict{String, Any}() :
                Dict{String, Any}("focus" => opt("--focus")))) do r
            print(out, r["outline"])
            foreach(q -> println(out, "problem: ", q["message"]), r["problems"])
        end
    elseif cmd == "edit"
        need(2, "edits")
        a = Dict{String, Any}("model" => model(),
            "edits" =>
                (q = parsejson(readarg(plain[2])); q isa AbstractDict ? q["edits"] : q),
            "create" => has("--create"),
            "dry_run" => has("--dry-run"))
        opt("--base") === nothing || (a["base_revision"] = opt("--base"))
        return shared("edit_model", a) do r
            foreach(q -> println(out, q), r["changes"])
            foreach(q -> println(out, "problem: ", q["message"]), r["problems"])
            println(out, r["saved"] ? "saved" : "not saved", ", revision ", r["revision"])
        end
    elseif cmd == "diff"
        need(2, "two models")
        return shared("compare", Dict{String, Any}("models" => [model(1), model(2)])) do r
            foreach(q -> println(out, q), r["changes"])
            println(out,
                r["equal"] ? "the same behaviour" : "",
                r["cosmetic"] > 0 ?
                " ($(r["cosmetic"]) changes to the drawing or names only)" : "")
        end
    elseif cmd == "equations"
        need(1, "model")
        ls = [l["code"]
              for l in readablecode(compile(loadmodel(modelfile(plain[1])); native = false))["lines"]]
        json ?
        println(out, mcpjson(Dict{String, Any}("ok" => true, "command" => cmd, "result" =>
            ls))) : foreach(l -> println(out, l), ls)
        return 0
    elseif cmd == "loadflow"
        need(1, "model")
        f = checkedflow(loadmodel(modelfile(plain[1])))
        json ?
        println(out, mcpjson(Dict{String, Any}("ok" => true, "command" => cmd, "result" =>
            f))) :
        printflow(out, f)
        return 0
    elseif cmd == "arrange"
        need(1, "model")
        savemodel(modelfile(plain[1]), arrange!(loadmodel(modelfile(plain[1]))))
        return 0
    elseif cmd == "export"
        need(2)
        ispath(plain[2]) && !has("--force") &&
            throw(ArgumentError("$(plain[2]) already exists; add --force to replace it"))
        write(plain[2], exportjulia(loadmodel(modelfile(plain[1]))))
        return 0
    elseif cmd == "circuit"
        need(2)
        ispath(plain[2]) && !has("--force") &&
            throw(ArgumentError("$(plain[2]) already exists; add --force to replace it"))
        write(plain[2],
            exportcircuit(loadmodel(modelfile(plain[1]));
                block = something(opt("--block"), ""), script = endswith(plain[2], ".jl")))
        return 0
    elseif cmd == "migrate"
        need(2)
        ispath(plain[2]) && throw(ArgumentError("$(plain[2]) already exists"))
        savemodel(plain[2], loadmodel(modelfile(plain[1])))
        return 0
    elseif cmd == "bundle"
        need(2)
        println(out, writebundle(plain[2], loadmodel(modelfile(plain[1])))["path"])
        return 0
    elseif cmd == "unbundle"
        need(2)
        println(out, extractbundle(plain[1], plain[2]))
        return 0
    elseif cmd == "opsd"
        need(2)
        col, from, days = opt("--column"), opt("--from"), opt("--days")
        (col === nothing || from === nothing) &&
            throw(ArgumentError("opsd needs --column and --from"))
        path, n, filled = importopsd(plain[1], plain[2]; column = col, from,
            days = days === nothing ? 1 : parse(Float64, days))
        println(out, path, ": ", n, " readings, ", filled, " filled in by the publisher")
        return 0
    elseif cmd == "plugin"
        need(1)
        if plain[1] == "add"
            need(2)
            println(out, "registered ", addplugin(plain[2]))
        elseif plain[1] == "remove"
            need(2)
            println(out, "removed ", removeplugin(plain[2]))
        else
            for q in loadplugins!()
                println(out,
                    q["name"],
                    q["ok"] ? "  provides $(join(q["blocks"], ", "))" :
                    "  NOT LOADED: $(q["message"])")
            end
        end
        return 0
    elseif cmd == "mcp"
        s = Service(something(opt("--workspace"), pwd()); readonly = has("--read-only"))
        isdir(s.workspace) || throw(ArgumentError("no such folder: $(s.workspace)"))
        s.studio = studiolink(Worker.home())
        redirect_stdout(stderr)              # stray prints must not corrupt the protocol
        mcpserve(s; input = stdin, output = out)
        return 0
    elseif cmd == "call"
        isempty(plain) && (
            foreach(t -> println(out, t.name, " {", argumentlist(t), "}\n    ", t.doc), TOOLS);
            return 0)
        ok, r = calltool(Service(pwd()),
            plain[1],
            length(plain) > 1 ?
            parsejson(plain[2] == "-" || isfile(plain[2]) ? readarg(plain[2]) : plain[2]) :
            Dict{String, Any}())
        println(out,
            mcpjson(Dict{String, Any}("ok" => ok, "command" => plain[1], (ok ? "result" :
                                                                          "error") => r)))
        return ok ? 0 : 1
    elseif cmd == "guide"
        print(out, has("--all") ? guidedocument() :
                   guidetext(isempty(plain) ? "start" : plain[1]))
        return 0
    elseif cmd == "version"
        v = versions()
        json ?
        println(out, mcpjson(Dict{String, Any}("ok" => true, "command" => cmd, "result" =>
            v))) : foreach(((k, q),) -> println(out, k, " ", q), sort!(collect(v)))
        return 0
    end
    cmd in ("help", "--help", "-h") && (println(out, USAGE); return 0)
    # the operations of `call` also work as commands of their own
    haskey(TOOLOF, cmd) && return command("call", [cmd; plain], options, json, out, err)
    names = [m[1] for m in eachmatch(r"(?:^  |\| )([a-z]+) "m, USAGE)]
    s = didyoumean(cmd, names)
    throw(ArgumentError("there is no command $cmd. $(isempty(s) ? "" : s * " ")`opendynamics help` lists them."))
end
"A model may be named without its ending, as the operations do."
modelfile(p) = isfile(p) || !isfile(p * ".od.json") ? p : p * ".od.json"
# commands name files relative to the current folder, wherever that is
relativemodel(p) = isabspath(p) ? relpath(p, pwd()) : p

"Judge every model in a folder against one experiment, as an instructor would. A verdict is a finding to look at, not a grade."
function batch(experiment, folder, json, out)
    e = loadexperiment(experiment)
    isdir(folder) || throw(ArgumentError("no such folder: $folder"))
    rows = Dict{String, Any}[]
    for f in sort!([joinpath(r, q) for (r, _, fs) in walkdir(folder)
                    for q in fs if endswith(q, ".od.json")])
        name = replace(relpath(f, folder), '\\' => '/')
        row = try
            r = compactchecks(verify(loadmodel(f), e))
            Dict{String, Any}(
                "model" => name, "status" => r["status"], "summary" => r["summary"],
                "failed" => [c["id"] for c in r["checks"] if c["status"] != "passed"],
                "counterexample" => r["counterexample"],
                "problems" => r["problems"], "evidence" => r["evidence"])
        catch err
            err isa ModelError || rethrow()
            Dict{String, Any}("model" => name, "status" => "invalid",
                "summary" => err.diagnostics[1].message,
                "failed" => [], "counterexample" => nothing,
                "problems" => diagnosticsof(err.diagnostics))
        end
        push!(rows, row)
        json || println(out,
            rpad(row["status"], 13),
            rpad(name, 32),
            isempty(row["problems"]) && row["counterexample"] !== nothing ?
            row["counterexample"]["message"] : row["summary"])
    end
    json &&
        println(out, mcpjson(Dict{String, Any}("ok" => true, "command" => "batch", "result" =>
            rows)))
    json || println(out, count(r -> r["status"] == "passed", rows),
        " of ", length(rows), " models pass every check")
    return all(r -> r["status"] == "passed", rows) ? 0 : 3
end

"The load flow as three short tables."
function printflow(out, f)
    number(v, n = 1) = lpad(string(round(v; digits = n)), 10)
    println(out, rpad("bus", 24), lpad("voltage", 10), lpad("angle", 10))
    for (path, v) in sort!(collect(f["buses"]); by = first)
        println(out, rpad(path, 24), number(v["v"], 5), number(v["angle"], 3))
    end
    println(out, "\n", rpad("into the line, MW and Mvar", 30), "at a", " "^17, "at b")
    for (path, v) in sort!(collect(f["branches"]); by = first)
        println(out, rpad(path, 24), (number(v[q][p]) for q in ("a", "b")
        for p in ("P", "Q"))...)
    end
    println(out, "\n", rpad("given, MW and Mvar", 24))
    for (path, v) in sort!(collect(f["generators"]); by = first)
        println(out, rpad(path, 24), number(v["P"]), number(v["Q"]),
            path in f["balances"] ? "  balances" : "", v["held"] ? "" : "  at its limit")
    end
end
