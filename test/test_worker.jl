# The real worker process, driven the way the editor drives it: many requests at once, from the first moment.
using JSON, Test

function talk(requests; wait = 60)
    root = normpath(joinpath(@__DIR__, ".."))
    replies, home = Dict{Any, Any}(), mktempdir()
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --project=$(joinpath(root, "editor", "server")) --threads=4,1 $(joinpath(root, "editor", "server", "worker.jl"))`,
        "OPENDYNAMICS_HOME" => home, "OPENDYNAMICS_PLUGINS" =>
            joinpath(home, "plugins.json"),
        "JULIA_LOAD_PATH" => nothing, "JULIA_PROJECT" => nothing)
    p = open(pipeline(cmd; stderr = devnull), "r+")
    timer = Timer(_ -> kill(p), wait)
    try
        for q in requests
            println(p, JSON.json(q))
        end
        flush(p)
        while length(replies) < length(requests) && !eof(p)
            r = JSON.parse(readline(p); dicttype = Dict{String, Any})
            haskey(r, "id") && (replies[r["id"]] = r)
        end
    finally
        close(timer)
        kill(p)
    end
    return replies
end

@testset "simultaneous requests at start-up" begin
    model = JSON.parsefile(
        joinpath(@__DIR__, "..", "examples", "labs", "lab1-solution.od.json");
        dicttype = Dict{String, Any})
    ask(k) = isodd(k) ? Dict("id" => k, "method" => "hello", "params" => Dict()) :
             Dict("id" => k, "method" => "run",
        "params" => Dict("model" => model, "runId" => "r$k", "revision" => k))
    for round in 1:2
        got = talk(ask.(1:40))
        @test length(got) == 40
        @test isempty([r["error"]["message"] for r in values(got) if haskey(r, "error")])
        runs = [r["result"] for (k, r) in got if iseven(k) && haskey(r, "result")]
        @test all(
            r -> r["status"] == "success" &&
                 r["revision"] == parse(Int, r["runId"][2:end]) &&
                 length(r["meta"]["versions"]) >= 4,
            runs)
    end
end

@testset "version record under simultaneous first calls" begin
    # Two `hello` requests used to fill one shared dictionary together. About one pair in twenty corrupted
    # it, and every later run in that session failed. The check needs threads, hence its own process.
    # A waiting loop without GC.safepoint() never lets the garbage collector start: everything then waits for ever.
    code = """
    using OpenDynamics, JSON
    bad = 0
    for _ in 1:3000
        OpenDynamics.VERSIONS[] = nothing
        go = Threads.Atomic{Bool}(false)
        ts = [Threads.@spawn begin; while !go[]; GC.safepoint(); end; try JSON.json(OpenDynamics.versions()); true catch; false end; end for _ in 1:2]
        go[] = true
        global bad += count(!, fetch.(ts))
    end
    print(bad)
    """
    out = Pipe()
    p = run(
        pipeline(
            `$(Base.julia_cmd()) --startup-file=no --project=$(normpath(joinpath(@__DIR__, ".."))) --threads=4 -e $code`;
            stdout = out);
        wait = false)
    close(out.in)
    timer = Timer(_ -> kill(p, Base.SIGKILL), 120)      # a process that hangs is a failed test, not an endless one
    @test read(out, String) == "0"
    close(timer)
end
