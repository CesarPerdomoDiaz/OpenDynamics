# Edits, comparison, layout, the operations agents use, the MCP server and proposals.
using OpenDynamics, JSON, Random
const OD = OpenDynamics
E(q...) = [Dict{String, Any}(String(k) => v for (k, v) in pairs(p)) for p in q]
function examples()
    [joinpath(r, f) for (r, _, fs) in walkdir(joinpath(@__DIR__, "..", "examples"))
     for f in fs if endswith(f, ".od.json")]
end
code(f) =
    try
        f()
        ""
    catch e
        e isa ModelError ? e.diagnostics[1].code : rethrow()
    end
full(m) = OD.canonical(OD.todict(m))

@testset "A01 edits can be shown, replayed and undone" begin
    rng, n = Xoshiro(5), 0
    for f in examples(), trial in 1:6

        a = loadmodel(f)
        b = deepcopy(a)
        ids = [i for i in OD.allpaths(a) if !occursin('/', i)]
        for _ in 1:rand(rng, 1:4)
            what = rand(rng, 1:5)
            if what == 1
                i = rand(rng, ids)
                haskey(b.graph.blocks, i) && removeblock!(b, i)
            elseif what == 2
                i = "new$(rand(rng, 1:99))"
                haskey(b.graph.blocks, i) || add_block!(
                    b, i, "control.gain"; K = rand(rng), at = (rand(rng, 0:50), 5))
            elseif what == 3
                ks = OD.scalarparams(b)
                isempty(ks) || (k = rand(rng, ks); setparam!(b, k, OD.paramat(b, k) * 1.5))
            elseif what == 4
                isempty(b.graph.wires) ||
                    delete!(b.graph.wires, rand(rng, sort!(collect(keys(b.graph.wires)))))
            else
                b.experiment["tStop"] = rand(rng, 1:50)
                b.name = "Renamed $(rand(rng, 1:9))"
            end
        end
        c, d = OD.comparemodels(a, b), OD.comparemodels(b, a)
        there, back = applyedits(a, OD.editsof(c); place = false, strict = false),
        applyedits(b, OD.editsof(d); place = false, strict = false)
        same(x, y) = isempty(OD.comparemodels(x, y))
        @test same(there, b) && same(back, a)
        n += 1
    end
    println("      $n random changes replayed and reversed")
end

@testset "A02 edits refuse mistakes and say what was meant" begin
    m = loadmodel(joinpath(@__DIR__, "..", "examples", "control", "motor-speed.od.json"))
    said(q; word) = (e = try
            applyedits(m, E(q))
            nothing
        catch err
            err
        end;
        e isa ModelError && occursin(word, sprint(showerror, e)))
    @test said((op = "add_block", id = "x", type = "control.pdi"); word = "control.pid")
    @test said((op = "add_block", id = "pi", type = "control.pid"); word = "already exists")
    @test said((op = "connect", from = "motor.speed", to = "pi.y"); word = "Did you mean w?")
    @test said((op = "connect", from = "pi.r", to = "ref.y"); word = "reversed")
    @test said((op = "connect", from = "load.y", to = "pi.r"); word = "already driven")
    @test said((op = "set", param = "pi.Kpp", value = 1); word = "Kp")
    @test said((op = "set", param = "pi.Ts", value = -1); word = "at least")
    @test said((op = "set", param = "pi.lower", value = 30); word = "below the upper")
    @test said((op = "settings", set = Dict("tstop" => 1)); word = "tStop")
    @test said((op = "settings", set = Dict("tStop" => -1)); word = "later than the start")
    both = applyedits(m,
        E((op = "set", param = "pi.lower", value = 30), (
            op = "set", param = "pi.upper", value = 40)))              # wrong in between, right at the end
    @test both.graph.blocks["pi"].params["upper"] == 40
    before = full(m)
    @test code(() -> applyedits(m,
        E((op = "set", param = "pi.Kp", value = 9), (
            op = "set", param = "pi.nope", value = 9)))) == "bad-edit" && full(m) == before      # all or none, and the original is untouched
end

