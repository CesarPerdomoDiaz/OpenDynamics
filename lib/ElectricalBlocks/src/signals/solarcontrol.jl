# Controller for a solar plant with a boost converter and a bridge at the grid.

"""
Runs a solar plant: the boost converter takes the most power from the cells, the bridge keeps the
direct voltage and feeds the grid, and in a voltage dip it supports the grid.
"""
struct SolarPlantController <: SampledBlock
    boost_inductance::Float64
    array_capacitance::Float64
    boost_current_limit::Float64
    array_bandwidth::Float64
    start_voltage::Float64
    search_step::Float64
    search_interval::Float64
    inductance::Float64
    resistance::Float64
    capacitance::Float64
    current_bandwidth::Float64
    voltage_bandwidth::Float64
    voltage_limit::Float64
    grid_amplitude::Float64
    rated_current::Float64
    current_limit::Float64
    dead_band::Float64
    support_gain::Float64
    direct_margin::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
    function SolarPlantController(boost_inductance, given...)
        b = new(boost_inductance, given...)
        b.voltage_bandwidth < b.current_bandwidth || refuse(SolarPlantController,
            "\"voltage_bandwidth\" has to be below \"current_bandwidth\", because the voltage is controlled through the currents.",
            "A tenth of it works well.")
        b.search_interval * b.sampling_frequency >= 4 || refuse(SolarPlantController,
            "\"search_interval\" has to last for at least four samples.")
        return b
    end
