# Measured values against their limits. With a folder in the variable EVIDENCE they are also
# written there, one file for each case, for docs/make_validation.py.

const MEASURED = Vector{NTuple{4, Any}}()
function record(id, what, value, limit)
    println(rpad(id, 5), rpad(what, 66), " ",
        round(Float64(value); sigdigits = 3), " ≤ ", limit)
    push!(MEASURED, (id, strip(what), Float64(value), Float64(limit)))
    @test value <= limit
end

atexit() do
    folder = get(ENV, "EVIDENCE", "")
    isempty(folder) && return
    mkpath(folder)
    for id in unique(q[1] for q in MEASURED)
        rows = ["""{"id": "$i", "check": "$what", "value": $v, "limit": $l, "pass": $(v <= l)}"""
                for (i, what, v, l) in MEASURED if i == id]
        write(joinpath(folder, "$id.json"), "[" * join(rows, ",\n ") * "]\n")
    end
end
