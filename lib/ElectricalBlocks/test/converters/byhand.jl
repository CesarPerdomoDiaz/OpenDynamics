# What several test files share: circuits in one call, the gates of a run, and the current of a
# coil worked out by hand.

"""
A circuit in one call: blocks by name, joints as texts `"a.p b.n"`, and what is at the reference.
"""
function circuit(blocks, joints, ground)
    c = Circuit()
    for (name, b) in blocks
        place!(c, name, b)
    end
    foreach(q -> join!(c, split(q)...), joints)
    ground!(c, split(ground)...)
    return c
end

"A value for each interval that ends at `ends[k]`, as a function of time."
function stairs(ends, values)
    return t -> values[min(searchsortedlast(ends, t) + 1, length(values))]
end

# The current i of a coil L with a resistance R and an opposing voltage E, fed by a bridge. While
# the current is positive, the bridge has the voltage v − r i with (v, r) = `forth`, and while it
# is negative the one of `back`. Without a current the bridge can take any voltage between the
# two. A direction that is blocked has v = −Inf forth or v = Inf back.
function carry(i, forth, back, E, R, L, h)
    while h > 0
        v, r = i > 0 || i == 0 && forth[1] > E ? forth :
               i < 0 || back[1] < E ? back :
               return 0.0
        aim, tau = (v - E) / (R + r), L / (R + r)
        if i * aim < 0
            zero_at = tau * log((i - aim) / -aim)
            if zero_at < h
                i, h = 0.0, h - zero_at
                continue
            end
        end
        return aim + (i - aim) * exp(-h / tau)
    end
    return i
end

"""
The two ways of a leg between a supply V and 0: forth for a current out of the leg, back for one
into it. `kind` is that of its valves; a MOSFET has to drop less than the voltage of its diode. The other
values are named as in the blocks.
"""
function leg(upper, lower; V, kind = "IGBT", r, vf = 0.0, vd, rd)
    kind == "MOSFET" && @assert vf == 0
    into = kind == "MOSFET"          # does an open channel conduct backwards?
    forth = upper ? (V - vf, r) : lower && into ? (0.0, r) : (-vd, rd)
    back = lower ? (vf, r) : upper && into ? (V, r) : (V + vd, rd)
    return forth, back
end
"The voltage between two legs, for a current that leaves the first and returns to the second."
function between((forth_a, back_a), (forth_b, back_b))
    forth = (forth_a[1] - back_b[1], forth_a[2] + back_b[2])
    back = (back_a[1] - forth_b[1], back_a[2] + forth_b[2])
    return forth, back
end

"x' = A x + b after the time h"
function after(A, b, x, h)
    n = length(x)
    return (exp([A b; zeros(1, n + 1)] * h) * [x; 1.0])[1:n]
end

const TEXTS = About("Test"; group = "Tests", help = "Only for a test.", source = "None")

"A sampled PI controller: duty = kp e + the sum of ki e, within limits."
struct Regulator <: SignalBlock
    period::Rational{Int}
    kp::Float64
    ki::Float64
    low::Float64
    high::Float64
    first::Float64
    count::Int           # how many equal outputs, 0 for a single number
end
about(::Type{<:Regulator}) = TEXTS
inports(::Regulator) = [Port("wanted"), Port("measured")]
outports(b::Regulator) = [Port("output"; size = b.count == 0 ? () : (b.count,))]
sample_time(b::Regulator) = b.period
initial_discrete(b::Regulator) = [b.first]
regulate(b::Regulator, e, s) = clamp(b.kp * e + s, b.low, b.high)
function outputs!(y, b::Regulator, x, z, u, t)
    v = regulate(b, u[1][] - u[2][], z[1])
    foreach(k -> y[1][k] = isodd(k) ? v : -v, eachindex(y[1]))
    return nothing
end
function update!(znext, b::Regulator, x, z, u, t)
    (znext[1] = z[1] + b.ki * (u[1][] - u[2][]); nothing)
