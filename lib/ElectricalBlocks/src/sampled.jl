# Sampled blocks: what a digital controller does once in each period.

"""
A block that reads its inputs at exact, regular instants and holds its outputs in between. It
says what one sample does, and the functions of the interface follow from that.

- `sample(b, z, u)` returns the next states and the outputs, both as flat tuples of numbers.
- `memory(b)` are the states at the start. Without a method there are none.
- The settings contain [`sampling`](@ref), and [`DELAY`](@ref) if the block may need a period to
  calculate. Its outputs then wait in the discrete state until the next sample. Everyone can see
  this delay, and it is off unless asked for.
"""
abstract type SampledBlock <: SignalBlock end
function sample end
memory(::SampledBlock) = Float64[]

"The setting `sampling_frequency` of a [`SampledBlock`](@ref)."
function sampling(default)
    Setting("sampling_frequency", :number, default; unit = "Hz", smallest = 1e-3,
        largest = 1e9, help = "How often per second the block reads its inputs")
end
"The setting `calculation_delay` of a [`SampledBlock`](@ref)."
const DELAY = Setting("calculation_delay", :flag, false;
    help = "The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate")

"The time from one sample to the next, in seconds."
period(b::SampledBlock) = 1 / b.sampling_frequency
"Does the block need a period to calculate?"
function late(b::T) where {T <: SampledBlock}
    hasfield(T, :calculation_delay) && b.calculation_delay
end

sample_time(b::SampledBlock) = inv(rationalize(Int, b.sampling_frequency))
function initial_discrete(b::SampledBlock)
    late(b) || return memory(b)
    return [memory(b); zeros(sum(p -> prod(p.size), outports(b)))]
end
feedthrough(b::SampledBlock) = fill(!late(b), length(inports(b)))
spread!(::Tuple{}, values, k) = nothing
function spread!(y::Tuple, values, k)
    for i in eachindex(y[1])
        y[1][i] = values[k + i]
    end
    return spread!(Base.tail(y), values, k + length(y[1]))
end
function outputs!(y, b::SampledBlock, x, z, u, t)
    late(b) ? spread!(y, z, length(z) - sum(length, y)) : spread!(y, sample(b, z, u)[2], 0)
    return nothing
end
function update!(znext, b::SampledBlock, x, z, u, t)
    states, values = sample(b, z, u)
    for i in eachindex(states)
        znext[i] = states[i]
    end
    if late(b)
        for i in eachindex(values)
            znext[length(states) + i] = values[i]
        end
    end
    return nothing
end