@testset "A03 changes made at the same time" begin
    m = loadmodel(joinpath(@__DIR__, "..", "examples", "control", "motor-speed.od.json"))
    go(q...) = applyedits(m, E(q...); place = false)
    r, c = OD.rebase(m, go((op = "set", param = "pi.Ki", value = 2)),
        go((op = "set", param = "pi.Kp", value = 0.5)))
    @test isempty(c) && r.graph.blocks["pi"].params["Ki"] == 2 &&
          r.graph.blocks["pi"].params["Kp"] == 0.5
    r, c = OD.rebase(m, go((op = "set", param = "pi.Kp", value = 0.4)),
        go((op = "set", param = "pi.Kp", value = 0.5)))
    @test r === nothing && length(c) == 1
    r, c = OD.rebase(m, go((op = "set", param = "pi.Kp", value = 0.5)),
        go((op = "set", param = "pi.Kp", value = 0.5)))
    @test isempty(c) && r.graph.blocks["pi"].params["Kp"] == 0.5                                                         # both made the same change
    r, c = OD.rebase(m, go((op = "remove_block", id = "load")),
        go((op = "set", param = "load.final", value = 0.1)))
    @test r === nothing
    r, c = OD.rebase(m,
        go((op = "disconnect", to = "motor.tau"),),
        go((op = "add_block", id = "g", type = "control.gain"),
            (op = "connect", from = "load.y", to = "g.u"),
            (op = "connect", from = "g.y", to = "motor.tau", replace = true)))
    @test r === nothing                                                                                                  # both rewired the same input
    r, c = OD.rebase(m, go((op = "move", id = "pi", at = [5, 5])),
        go((op = "set", param = "pi.Kp", value = 0.5)))
    @test isempty(c) && r.layout["pi"]["x"] == 5
end

@testset "A04 diagrams made without looking are readable" begin
    faults = 0
    for f in examples()
        m = loadmodel(f)
        empty!(m.layout)
        OD.placemissing!(m)
        faults += length(OD.layoutfaults(m))
        @test OD.mathdigest(m) == OD.mathdigest(loadmodel(f))
    end
    rng = Xoshiro(3)
    for _ in 1:60          # random diagrams with loops, then a few more blocks added to the finished drawing
        m = Model("r")
        n = rand(rng, 3:14)
        for i in 1:n
            add_block!(m,
                "b$i",
                rand(rng,
                    ("control.gain", "control.first_order", "control.sum",
                        "control.discrete_pid", "control.dc_motor")))
        end
        for _ in 1:2n
            a, b = rand(rng, 1:n), rand(rng, 1:n)
            o, i = first(q.name for q in OD.portsat(m, "b$a") if q.dir === :out),
            rand(rng, [q.name for q in OD.portsat(m, "b$b") if q.dir === :in])
            any(w -> w.to == ("b$b", i), values(m.graph.wires)) ||
                connect!(m, "b$a.$o" => "b$b.$i")
        end
        OD.placemissing!(m)
        faults += length(OD.layoutfaults(m))
        m = applyedits(m,
            E((op = "add_block", id = "x1", type = "control.scope"),
                (op = "add_block", id = "x2", type = "control.gain"),
                (op = "connect",
                    from = "b1.$(first(q.name for q in OD.portsat(m, "b1") if q.dir === :out))",
                    to = "x1.u1")))
        faults += length(OD.layoutfaults(m))
    end
    record("A04", "blocks drawn on top of each other or without a place", faults, 0)
end

