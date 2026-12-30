# The tests of the package. They need nothing else of the repository.
# The files in circuits/ test the network beneath, the others the blocks made of it.
# With several threads (JULIA_NUM_THREADS) the random circuits run side by side.
using ElectricalBlocks, LinearAlgebra, Random, Test
using ElectricalBlocks.Circuits
using ElectricalBlocks: Circuits

include("record.jl")

"The refusal that a call ends with, or nothing."
function refusal(f)
    try
        f()
        return nothing
    catch e
        return e isa Refusal ? e : rethrow()
    end
end
says(e, words...) = e !== nothing && all(w -> occursin(w, sprint(showerror, e)), words)

include("circuits/run.jl")
include("circuits/random.jl")
include("circuits/stubborn.jl")
include("simulator.jl")
include("checkblock.jl")

@testset "ElectricalBlocks" verbose = true begin
    include("circuits/test_known.jl")
    include("circuits/test_refusals.jl")
    include("circuits/test_hosts.jl")
    include("circuits/test_random.jl")
    include("test_circuit.jl")
    include("test_circuitblock.jl")
end
