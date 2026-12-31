"""
Circuits with ideal switches, diodes and thyristors as ordinary differential equations, one set
for each position of the switches.

    c = Network([source("V1", 1, 0; input = 1), switch("S1", 1, 2; gate = 1),
        diode("D1", 0, 2), inductor("L1", 2, 3, 1e-4), resistor("R1", 3, 0, 5.0)])
    x, z = initialstates(c), initialmemory(c)
    commutate!(x, z, c, u, gates)      # finds the position z, puts x on its constraints
    derivatives!(dx, c, x, z, u)       # x' = A x + B u + b in this position
    margins!(g, c, x, z, u, gates)     # a value below zero asks for commutate! again

Everything is a function of four vectors of numbers: the states `x` are the capacitor voltages
and coil currents in the order of the parts, the memory `z` is the position and only changes at
events, `u` are the values of the sources, and `gates` the signals of the switches, on above
one half. An open switch is truly open and a closed one may have no resistance.

The module needs only LinearAlgebra. It knows no solver and no editor. All units are SI.
"""
module Circuits

using LinearAlgebra

export Part, Network, Position, Refusal
export resistor, capacitor, inductor, source, currentsource, switch, diode, thyristor,
       transformer, gyrator, voltage_to_voltage, voltage_to_current, current_to_voltage,
       current_to_current, law, voltage_function, current_function
export nstates, ninputs, ngates, nvalves, nmemory, initialstates, initialmemory
export derivatives!, branches!, branch, margins!, conducts, conducts!, isclosed, commutate!,
       commutate,
       observe!
export immediate

include("parts.jl")
include("linear.jl")
include("store.jl")
include("pieces.jl")
include("laws.jl")
include("positions.jl")
include("evaluate.jl")
include("search.jl")
include("immediate.jl")

end