@testset "A05 the operations" begin
    dir = mktempdir()
    s = OD.Service(dir)
    call(n; kw...) = OD.calltool(s, n, Dict{String, Any}(String(k) => v for (k, v) in kw))
    # the worked example of the guide, exactly as printed
    g = OD.guidetext("start")
    i = findfirst("{\"model\"", g)[1]
    j = findfirst("}]}}]}", g)[end]
    ok, r = OD.calltool(s, "edit_model", OD.parsejson(g[i:j]))
    @test ok && r["ready"] && isempty(r["layout"])
    ok, v = call("verify"; model = "loop")
    @test ok && v["status"] == "passed"
    ok, r = call(
        "edit_model"; model = "loop", edits = E((op = "set", param = "gain.K", value = 2)),
        base_revision = "000000000000")
    @test !ok && r["code"] == "changed-meanwhile"
    ok, r = call("edit_model"; model = "loop",
        edits = E((op = "set", param = "gain.K", value = 2)), dry_run = true)
    @test ok && !r["saved"] && r["changes"] == ["Gain: gain K from 9 to 2."]
    @test call("verify"; model = "loop")[2]["evidence"] == v["evidence"]                                                      # the dry run changed nothing
    ok, r = call("simulate"; model = "loop", set = Dict("gain.K" => 4))
    @test ok &&
          abs(only(q for q in r["signals"] if q["signal"] == "plant.y")["end"] - 0.8) < 1e-6
    ok, q = call(
        "read_signal"; run = r["run"], signals = ["plant.y"], from = 0, to = 1, points = 11)
    @test ok && length(q["t"]) <= 12 && q["t"][1] == 0
    ok, r = call("compare"; models = ["loop", "loop"])
    @test ok && r["equal"]
    for (n, a, c) in (("verify", Dict("model" => "nope"), "missing-file"),
        ("verify", Dict(), "missing-argument"),
        ("verify", Dict("model" => 3), "bad-argument"),
        ("verify", Dict("modell" => "loop"), "bad-argument"),
        ("nothing", Dict(), "unknown-tool"),
        ("read_model", Dict("model" => "../secret"), "outside-workspace"), (
        "read_model", Dict("model" => joinpath(homedir(), "x.od.json")),
        "outside-workspace"),
        ("read_model", Dict("model" => "studio"), "no-studio"),
        ("edit_model", Dict("model" => "studio", "edits" => []), "needs-review"), (
        "verify", Dict("model" => "loop", "experiment" => "../x.json"),
        "outside-workspace"),
        ("guide", Dict("topic" => "zzz"), "bad-argument"))
        ok, r = OD.calltool(s, n, a)
        @test !ok && r["code"] == c
    end
    ro = OD.Service(dir; readonly = true)
    @test OD.calltool(ro,
        "edit_model",
        Dict("model" => "loop", "edits" => E((op = "set", param = "gain.K", value = 2))))[2]["code"] ==
          "read-only"
    @test all(t -> t.schema["type"] == "object" && !isempty(t.doc), OD.TOOLS)
    @test read(joinpath(@__DIR__, "..", "docs", "agents.md"), String) == OD.guidedocument()                                  # after a change: opendynamics guide --all > docs/agents.md
end

@testset "A06 command line" begin
    dir = mktempdir()
    cp(joinpath(@__DIR__, "..", "examples", "labs", "lab1-solution.od.json"), joinpath(dir, "a.od.json"))
    run_(a...) = cd(dir) do ;
        o, e = IOBuffer(), IOBuffer()
        c = OD.main(collect(String, a); out = o, err = e)
        (c, String(take!(o)), String(take!(e)))
    end
    exp(l) = write(joinpath(dir, "e.od-exp.json"),
        JSON.json(Dict("checks" =>
            [Dict("id" => "end", "kind" => "final", "signal" => "plant.y",
                "target" => l, "tolerance" => 0.01)])))
    exp(2 / 3)
    c, o, _ = run_("verify", "a", "e.od-exp.json", "--json")
    d = JSON.parse(o)
    @test c == 0 && d["ok"] && d["result"]["status"] == "passed" && count('\n', o) == 1
    exp(0.9)
    @test run_("verify", "a", "e.od-exp.json")[1] == 3
    write(joinpath(dir, "e.od-exp.json"),
        "{\"checks\":[{\"kind\":\"maximum\",\"signal\":\"nope.y\",\"limit\":1}]}")
    @test run_("verify", "a", "e.od-exp.json")[1] == 4
    @test run_("verify", "missing", "--json")[1] == 1 &&
          JSON.parse(run_("verify", "missing", "--json")[2])["error"]["code"] ==
          "missing-file"
    @test run_("verify")[1] == 2 && run_("nonsense")[1] == 2 &&
          run_("run", "a.od.json", "--stopp", "3")[1] == 2 && run_("help")[1] == 0
    # an instructor's batch: a lock on the plant, one good submission, one that altered the plant, one with positive feedback
    exp(2 / 3)
    @test run_("lock", "a.od.json", "e.od-exp.json", "plant", "ref")[1] == 0
    mkdir(joinpath(dir, "in"))
    for (n, f) in ("good" => m -> setparam!(m, "gain.K", 2.0),
        "altered" => m -> (setparam!(m, "gain.K", 1); setparam!(m, "plant.K", 2)),
        "sign" => m -> setparam!(m, "err.signs", "++"))
        m = loadmodel(joinpath(dir, "a.od.json"))
        f(m)
        savemodel(joinpath(dir, "in", "$n.od.json"), m)
    end
    c, o, _ = run_("batch", "e.od-exp.json", "in", "--json")
    rows = Dict(r["model"] => r["status"] for r in JSON.parse(o)["result"])
    @test c == 3 &&
          rows ==
          Dict("good.od.json" => "passed", "altered.od.json" => "invalid", "sign.od.json" => "failed")
