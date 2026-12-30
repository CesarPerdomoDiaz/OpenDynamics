# Circuits with ideal switches, diodes and thyristors.
using ElectricalBlocks, LinearAlgebra, Random, Test
using ElectricalBlocks: Circuits

include("../record.jl")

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

include("run.jl")
include("random.jl")
include("stubborn.jl")

include("test_known.jl")
include("test_refusals.jl")
include("test_hosts.jl")
include("test_random.jl")
