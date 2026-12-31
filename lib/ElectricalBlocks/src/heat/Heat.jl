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
include("magnetism.jl")
include("solenoid.jl")
include("piezo.jl")
include("actuators.jl")
include("rotor.jl")
include("sensors.jl")

publish!(
    HeatCapacity, HeatResistance, CauerLadder, FosterLadder, HeatSink, HeatingResistor,
    HeatSource, TemperatureSource, HeatMeter, Housing, Inertia, TorsionSpring, RotaryFriction, Clutch,
    Gear, RackDrive, TorqueSource, SpeedSource, RotationMeter, Mass, LinearSpring,
    LinearFriction, LinearStop, ForceSource, VelocitySource, MotionMeter, Frame)

publish!(Winding, Reluctance, PermanentMagnet, EddyCurrents, MmfSource, FluxSource,
    MagneticMeter, MagneticGround, Solenoid, RotaryActuator, LinearActuator, PiezoStack,
    PiezoBender, PiezoRotor, LinearMotor)

publish!(MagnetRotor, Thermocouple, PeltierElement, Accelerometer, RateGyro,
    ProximitySensor, StrainBridge, PressureTransducer)

end
