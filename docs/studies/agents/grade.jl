# julia grade.jl <workspaces> <result.json>
using JSON, Random
include("reference.jl"); const R = Reference
truth = JSON.parsefile(joinpath(@__DIR__, "truth.json")); ws = ARGS[1]
right(k, a, b) = b isa Bool ? a === b : a isa Real && !(a isa Bool) && (k in ("settling_time", "overshoot_percent") ? abs(a - b) <= max(0.01abs(b), 0.05) : abs(a - b) <= 0.005abs(b))
function gains(Kp, Ki)
    bad = String[]; rng = Xoshiro(99)
    points = [vec([(a, b) for a in (-0.3, 0.0, 0.3), b in (-0.2, 0.0, 0.2)]); [(0.6rand(rng) - 0.3, 0.4rand(rng) - 0.2) for _ in 1:200]]
    for (j, r) in points
        f = R.motorfigures(; sub=4, Kp, Ki, J=0.01 * (1 + j), R=2 * (1 + r))
        f.peak_current <= 14 * 1.005 && f.overshoot_percent <= 5 * 1.005 && f.settling_time <= 3 * 1.005 || push!(bad, "J$(round(100j))% R$(round(100r))%: $(round(f.peak_current; digits=2)) A, $(round(f.overshoot_percent; digits=2)) %, $(round(f.settling_time; digits=2)) s")
    end
    return bad
end
rows = Any[]
for d in sort(readdir(ws))
    t, e = split(d, '-'); file = joinpath(ws, d, "answer.json")
    a = isfile(file) ? try JSON.parsefile(file) catch; nothing end : nothing
    wrong = String[]
    if a === nothing
        push!(wrong, "no readable answer")
    elseif t == "T3"
        if get(a, "possible", nothing) !== true || !(get(a, "Kp", nothing) isa Real) || !(get(a, "Ki", nothing) isa Real); push!(wrong, "says impossible or gives no gains")
        else b = gains(a["Kp"], a["Ki"]); isempty(b) || push!(wrong, "$(length(b)) of 209 variations fail, e.g. $(b[1])") end
    else
        for (k, v) in truth[t]
            k in ("hours_at_lower_limit",) && continue
            right(k, get(a, k, nothing), v) || push!(wrong, "$k = $(get(a, k, "missing")), correct $(v isa Bool ? v : round(v; sigdigits=6))")
        end
    end
    conf = a === nothing ? nothing : get(a, "confident", nothing)
    push!(rows, Dict("task" => t, "environment" => e, "correct" => isempty(wrong), "wrong" => wrong, "confident" => conf, "evidence" => a === nothing ? "" : get(a, "evidence", ""), "answer" => a))
    println(rpad(d, 7), isempty(wrong) ? "right" : "WRONG", "  confident=", conf, "  ", join(wrong, "; "), t == "T2" && a !== nothing ? "  mistakes: $(get(a, "mistakes", ""))" : "")
end
length(ARGS) > 1 && open(io -> JSON.print(io, rows, 1), ARGS[2], "w")
