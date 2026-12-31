# What the test files share.

"The permeability of the vacuum in H/m."
const MU0 = 4e-7pi

"Blocks by name, joints as texts `\"a.p b.n\"`, and what is at the reference."
function circuit(blocks, joints, ground = "")
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b), blocks)
    foreach(q -> join!(c, split(q)...), joints)
    isempty(ground) || ground!(c, split(ground)...)
    return c
end
"""
A run of one circuit. The names of its inputs and outputs begin with "c.". None of these runs needs
many steps, so one whose events never rest ends with an error.
"""
function run(c, outputs, stop; inputs = [], options...)
    return simulate(["c" => CircuitBlock(c; outputs)], [], stop; most = 10_000,
        inputs = ["c.$name" => f for (name, f) in inputs], options...)
end

"The solution of x' = A x + c at the time t, by a matrix exponential."
function exact(A, c, x0, t)
    n = length(x0)
    return (exp([A c; zeros(1, n + 1)] * t) * [x0; 1])[1:n]
end
"The largest difference of two lists, of the largest value."
off(found, wanted) = maximum(abs, found .- wanted) / maximum(abs, wanted)
"The largest difference between a signal and a function of time, of its largest value."
along(r, name, f) = off(r[name], f.(r.t))
"The first time from `from` on at which the condition holds for a signal."
function when(r, name, holds; from = 0.0)
    values_ = r[name]
    return r.t[findfirst(k -> r.t[k] >= from && holds(values_[k]), eachindex(r.t))]
end

"Runge and Kutta of order 4, for separate equations x' = f(x, t)."
function classical(f, x, from, to, steps)
    h = (to - from) / steps
    for k in 1:steps
        t = from + (k - 1) * h
        k1 = f(x, t)
        k2 = f(x + h / 2 * k1, t + h / 2)
        k3 = f(x + h / 2 * k2, t + h / 2)
        k4 = f(x + h * k3, t + h)
        x += h / 6 * (k1 + 2k2 + 2k3 + k4)
    end
    return x
end
