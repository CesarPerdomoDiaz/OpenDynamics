# The system with nine buses against PowerSimulationsDynamics, with the same data on both sides.
#   julia --project=test/reference/powersystems -e "using Pkg; Pkg.instantiate()"
#   julia --project=test/reference/powersystems test/reference/powersystems/runtests.jl
# This environment holds that program and nothing of ours. It is used for these tests only.
#
# The other program keeps the admittances of the network in single precision, so both cannot agree
# better than to about 1e-6.
using Test, LinearAlgebra, SparseArrays, Logging
using PowerSystems, PowerSimulationsDynamics
using OrdinaryDiffEqRosenbrock, OrdinaryDiffEqNonlinearSolve
using DiffEqBase: BrownFullBasicInit
const PSY, PSID = PowerSystems, PowerSimulationsDynamics

const PACKAGE = joinpath(@__DIR__, "../../../lib/ElectricalBlocks")
push!(LOAD_PATH, PACKAGE)
import ElectricalBlocks
const Grids = ElectricalBlocks.Grids
include(joinpath(PACKAGE, "test/record.jl"))
# The small simulator of the package tests, in a module of its own.
module Small
include(joinpath(@__DIR__, "../../../lib/ElectricalBlocks/test/host.jl"))
end
include(joinpath(PACKAGE, "test/grids/systems.jl"))

# ---------------------------------------------------------------- the same data for both

const FREQUENCY, STOP = 60.0, 5.0
# A short circuit at bus 7 behind a reactance. Then line 3 opens.
const BEGIN, END, REACTANCE, OPENS = 0.5, 0.55, 0.05, 3
const ROUND = (; Xd = 1.8, Xq = 1.7, Xd_p = 0.3, Xq_p = 0.5, Xd_pp = 0.25, Xl = 0.2,
    Td0_p = 8.0, Tq0_p = 0.8, Td0_pp = 0.03, Tq0_pp = 0.05)
const POLES = (; Xd = 0.6, Xq = 0.4, Xd_p = 0.15, Xd_pp = 0.1, Xl = 0.06, Td0_p = 6.0,
    Td0_pp = 0.04, Tq0_pp = 0.06)
const SLOW = (; Xd = 1.3, Xq = 1.2, Xd_p = 0.2, Xq_p = 0.35, Td0_p = 6.0, Tq0_p = 0.6)
const INERTIA = (12.0, 6.0, 4.0)
const IRON = (0.1, 0.4)
const EXCITER = (;
    Tr = 0.02, Tc = 1.0, Tb = 5.0, Ka = 100.0, Ta = 0.02, Kc = 0.05, Kf = 0.01, Tf = 1.0)
const GOVERNOR = (; R = 0.05, T1 = 0.4, T2 = 2.0, T3 = 7.0)

# ---------------------------------------------------------------- their side

"Admittances of all lines but one, with a shunt for the short circuit, as the other program wants them."
function admittances(; without = 0, shorted = 0)
    y = zeros(ComplexF64, 9, 9)
    for (k, (from, to, r, x, b, _, _)) in enumerate(eachrow(NINE.lines))
        k == without && continue
        i, j, s = Int(from), Int(to), 1 / complex(r, x)
        y[[i, j], [i, j]] += [s+im*b/2 -s; -s s+im*b/2]
    end
    shorted > 0 && (y[shorted, shorted] += 1 / complex(0, REACTANCE))
    return sparse(Matrix{ComplexF32}(y))
