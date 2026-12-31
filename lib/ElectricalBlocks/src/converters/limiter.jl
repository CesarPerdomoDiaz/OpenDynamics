# A current limiter without states: each direction has a constant current source beside an ideal
# diode.

"The two constant currents of a limiter, and the heat that they turn the energy into."
struct LimitCurrents <: SignalBlock
    limit_forward::Float64
    limit_backward::Float64
end
function inports(::LimitCurrents)
    [Port("limiter_voltage"; size = (2,), unit = "V",
        help = "Voltage over the part for each direction, 0 while it does not limit")]
end
function outports(::LimitCurrents)
    [Port("limits"; size = (2,), unit = "A", help = "The limits forwards and backwards")]
end
feedthrough(::LimitCurrents) = [false]
function outputs!(y, b::LimitCurrents, x, z, u, t)
    y[1][1], y[1][2] = b.limit_forward, b.limit_backward
    return nothing
end
function balance(b::LimitCurrents, x, z, u, t)
    power = b.limit_forward * u[1][1] + b.limit_backward * u[1][2]
    return (; supplied = power, lost = power, stored = zero(power))
end

"""
A resistance that lets a current pass up to a limit in each direction.
"""
struct CurrentLimiter <: Enclosed
    resistance::Float64
    inside::LimitCurrents
end
function settings(::Type{<:CurrentLimiter})
    [
        Setting("limit_forward", :number, 1.0; unit = "A", POSITIVE...,
            help = "Largest current from p to n"),
        Setting("limit_backward", :number, 1.0; unit = "A", POSITIVE...,
            help = "Largest current from n to p"),
        Setting("resistance", :number, 0.01; unit = "Ω", NONNEGATIVE...,
            help = "Resistance below the limits, may be 0")]
end
function about(::Type{<:CurrentLimiter})
    About("Current limiter"; group = "Protection",
        help = "Behaves like a small resistor until its current reaches a limit. Then the current stays at the limit, whatever the voltage is, and the limiter turns the rest of the power into heat. A coil in series that carries more at the start is refused.",
        source = "Definition: a resistance, and a constant current beyond it. Built from two current sources, each with an ideal diode beside it",
        symbol = "current_limiter")
end
terminals(::CurrentLimiter) = ["p", "n"]
function parts(b::CurrentLimiter)
    q = Assembly(b)
    voltmeter!(q, "voltage", 1, 2)
    a = b.resistance > 0 ? node!(q) : 1
    b.resistance > 0 && add!(q, Circuits.resistor("resistance", 1, a, b.resistance))
    # The limiting part stands behind an ideal transformer, on the reference. So its diodes are
    # judged by the limits, and not by the current that the voltage could drive through a wire.
    y, m = node!(q), node!(q)
    add!(q, Circuits.transformer("current", a, 2, y, 0, 1.0))
    # The source gives the limit, and what the circuit does not take returns through the diode.
    # Without a voltage the diode conducts. It blocks when the circuit takes all.
    add!(q, Circuits.currentsource("forward", y, m; input = 1))
    add!(q, Circuits.diode("forward_rest", m, y))
    add!(q, Circuits.currentsource("backward", 0, m; input = 2))
    add!(q, Circuits.diode("backward_rest", m, 0))
    return q.list
end
steady(::CurrentLimiter) = [1, 2]
function measures(b::CurrentLimiter)
    ["voltage" => (at(b, "voltage"), :v, "Voltage from p to n"),
        "current" => (at(b, "current"), :i, "Current from p to n"),
        "limiter_voltage" => ([at(b, "forward"), at(b, "backward")], :v,
            "Voltage over the part for each direction, 0 while it does not limit")]
end
