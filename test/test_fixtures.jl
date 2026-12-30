# The checked-in fixtures: models still give their recorded traces, exported scripts still run, bad models are still refused.
using OpenDynamics
const FIX = joinpath(@__DIR__, "fixtures")
function readtrace(path)
    (l = filter(!startswith('#'), readlines(path));
        (split(l[1], ','),
            reduce(vcat, permutedims(parse.(Float64, split(q, ','))) for q in l[2:end])))
end
@testset "recorded traces" begin
    worst = 0.0
    for f in filter(endswith(".od.json"), readdir(joinpath(FIX, "valid"); join = true))
        base = f[1:(end - 8)]
        tmp = tempname() * ".csv"
        OpenDynamics.writecsv(tmp, simulate(loadmodel(f)))
        # the exported script, run as a user would, but in this process
        script = tempname() * ".csv"
        empty!(ARGS)
        push!(ARGS, script)
        redirect_stdout(devnull) do ;
            include_string(Module(),
                replace(read(base * ".jl", String), "@__DIR__" =>
                    repr(joinpath(FIX, "valid"))),
                base * ".jl")
        end
        empty!(ARGS)
        (h0, a), (h1, b), (h2, c) = readtrace(base * ".csv"), readtrace(tmp),
        readtrace(script)
        @test h0 == h1 == h2 && size(a) == size(b) == size(c)
        size(a) == size(b) == size(c) && (scale = max.(1, maximum(abs, a; dims = 1));
            worst = max(worst, maximum(abs.(a .- b) ./ scale), maximum(abs.(a .- c) ./
                                                                       scale)))
    end
    record("FIX", "models and scripts against recorded traces", worst, 1e-8)
end
@testset "refused models" begin
    for f in readdir(joinpath(FIX, "invalid"); join = true)
        code = basename(f)[1:(end - 8)]
        found = try
            [q.code for q in check(loadmodel(f)) if q.severity === :error]
        catch e
            e isa ModelError ? [q.code for q in e.diagnostics] : rethrow()
        end
        @test code in found
    end
end
