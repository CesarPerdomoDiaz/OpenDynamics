# Long lines as blocks for circuits. The waves inside are described in waves.jl.

"The waves on a line, driven by the currents at its two ends."
struct WavesInside <: SignalBlock
    length::Float64
    sections::Int
    resistance::Matrix{Float64}
    inductance::Matrix{Float64}
    capacitance::Matrix{Float64}
    terms::Matrix{Float64}             # the matrices K, one below the other
    rates::Vector{Float64}
    waves::Waves
end
matrix_setting(name, value, unit, help) = Setting(name, :table, value; unit, help)
function settings(::Type{<:WavesInside})
    each = "for a metre, one row and one column for each conductor"
    return [Setting("length", :number, 1e4; unit = "m", help = "Length", POSITIVE...),
        Setting("sections", :whole, 1; help = "Number of equal sections",
            smallest = 1, largest = 200),
        matrix_setting("resistance", [1e-4;;], "Ω/m", "Resistance $each"),
        matrix_setting("inductance", [1.5e-6;;], "H/m", "Inductance $each"),
        matrix_setting("capacitance", [1e-11;;], "F/m", "Capacitance $each"),
        matrix_setting("terms", zeros(0, 1), "Ω/m",
            "Resistances of the terms that depend on the frequency, one table below the other"),
        Setting("rates", :numbers, Float64[]; unit = "1/s",
            help = "The rate of each term", POSITIVE...)]
end
function about(::Type{<:WavesInside})
    About("Waves on a line"; group = "Lines",
        help = "The waves on a line in both directions, driven by the currents at its two ends.",
        source = COURSE, symbol = "three_phase_line")
end
function make(::Type{WavesInside}, length_, sections, R, L, C, terms, rates)
    n = size(R, 1)
    more = [terms[(n * (k - 1) + 1):(n * k), :] for k in eachindex(rates)]
    return WavesInside(length_, sections, R, L, C, terms, rates,
        Waves(R, L, C, length_, sections, more, rates))
end
function inports(b::WavesInside)
    n = (b.waves.n,)
    return [Port("current1"; size = n, unit = "A", help = "Currents into the first end"),
        Port("current2"; size = n, unit = "A", help = "Currents into the second end")]
end
function outports(b::WavesInside)
    [Port("arriving"; size = (2b.waves.n,),
        help = "In √W: waves that arrive at the first and at the second end, one for each mode")]
end
feedthrough(::WavesInside) = [false, false]
initial_continuous(b::WavesInside) = zeros(states(b.waves))
initial_discrete(::WavesInside) = Float64[]
start!(x, z, ::WavesInside, u, t) = nothing
function outputs!(y, b::WavesInside, x, z, u, t)
    for i in eachindex(y[1])
        y[1][i] = @inbounds rowtimes(b.waves.C, i, x, zero(eltype(x)))
    end
    return nothing
end
"The waves that enter: twice the current of a mode, and what arrives and goes on."
struct Entering{Q, X, U}
    waves::Q
    x::X
    u::U
end
function Base.getindex(q::Entering, k)
    n = q.waves.n
    port, m = k <= n ? (q.u[1], k) : (q.u[2], k - n)
    g = rowtimes(q.waves.C, k, q.x, zero(eltype(q.x)))
    for i in 1:n
        g += 2q.waves.modes[i, m] * port[i]
    end
    return g
end
function derivatives!(dx, b::WavesInside, x, z, u, t)
    w = Entering(b.waves, x, u)
    for i in eachindex(dx)
        d = @inbounds rowtimes(b.waves.A, i, x, zero(eltype(x)))
        dx[i] = rowtimes(b.waves.B, i, w, d)
    end
    return nothing
