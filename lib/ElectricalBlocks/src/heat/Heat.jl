"""
Heat, magnetism and motion: thermal and magnetic circuits, actuators and sensors.
"""
module Heat

include("../names.jl")
using ..Assemblies
include("bodies.jl")
include("cooling.jl")
include("motion.jl")
include("friction.jl")
include("stop.jl")
include("meters.jl")

publish!(
    HeatCapacity, HeatResistance, CauerLadder, FosterLadder, HeatSink, HeatingResistor,
    HeatSource, TemperatureSource, HeatMeter, Housing, Inertia, TorsionSpring, RotaryFriction, Clutch,
    Gear, RackDrive, TorqueSource, SpeedSource, RotationMeter, Mass, LinearSpring,
    LinearFriction, LinearStop, ForceSource, VelocitySource, MotionMeter, Frame)

end
