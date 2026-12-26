const USAGE = """
opendynamics — run block diagrams without the editor

  run <model> [--csv file] [--set block.param=value]... [--stop seconds] [--quiet]
  check <model>                  report problems without running
  export <model> <script.jl> [--force]
                                 write a Julia script that rebuilds and runs the model
  equations <model>              print the generated equations
  migrate <model> <new file>     rewrite an older file in the present format
  bundle <model> <file>          pack the model with its data files
  unbundle <file> <new folder>   check and unpack a bundle
  opsd <household csv> <new csv> --column name --from 2016-06-01 [--days n]
                                 cut a load profile out of a downloaded Open Power System Data file
  plugin add <folder> | remove <name> | list
  version

Exit status: 0 success, 1 the model has problems or the run did not finish, 2 wrong usage."""

"Run the command line interface and return its exit status."
function main(args::Vector{String}; out::IO=stdout, err::IO=stderr)
    isempty(args) && (println(out, USAGE); return 2)
    cmd, rest = args[1], args[2:end]
    opt(name) = (i = findfirst(==(name), rest); i === nothing ? nothing : i < length(rest) ? rest[i+1] : throw(ArgumentError("$name needs a value")))
    need(n) = length(rest) >= n || throw(ArgumentError("missing argument"))
    try
        cmd == "plugin" || loadplugins!()
        return Base.invokelatest() do
            if cmd == "run"
                need(1)
                m = loadmodel(rest[1])
                for (i, a) in enumerate(rest)
                    a == "--set" || continue
                    i < length(rest) || throw(ArgumentError("--set needs block.param=value"))
                    k, v = split(rest[i+1], '='; limit=2)
                    q = tryparse(Float64, v)
                    setparam!(m, String(k), q === nothing ? (v in ("true", "false") ? v == "true" : startswith(v, "[") || startswith(v, "{") ? parsejson(String(v)) : String(v)) : q)
                end
                st = opt("--stop")
                st === nothing || (m.experiment["tStop"] = parse(Float64, st))
                r = simulate(m)
                csv = opt("--csv")
                csv === nothing || writecsv(csv, r)
                if !("--quiet" in rest)
                    println(out, r)
                    isempty(r.message) || println(out, r.message)
                    println(out, "compile ", round(1e3 * get(r.meta, "compileSeconds", 0.0); digits=1), " ms, run ", round(1e3 * get(r.meta, "runSeconds", 0.0); digits=1), " ms")
                    haskey(r.ledger, "relativeResidual") && println(out, "energy residual ", r.ledger["relativeResidual"])
                end
                return r.status === :success ? 0 : 1
            elseif cmd == "check"
                need(1)
                ds = check(loadmodel(rest[1]))
                foreach(q -> (println(out, q, isempty(q.block) ? "" : " (block $(q.block))"); isempty(q.hint) || println(out, "    ", q.hint)), ds)
                haserrors(ds) || println(out, "ready to run")
                return haserrors(ds) ? 1 : 0
            elseif cmd == "export"
                need(2)
                ispath(rest[2]) && !("--force" in rest) && throw(ArgumentError("$(rest[2]) already exists; add --force to replace it"))
                write(rest[2], exportjulia(loadmodel(rest[1])))
                return 0
            elseif cmd == "equations"
                need(1)
                foreach(l -> println(out, l["code"]), readablecode(compile(loadmodel(rest[1]); native=false))["lines"])
                return 0
            elseif cmd == "migrate"
                need(2)
                ispath(rest[2]) && throw(ArgumentError("$(rest[2]) already exists"))
                savemodel(rest[2], loadmodel(rest[1]))
                return 0
            elseif cmd == "bundle"
                need(2)
                println(out, writebundle(rest[2], loadmodel(rest[1]))["path"])
                return 0
            elseif cmd == "unbundle"
                need(2)
                println(out, extractbundle(rest[1], rest[2]))
                return 0
            elseif cmd == "opsd"
                need(2)
                col, from, days = opt("--column"), opt("--from"), opt("--days")
                (col === nothing || from === nothing) && throw(ArgumentError("opsd needs --column and --from"))
                path, n, filled = importopsd(rest[1], rest[2]; column=col, from, days=days === nothing ? 1 : parse(Float64, days))
                println(out, path, ": ", n, " readings, ", filled, " filled in by the publisher")
                return 0
            elseif cmd == "plugin"
                need(1)
                if rest[1] == "add"
                    need(2)
                    println(out, "registered ", addplugin(rest[2]))
                elseif rest[1] == "remove"
                    need(2)
                    println(out, "removed ", removeplugin(rest[2]))
                else
                    for q in loadplugins!()
                        println(out, q["name"], q["ok"] ? "  provides $(join(q["blocks"], ", "))" : "  NOT LOADED: $(q["message"])")
                    end
                end
                return 0
            elseif cmd == "version"
                foreach(((k, v),) -> println(out, k, " ", v), sort!(collect(versions())))
                return 0
            end
            println(out, USAGE)
            return cmd in ("help", "--help", "-h") ? 0 : 2
        end
    catch e
        if e isa ArgumentError
            println(err, "opendynamics: ", e.msg)
            return 2
        elseif e isa ModelError
            showerror(err, e)
            println(err)
            return 1
        end
        rethrow()
    end
end
