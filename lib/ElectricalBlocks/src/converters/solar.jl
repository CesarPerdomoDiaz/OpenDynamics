# Solar cells: one diode, a resistor in series and one across.

const BOLTZMANN = 8.617333262145e-5       # in electronvolt per kelvin, so kT/q is this times T

"The current of solar cells from their voltage, the light and the temperature."
struct CellCurrent <: SignalBlock
    photocurrent::Float64
    saturation_current::Float64
    ideality::Float64
    cells_in_series::Int
    series_resistance::Float64
    shunt_resistance::Float64
    current_coefficient::Float64
    band_gap::Float64
    band_gap_coefficient::Float64
    reference_light::Float64
    reference_temperature::Float64
    modules_in_series::Int
    strings::Int
end
function inports(::CellCurrent)
    [
        Port("voltage"; unit = "V", help = "Voltage from the positive to the negative terminal"),
        Port("light"; unit = "W/m²", help = "Light on the cells. Below 0 counts as 0"),
        Port("temperature"; unit = "K",
            help = "Temperature of the cells. Below 100 K counts as 100 K")]
end
function outports(::CellCurrent)
    [Port("cell_current"; unit = "A", help = "Current of the cells, without that of the capacitor")]
end

"""
The w for which w + ln(w) = q. The function rises ever more slowly, so from any point below the
solution Newton's method climbs to it without ever going too far, and doubles the right digits.
Such points are known: q − ln(q) for q above 1, and exp(q − exp(q)) for all others.
"""
function product_log(q)
    w = q > 1 ? q - log(q) : exp(q - exp(q))
    for _ in 1:100
        better = w * (1 + q - log(w)) / (1 + w)
        better > w || return better
        w = better
    end
    return w
end

"Photocurrent, logarithm of the saturation current, conductance across, and voltage of the diode's exponent."
function conditions_of(b::CellCurrent, light, temperature)
    S, T = max(light, 0.0) / b.reference_light, max(temperature, 100.0)
    warmer = T - b.reference_temperature
    gap = b.band_gap * (1 + b.band_gap_coefficient * warmer)
    log_saturation = log(b.saturation_current) + 3log(T / b.reference_temperature) +
                     b.band_gap / (BOLTZMANN * b.reference_temperature) -
                     gap / (BOLTZMANN * T)
    return S * max(b.photocurrent + b.current_coefficient * warmer, 0.0), log_saturation,
    S / b.shunt_resistance, b.ideality * b.cells_in_series * BOLTZMANN * T
end
"The current of a module at the voltage v."
function module_current(b::CellCurrent, v, light, temperature)
    photo, log_saturation, G, a = conditions_of(b, light, temperature)
    R, saturation = b.series_resistance, exp(log_saturation)
    share = 1 + R * G
    w = product_log(log(R / (a * share)) + log_saturation +
                    (R * (photo + saturation) + v) / (a * share))
    i = (photo + saturation - v * G) / share - a / R * w
    # This is a difference of large numbers. Two steps on the equation itself bring the last digits.
    for _ in 1:2
        diode = exp(log_saturation + (v + i * R) / a)
        i += (photo + saturation - diode - (v + i * R) * G - i) / (1 + R * (diode / a + G))
    end
    return i
end
function outputs!(y, b::CellCurrent, x, z, u, t)
    v = u[1][] / b.modules_in_series
    y[1][] = b.strings * module_current(b, v, u[2][], u[3][])
    return nothing
end
"Supplied is also what the light gives to the charge that it sets free."
function balance(b::CellCurrent, x, z, u, t)
    v = u[1][] / b.modules_in_series
    i = module_current(b, v, u[2][], u[3][])
    photo, log_saturation, G, a = conditions_of(b, u[2][], u[3][])
    inner = v + i * b.series_resistance
    diode = exp(log_saturation + inner / a) - exp(log_saturation)
    modules = b.modules_in_series * b.strings
    return (; supplied = modules * (photo * inner - v * i),
        lost = modules * (inner * (diode + inner * G) + i^2 * b.series_resistance),
        stored = zero(v))
end

"""
Solar cells in a row, a module, or a field of modules.
"""
struct SolarArray <: Enclosed
    capacitance::Float64
    start_voltage::Float64
    inside::CellCurrent
end
function settings(::Type{<:SolarArray})
    [
        Setting("photocurrent", :number, 8.0; unit = "A",
            help = "Current that the light makes at the reference", POSITIVE...),
        Setting("saturation_current", :number, 1e-9; unit = "A",
            help = "Saturation current of the diode at the reference", POSITIVE...),
        Setting("ideality", :number, 1.1; help = "Ideality of the diode, about 1 to 2",
            POSITIVE...),
        Setting("cells_in_series", :whole, 60; help = "Cells in a row in a module",
            smallest = 1, largest = 1e6),
        Setting("series_resistance", :number, 0.3; unit = "Ω",
            help = "Resistor in series, for a module", POSITIVE...),
        Setting("shunt_resistance", :number, 300.0; unit = "Ω",
            help = "Resistor across the diode at the reference, for a module. It grows as the light fades",
            POSITIVE...),
        Setting("current_coefficient", :number, 4e-3; unit = "A/K",
            help = "How the photocurrent grows with the temperature"),
        Setting("band_gap", :number, 1.121; unit = "eV",
            help = "Band gap at the reference, 1.121 for silicon", POSITIVE...),
        Setting("band_gap_coefficient", :number, -0.0002677; unit = "1/K",
            help = "How it changes with the temperature, as a part of itself"),
        Setting("reference_light", :number, 1000.0; unit = "W/m²",
            help = "Light at which the values above hold", POSITIVE...),
        Setting("reference_temperature", :number, 298.15; unit = "K",
            help = "Temperature of the cells at which they hold", POSITIVE...),
        Setting("modules_in_series", :whole, 1; help = "Modules in a row",
            smallest = 1, largest = 1e6),
        Setting("strings", :whole, 1; help = "Equal rows side by side",
            smallest = 1, largest = 1e6),
        Setting("capacitance", :number, 1e-5; unit = "F",
            help = "Capacitor across the terminals. The current of the cells depends at once on their voltage, so the voltage has to come from somewhere",
            POSITIVE...),
        Setting("start_voltage", :number, 0.0; unit = "V",
            help = "Voltage of this capacitor at the start")]
end
function about(::Type{<:SolarArray})
    About("Solar cells"; group = "Sources",
        help = "The current of a module or a field of equal modules in equal light, from its voltage, the light and the temperature. A capacitor lies across the terminals.",
        source = "pvlib python, user guide on single diode models and calcparams_desoto (BSD licence), which name W. De Soto and others, Solar Energy 80 (2006) 78, and A. Jain, A. Kapoor (2004)",
        symbol = "solar_array")
end
terminals(::SolarArray) = ["p", "n"]
# The numbers 1 and 2 are light and temperature, 3 is the current of the cells.
function parts(b::SolarArray)
    q = Assembly(b)
    top = ammeter_to!(q, "current", 1)
    add!(q, Circuits.capacitor("store", top, 2, b.capacitance; x0 = b.start_voltage))
    add!(q, Circuits.currentsource("cells", 2, top; input = 3))
    return q.list
end
function measures(::SolarArray)
    ["voltage" => (2, :v, "Voltage from p to n"), "current" => (1, :i, "Current out of p")]
end