end

@testset "A07 the MCP server, both generations of the protocol" begin
    dir = mktempdir()
    cp(joinpath(@__DIR__, "..", "examples", "labs", "lab1-solution.od.json"), joinpath(dir, "a.od.json"))
    meta(v) = Dict("io.modelcontextprotocol/protocolVersion" => v,
        "io.modelcontextprotocol/clientInfo" => Dict("name" => "test", "version" => "1"),
        "io.modelcontextprotocol/clientCapabilities" => Dict())
    function talk(reqs)
        i = IOBuffer(join(
            (r isa String ? r : JSON.json(merge(Dict("jsonrpc" => "2.0"), r))
            for r in reqs),
            "\n") * "\n")
        o = IOBuffer()
        OD.mcpserve(OD.Service(dir); input = i, output = o)
        lines = split(String(take!(o)), '\n'; keepempty = false)
        return Dict(d["id"] => d for d in JSON.parse.(lines))
    end
    now = "2026-07-28"
    r = talk([
        Dict("id" => 1, "method" => "server/discover", "params" =>
            Dict("_meta" => meta(now))),
        Dict("id" => 2, "method" => "tools/list", "params" => Dict("_meta" => meta(now))),
        Dict("id" => "a",
            "method" => "tools/call",
            "params" => Dict("_meta" => meta(now), "name" => "read_model", "arguments" =>
                Dict("model" => "a"))),
        Dict("id" => 4,
            "method" => "tools/call",
            "params" => Dict("_meta" => meta(now), "name" => "read_model", "arguments" =>
                Dict("model" => "b"))),
        Dict("id" => 5, "method" => "tools/call", "params" =>
            Dict("_meta" => meta(now), "name" => "nope")), Dict(
            "id" => 6, "method" => "nope", "params" => Dict("_meta" => meta(now))),
        Dict("id" => 7, "method" => "tools/list", "params" =>
            Dict("_meta" => meta("1999-01-01"))), Dict("id" => 8,
            "method" => "resources/read",
            "params" => Dict("_meta" => meta(now), "uri" => "opendynamics://guide/checks"))])
    @test r[1]["result"]["resultType"] == "complete" &&
          now in r[1]["result"]["supportedVersions"] && r[1]["result"]["ttlMs"] > 0 &&
          r[1]["result"]["_meta"]["io.modelcontextprotocol/serverInfo"]["name"] ==
          "opendynamics"
    names = [t["name"] for t in r[2]["result"]["tools"]]
    @test names == [t.name for t in OD.TOOLS] && all(
        t -> occursin(r"^[A-Za-z0-9_.-]{1,128}$", t["name"]) &&
             t["inputSchema"]["type"] == "object",
        r[2]["result"]["tools"])
    @test !r["a"]["result"]["isError"] &&
          occursin("control.gain", r["a"]["result"]["structuredContent"]["outline"])
    @test r[4]["result"]["isError"] &&
          r[4]["result"]["structuredContent"]["code"] == "missing-file"                      # a mistake the agent can correct
    @test r[5]["error"]["code"] == -32602 && r[6]["error"]["code"] == -32601 &&
          r[7]["error"]["code"] == -32022 && now in r[7]["error"]["data"]["supported"]
    @test occursin("settling", r[8]["result"]["contents"][1]["text"])
    r = talk([
        Dict("id" => 0,
            "method" => "initialize",
            "params" => Dict("protocolVersion" => "2025-06-18", "capabilities" => Dict(),
                "clientInfo" => Dict("name" => "old", "version" => "1"))),
        Dict("method" => "notifications/initialized"),
        Dict("id" => 1, "method" => "ping"),
        Dict("id" => 2,
            "method" => "tools/call",
            "params" => Dict("name" => "verify",
                "arguments" => Dict("model" => "a", "experiment" =>
                    Dict("checks" => [Dict("kind" => "stable")]))))])
    @test r[0]["result"]["protocolVersion"] == "2025-06-18" &&
          !haskey(r[0]["result"], "resultType") && r[1]["result"] == Dict() &&
          r[2]["result"]["structuredContent"]["status"] == "passed" && length(r) == 3
    r = talk(["{broken", "[]"])
    @test haskey(r, nothing)
