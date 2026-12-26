# julia --project=. test/runtests.jl [group ...]   groups: document control hierarchy plugins worker microgrids fixtures verify agent blocks, extended, and predictive and stiff (with --project=bridge)
using Test
include("models.jl")
include("evidence.jl")
const GROUPS = isempty(ARGS) ? ["document", "control", "hierarchy", "plugins", "worker", "microgrids", "fixtures", "verify", "agent", "blocks"] : ARGS
@testset "OpenDynamics $(join(GROUPS, " "))" verbose = true begin
    for g in GROUPS
        @testset "$g" begin
            include("$g.jl")
        end
    end
end
