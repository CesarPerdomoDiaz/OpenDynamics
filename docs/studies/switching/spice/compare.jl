# The circuits of smooth.jl in ngspice.   julia --project=docs/studies/switching/spice docs/studies/switching/spice/compare.jl
include("ngspice.jl")
const LAW = ".model D D(IS=1e-14 N=1)"
t, a, b = NgSpice.transient("V1 1 0 SIN(0 20 50)\nR1 1 2 1\nC1 3 4 100u IC=0\nR2 3 4 100\nR3 4 0 1k\nD1 2 3 D\nD2 0 3 D\nD3 4 2 D\nD4 4 0 D\n$LAW", ["3", "4"]; tstop=0.055, step="1u")
println("bridge ", a[end] - b[end])
t, v, i = NgSpice.transient("V1 1 0 SIN(0 5 200)\nR1 1 2 1k\nR2 2 3 100\nL1 3 0 0.1 IC=0\nD1 2 0 D\nD2 0 2 D\n$LAW", ["2", "l1#branch"]; tstop=0.0112, step="0.2u")
println("limiter ", v[end], " ", i[end])