end

@testset "A08 proposals leave the decision to the person" begin
    W = OD.Worker
    W.REALOUT[] = IOBuffer()
    m = loadmodel(joinpath(@__DIR__, "..", "examples", "control", "motor-speed.od.json"))
    m.extra["checks"] = Dict{String, Any}("checks" =>
        [Dict{String, Any}("id" => "peak", "kind" => "maximum", "signal" => "motor.i", "limit" =>
            10)])
    share(x) = W.share(Dict("model" => OD.todict(x)))["revision"]
    propose(q...; base = nothing, experiment = nothing) = W.propose(Dict{String, Any}(
        "edits" => E(q...), "intent" => "test", "base" => base,
        "experiment" => experiment, "author" => "agent"))
    @test code(() -> propose((op = "set", param = "pi.Kp", value = 0.2))) == "no-studio"
    rev = share(m)
    p = propose((op = "set", param = "pi.Kp", value = 0.1); base = rev)
    @test p["status"] == "open" && p["before"]["status"] == "failed" &&
          p["checksFrom"] == "the person's model" &&
          OD.modelfromdict(W.sharedread(Dict())["model"]).graph.blocks["pi"].params["Kp"] ==
          0.3
    # a proposal that loosens the check it fails is still judged by the person's own check
    c = deepcopy(m.extra["checks"])
    c["checks"][1]["limit"] = 100
    q = propose((op = "checks", set = c), (op = "set", param = "pi.Kp", value = 0.5))
    @test q["after"]["status"] == "failed" && any(contains("loosened"), q["changes"])
    @test code(() -> propose((op = "disconnect", to = "motor.v"))) == "breaks-model" &&
          code(() -> propose((op = "set", param = "pi.Kp", value = 0.3))) == "no-change" &&
          code(() -> propose((op = "set", param = "pi.Kp", value = 1); base = "ffffffffffff")) ==
          "unknown-revision"
    # the person changes something else, then the same thing
    m2 = applyedits(m, E((op = "set", param = "ref.final", value = 50)))
    share(m2)
    p2 = propose((op = "set", param = "pi.Kp", value = 0.2); base = rev)
    @test p2["changes"] == ["Speed controller: proportional gain Kp from 0.3 to 0.2."]
    m3 = applyedits(m2, E((op = "set", param = "pi.Kp", value = 0.35)))
    share(m3)
    @test code(() -> propose((op = "set", param = "pi.Kp", value = 0.2); base = rev)) ==
          "conflict"
    r = W.applyproposal(Dict("id" => p2["proposal"], "model" => OD.todict(m3)))
    @test length(r["conflicts"]) == 1 && !haskey(r, "model")
    r = W.applyproposal(Dict("id" => p2["proposal"],
        "model" =>
            OD.todict(applyedits(m2, E((op = "set", param = "load.final", value = 0.02))))))
    m4 = OD.modelfromdict(r["model"])
    @test r["reverified"] && m4.graph.blocks["pi"].params["Kp"] == 0.2 &&
          m4.graph.blocks["load"].params["final"] == 0.02
    W.decideproposal(Dict("id" => p2["proposal"], "decision" => "rejected", "note" => "Too slow."))
    st = Dict(x["id"] => x for x in W.sharedproposals(Dict())["proposals"])
    @test st[p2["proposal"]]["note"] == "Too slow." && st[p["proposal"]]["status"] == "open"
    W.share(Dict("on" => false))
    @test code(() -> propose((op = "set", param = "pi.Kp", value = 0.2))) == "no-studio"
    W.REALOUT[] = devnull
end

