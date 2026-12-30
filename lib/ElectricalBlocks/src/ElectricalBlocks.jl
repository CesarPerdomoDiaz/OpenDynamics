"""
Electrical parts as plain functions, for any simulator that is written in Julia.

The first part is [`Circuits`](@ref): circuits with ideal switches, diodes and thyristors.
"""
module ElectricalBlocks

include("circuits/Circuits.jl")
using .Circuits
for name in names(Circuits)
    @eval export $name
end

end