end

"Hands one number to several gates."
struct Fan <: SignalBlock
    count::Int
end
about(::Type{<:Fan}) = TEXTS
inports(::Fan) = [Port("one")]
outports(b::Fan) = [Port("many"; size = (b.count,))]
outputs!(y, ::Fan, x, z, u, t) = (y[1] .= u[1][]; nothing)

"Exchanges two gates."
struct Turned <: SignalBlock end
about(::Type{Turned}) = TEXTS
inports(::Turned) = [Port("gates"; size = (2,))]
outports(::Turned) = [Port("turned"; size = (2,))]
outputs!(y, ::Turned, x, z, u, t) = (y[1] .= (u[1][2], u[1][1]); nothing)

"The results of `f` for all cases, worked out side by side."
together(f, cases) = fetch.([Threads.@spawn f(q...) for q in cases])

"The largest difference of two lists, of the largest value."
off(found, wanted) = maximum(abs, found .- wanted) / maximum(abs, wanted)

"""
How a circuit without valves answers a sine of the angular frequency w at each of its inputs:
outputs in rows, inputs in columns, as complex amplitudes.
"""
function answer(b::CircuitBlock, w)
    x0, z = EB.initial_continuous(b), [0.0]
    n = EB.Circuits.nstates(b.network)
    zero_u = Tuple(zeros(p.size) for p in inports(b))
    EB.event!(x0, b, 1, true, z, zero_u, 1.0)
    m = length(outports(b))
    function both(x, u)
        dx, y = zero(x0), Tuple(zeros(p.size) for p in outports(b))
        EB.derivatives!(dx, b, x, z, u, 1.0)
        outputs!(y, b, x, z, u, 1.0)
        return [dx[1:n]; [q[] for q in y]]
    end
    unit(k) = [j == k ? 1.0 : j > n ? x0[j] : 0.0 for j in eachindex(x0)]
    X = reduce(hcat, [both(unit(k), zero_u) for k in 1:n]; init = zeros(n + m, 0))
    U = reduce(hcat,
        [both(unit(0), Tuple(fill(Float64(j == k)) for j in eachindex(zero_u)))
         for k in eachindex(zero_u)])
    A, C, B, D = X[1:n, :], X[(n + 1):end, :], U[1:n, :], U[(n + 1):end, :]
    return C * ((im * w * I - A) \ B) + D
end

"The states x at the time t of x' = f(x, t), from x at 0, by n steps of the classical method of order 4."
function march(f, x, t, n)
    h = t / n
    for k in 0:(n - 1)
        s = k * h
        k1 = f(x, s)
        k2 = f(x + h / 2 * k1, s + h / 2)
        k3 = f(x + h / 2 * k2, s + h / 2)
        k4 = f(x + h * k3, s + h)
        x = x + h / 6 * (k1 + 2k2 + 2k3 + k4)
    end
    return x
end

"The place between lo and hi where f changes its sign."
function root(f, lo, hi)
    s = sign(f(lo))
    @assert sign(f(hi)) != s
    while (m = (lo + hi) / 2; lo < m < hi)
        sign(f(m)) == s ? (lo = m) : (hi = m)
    end
    return hi
end

"""
A block that gives an inner voltage, as a source in series with a resistor R, and `rest` between
its terminals: blocks by name and joints with "top" for the positive side.
"""
function as_source(
        b, R, rest, joints, ground; stop, inputs = [], outputs = String[], kw...)
    c = circuit(["cell" => VoltageSource(); "inner" => Resistor(R); rest],
        ["cell.p inner.p"; joints], "cell.n " * ground)
    return simulate(
        ["b" => b, "c" => CircuitBlock(c; outputs = ["cell.current"; outputs])],
        ["b.voltage" => "c.cell_voltage", "c.cell_current" => "b.current"], stop;
        inputs, kw...)
end