end
function settings(::Type{<:SolarPlantController})
    return [
        Setting("boost_inductance", :number, 2e-3; unit = "H", POSITIVE...,
            help = "Coil of the boost converter"),
        Setting("array_capacitance", :number, 1e-4; unit = "F", POSITIVE...,
            help = "Capacitance across the cells"),
        Setting("boost_current_limit", :number, 40.0; unit = "A", POSITIVE...,
            help = "Largest current of that coil"),
        speed_setting("array_bandwidth", 500.0,
            "How fast the voltage of the cells follows. The current of the coil is eight times as fast, so at most about a tenth of the sampling frequency"),
        Setting("start_voltage", :number, 300.0; unit = "V", POSITIVE...,
            help = "Voltage of the cells at which the search begins, a little below that without a load"),
        Setting("search_step", :number, 4.0; unit = "V", POSITIVE...,
            help = "Step of the voltage in the search. Larger steps find the best point faster and swing more around it"),
        Setting("search_interval", :number, 0.02; unit = "s", POSITIVE...,
            help = "Time between two steps. The power counts in its second half, so the voltage has to settle in the first"),
        Setting("inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Inductance between bridge and grid in each phase"),
        Setting("resistance", :number, 0.1; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of each phase"),
        Setting("capacitance", :number, 1e-3; unit = "F", POSITIVE...,
            help = "Capacitance at the direct voltage"),
        speed_setting("current_bandwidth", 1500.0,
            "How fast the currents in the grid follow, at most about a tenth of 2π times the sampling frequency"),
        speed_setting("voltage_bandwidth", 150.0,
            "How fast the direct voltage follows, about a tenth of the bandwidth of the currents"),
        Setting("voltage_limit", :number, 2 / ROOT3; smallest = 0.0, largest = 2 / ROOT3,
            help = "Longest voltage vector, 1 for half the direct voltage. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547"),
        Setting("grid_amplitude", :number, 325.0; unit = "V", POSITIVE...,
            help = "Rated peak value of a phase of the grid"),
        Setting("rated_current", :number, 20.0; unit = "A", POSITIVE...,
            help = "Rated peak value of the current of a phase"),
        Setting("current_limit", :number, 24.0; unit = "A", POSITIVE...,
            help = "Largest peak value of the current of a phase"),
        Setting("dead_band", :number, 0.1; smallest = 0.0, largest = 0.9,
            help = "A voltage below its rated value by more than this part is a dip"),
        Setting("support_gain", :number, 2.0; NONNEGATIVE...,
            help = "Reactive current in a dip, in rated currents for each rated voltage that is missing"),
        Setting("direct_margin", :number, 0.05; smallest = 1e-3, largest = 1.0,
            help = "Part by which the direct voltage may be too high before the boost converter takes less from the cells. At twice this it takes nothing"),
        sampling(10e3), DELAY]
end
function about(::Type{<:SolarPlantController})
    About("Controller for a solar plant"; group = "Controllers",
        help = "Searches for the voltage at which the cells give most, by small steps, and keeps going in the direction in which the power rises. The bridge feeds what arrives into the grid, with the reactive power that is asked for. In a voltage dip the reactive current has priority, the search waits, and if the grid cannot take the power, the direct voltage rises a little and the boost converter takes less. Unequal phases are not treated separately.",
        source = "Search and structure with two stages: S. Fahad and others, An Advanced Two-Stage Grid Connected PV System: A Fractional-Order Controller, arXiv 2004.14106 (2020), here with loops designed as in the other blocks. Reactive current in a dip in proportion to the missing voltage and before the active one: Y. Guo, B. C. Pal, R. A. Jabr, Global Optimality of Inverter Dynamic Voltage Support, arXiv 2106.16096 (2021), equation 8 and the usual rule they compare with. The way the boost converter gives way is our own",
        symbol = "solar_plant_controller")
end
function inports(::SolarPlantController)
    [
        Port("array_voltage"; unit = "V", help = "Voltage of the cells"),
        Port("array_current"; unit = "A",
            help = "Current out of the cells and their capacitor, through the coil of the boost converter"),
        Port("direct_reference"; unit = "V",
            help = "Wanted direct voltage, above the peak value between two phases"),
        Port("direct_voltage"; unit = "V", help = "Direct voltage between both converters"),
        Port("grid_current"; size = (3,), unit = "A", help = "Currents from the bridge into the grid"),
        Port("grid_voltage"; size = (3,), unit = "V", help = "Voltages of the grid against its star point"),
        Port("angle"; unit = "rad",
            help = "Angle of the grid: phase a is largest at zero. From a phase-locked loop"),
        GRID_FREQUENCY,
        Port("reactive_power"; unit = "var",
            help = "Reactive power that the grid shall get, outside of dips. Positive raises its voltage")]
end
function outports(::SolarPlantController)
    [
        Port("duty"; help = "Duty cycle of the boost converter"),
        Port("reference"; size = (3,),
            help = "Wanted voltage of each phase for a modulator, 1 for half the direct voltage"),
        Port("array_reference"; unit = "V", help = "Voltage at which the search is now"),
        Port("dip"; help = "1 during a voltage dip, else 0")]
end
# States: three of the side of the grid; the current that the cells give, as far as the loop knows;
# then the search: its voltage, its direction, the samples of this interval, the sum of the power,
# and the mean power of the last interval, below zero before the first.
memory(b::SolarPlantController) = [0.0, 0, 0, 0, b.start_voltage, -1, 0, 0, -1]

"The next state of the search. Beyond the best point the power falls, and the direction changes."
function search(b, v, way, n, total, last_, power, waits)
    waits && return (v, way, zero(n), zero(total), oftype(last_, -1))
    whole = round(b.search_interval * b.sampling_frequency)
    n += 1
    n > whole / 2 && (total += power)
    n >= whole - 0.5 || return (v, way, n, total, last_)
    mean = total / (whole - floor(whole / 2))
    last_ >= 0 && mean < last_ && (way = -way)
    return (max(v + way * b.search_step, b.search_step), way, zero(n), zero(total), mean)
end
function sample(b::SolarPlantController, z, u)
    T, cells, i, wanted, direct = period(b), u[1][], u[2][], u[3][], u[4][]
    g = u[6]
    alpha, beta, _ = clarke(g[1], g[2], g[3])
    amplitude = hypot(alpha, beta)
    share = amplitude / b.grid_amplitude
    dip = share < 1 - b.dead_band
    # Reactive current first; the active one gets what is left of the limit. Currents count into
    # the bridge here, so a current a quarter turn ahead raises the voltage of the grid.
    asked = dip ? b.support_gain * (1 - share) * b.rated_current :
            amplitude > 0 ? u[9][] / (1.5amplitude) : zero(amplitude)
    a_q = clamp(asked, -b.current_limit, b.current_limit)
    most = sqrt(max(b.current_limit^2 - a_q^2, 0.0))
    side, m, _, _ = grid_side(
        b, (z[1], z[2], z[3]), wanted, direct, map(-, (u[5][1], u[5][2], u[5][3])),
        g, u[7][], 2pi * u[8][], -most, most, a_q)
    # The boost converter: the current of its coil discharges the capacitor of the cells.
    gain = b.array_capacitance * b.array_bandwidth
    raw = gain * (cells - z[5]) + z[4]
    room = wanted > 0 ? clamp(2 - (direct / wanted - 1) / b.direct_margin, 0.0, 1.0) :
           one(direct)
    aim = clamp(raw, 0.0, b.boost_current_limit) * room
    volts, _ = coil_loop(b.boost_inductance, 0.0, 8b.array_bandwidth, T)
    duty, reached = coil_duty(
        "boost", true, cells, direct, i, aim, volts, b.boost_inductance,
        T, 0.95)
    known = z[4] + T * b.array_bandwidth / 4 * (gain * (cells - z[5]) + reached - raw)
    found = search(b, z[5], z[6], z[7], z[8], z[9], cells * i, dip || room < 1)
    return (side..., known, found...), (duty, m..., z[5], Float64(dip))
end