end
condition_count(::WavesInside) = 0
conditions!(on, ::WavesInside, x, z, u, t) = nothing
event!(x, ::WavesInside, k, on, z, u, t) = nothing
# To the circuit a line looks like resistances with voltages behind them. The heat of these
# resistances is no loss: it is what goes on into the line. So it is taken off again here.
function balance(b::WavesInside, x, z, u, t)
    q, n = b.waves, b.waves.n
    w = [Entering(q, x, u)[k] for k in 1:2n]
    stored, lost = energy(q, x, w)
    supplied = zero(lost)
    for k in 1:2n
        g = rowtimes(q.C, k, x, zero(eltype(x)))
        j = (w[k] - g) / 2                       # current of the mode, into the line
        supplied += g * j
        lost -= j^2
    end
    return (; supplied, lost, stored)
end

"A line whose waves are solved along its length."
abstract type WaveLine <: TerminalBlock end
behaviour(b::WaveLine) = b.inside
const LETTERS = string.('a':'z')
"One letter for each conductor and a number for each end, and the ground."
function terminals(b::WaveLine)
    n = b.inside.waves.n
    return [["$(q)1" for q in LETTERS[1:n]]; ["$(q)2" for q in LETTERS[1:n]]; "n"]
end
function parts(b::WaveLine)
    q, T = Assembly(b), b.inside.waves.modes
    n = size(T, 1)
    ground = 2n + 1
    foreach(k -> voltmeter!(q, "voltage$(k > n ? 2 : 1)_$(LETTERS[mod1(k, n)])", k, ground), 1:2n)
    for port in 1:2
        # Each mode has one place where its current is the sum of those of the conductors, each times
        # its part T, and each conductor has the sum of the voltages of the modes times these parts.
        modes_ = [node!(q) for _ in 1:n]
        for i in 1:n
            used = findall(m -> abs(T[i, m]) > 1e-9 * maximum(abs, T[i, :]), 1:n)
            a = i + (port - 1) * n
            for m in used
                next = m == used[end] ? ground : node!(q)
                add!(q,
                    Circuits.transformer(
                        "end$(port)_$(LETTERS[i])_mode$m", a, next, modes_[m],
                        ground, T[i, m]))
                a = next
            end
        end
        for m in 1:n
            inner = node!(q)
            add!(q, Circuits.resistor("end$(port)_wave$m", modes_[m], inner, 1.0))
            add!(q, Circuits.source("end$(port)_arriving$m", inner, ground;
                input = m + (port - 1) * n))
        end
    end
    return q.list
end
function measures(b::WaveLine)
    n, list = b.inside.waves.n, parts(b)
    currents(port) = [findfirst(p -> startswith(p.name, "end$(port)_$(q)_mode"), list)
                      for q in LETTERS[1:n]]
    return ["voltage1" => (collect(1:n), :v, "Voltages of the first end against n"),
        "voltage2" => (collect((n + 1):2n), :v, "Voltages of the second end against n"),
        "current1" => (currents(1), :i, "Currents into the first end"),
        "current2" => (currents(2), :i, "Currents into the second end")]
end
const SECTIONS_HELP = "Number of equal sections. A section may be as long as half a wave of the highest frequency that matters: with four of them, 100 km are good up to 6 kHz. Far shorter waves die away. A front that rises in the time of one section overshoots by 1 %, a sudden step by 6 %"
const NO_DELAY = "The waves themselves are the states, so there is no delay and no fixed step. Seen from outside the line is its characteristic impedance with a voltage behind it, so it can be joined to a source, a switch or another line directly."

"A line with any number of conductors and constant values."
struct TravellingWaveLine <: WaveLine
    length::Float64
    sections::Int
    resistance::Matrix{Float64}
    inductance::Matrix{Float64}
    capacitance::Matrix{Float64}
    inside::WavesInside
end
function settings(::Type{<:TravellingWaveLine})
    three(own, mutual) = [i == j ? own : mutual for i in 1:3, j in 1:3]
    return [Setting("length", :number, 100e3; unit = "m", help = "Length", POSITIVE...),
        Setting("sections", :whole, 4; help = SECTIONS_HELP, smallest = 1, largest = 200),
        matrix_setting("resistance", three(2e-4, 1e-4), "Ω/m",
            "Resistance per metre, one row and one column for each conductor. What stands beside the diagonal is the resistance of the common return"),
        matrix_setting("inductance", three(1.6e-6, 0.6e-6), "H/m", "Inductance per metre in the same form"),
        matrix_setting("capacitance", three(1e-11, -2e-12), "F/m",
            "Charge per metre and volt in the same form. The numbers beside the diagonal are zero or negative")]
