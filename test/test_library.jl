# Blocks of the electrical library on the canvas: the same results as in the small simulator of the package, for every
# block and for systems of several.
using OpenDynamics
isdefined(Main, :LibraryRuns) || include("library.jl")
using .LibraryRuns: difference, studio, someinputs, signalblocks, three, plant, Wave, Stand,
                    Host, EB

const LENGTH = Dict("Signals" => 0.045, "Machines" => 0.03, "Grids" => 2.0, "Converters" =>
    0.01)
"Blocks with many pulses need no long run to show all they do."
function short(b)
    b isa Union{EB.PulseWidthModulator, EB.BridgeModulator, EB.ModuleModulator} ? 1e-3 : Inf
end
"The inductance of a machine from tables jumps at the lines of its table, and each jump costs both solvers digits."
function tolerances(b)
    b isa Union{EB.PermanentMagnetTableMachine, EB.SynchronousTableMachine,
        EB.InductionTableMachine} ? (; reltol = 1e-11, abstol = 1e-13) : (;)
end

@testset "every signal block gives the same as in the package" begin
    results = map(signalblocks()) do T
        b = T()
        stop = min(short(b), get(LENGTH, String(EB.library(T)), 0.01))
        worst, place, r, h = difference(["b" => b], [], someinputs(b), stop; tolerances(b)...)
        worst > 1e-7 && println(nameof(T), ": ", place)
        (worst, nameof(T))
    end
    worst, T = maximum(results)
    record("LB01", "$(length(results)) blocks against the package, worst: $T", worst, 1e-7)
end

# ---------------------------------------------------------------- systems

"An inverter whose legs are ideal: the voltages of three phases from six gates."
struct Legs <: EB.SignalBlock
    supply::Float64
end
EB.inports(::Legs) = [EB.Port("gates"; size = (6,))]
EB.outports(::Legs) = [EB.Port("voltage"; size = (3,), unit = "V")]
function EB.outputs!(y, b::Legs, x, z, u, t)
    foreach(k -> y[1][k] = b.supply * (u[1][2k - 1] - 0.5), 1:3)
    return nothing
end
function legs(supply)
    build!(m, name) = begin
        K = [j == 2i - 1 ? supply / 2 : j == 2i ? -supply / 2 : 0.0 for i in 1:3, j in 1:6]
        add_block!(m, name, "control.matrix_gain"; K)       # one of the two gates is always on
    end
    return Stand(Legs(supply), build!, Dict("gates" => "inverter.u", "voltage" => "inverter.y"))
end

@testset "a drive with a space-vector modulator, in closed loop" begin
    supply = 400.0
    control = EB.SynchronousControl(; voltage_limit = 1.15, calculation_delay = true)
    parts = ["speed_control" => EB.SpeedController(; torque_limit = 20.0),
        "control" => control,
        "modulator" => EB.BridgeModulator(; common_mode = "space vector"),
        "inverter" => legs(supply), "machine" => EB.PermanentMagnetMachine(), "shaft" =>
            EB.Shaft()]
    wires = ["speed_control.torque_reference" => "control.torque_reference",
        "control.reference" => "modulator.reference", "modulator.gates" => "inverter.gates",
        "inverter.voltage" => "machine.voltage", "machine.torque" => "shaft.torque",
        "machine.current" => "control.current", "shaft.angle" => "machine.angle",
        "shaft.angle" => "control.angle", "shaft.speed" => "machine.speed",
        "shaft.speed" => "control.speed", "shaft.speed" => "speed_control.speed"]
    inputs = ["speed_control.speed_reference" => Wave(jump = 50.0, at = 1e-3),
        "control.supply_voltage" => Wave(bias = supply), "shaft.load" =>
            Wave(jump = 5.0, at = 0.02)]
    worst, place, r, h = difference(parts, wires, inputs, 0.03)
    worst > 1e-6 && println(place)
    record("LB02", "drive with 10 kHz pulses against the package", worst, 1e-6)
    record("LB02", "energy balance of machine and shaft", r.ledger["relativeResidual"], 1e-8)
    @test r["shaft.speed"][end] > 30
    # each leg switches twice in a period, and each of its changes is an edge known in advance
    @test r.meta["switchings"]["modulator"] > 300
end

@testset "a phase-locked loop with measurements" begin
    parts = ["pll" => EB.PhaseLockedLoop(), "park" => EB.ParkTransform(),
        "rms" => EB.RmsMeasurement(; channels = 3, frequency_input = true),
        "power" => EB.PowerMeasurement(), "sequence" => EB.SequenceMeasurement()]
    wires = ["pll.angle" => "park.angle", "pll.frequency" => "rms.frequency"]
    grid = three(325.0; omega = 2pi * 49.0)
    unequal = [Wave(amplitude = a, omega = 2pi * 49.0, phase = -2pi * k / 3 - 0.4)
               for (k, a) in ((0, 10.0), (1, 8.0), (2, 11.0))]
    inputs = ["pll.voltage" => grid, "park.phases" => grid, "rms.signal" => grid,
        "power.voltage" => grid, "power.current" => unequal, "sequence.phases" => unequal]
    worst, place, r, _ = difference(parts, wires, inputs, 0.2)
    worst > 1e-6 && println(place)
    record("LB03", "phase-locked loop and measurements against the package", worst, 1e-6)
    record(
        "LB03", "frequency of the loop [Hz] against 49", abs(r["pll.frequency"][end] -
                                                             49), 0.01)
    record(
        "LB03", "RMS value [V] against 325/√2", abs(r["rms.rms[1]"][end] -
                                                    325 / sqrt(2)), 0.05)
end

@testset "an exciter and a stabiliser at their limits" begin
    parts, wires = plant(; exciter = (; lower = -3.0, upper = 3.0),
        stabiliser = (; lower = -0.005, upper = 0.005))
    inputs = ["exciter.reference" => Wave(jump = 0.08, at = 0.5),
        "governor.load_reference" => Wave(jump = 0.1, at = 1.5)]
    worst, place, r, _ = difference(parts, wires, inputs, 4.0; points = 101)
    worst > 1e-7 && println(place)
    record("LB04", "exciter, stabiliser and governor at their limits against the package", worst, 1e-7)
    signal = r["stabiliser.signal"]
    @test maximum(signal) == 0.005 && minimum(signal) == -0.005 &&
          count(q -> abs(q) == 0.005, signal) > 5
    @test r.meta["switchings"]["exciter"] > 1 && r.meta["switchings"]["stabiliser"] > 1
end