end
span(a, b) = (min = a, max = b)
function theirs(flow, controlled)
    sys = PSY.System(100.0; frequency = FREQUENCY)
    set_units_base_system!(sys, "SYSTEM_BASE")
    kinds = [ACBusTypes.REF; fill(ACBusTypes.PV, 2); fill(ACBusTypes.PQ, 6)]
    buses = map(1:9) do k
        v = flow.voltage[k]
        ACBus(; number = k, name = "bus $k", available = true, bustype = kinds[k],
            angle = angle(v), magnitude = abs(v), voltage_limits = span(0.5, 1.5),
            base_voltage = 100.0)
    end
    foreach(b -> add_component!(sys, b), buses)
    for (k, (from, to, r, x, b, _, _)) in enumerate(eachrow(NINE.lines))
        arc = Arc(; from = buses[Int(from)], to = buses[Int(to)])
        add_component!(sys, arc)
        add_component!(sys,
            Line(; name = "line $k", available = true, active_power_flow = 0.0,
                reactive_power_flow = 0.0, arc, r, x, b = (from = b / 2, to = b / 2),
                rating = 2.5, angle_limits = span(-pi / 2, pi / 2)))
    end
    for (bus, p, q) in eachrow(NINE.loads)
        # the other program counts an impedance as its power at the voltage of the load flow
        add_component!(sys,
            StandardLoad(;
                name = "load $(Int(bus))", available = true, bus = buses[Int(bus)],
                base_power = 100.0, impedance_active_power = p, impedance_reactive_power = q,
                max_impedance_active_power = p, max_impedance_reactive_power = q))
    end
    rotors = (SalientPoleQuadratic(; R = 0.0, POLES..., Se = IRON),
        RoundRotorQuadratic(; R = 0.0, ROUND..., Se = IRON), OneDOneQMachine(; R = 0.0, SLOW...))
    for k in 1:3
        s = flow.generation[k]
        unit = ThermalStandard(; name = "unit $k", available = true, status = true,
            bus = buses[k], active_power = real(s), reactive_power = imag(s), rating = 5.0,
            active_power_limits = span(0.0, 5.0), reactive_power_limits = span(-5.0, 5.0),
            ramp_limits = nothing, operation_cost = ThermalGenerationCost(nothing), base_power = 100.0)
        add_component!(sys, unit)
        avr = controlled ?
              PSY.EXST1(; EXCITER..., Vi_lim = span(-9.0, 9.0), Vr_lim = span(-99.0, 99.0)) :
              AVRFixed(0.0)
        turbine = controlled ?
                  SteamTurbineGov1(; GOVERNOR..., valve_position_limits = span(0.0, 9.0),
            D_T = 0.0, DB_h = 0.0, DB_l = 0.0, T_rate = 0.0) : TGFixed(1.0)
        add_component!(sys,
            DynamicGenerator(; name = "unit $k", ω_ref = 1.0, machine = rotors[k],
                shaft = SingleMass(INERTIA[k], 0.0), avr, prime_mover = turbine, pss = PSSFixed(0.0)),
            unit)
    end
    folder = mktempdir()
    sim = Simulation(MassMatrixModel, sys, folder, (0.0, STOP),
        [NetworkSwitch(BEGIN, admittances(; shorted = 7)),
            NetworkSwitch(END, admittances(; without = OPENS))];
        frequency_reference = PSID.ConstantFrequency(), console_level = Logging.Error)
    values = small_signal_analysis(sim).eigenvalues
    # The voltages of the buses jump when the network changes, so they are solved again there.
    status = execute!(
        sim, Rodas5P(); abstol = 1e-10, reltol = 1e-9, dtmax = 0.005, saveat = 0.01,
        initializealg = BrownFullBasicInit(abstol = 1e-10))
    if status != PSID.SIMULATION_FINALIZED
        for file in filter(endswith(".log"), readdir(folder; join = true))
            println(last(read(file, String), 6000))
        end
        error("the other program has not finished: $status")
    end
    results = read_results(sim)
    angles = [get_state_series(results, ("unit $k", :δ)) for k in 1:3]
    speeds = [get_state_series(results, ("unit $k", :ω)) for k in 1:3]
    volts = [get_voltage_magnitude_series(results, k) for k in 1:9]
    return (;
        t = angles[1][1], angles = [q[2] for q in angles], speeds = [q[2] for q in speeds],
        volts = [q[2] for q in volts], volt_times = volts[1][1], values)
end

# ---------------------------------------------------------------- our side

function ours(flow, controlled)
    common(k) = (; Grids.terminal(flow, k)..., inertia = INERTIA[k], frequency = FREQUENCY,
        # the governor of the other program gives power, and its fixed turbine gives torque
        mechanical_input = controlled ? "power" : "torque")
    iron = (; saturation = "scaled quadratic", factor_10 = IRON[1], factor_12 = IRON[2])
    machines = [
        Grids.SalientPoleMachine(; common(1)..., iron..., d_reactance = POLES.Xd,
            q_reactance = POLES.Xq, d_transient_reactance = POLES.Xd_p,
            subtransient_reactance = POLES.Xd_pp, q_subtransient_reactance = POLES.Xd_pp,
            leakage_reactance = POLES.Xl, d_transient_time = POLES.Td0_p,
            d_subtransient_time = POLES.Td0_pp, q_subtransient_time = POLES.Tq0_pp),
        Grids.RoundRotorMachine(; common(2)..., iron..., d_reactance = ROUND.Xd,
            q_reactance = ROUND.Xq, d_transient_reactance = ROUND.Xd_p,
            q_transient_reactance = ROUND.Xq_p, subtransient_reactance = ROUND.Xd_pp,
            leakage_reactance = ROUND.Xl, d_transient_time = ROUND.Td0_p,
            q_transient_time = ROUND.Tq0_p, d_subtransient_time = ROUND.Td0_pp,
            q_subtransient_time = ROUND.Tq0_pp),
        Grids.TransientMachine(;
            common(3)..., d_reactance = SLOW.Xd, q_reactance = SLOW.Xq,
            d_transient_reactance = SLOW.Xd_p, q_transient_reactance = SLOW.Xq_p,
            d_transient_time = SLOW.Td0_p, q_transient_time = SLOW.Tq0_p)]
    points = Grids.operating_point.(machines)
    net = Grids.GridNetwork(flow, machines; bus_faults = [7 BEGIN END 0 REACTANCE],
        open_lines = [OPENS END 1e6])
    blocks, wires, inputs = Any["n" => net], [], Any[]
    for k in 1:3
        append!(blocks, ["m$k" => machines[k], "x$k" => Grids.GridMachineMeter()])
        append!(wires,
            ["m$k.rotor" => "n.machine_$k", "n.stator_$k" => "m$k.stator",
                "m$k.rotor" => "x$k.rotor", "n.stator_$k" => "x$k.stator"])
        if controlled
            append!(blocks,
                [
                    "e$k" => Grids.at_rest(Grids.StaticExciter, points[k]; form = "1981",
                        filter_time = EXCITER.Tr, lead_time = EXCITER.Tc, lag_time = EXCITER.Tb,
                        gain = EXCITER.Ka, time = EXCITER.Ta, commutation = EXCITER.Kc,
                        feedback_gain = EXCITER.Kf, feedback_time = EXCITER.Tf, lower = -99.0,
                        upper = 99.0, lowest_error = -9.0, highest_error = 9.0),
                    "g$k" =>
                        Grids.at_rest(Grids.SteamGovernor, points[k]; droop = GOVERNOR.R,
                            valve_time = GOVERNOR.T1, lead_time = GOVERNOR.T2, lag_time = GOVERNOR.T3,
                            upper = 9.0)])
            append!(wires,
                ["x$k.terminal_voltage" => "e$k.terminal_voltage",
                    "x$k.field_current" => "e$k.field_current", "e$k.field_voltage" => "m$k.field_voltage",
                    "m$k.speed" => "g$k.speed", "g$k.power" => "m$k.mechanical"])
            append!(inputs,
                ["e$k.reference" => t -> 0.0, "e$k.stabiliser" => t -> 0.0,
                    "g$k.load_reference" => t -> 0.0])
        else
            append!(inputs,
                ["m$k.field_voltage" => t -> points[k].start_field_voltage,
                    "m$k.mechanical" => t -> points[k].start_power])
        end
    end
    at_start = [k => f(0.0) for (k, f) in inputs]
    list = Grids.modes(blocks, wires; inputs = at_start)
    values = eigvals(Grids.linear_model(blocks, wires; inputs = at_start).A)
    # a step ends at every time at which the other program gives a value
    return list, values, Small.simulate(
        blocks, wires, STOP; inputs, stops = 0.01:0.01:STOP, reltol = 1e-9,
        abstol = 1e-11)