@testset "A09 nonsense from an agent never breaks the program" begin
    dir = mktempdir()
    s = OD.Service(dir)
    rng = Xoshiro(11)
    g = OD.guidetext("start")
    base = OD.parsejson(g[findfirst("{\"model\"", g)[1]:findfirst("}]}}]}", g)[end]])
    @test OD.calltool(s, "edit_model", base)[1]
    before = read(joinpath(dir, "loop.od.json"), String)
    junk() = rand(rng,
        Any[nothing, true, -1, 0, 1e308, "", "x", "plant.y", "../..", "plant.",
            ".y", "a.b.c", [], [1, "a"], [nothing], Dict{String, Any}(),
            Dict{String, Any}("a" => 1), "\0", "ü", ["plant.y"],
            Dict{String, Any}("checks" => [Dict{String, Any}()]),
            Dict{String, Any}("value" => "z", "unit" => "ms"), repeat("(", 50)])
    # half of the arguments are right, so that the nonsense gets past the first door
    good = Dict{String, Any}("model" => "loop",
        "run" => "run-1",
        "signals" => ["plant.y"],
        "check" => "end",
        "over" => Dict{String, Any}("gain.K" => [5, 9]),
        "tunable" => Dict{String, Any}("gain.K" => [1, 20]),
        "evaluations" => 20,
        "edits" => Any[Dict{String, Any}("op" => "set", "param" => "gain.K", "value" => 3)],
        "experiment" => base["edits"][end]["set"],
        "points" => 5,
        "dry_run" => true,
        "data" => Dict{String, Any}("t" => [0, 1, 2, 3],
            "columns" => Dict{String, Any}("plant.y" => [0, 0.5, 0.7, 0.8])),
        "parameters" => ["gain.K"])
    OD.calltool(s, "simulate", Dict("model" => "loop"))
    internal = String[]
    n = 0
    for t in OD.TOOLS, _ in 1:40

        t.name in ("tune", "check_strength", "find_limits", "fit") && rand(rng) < 0.7 &&
            continue
        a = Dict{String, Any}(k =>
                                  rand(rng) < 0.6 && haskey(good, k) ? deepcopy(good[k]) :
                                  junk()
        for k in keys(t.schema["properties"])
        if k in t.schema["required"] || rand(rng) < 0.4)
        t.name == "edit_model" && (a["dry_run"] = true)
        # and nonsense deeper down
        haskey(a, "edits") && a["edits"] isa Vector && !isempty(a["edits"]) &&
            a["edits"][1] isa AbstractDict && rand(rng) < 0.7 &&
            (a["edits"][1][rand(rng, ["op", "param", "value", "id", "zz"])] = junk())
        haskey(a, "experiment") && a["experiment"] isa AbstractDict &&
            haskey(a["experiment"], "checks") && !isempty(a["experiment"]["checks"]) &&
            a["experiment"]["checks"][1] isa AbstractDict && rand(rng) < 0.7 &&
            (a["experiment"]["checks"][1][rand(rng,
                ["signal", "kind", "limit", "target", "from", "to", "unit", "where", "id"])] = junk())
        ok, r = OD.calltool(s, t.name, a)
        n += 1
        ok || r["code"] != "internal" ||
            push!(internal, "$(t.name) $(JSON.json(a; allownan=true)): $(r["message"])")
        JSON.parse(OD.mcpjson(r))                                         # whatever comes back can be sent
    end
    println("      $n calls with nonsense, $(length(internal)) without a proper explanation")
    foreach(q -> println("      ", first(q, 300)),
        first(unique(q -> first(split(q, ": ")) |> x -> last(split(q, ": ")), internal), 12))
    @test read(joinpath(dir, "loop.od.json"), String) == before
    record("A09", "calls that failed without a proper explanation", length(internal), 0)
end

