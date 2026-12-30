# A minimal block-diagram simulator for the tests. It knows nothing but the functions of
# src/interface.jl and works like common simulators do:
#
# - it looks at the conditions at the end of each step and compares them with their values after
#   the last event; those at the start count as handled,
# - it finds the moment of the first change by halving the step, calls `event!` once for each
#   condition that changed, and repeats that until nothing changes, ten times at most,
# - it varies every state to find slopes, the memory of a block too,
# - it never tells a block how fast its inputs change, and it lets only those inputs be read at
#   the outputs that are declared.
#
# The solver is the Radau method with three stages (order 5; Hairer and Wanner, Solving Ordinary
# Differential Equations II, section IV.8), because random circuits can be stiff. Each step is
# done once as a whole and once in halves, and the difference decides its length.
using ElectricalBlocks: inports, outports, feedthrough, initial_continuous,
                        initial_discrete,
                        start!, outputs!, condition_count, conditions!, event!,
                        largest_step,
                        settingvalues, settings, build, about
const EB = ElectricalBlocks

"An input that must not be read."
struct Forbidden <: AbstractArray{Float64, 0} end
Base.size(::Forbidden) = ()
Base.getindex(::Forbidden) = error("an input without feedthrough was read")
Base.getindex(::Forbidden, ::Int...) = error("an input without feedthrough was read")

const RADAU = let r = sqrt(6)
    [(88 - 7r)/360 (296 - 169r)/1800 (-2 + 3r)/225
     (296 + 169r)/1800 (88 + 7r)/360 (-2 - 3r)/225
     (16 - r)/36 (16 + r)/36 1/9]
end
const STAGES = [(4 - sqrt(6)) / 10, (4 + sqrt(6)) / 10, 1.0]

mutable struct Simulation{B}
    b::B
    input::Any                          # input(port, t) between two edges
    x::Vector{Float64}
    z::Vector{Float64}
    u::Vector{Array{Float64, 0}}
    handled::Vector{Bool}               # the conditions after the last event
    now::Vector{Bool}
    slopes::Matrix{Float64}             # how the rates depend on the states
    events::Int
end
function Simulation(b, input, t)
    x, z = Float64.(initial_continuous(b)), Float64.(initial_discrete(b))
    u = [fill(0.0) for _ in inports(b)]
    n, m = length(x), condition_count(b)
    s = Simulation(b, input, x, z, u, fill(false, m), fill(false, m), zeros(n, n), 0)
    start!(x, z, b, allowed(s, t), t)
    conditions!(s.handled, b, x, z, inputs!(s, t), t)
    return s
end
function inputs!(s, t)
    for i in eachindex(s.u)
        s.u[i][] = s.input(i, t)
    end
    return s.u
end
"The inputs that outputs may read; the others say so if they are."
function allowed(s, t)
    inputs!(s, t)
    return AbstractArray{Float64, 0}[ok ? v : Forbidden()
                                     for (ok, v) in zip(feedthrough(s.b), s.u)]
end
function outputs(s, t)
    y = [fill(NaN) for _ in outports(s.b)]
    outputs!(y, s.b, s.x, s.z, allowed(s, t), t)
    return [q[] for q in y]
end
rates(s, x, t) = (dx = similar(x); EB.derivatives!(dx, s.b, x, s.z, inputs!(s, t), t); dx)

"Slopes from differences on both sides, as many solvers do that know nothing about a block."
function measure!(s, t)
    for j in eachindex(s.x)
        d = 6.1e-6 * max(abs(s.x[j]), 1.0)
        a, b = copy(s.x), copy(s.x)
        a[j] += d
        b[j] -= d
        s.slopes[:, j] = (rates(s, a, t) - rates(s, b, t)) / (a[j] - b[j])
    end
end
function radau(s, x, t, h)
    n = length(x)
    n == 0 && return x
    k, f = zeros(3n), zeros(3n)
    F = lu(I - h * kron(RADAU, s.slopes))
    for round in 1:6                    # Newton's method
        for i in 1:3
            stage = x + h * sum(RADAU[i, j] * k[((j - 1) * n + 1):(j * n)] for j in 1:3)
            f[((i - 1) * n + 1):(i * n)] = rates(s, stage, t + STAGES[i] * h)
        end
        d = F \ (f - k)
        k += d
        maximum(abs, d) <= 1e-13 * maximum(abs, k) && break
    end
    return x + h * sum(RADAU[3, j] * k[((j - 1) * n + 1):(j * n)] for j in 1:3)
end
changed(s, x, t) = (conditions!(s.now, s.b, x, s.z, inputs!(s, t), t); s.now != s.handled)

"Report every condition that changed, until none does."
function settle!(s, t)
    for round in 1:10
        changed(s, s.x, t) || return
        on = copy(s.now)
        for k in eachindex(on)
            on[k] == s.handled[k] ||
                (event!(s.x, s.b, k, on[k], s.z, s.u, t); s.events += 1)
        end
        copyto!(s.handled, on)
    end
end

"""
    simulate(block, input, edges, tend; most, watch)

`input(port, t, interval)` gives the inputs, which may jump at the `edges`; between two edges,
`interval` is a time in the middle. No step is longer than `most` or than the block allows.
`watch(s, t)` is called after every step.
"""
function simulate(b, input, edges, tend; most = Inf, tolerance = 1e-9, scale = 1.0,
        watch = (s, t) -> nothing)
    limit = min(most, Float64(largest_step(b)))
    ts = [0.0; filter(t -> 0 < t < tend, edges); tend]
    s = Simulation(b, (i, t) -> input(i, t, ts[2] / 2), 0.0)
    for (left, right) in zip(ts[1:(end - 1)], ts[2:end])
        right > left || continue
        s.input = (i, t) -> input(i, t, (left + right) / 2)
        left > 0 && settle!(s, left)
        t, h = left, min(limit, (right - left) / 10)
        measure!(s, t)
        while t < right
            last = right - t <= h * (1 + 1e-9)
            last && (h = right - t)
            whole = radau(s, s.x, t, h)
            x = radau(s, radau(s, s.x, t, h / 2), t + h / 2, h / 2)
            size = maximum(abs, s.x; init = scale)
            off = maximum(abs, x - whole; init = 0.0) / size
            if off > tolerance && h > 1e-15
                h *= clamp(0.8 * (tolerance / off)^(1 / 6), 0.1, 0.8)
                continue
            end
            if changed(s, x, t + h)
                lo, hi = 0.0, h
                while hi - lo > 1e-9 * h && hi > 1e-17
                    m = lo > 0 ? (lo + hi) / 2 : hi / 8
                    y = radau(s, radau(s, s.x, t, m / 2), t + m / 2, m / 2)
                    changed(s, y, t + m) ? (hi = m; x = y) : (lo = m)
                end
                s.x, t, last = x, t + hi, false
                settle!(s, t)
                measure!(s, t)
                h = min(limit, max(hi, 1e-9))
            else
                s.x, t = x, last ? right : t + h
                h = min(limit, h *
                               clamp(0.8 * (tolerance / max(off, 1e-30))^(1 / 6), 0.5, 3))
            end
            watch(s, t)
        end
    end
    return s
end
