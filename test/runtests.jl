# julia --project=. test/runtests.jl [group ...]   groups: document control hierarchy plugins worker microgrids fixtures verify search agent blocks drives library libraryuse circuits shafts grids, extended, and predictive and stiff (with --project=editor/server)
using Test
include("models.jl")
include("evidence.jl")
const GROUPS = isempty(ARGS) ?
               ["document", "control", "hierarchy", "plugins", "worker", "microgrids",
    "fixtures", "verify", "search", "agent", "blocks", "drives",
    "library", "libraryuse", "circuits", "shafts", "grids"] : copy(ARGS)      # a copy: a test may change ARGS
const RAN = String[]
@testset "OpenDynamics $(join(GROUPS, " "))" verbose = true begin
    for g in GROUPS
        @testset "$g" begin
            include("test_$g.jl")
            @test Test.get_testset().n_passed + length(Test.get_testset().results) > 0      # a group without tests is a mistake
            push!(RAN, g)
        end
    end
    RAN == GROUPS || error("ran $RAN instead of $GROUPS")      # no @test: the number of checks must not depend on how the groups are split
end
