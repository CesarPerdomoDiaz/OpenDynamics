# Local web server. Serves the bundled editor and relays messages between one browser session and the
# numerical worker, which it restarts after a crash. Listens on the loopback interface only.
module OpenDynamicsServer
using HTTP, JSON, Random, Sockets
using PrecompileTools: @compile_workload, @setup_workload

# Set by main(): a packaged copy may have been moved since it was compiled, and the token must be fresh.
const DIST = Ref("")
const WORKERFILE = Ref("")
const MIME = Dict(".html" => "text/html; charset=utf-8",
    ".js" => "text/javascript; charset=utf-8", ".css" => "text/css; charset=utf-8",
    ".svg" => "image/svg+xml", ".json" => "application/json",
    ".woff2" => "font/woff2", ".png" => "image/png", ".ico" => "image/x-icon")
const TOKEN = Ref("")

mutable struct Worker
    proc::Union{Nothing, Base.Process}
    ready::Bool
    pending::Vector{String}
    crashes::Vector{Float64}
end
const WORKER = Worker(nothing, false, String[], Float64[])
const CLIENTS = Set{Any}()
const LOCK = ReentrantLock()
const LASTSEEN = Ref(time())
const PORT = Ref(0)

# ---- an agent invited by the person at the editor. It gets its own key, may call only the methods below, and
# loses access when the invitation ends.
const AGENTKEY = Ref("")
const AGENTMETHODS = ("shared.read", "shared.propose", "shared.proposals")
const AWAITED = Dict{String, Channel{String}}()
const AGENTCOUNT = Ref(0)
home() = get(ENV, "OPENDYNAMICS_HOME", joinpath(homedir(), "OpenDynamics"))
sessionfile() = joinpath(home(), ".agent-session.json")

function invite(on, port)
    if on
        AGENTKEY[] = randstring(RandomDevice(), ['a':'z'; '0':'9'], 40)
        mkpath(home())
        write(sessionfile(), JSON.json(Dict("port" => port, "key" => AGENTKEY[], "pid" =>
            getpid())))
        Sys.iswindows() || chmod(sessionfile(), 0o600)
    else
        AGENTKEY[] = ""
        rm(sessionfile(); force = true)
    end
    return Dict("invited" => on, "command" => ["mcp"])
end

function agentrequest(stream, req)
    key = AGENTKEY[]
    (!isempty(key) && HTTP.header(req, "Authorization") == "Bearer " * key) ||
        return reply(stream,
            403,
            "application/json",
            JSON.json(Dict("code" => "not-invited", "message" => "The invitation has ended.")))
    q = try
        JSON.parse(String(read(stream)))
    catch
        nothing
    end
    (q isa AbstractDict && get(q, "method", "") in AGENTMETHODS) || return reply(stream,
        400,
        "application/json",
        JSON.json(Dict("code" => "forbidden",
            "message" => "An agent may only read the shared diagram and propose changes.")))
    id, box = lock(LOCK) do
        AGENTCOUNT[] += 1
        i, c = "agent-$(AGENTCOUNT[])", Channel{String}(1)
        AWAITED[i] = c
        (i, c)
    end
    timer = Timer(_ -> close(box), 300)
    try
        toworker(JSON.json(Dict("id" => id, "method" => q["method"], "params" =>
            get(q, "params", Dict()))))
        line = try
            take!(box)
        catch
            return reply(stream,
                504,
                "application/json",
                JSON.json(Dict("code" => "timeout", "message" => "The engine did not answer.")))
        end
        reply(stream, 200, "application/json", line)
    finally
        close(timer)
        lock(() -> delete!(AWAITED, id), LOCK)
    end
end

function broadcast_line(s)
    # replies to an agent go to the agent only
    if occursin("\"agent-", s)
        id = try
            get(JSON.parse(s), "id", nothing)
        catch
            nothing
        end
        box = id isa AbstractString ? lock(() -> get(AWAITED, id, nothing), LOCK) : nothing
        box === nothing || (try
                put!(box, s)
            catch
            end; return)
        id isa AbstractString && startswith(id, "agent-") && return
    end
    sendall(s)