end

"Our values at the times of the other program, and which of them count: not the instants of the changes."
function at_times(r, name, t; element = 0)
    all_ = r[name]
    found = [findfirst(q -> abs(q - s) < 1e-9, r.t) for s in t]
    counts = [i !== nothing && all(q -> abs(s - q) > 0.006, (BEGIN, END))
              for (i, s) in zip(found, t)]
    return [element == 0 ? all_[i] : all_[element, i] for i in found[counts]], counts
end

@testset "nine buses against PowerSimulationsDynamics" begin
    flow = Grids.load_flow(; buses = 9, NINE.lines, NINE.loads, NINE.generators)
    for (id, controlled, name) in (("PS01", false, "machines alone"),
        ("PS02", true, "machines with exciters and governors"))
        them, (list, values, us) = theirs(flow, controlled), ours(flow, controlled)
        angles = [at_times(us, "m$k.rotor", them.t; element = 3)[1] for k in 1:3]
        counts = at_times(us, "m1.speed", them.t)[2]
        apart = [them.angles[k][counts] - them.angles[1][counts] for k in 2:3]
        swing = maximum(maximum(q) - minimum(q) for q in apart)
        println("      $name: $(count(counts)) points, the angles between the rotors change by up to $(round(swing; digits = 2)) rad")
        @test count(counts) > 450 && 0.3 < swing < 3
        for k in 1:3
            println("      angle of machine $k at the start: $(us["m$k.rotor"][3, 1]) and $(them.angles[k][1])")
        end
        record(id, "$name: angles at the start",
            maximum(abs(us["m$k.rotor"][3, 1] - them.angles[k][1]) for k in 1:3), 1e-5)
        record(id, "  angles between the rotors, in rad",
            maximum(maximum(abs, angles[k + 1] - angles[1] - apart[k]) for k in 1:2), 1e-4)
        # Each program finds the modes of the system at rest from its own equations. The angles count
        # from different axes, so what stands still, near zero, is left out. All eigenvalues are
        # counted one by one: of two that are almost equal, rounding can make a pair.
        theirs_, found = (filter(v -> abs(v) > 0.01, q) for q in (them.values, values))
        println(
            "      $(length(found)) eigenvalues here and $(length(theirs_)) there; swings: ",
            join(Grids.swings(list), ", "))
        @test length(found) == length(theirs_)
        record(id, "  modes, relative to each",
            maximum(v -> minimum(abs(v - w) for w in found) / abs(v), theirs_), 1e-3)
        record(id, "  speeds",
            maximum(maximum(abs, at_times(us, "m$k.speed", them.t)[1] .+ 1 -
                                 them.speeds[k][counts])
            for k in 1:3), 1e-5)
        worst = 0.0
        for k in 1:9
            volts, counts = at_times(us, "n.voltage", them.volt_times; element = k)
            worst = max(worst, maximum(abs, volts - them.volts[k][counts]))
        end
        record(id, "  voltages of all buses", worst, 1e-4)
    end
end
