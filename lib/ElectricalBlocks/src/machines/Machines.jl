"""
Machines and drives: motors, generators, their sensors and their control.
"""
module Machines

include("../names.jl")
using ..Signals: PulseWidthModulator
include("shaft.jl")
include("windings.jl")
include("curves.jl")
include("tables.jl")
include("currenttables.jl")
include("synchronous.jl")
include("inductiontable.jl")
include("induction.jl")
include("fieldmachine.jl")
include("brushless.jl")
include("measurements.jl")
include("control.jl")
include("references.jl")
include("drives.jl")
include("switching.jl")
include("fieldwinding.jl")
include("onecurrent.jl")
include("torque.jl")
include("sensors.jl")
include("motors.jl")
include("singlephase.jl")
include("reluctance.jl")
include("reluctancemotor.jl")
include("stepper.jl")

publish!(Shaft, InductionMachine, PermanentMagnetMachine, SynchronousReluctanceMachine,
    HybridExcitationMachine, PermanentMagnetTableMachine, SynchronousMachine,
    SynchronousTableMachine, InductionTableMachine, BrushlessMachine, MachineMeasurement, SlipMeasurement,
    CurrentController, VoltageLimiter, CurrentReference, SpeedController, SynchronousControl,
    TorqueEstimator, RotorFluxObserver, InductionControl, ScalarControl, SixStepCommutation,
    HysteresisControl, FieldCurrentController, FieldCurrentReference, FieldWindingControl,
    BrushlessCurrentController, DCCurrentController, DCVoltageController,
    DirectTorqueControl, DirectTorqueVectorControl, IncrementalEncoder, QuadratureDecoder,
    HallSensors, HallDecoder, InductivePositionSensor, Resolver, ResolverConverter,
    DCMotor, InductionMotor, PermanentMagnetMotor, BrushlessMotor,
    SinglePhaseInductionMotor, SinglePhaseInductionControl, SinglePhaseTorqueControl,
    SwitchedReluctanceMachine, ReluctanceCommutation, ReluctanceHysteresisControl,
    ReluctanceCurrentController, ReluctancePulses, StepperMotor, StepperDriver, ServoPulseDecoder,
    SwitchedReluctanceMotor, ReluctanceBridge, StepperMotorDriver)

end
