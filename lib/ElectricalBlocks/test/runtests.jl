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

"The folder with the tests of a block."
function folder(T)
    name = lowercase(String(ElectricalBlocks.library(T)))
    return name == "electricalblocks" ? "circuits" : name
end

@testset "ElectricalBlocks" verbose = true begin
    chosen = filter(q -> isfile(joinpath(@__DIR__, q, "runtests.jl")), CHOSEN)
    # The check comes first, while only one thread compiles. If one thread compiles a function while
    # another is still busy with the one that it calls, Julia 1.13 may join them by a slower call,
    # which takes a little memory each time, and the check would complain about it.
    @testset "every block" begin
        for T in filter(T -> folder(T) in chosen, blocks())
            @test check(T())
            @test !isdefined(Base, nameof(T))
        end
        @test allunique(nameof.(blocks()))
    end
    for name in chosen
        @testset "$name" begin
            run_tests(name)
        end
    end
end
