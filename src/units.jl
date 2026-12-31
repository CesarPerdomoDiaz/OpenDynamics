# Unit names used on ports and parameters. Values are converted to the unit a block declares
# before they reach the engine; nothing is converted silently on a wire.

const UNIT_TABLE = Dict{String, Tuple{String, Float64}}(
    "" => ("", 1.0), "1" => ("", 1.0), "%" => ("", 0.01), "pu" => ("", 1.0),
    "s" => ("time", 1.0), "ms" => ("time", 1e-3), "us" => ("time", 1e-6), "min" =>
        ("time", 60.0),
    "h" => ("time", 3600.0), "d" => ("time", 86400.0),
    "W" => ("power", 1.0), "kW" => ("power", 1e3), "MW" => ("power", 1e6), "mW" =>
        ("power", 1e-3),
    "J" => ("energy", 1.0), "kJ" => ("energy", 1e3), "MJ" => ("energy", 1e6),
    "Wh" => ("energy", 3600.0), "kWh" => ("energy", 3.6e6), "MWh" => ("energy", 3.6e9),
    "V" => ("voltage", 1.0), "mV" => ("voltage", 1e-3), "kV" => ("voltage", 1e3),
    "A" => ("current", 1.0), "mA" => ("current", 1e-3), "kA" => ("current", 1e3),
    "Ω" => ("resistance", 1.0), "mΩ" => ("resistance", 1e-3), "kΩ" => ("resistance", 1e3), "MΩ" =>
        ("resistance", 1e6),
    "F" => ("capacitance", 1.0), "mF" => ("capacitance", 1e-3),
    "µF" => ("capacitance", 1e-6), "nF" => ("capacitance", 1e-9),
    "H" => ("inductance", 1.0), "mH" => ("inductance", 1e-3), "µH" => ("inductance", 1e-6),
    "C" => ("charge", 1.0), "Ah" => ("charge", 3600.0),
    "rad" => ("angle", 1.0), "deg" => ("angle", pi / 180),
    "rad/s" => ("angular velocity", 1.0), "rpm" => ("angular velocity", 2pi / 60), "deg/s" =>
        ("angular velocity", pi / 180),
    "Hz" => ("frequency", 1.0), "kHz" => ("frequency", 1e3),
    "N·m" => ("torque", 1.0), "N" => ("force", 1.0), "kg" => ("mass", 1.0), "kg·m²" =>
        ("inertia", 1.0),
    "N·m·s/rad" => ("viscous friction", 1.0), "V·s/rad" => ("back-EMF constant", 1.0), "N·m/A" =>
        ("torque constant", 1.0),
    "m" => ("length", 1.0), "m/s" => ("velocity", 1.0), "m/s²" => ("acceleration", 1.0),
    "km" => ("length", 1e3), "km/h" => ("velocity", 1 / 3.6), "var" =>
        ("reactive power", 1.0),
    "kvar" => ("reactive power", 1e3),
    "Mvar" => ("reactive power", 1e6), "VA" => ("apparent power", 1.0),
    "kVA" => ("apparent power", 1e3), "MVA" => ("apparent power", 1e6),
    "m²" => ("area", 1.0), "kg/m³" => ("density", 1.0), "Wb" => ("flux linkage", 1.0),
    "N·m/rad" => ("torsional stiffness", 1.0),
    "N·s/m" => ("linear friction", 1.0), "W/m²" => ("irradiance", 1.0), "kW/m²" =>
        ("irradiance", 1e3),
    "°C" => ("temperature", 1.0), "1/K" => ("temperature coefficient", 1.0),
    "W/V" => ("droop", 1.0), "kW/V" => ("droop", 1e3), "1/kWh" => ("energy price", 1.0), "1/s" =>
        ("rate", 1.0),
    "Hz/s" => ("rate of frequency", 1.0), "s²" => ("time squared", 1.0),
    "Ω/m" => ("resistance per length", 1.0), "H/m" => ("inductance per length", 1.0), "F/m" =>
        ("capacitance per length", 1.0),
    "S/m" => ("conductance per length", 1.0), "K" => ("absolute temperature", 1.0),
    "A/K" => ("current per temperature", 1.0), "F/V" => ("capacitance per voltage", 1.0),
    "A²·s" => ("melting integral", 1.0), "mol/s" => ("amount per time", 1.0),
    "eV" => ("band gap", 1.0), "J/K" => ("heat capacity", 1.0),
    "K/W" => ("thermal resistance", 1.0), "W/(m·K)" => ("thermal conductivity", 1.0),
    "W/(m²·K)" => ("heat transfer coefficient", 1.0), "N/m" => ("stiffness", 1.0),
    "1/H" => ("reluctance", 1.0), "T" => ("flux density", 1.0),
    "Ω·m" => ("resistivity", 1.0), "m/V" => ("strain per field", 1.0),
    "Pa" => ("pressure", 1.0), "W/(N·m)²" => ("loss per torque squared", 1.0),
    "W/N²" => ("loss per force squared", 1.0), "S" => ("conductance", 1.0),
    "V/K" => ("voltage per temperature", 1.0), "V/K²" =>
        ("voltage per temperature squared", 1.0),
    "W/K" => ("thermal conductance", 1.0), "V/V" => ("", 1.0),
    "V/(m/s²)" => ("voltage per acceleration", 1.0),
    "V/(rad/s)" => ("voltage per speed", 1.0),
    "1/K²" => ("temperature coefficient of second order", 1.0),
    "A/W" => ("current per power", 1.0), "W/A" => ("power per current", 1.0),
    "Hz/V" => ("frequency per voltage", 1.0))

const UNIT_ALIAS = Dict("ohm" => "Ω", "Ohm" => "Ω", "kohm" => "kΩ",
    "mohm" => "mΩ", "uF" => "µF", "μF" => "µF", "uH" => "µH",
    "μH" => "µH", "N*m" => "N·m", "Nm" => "N·m", "N.m" => "N·m", "µs" => "us",
    "sec" => "s", "hour" => "h", "kg*m^2" => "kg·m²", "N*m*s/rad" => "N·m·s/rad", "V*s/rad" => "V·s/rad",
    "V*s" => "Wb", "s^2" => "s²", "RPM" => "rpm", "A·h" => "Ah", "A*h" => "Ah", "A^2*s" => "A²·s",
    "W/m2" => "W/m²", "W/m^2" => "W/m²", "kW/m2" => "kW/m²", "degC" => "°C")

normunit(u::AbstractString) = (s = strip(String(u)); get(UNIT_ALIAS, s, String(s)))
knownunit(u) = haskey(UNIT_TABLE, normunit(u))
dimension(u) = (n = normunit(u); haskey(UNIT_TABLE, n) ? UNIT_TABLE[n][1] : n)

"""
    unitfactor(from, to)

Multiplier taking a value in `from` to `to`. Throws when the dimensions differ.
"""
function unitfactor(from::AbstractString, to::AbstractString)
    a, b = normunit(from), normunit(to)
    a == b && return 1.0
    (haskey(UNIT_TABLE, a) && haskey(UNIT_TABLE, b)) ||
        throw(ArgumentError("unknown unit conversion $a → $b"))
    da, fa = UNIT_TABLE[a]
    db, fb = UNIT_TABLE[b]
    da == db ||
        throw(ArgumentError("cannot convert $a ($(isempty(da) ? "dimensionless" : da)) to $b ($(isempty(db) ? "dimensionless" : db))"))
    return fa / fb
end