end
sendall(s) =
    for ws in lock(() -> collect(CLIENTS), LOCK)
        try
            HTTP.WebSockets.send(ws, s)
        catch
            lock(() -> delete!(CLIENTS, ws), LOCK)
        end
    end

function startworker()
    threads = max(2, min(4, Sys.CPU_THREADS - 1))
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) --threads=$threads,1 $(WORKERFILE[])`
    sys = get(ENV, "OPENDYNAMICS_SYSIMAGE", "")
    isempty(sys) || (cmd = `$cmd --sysimage $sys`)
    p = open(pipeline(cmd; stderr = stderr), "r+")
    lock(LOCK) do
        WORKER.proc = p
        WORKER.ready = false
    end
    @async begin
        for line in eachline(p)
            if !WORKER.ready
                lock(LOCK) do
                    WORKER.ready = true
                    foreach(q -> println(p, q), WORKER.pending)
                    empty!(WORKER.pending)
                    flush(p)
                end
            end
            broadcast_line(line)
        end
        wait(p)
        if WORKER.proc === p
            push!(WORKER.crashes, time())
            recent = count(>(time() - 60), WORKER.crashes)
            lock(() -> empty!(WORKER.pending), LOCK)
            broadcast_line(JSON.json(Dict("event" => "worker-exit", "code" => p.exitcode,
                "restarting" => recent <= 4)))
            recent <= 4 && startworker()
        end
    end
    return p
end

function toworker(line)
    lock(LOCK) do
        if WORKER.ready && WORKER.proc !== nothing && process_running(WORKER.proc)
            println(WORKER.proc, line)
            flush(WORKER.proc)
        else
            push!(WORKER.pending, line)
        end
    end
end

# Only pages served by this process, on a loopback name, may talk to the engine. This blocks other
# web sites open in the same browser and DNS-rebinding tricks.
localhosts(port) = ("127.0.0.1:$port", "localhost:$port")
function trusted(req, port)
    HTTP.header(req, "Host") in localhosts(port) || return false
    origin = HTTP.header(req, "Origin")
    return isempty(origin) || origin in ("http://" .* localhosts(port))
end

function reply(stream, status, type, body)
    HTTP.setstatus(stream, status)
    HTTP.setheader(stream, "Content-Type" => type)
    HTTP.setheader(stream, "Content-Length" => string(sizeof(body)))
    HTTP.setheader(stream, "Cache-Control" => "no-cache")
    HTTP.setheader(stream, "X-Content-Type-Options" => "nosniff")
    HTTP.setheader(stream, "Referrer-Policy" => "no-referrer")
    HTTP.setheader(stream,
        "Content-Security-Policy" => "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; connect-src 'self' ws://127.0.0.1:* ws://localhost:*; frame-ancestors 'self'; base-uri 'none'; form-action 'none'")
    HTTP.startwrite(stream)
    write(stream, body)
end

function session(ws)
    first = JSON.parse(String(HTTP.WebSockets.receive(ws)))
    if get(first, "token", "") != TOKEN[]
        HTTP.WebSockets.send(ws, JSON.json(Dict("event" => "denied")))
        return
    end
    lock(() -> push!(CLIENTS, ws), LOCK)
    HTTP.WebSockets.send(ws,
        JSON.json(Dict("event" => "welcome", "ready" => WORKER.ready, "invited" =>
            !isempty(AGENTKEY[]))))
    try
        for msg in ws
            LASTSEEN[] = time()
            text = replace(String(msg), '\n' => ' ')
            if occursin("\"agent.invite\"", text) &&
               (q = JSON.parse(text); get(q, "method", "") == "agent.invite")
                HTTP.WebSockets.send(ws,
                    JSON.json(Dict("id" => q["id"], "result" =>
                        invite(q["params"]["on"] == true, PORT[]))))
                continue
            end
            toworker(text)
        end
    finally
        lock(() -> delete!(CLIENTS, ws), LOCK)
        LASTSEEN[] = time()
    end
end

function handler(port)
    return function (stream)
        req = stream.message
        trusted(req, port) ||
            return reply(stream, 403, "text/plain", "This address is only for the local editor.")
        path = first(split(req.target, '?'))
        path == "/agent" && return req.method == "POST" ? agentrequest(stream, req) :
               reply(stream, 405, "text/plain", "POST expected.")
        if path == "/ws"
            HTTP.WebSockets.isupgrade(req) ||
                return reply(stream, 400, "text/plain", "WebSocket expected.")
            return HTTP.WebSockets.upgrade(session, stream)
        end
        rel = path == "/" ? "index.html" : HTTP.unescapeuri(path[2:end])
        file = normpath(joinpath(DIST[], rel))
        (startswith(file, joinpath(DIST[], "")) && isfile(file)) ||
            return reply(stream, 404, "text/plain", "Not found.")
        reply(stream, 200, get(MIME, lowercase(splitext(file)[2]), "application/octet-stream"), read(file))
    end
end

function freeport(want)
    for p in (want, 0)
        try
            s = listen(ip"127.0.0.1", p)
            port = Int(getsockname(s)[2])
            close(s)
            return port
        catch
        end
    end
    error("no free local port")
end

function openbrowser(url)
    try
        Sys.iswindows() ?
        Base.run(`rundll32 url.dll,FileProtocolHandler $url`; wait = false) :
        Sys.isapple() ? Base.run(`open $url`; wait = false) :
        Base.run(pipeline(`xdg-open $url`; stdout = devnull, stderr = devnull); wait = false)
    catch
        println("Open this address in a browser: ", url)
    end
end

function serve(; port = 8471, browser = true, linger = true)
    isfile(joinpath(DIST[], "index.html")) ||
        error("The editor bundle is missing. Run `npm ci && npm run build` in the editor folder.")
    port = freeport(port)
    PORT[] = port
    rm(sessionfile(); force = true)       # left behind by a session that was killed
    startworker()
    HTTP.listen!(handler(port), "127.0.0.1", port)
    url = "http://127.0.0.1:$port/#token=$(TOKEN[])"
    println("OpenDynamics Studio is running at ", url)
    println("Close the browser tab and press Ctrl+C here to stop.")
    flush(stdout)
    browser && openbrowser(url)
    try
        while true
            sleep(1)
            # started from a desktop shortcut: leave once the last tab has been closed for a while
            linger || (isempty(CLIENTS) && time() - LASTSEEN[] > 120 && break)
        end
    catch e
        e isa InterruptException || rethrow()
    finally
        isempty(AGENTKEY[]) || rm(sessionfile(); force = true)
        p = WORKER.proc
        WORKER.proc = nothing
        p === nothing || kill(p)
    end
end

function main(args; folder)
    DIST[] = normpath(joinpath(folder, "..", "dist"))
    WORKERFILE[] = joinpath(folder, "worker.jl")
    TOKEN[] = get(ENV, "OPENDYNAMICS_TOKEN", randstring(RandomDevice(), ['a':'z'; '0':'9'], 40))
    LASTSEEN[] = time()
    p = findfirst(==("--port"), args)
    serve(; port = p === nothing ? 8471 : parse(Int, args[p + 1]),
        browser = !("--no-browser" in args), linger = !("--autoexit" in args))
end

# Serve one page and one socket to ourselves while the package is compiled, so that a start takes no compiling.
@setup_workload begin
    @compile_workload begin
        mktempdir() do dir
            write(joinpath(dir, "index.html"), "<p>warm-up")
            DIST[], TOKEN[] = dir, "warm"
            port = freeport(0)
            server = HTTP.listen!(handler(port), "127.0.0.1", port)
            try
                HTTP.get("http://127.0.0.1:$port/")
                HTTP.get("http://127.0.0.1:$port/none"; status_exception = false)
                HTTP.WebSockets.open("ws://127.0.0.1:$port/ws") do ws
                    HTTP.WebSockets.send(ws, JSON.json(Dict("token" => "warm")))
                    HTTP.WebSockets.receive(ws)
                    HTTP.WebSockets.send(ws, "{}")
                    broadcast_line("{}")
                    HTTP.WebSockets.receive(ws)
                end
            finally
                close(server)
            end
        end
    end
    precompile(startworker, ())
    precompile(main, (Vector{String},))
    precompile(openbrowser, (String,))
    empty!(CLIENTS)
    empty!(WORKER.pending)
    DIST[], TOKEN[] = "", ""
end
end
