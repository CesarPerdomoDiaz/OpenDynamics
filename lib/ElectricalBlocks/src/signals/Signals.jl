"""
Signals and control: pulses, transforms, filters, measurements and controllers.
"""
module Signals

include("../names.jl")
include("pulses.jl")

publish!(PulseWidthModulator)

end
