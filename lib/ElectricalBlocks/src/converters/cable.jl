# A cable of several wires with a plug at each end.

"""
Several equal wires side by side, with the resistance of the contacts at both ends.
"""
struct WiredCable <: TerminalBlock
    wires::Int
    length::Float64
    resistance::Float64
    inductance::Float64
    contact_resistance::Float64
end
function settings(::Type{<:WiredCable})
    [
        Setting("wires", :whole, 2; help = "Number of wires", smallest = 1, largest = 32),
        Setting(
            "length", :number, 1.0; unit = "m", help = "Length of the cable", POSITIVE...),
        Setting("resistance", :number, 0.02; unit = "Ω/m", NONNEGATIVE...,
            help = "Resistance of each wire per metre, may be 0"),
        Setting("inductance", :number, 0.0; unit = "H/m", NONNEGATIVE...,
            help = "Inductance of each wire per metre, 0 for none. With it, a switch cannot interrupt the current of a wire without another path"),
        Setting("contact_resistance", :number, 5e-3; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of one contact. Each wire has two, one in the plug at each end")]
end
function about(::Type{<:WiredCable})
    About("Cable with plugs"; group = "Lines",
        help = "Joins the terminals a1, a2 and so on to b1, b2 and so on, each through a wire and two contacts. The wires do not act on each other, and there is no capacitance between them. The blocks for lines have both.",
        source = "Ohm's law and v = L·di/dt", symbol = "wired_cable")
end
terminals(b::WiredCable) = [side * string(k) for side in ("a", "b") for k in 1:(b.wires)]
function parts(b::WiredCable)
    q = Assembly(b)
    for k in 1:(b.wires)
        # first all meters of the currents, so that wire k has the part k
        ammeter!(q, "current$k", k)
    end
    R, L = b.resistance * b.length + 2 * b.contact_resistance, b.inductance * b.length
    for k in 1:(b.wires)
        here, there = length(terminals(b)) + k, b.wires + k
        if L > 0
            impedance!(q, "wire$k", here, R, L; to = there)
        elseif R > 0
            add!(q, Circuits.resistor("wire$k", here, there, R))
        else
            add!(q, Circuits.transformer("wire$k", here, there, here, here, 1.0))
        end
        voltmeter!(q, "voltage$k", k, there)
    end
    return q.list
end
function measures(b::WiredCable)
    [
        "voltage" => ([at(b, "voltage$k") for k in 1:(b.wires)], :v,
            "Voltage of each wire from side a to side b"),
        "current" =>
            (collect(1:(b.wires)), :i, "Current of each wire from side a to side b")]
end
