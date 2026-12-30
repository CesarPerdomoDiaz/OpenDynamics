# The tests of the package. They need nothing else of the repository.
#   julia --project=lib/ElectricalBlocks -e "using Pkg; Pkg.test()"
#   julia --project=lib/ElectricalBlocks -e "using Pkg; Pkg.test(test_args = [\"signals\"])"      one library
# With several threads (JULIA_NUM_THREADS) the random circuits run side by side.
using ElectricalBlocks, Test

"Every library has its own module, so that the names in their tests cannot meet."
function run_tests(name)
    m = Module(Symbol(name))
    Core.eval(m, :(include(path) = Base.include($m, path)))
    Base.include(m, joinpath(@__DIR__, name, "runtests.jl"))
end
const FOLDERS = [
    "base", "circuits", "signals", "machines", "grids", "converters", "threephase",
    "heat", "electronics"]
const CHOSEN = isempty(ARGS) ? FOLDERS : ARGS
@assert issubset(CHOSEN, FOLDERS) "libraries: $(join(FOLDERS, ", "))"

@testset "ElectricalBlocks" verbose = true begin
    for name in filter(q -> isfile(joinpath(@__DIR__, q, "runtests.jl")), CHOSEN)
        @testset "$name" begin
            run_tests(name)
            for T in filter(T -> lowercase(String(ElectricalBlocks.library(T))) == name, blocks())
                @test check(T())
                @test !isdefined(Base, nameof(T))
            end
        end
    end
    names_ = nameof.(blocks())
    @test allunique(names_)
end