@testset "A10 what the first agents stumbled over" begin
    # Every item was reported by an agent of the study in docs/studies/agents.
    dir = mktempdir()
    s = OD.Service(dir)
    run_(a...; input = nothing) = cd(dir) do ;
        o, e = IOBuffer(), IOBuffer()
        c = OD.main(collect(String, a); out = o, err = e)
        (c, String(take!(o)), String(take!(e)))
    end
    for dd in values(OD.REGISTRY)                                                       # describe crashed on blocks with an empty default
        c, o, _ = run_("describe", dd.type)
        @test c == 0 && all(q -> occursin(String(q.name), o), dd.params)
    end
    g = OD.guidetext("start")
    write(joinpath(dir, "loop.json"), g[findfirst("{\"model\"", g)[1]:findfirst("}]}}]}", g)[end]])
    @test run_("call", "edit_model", "loop.json")[1] == 0
    for c in ("run", "check", "equations", "show", "verify")
        @test run_(c, "loop")[1] == 0
    end                    # names without the ending
    # a person may name any file, an operation called as by an agent may not leave its folder
    away = joinpath(@__DIR__, "..", "examples", "control", "motor-speed.od.json")
    @test run_("verify", away)[1] == 0 && run_("show", away)[1] == 0 &&
          run_("call", "verify", JSON.json(Dict("model" => away)))[1] == 1
    before = read(joinpath(dir, "loop.od.json"), String)
    write(joinpath(dir, "e.json"),
        JSON.json(Dict("model" => "loop", "edits" =>
            E((op = "set", param = "gain.K", value = 1)))))
    c, _, e = run_("call", "edit_model", "e.json", "--dry-run")
    @test c == 2 && occursin("dry_run", e) &&
          read(joinpath(dir, "loop.od.json"), String) == before
    @test run_("find_blocks", "{\"query\": \"motor\"}")[1] == 0                                                 # operations work as commands
    @test occursin("blocks", run_("block", "motor")[3]) &&
          occursin("\"type\"", OD.calltool(s, "describe", Dict())[2]["hint"]) &&
          occursin("type?", OD.calltool(s, "find_blocks", Dict("describe" => "x"))[2]["hint"])
    @test occursin("control.zoh", OD.likelyblocks("control.zero_order_hold")) &&
          occursin("microgrid.battery", OD.likelyblocks("lithium_battery"))
    @test OD.calltool(s, "compare", Dict())[2]["code"] == "missing-argument"
    twice = Dict("checks" => [Dict("kind" => "stable")],
        "scenarios" => [Dict("id" => "heavy", "set" => Dict("plant.tau" => 2))],
        "vary" => Dict("plant.tau" => Dict("relative" => 0.3)))
    @test occursin("applied twice",
        OD.calltool(s, "verify", Dict("model" => "loop", "experiment" => twice))[2]["message"])
    ok, r = OD.calltool(s,
        "tune",
        Dict("model" => "loop", "tunable" => Dict("gain.K" => [1, 5]), "evaluations" => 20))
    @test r["status"] == "no-solution" && occursin("no proof", r["notes"][1]) &&
          occursin("widen", r["notes"][1])
    # the complete example on energy, as printed in the guide, and the meter task of the study solved with the program itself
    q = OD.guidetext("energy")
    house = OD.parsejson(q[findfirst("{\"model\"", q)[1]:findfirst("}}]}", q)[end]])
    ok, r = OD.calltool(s, "edit_model", house)
    @test ok && r["ready"]
    d = JSON.parsefile(joinpath(@__DIR__, "..", "docs", "studies", "agents", "meters.json"))
    L, P = Float64.(d["load"]), Float64.(d["pv"])
    open(
        io -> (println(io, "time,load,pv");
            for k in 0:96
                println(io, lpad(k ÷ 4, 2, '0'), ":", lpad(15 * (k % 4), 2, '0'),
                    ",", L[k + 1], ",", P[k + 1])
            end),
        joinpath(dir, "meters.csv"),
        "w")
    meter(c) = Dict("path" => "meters.csv", "column" => c, "unit" => "kWh", "kind" => "cumulative")
    @test OD.calltool(s,
        "edit_model",
        Dict("model" => "house",
            "edits" => E((op = "set", param = "load.profile", value = meter("load")),
                (op = "set", param = "pv.profile", value = meter("pv")))))[1]
    ok, r = OD.calltool(s, "simulate", Dict("model" => "house", "signals" => ["bat.soc"]))
    @test ok
    # reference: an independent interval calculation (docs/studies/agents/reference.jl) gave these three numbers
    record("A10", "battery and meters: import against the reference [kWh]",
        abs(r["energy"]["flows"]["grid.import"] / 3.6e6 - 5.995000000004439), 1e-6)
    @test abs(only(r["signals"])["end"] - 0.2) < 1e-9                                                            # the true state of charge, not the usable share
    record("A10", "export against the reference [kWh]",
        abs(r["energy"]["export"] / 3.6e6 - 10.702789473686655), 1e-6)
end
