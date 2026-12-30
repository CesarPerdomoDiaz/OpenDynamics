# A Model Context Protocol server on standard input and output. It speaks the stateless 2026-07-28 revision and
# the older ones that begin with `initialize`. Every tool is one of the operations in service.jl.

const MCP_VERSIONS = ["2026-07-28", "2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
const MCP_MODERN = "2026-07-28"
function mcpinfo()
    Dict{String, Any}("name" => "opendynamics", "title" => "OpenDynamics",
        "version" => string(pkgversion(@__MODULE__)))
end
const MCP_HELP = "Build, simulate and verify dynamic models (control systems, circuits, DC microgrids) as block diagrams. Call guide first."

function mcptool(t::Tool)
    Dict{String, Any}("name" => t.name, "title" => t.title,
        "description" => t.doc, "inputSchema" => t.schema,
        "annotations" =>
            Dict{String, Any}("readOnlyHint" => !t.writes, "destructiveHint" => false,
                "idempotentHint" => !t.writes, "openWorldHint" => false))
end

function mcpreply(s::Service, q)
    method, prm = get(q, "method", ""), asdict(get(q, "params", nothing))
    meta = asdict(get(prm, "_meta", nothing))
    asked = get(meta, "io.modelcontextprotocol/protocolVersion", nothing)
    modern = asked !== nothing || method == "server/discover"
    err(code, msg; data = nothing) = Dict{String, Any}("error" =>
        merge(Dict{String, Any}("code" => code, "message" => msg),
            data === nothing ? Dict{String, Any}() : Dict{String, Any}("data" => data)))
    asked === nothing || asked in MCP_VERSIONS ||
        return err(-32022, "Unsupported protocol version";
            data = Dict{String, Any}("supported" => MCP_VERSIONS, "requested" => asked))
    function done(r; cache = false)
        if modern
            r["resultType"] = "complete"
            r["_meta"] = Dict{String, Any}("io.modelcontextprotocol/serverInfo" =>
                mcpinfo())
            cache && (r["ttlMs"] = 3_600_000; r["cacheScope"] = "public")
        end
        return Dict{String, Any}("result" => r)
    end
    caps = Dict{String, Any}("tools" => Dict{String, Any}(), "resources" =>
        Dict{String, Any}())
    if method == "server/discover"
        return done(
            Dict{String, Any}("supportedVersions" => MCP_VERSIONS,
                "capabilities" => caps, "instructions" => MCP_HELP);
            cache = true)
    elseif method == "initialize"
        v = get(prm, "protocolVersion", "")
        return done(Dict{String, Any}(
            "protocolVersion" => v in MCP_VERSIONS && v != MCP_MODERN ? v : MCP_VERSIONS[2],
            "capabilities" => caps, "serverInfo" => mcpinfo(), "instructions" => MCP_HELP))
    elseif method == "ping"
        return done(Dict{String, Any}())
    elseif method == "tools/list"
        return done(
            Dict{String, Any}("tools" => [mcptool(t)
             for t in TOOLS if !(s.readonly && t.name in ("propose_change",))]);
            cache = true)
    elseif method == "tools/call"
        name = get(prm, "name", nothing)
        name isa AbstractString && haskey(TOOLOF, name) ||
            return err(-32602, "Unknown tool: $name")
        ok, r = calltool(s, name, get(prm, "arguments", nothing))
        # the guide and outlines are text; quoting them inside JSON would only make them harder to read
        text = ok && haskey(r, "text") ? r["text"] : mcpjson(r)
        return done(Dict{String, Any}(
            "content" => [Dict{String, Any}("type" => "text", "text" => text)],
            "structuredContent" => r, "isError" => !ok))
    elseif method == "resources/list"
        return done(
            Dict{String, Any}("resources" =>
                [Dict{String, Any}(
                     "uri" => "opendynamics://guide/$t", "name" => "guide-$t",
                     "title" => "Guide: $t", "mimeType" => "text/markdown")
                 for t in ("start", "edits", "checks", "data", "energy",
                    "shell", "blocks", "units", "studio", "limits")]);
            cache = true)
    elseif method == "resources/templates/list"
        return done(Dict{String, Any}("resourceTemplates" => []); cache = true)
    elseif method == "resources/read"
        uri = string(get(prm, "uri", ""))
        t = replace(uri, "opendynamics://guide/" => "")
        haskey(GUIDE, t) || return err(-32602, "Resource not found: $uri")
        return done(
            Dict{String, Any}("contents" =>
                [Dict{String, Any}("uri" => uri, "mimeType" => "text/markdown", "text" =>
                    guidetext(t))]);
            cache = true)
    end
    return err(-32601, "Method not found: $method")
end
mcpjson(x) = JSON.json(x; allownan = true, nan = "null", inf = "null", ninf = "null")

"""
    mcpserve(service; input, output)

Answer requests until the input closes. Requests run side by side; a cancelled one gets no answer.
"""
function mcpserve(s::Service; input::IO = stdin, output::IO = stdout)
    lk = ReentrantLock()
    cancelled = Set{Any}()
    say(x) = (line = mcpjson(merge(Dict{String, Any}("jsonrpc" => "2.0"), x));
        lock(lk) do ;
            write(output, line, '\n')
            flush(output)
        end)
    tasks = Task[]
    for line in eachline(input)
        isempty(strip(line)) && continue
        q = try
            JSON.parse(line; dicttype = Dict{String, Any})
        catch
            say(Dict{String, Any}("id" => nothing,
                "error" => Dict{String, Any}("code" => -32700, "message" => "Parse error")))
            continue
        end
        if !(q isa AbstractDict) || !(get(q, "method", nothing) isa AbstractString)
            say(Dict{String, Any}(
                "id" => q isa AbstractDict ? get(q, "id", nothing) : nothing,
                "error" =>
                    Dict{String, Any}("code" => -32600, "message" => "Invalid request")))
            continue
        end
        if !haskey(q, "id")       # a notification
            q["method"] == "notifications/cancelled" &&
                lock(() -> push!(cancelled, get(asdict(get(q, "params", nothing)), "requestId", nothing)), lk)
            continue
        end
        push!(tasks,
            Threads.@spawn :default begin
                r = try
                    mcpreply(s, q)
                catch e
                    @error "request failed" exception = (e, catch_backtrace())
                    Dict{String, Any}("error" =>
                        Dict{String, Any}("code" => -32603, "message" => "Internal error"))
                end
                lock(() -> q["id"] in cancelled, lk) ||
                    say(merge(Dict{String, Any}("id" => q["id"]), r))
            end)
        filter!(!istaskdone, tasks)
    end
    foreach(wait, tasks)
    return nothing
end

"Ask an open editor something over its local port. The address and key are in a file that exists only while an agent is invited."
function studiolink(home)
    file = joinpath(home, ".agent-session.json")
    return function (method, params)
        isfile(file) || fail("no-studio",
            "No editor has invited an agent.";
            hint = "Ask the person to choose Agent › Invite an agent in OpenDynamics Studio.")
        d = JSON.parsefile(file; dicttype = Dict{String, Any})
        body = JSON.json(Dict("method" => method, "params" => params))
        sock = try
            Sockets.connect(ip"127.0.0.1", Int(d["port"]))
        catch
            fail("no-studio", "The editor that invited an agent is no longer running.")
        end
        try
            write(sock,
                "POST /agent HTTP/1.1\r\nHost: 127.0.0.1:$(d["port"])\r\nAuthorization: Bearer $(d["key"])\r\nContent-Type: application/json\r\nContent-Length: $(sizeof(body))\r\nConnection: close\r\n\r\n",
                body)
            head = readuntil(sock, "\r\n\r\n")
            code = parse(Int, split(head, ' ')[2])
            text = String(read(sock))
            n = match(r"content-length:\s*(\d+)"i, head)
            n === nothing || (text = String(codeunits(text)[1:min(end, parse(Int, n[1]))]))
            r = JSON.parse(text; dicttype = Dict{String, Any})
            code == 200 || fail(string(get(r, "code", "studio")),
                string(get(r, "message", "The editor refused the request.")))
            if haskey(r, "error")
                e = r["error"]
                ds = get(e, "diagnostics", [])
                isempty(ds) ? fail("studio", string(e["message"])) :
                throw(ModelError([Diagnostic(Symbol(q["severity"]), q["code"],
                                      q["message"]; block = q["block"],
                                      port = q["port"], hint = q["hint"]) for q in ds]))
            end
            return r["result"]
        finally
            close(sock)
        end
    end
end