end
function about(::Type{<:TravellingWaveLine})
    About("Line with travelling waves"; group = "Lines",
        help = "A long line or cable for up to twelve conductors that act on each other, with the same values at all frequencies. For three phases the terminals are a1, b1, c1 and a2, b2, c2, for more it goes on with d. $NO_DELAY",
        source = "Equations of a line with distributed values. $COURSE", symbol = "three_phase_line")
end
function make(T::Type{<:TravellingWaveLine}, given...)
    p = named(T, given)
    n = size(p.resistance, 1)
    1 <= n <= 12 || refuse(T, "it is for 1 to 12 conductors, not for $n.")
    for name in (:resistance, :inductance, :capacitance)
        m = p[name]
        size(m) == (n, n) ||
            refuse(T,
                "\"$name\" has $(size(m, 1)) rows and $(size(m, 2)) columns, but there are $n conductors.")
        maximum(abs, m - m') <= 1e-9 * maximum(abs, m) ||
            refuse(T, "\"$name\" is not symmetrical.")
        lowest = eigmin(Symmetric(m))
        (name === :resistance ? lowest >= -1e-9 * maximum(abs, m) : lowest > 0) ||
            refuse(
                T, "with this \"$name\" the line would give energy that it does not have.",
                name === :capacitance ?
                "The numbers beside the diagonal are zero or negative, and each row has a sum above zero." :
                "The numbers beside the diagonal are too large.")
    end
    inside = make(
        WavesInside, p.length, p.sections, p.resistance, p.inductance, p.capacitance,
        zeros(0, 1), Float64[])
    minimum(inside.waves.slowness) * LIGHT >= 1 - 1e-3 ||
        refuse(T, "its waves would be faster than light.",
            "Inductance and capacitance are given for a metre, not for a kilometre.")
    return T(given..., inside)
end

"An overhead line from the places of its wires, whose values depend on the frequency."
struct OverheadLine <: WaveLine
    length::Float64
    sections::Int
    conductors::Matrix{Float64}
    radius::Float64
    resistance::Float64
    wires::Int
    spacing::Float64
    ground_wires::Matrix{Float64}
    ground_radius::Float64
    ground_resistance::Float64
    earth_conductivity::Float64
    transposed::Bool
    lowest_frequency::Float64
    highest_frequency::Float64
    branches::Int
    inside::WavesInside
end
function settings(::Type{<:OverheadLine})
    metres(name, value, help) = Setting(name, :number, value; unit = "m", help, POSITIVE...)
    hertz(name, value, help) = Setting(name, :number, value; unit = "Hz", help, POSITIVE...)
    places = "Columns: place across the line, mean height above the ground"
    return [metres("length", 100e3, "Length"),
        Setting("sections", :whole, 4; help = SECTIONS_HELP, smallest = 1, largest = 200),
        Setting("conductors", :table, [-8.0 20.0; 0.0 20.0; 8.0 20.0]; unit = "m",
            help = "One row for each conductor. $places"),
        metres("radius", 0.015, "Radius of one wire of the conductors"),
        Setting("resistance", :number, 5e-5; unit = "Ω/m",
            help = "Resistance of one such wire for direct current", POSITIVE...),
        Setting("wires", :whole, 1; help = "Wires in the bundle of each conductor",
            smallest = 1, largest = 12),
        metres("spacing", 0.4, "Distance between two neighbours in a bundle"),
        Setting("ground_wires", :table, zeros(0, 2); unit = "m",
            help = "One row for each wire that is joined to the ground at every tower. $places"),
        metres("ground_radius", 0.006, "Radius of these wires"),
        Setting("ground_resistance", :number, 1e-3; unit = "Ω/m",
            help = "Their resistance for direct current", POSITIVE...),
        Setting("earth_conductivity", :number, 0.01; unit = "S/m",
            help = "Conductivity of the ground, about 0.03 when wet and 0.001 when rocky", POSITIVE...),
        Setting("transposed", :flag, false;
            help = "The conductors change places so often that all are alike"),
        hertz("lowest_frequency", 1.0,
            "From here on the impedance is met. For direct current it is always exact"),
        hertz("highest_frequency", 1e5, "Up to here the impedance is met"),
        Setting("branches", :whole, 10;
            help = "Number of terms that follow the impedance over the frequency. Each adds half as many states as a line without them has. Two for each decade meet it within a few percent",
            smallest = 2, largest = 30)]
end
function about(::Type{<:OverheadLine})
    About("Overhead line that depends on the frequency"; group = "Lines",
        help = "A long overhead line from the places of its wires, with the skin effect and the return through the ground. Both raise the resistance and lower the inductance at high frequencies, so a steep wave is worn down as on a real line. $NO_DELAY It never gives energy that it did not get.",
        source = "$WIRES. $COURSE", symbol = "three_phase_line")
end
function make(T::Type{<:OverheadLine}, given...)
    p = named(T, given)
    n = size(p.conductors, 1)
    1 <= n <= 12 || refuse(T, "it is for 1 to 12 conductors, not for $n.")
    p.lowest_frequency < p.highest_frequency ||
        refuse(T, "the highest frequency has to be above the lowest one.")
    size(p.conductors, 2) == 2 &&
    (isempty(p.ground_wires) || size(p.ground_wires, 2) == 2) ||
        refuse(T, "the tables of the wires need two columns: the place across the line and the height.")
    lines = [Conductors(
        p.conductors[:, 1], p.conductors[:, 2], p.radius, p.resistance, p.wires,
        p.spacing)]
    isempty(p.ground_wires) ||
        push!(lines,
            Conductors(p.ground_wires[:, 1], p.ground_wires[:, 2], p.ground_radius,
                p.ground_resistance, 1, p.spacing))
    points = [(c.x[k], c.height[k], outer_radius(c)) for c in lines for k in eachindex(c.x)]
    for (i, a) in enumerate(points)
        a[2] > 2a[3] ||
            refuse(T, "wire $i hangs $(a[2]) m above the ground, which is too low.")
        for b in points[1:(i - 1)]
            hypot(a[1] - b[1], a[2] - b[2]) > 2 * (a[3] + b[3]) ||
                refuse(T, "two wires are almost at the same place.")
        end
    end
    p.wires == 1 || p.spacing > 2p.radius ||
        refuse(T, "the wires of a bundle touch each other.")
    alike(m) = p.transposed ? mean_places(m) : m
    values(s) = alike(impedance(lines, 1 / p.earth_conductivity, s, n))
    L, C = alike.(outside_matrices(lines, n))
    R = real(values(0.0im))
    # the terms reach a little beyond both ends, where the fit would be worst otherwise
    spread(low, high, count) = 2pi * exp10.(range(log10(low), log10(high); length = count))
    w = spread(p.lowest_frequency, p.highest_frequency, 60)
    rates = spread(p.lowest_frequency / 3, 5p.highest_frequency, p.branches)
    K = branches([values(im * q) for q in w], w, R, L, rates)
    used = findall(m -> maximum(abs, m) > 0, K)
    terms = isempty(used) ? zeros(0, 1) : reduce(vcat, K[used])
    return T(given...,
        make(WavesInside, p.length, p.sections, R, L, C, terms, rates[used]))
end
"The mean of all that is alike when the conductors change their places."
function mean_places(m)
    n = size(m, 1)
    own = sum(m[k, k] for k in 1:n) / n
    n == 1 && return m
    mutual = (sum(m) - n * own) / (n * (n - 1))
    return [i == j ? own : mutual for i in 1:n, j in 1:n]
end
"Impedance per metre of an overhead line as it is calculated with, for the complex frequency s."
function impedance(b::WaveLine, s)
    q = b.inside.waves
    inner = q.resistance +
            sum(q.more[k] * s / (s + q.rates[k]) for k in eachindex(q.more);
                init = zero(q.resistance) * s) + s * diagm(q.slowness)
    return q.modes * inner * q.modes'
end
