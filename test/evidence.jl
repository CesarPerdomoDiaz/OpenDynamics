# Measured values of every acceptance case, written to build/evidence for the validation report.
using JSON
const EVIDENCE = Dict{String, Any}[]
function record(id, what, value, limit)
    pass = value <= limit
    push!(EVIDENCE,
        Dict("id" => id, "check" => what, "value" => Float64(value),
            "limit" => Float64(limit), "pass" => pass))
    println(rpad(id, 5), rpad(what, 52), " ",
        rpad(string(round(Float64(value); sigdigits = 4)), 12),
        " ≤ ", limit, pass ? "" : "   FAIL")
    @test value <= limit
end
atexit() do
    isempty(EVIDENCE) && return
    dir = joinpath(@__DIR__, "..", "build", "evidence")
    mkpath(dir)
    for id in unique(e["id"] for e in EVIDENCE)
        write(joinpath(dir, "$id.json"), JSON.json(filter(e -> e["id"] == id, EVIDENCE)))
    end
end
