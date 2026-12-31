# Signals and control. Every block is compared with a formula from a book or with the same
# pattern worked out in another form.
using ElectricalBlocks, LinearAlgebra, Test
import ElectricalBlocks: inports, outports, feedthrough, sample_time, initial_continuous,
                         initial_discrete, start!, outputs!, derivatives!, update!,
                         condition_count, conditions!, event!, balance, settings, about
using ElectricalBlocks: SignalBlock, Port, Setting, About, Refusal

include("../record.jl")
include("../host.jl")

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
const GRID = 2pi * 50
"Three phases with the amplitude A."
three(angle, A = 1.0) = [A * cos(angle - 2pi * k / 3) for k in 0:2]
const TEXTS = About("Test"; group = "Tests", help = "Only for a test.", source = "None")

# The blocks are checked first, because the check counts memory and nothing else may run beside it.
include("test_settings.jl")
# The long runs begin here and go on beside all other tests, if Julia has several threads.
include("longruns.jl")
include("test_edges.jl")
include("test_spectra.jl")
include("test_common_mode.jl")
include("test_drive.jl")
include("test_thyristors.jl")
include("test_transforms.jl")
include("test_measurements.jl")
include("test_lockedloops.jl")
include("test_waves.jl")
include("test_sourcewaves.jl")
include("test_logic.jl")
include("test_filters.jl")
include("test_controllers.jl")
include("test_sameinstant.jl")
include("test_convertercontrol.jl")
include("test_gridmeasurements.jl")
include("test_solarcontrol.jl")
include("test_renewables.jl")
