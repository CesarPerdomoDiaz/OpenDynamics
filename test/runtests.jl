# julia --project=. test/runtests.jl [group ...]   groups: document control hierarchy microgrid ems plugins
using Test
include("models.jl")
include("evidence.jl")
const GROUPS = isempty(ARGS) ? ["document", "control", "hierarchy", "plugins", "microgrids"] : ARGS
@testset "OpenDynamics $(join(GROUPS, " "))" verbose = true begin
    for g in GROUPS
        @testset "$g" begin
            include("$g.jl")
        end
    end
end
