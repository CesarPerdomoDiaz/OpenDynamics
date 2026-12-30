# Signals and control. Every block is compared with a formula from a book or with the same
# pattern worked out in another form.
using ElectricalBlocks, LinearAlgebra, Test
import ElectricalBlocks: inports, outports, feedthrough, sample_time, initial_continuous,
                         initial_discrete, start!, outputs!, derivatives!, update!,
                         condition_count, conditions!, event!, balance, settings, about
using ElectricalBlocks: SignalBlock, Port, Setting, About, Refusal

include("../record.jl")
include("../host.jl")

"""
`simulate`, always with the same types of arguments. Without this Julia would compile the whole
simulator again for each list of blocks and each input, which takes longer than the runs.
"""
function run_model(
        blocks, wires, stop; inputs = [], stops = [], start = 0.0, maxstep = Inf,
        edges = false)
    return simulate(Pair{String, Any}[blocks...], Pair{String, String}[wires...],
        Float64(stop); inputs = Pair{String, Any}[inputs...], stops = Float64[stops...],
        start = Float64(start), maxstep = Float64(maxstep), edges)
end
"The outputs of a block without states."
function evaluate(b, u...)
    y = Tuple(zeros(p.size) for p in outports(b))
    outputs!(
        y, b, Float64[], Float64[], map(v -> v isa Number ? fill(float(v)) : v, u), 0.0)
    return length(y) == 1 ? y[1] : y
end
"The times at which each element of a port rises above one half, and at which it falls."
function edges_of(r, name)
    s = r[name]
    s = s isa Vector ? reshape(s, 1, :) : s
    return map(axes(s, 1)) do i
        ks = [k for k in 2:size(s, 2) if (s[i, k] > 0.5) != (s[i, k - 1] > 0.5)]
        (rises = [r.t[k] for k in ks if s[i, k] > 0.5],
            falls = [r.t[k] for k in ks if s[i, k] <= 0.5])
    end
end
"The largest distance between two lists of times, or infinity if one has more than the other."
function distance(found, wanted)
    length(found) == length(wanted) || return Inf
    return maximum(abs, found - wanted; init = 0.0)
end
"""
The largest result of `f` for all cases, or of each if it gives several. The runs go side by side
if Julia has several threads, so what `f` assigns has to be its own: `local`.
"""
function worst_of(f, cases)
    return reduce((a, b) -> max.(a, b), fetch.([Threads.@spawn f(c...) for c in cases]))
end
const TEXTS = About("Test"; group = "Tests", help = "Only for a test.", source = "None")

include("test_edges.jl")
include("test_spectra.jl")
include("test_common_mode.jl")
include("test_drive.jl")
include("test_thyristors.jl")
include("test_transforms.jl")
include("test_measurements.jl")
include("test_lockedloops.jl")
