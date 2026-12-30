# Diodes with an exponential law instead of an ideal one.   julia --project=editor/server docs/studies/switching/smooth.jl
# The states are held, and the network is solved for all voltages by Newton's method in every evaluation. `spice/compare.jl` runs the same circuits in ngspice.
include("run.jl")
const VT = 1.380649e-23 * 300.15 / 1.602176634e-19
const CRITICAL = VT * log(VT / (sqrt(2) * 1e-14))
law(v) = (z = min(v / VT, 200.0); (1e-14 * (exp(z) - 1) + 1e-12 * v, 1e-14 / VT * exp(z) + 1e-12))       # current and conductance; ngspice adds the same 1e-12 S
# Newton's step is shortened where the exponential would run away, as SPICE does.
shorten(v, o) = v <= CRITICAL || abs(v - o) <= 2VT ? v : o > 0 ? (a = 1 + (v - o) / VT; a > 0 ? o + VT * log(a) : CRITICAL) : VT * log(v / VT)
function smooth(net, diodes, source!, tend)
    q, nx = equations(net, Bool[]), length(net.stores)
    D, v = [drop(part(:D, a, b), q.n) for (a, b) in diodes], zeros(length(diodes))
    Z = reduce(vcat, [net.parts[k].kind === :C ? (w = zeros(1, q.n); w[q.row[k]] = 1; w) : drop(net.parts[k], q.n) for k in net.stores])
    u, solves, calls, worst = zeros(net.inputs + 1), 0, 0, 0
    function network(x, t)
        source!(u, t); u[end] = 1.0
        r = q.R * [x; u]; calls += 1
        for it in 1:200
            J, b = copy(q.M), copy(r)
            for (j, w) in enumerate(D); i, g = law(v[j]); J .+= g .* (w' * w); b .-= vec(w) .* (i - g * v[j]); end
            y, done = J \ b, true
            for (j, w) in enumerate(D); new = shorten((w*y)[1], v[j]); abs(new - v[j]) > 1e-8 * max(1, abs(new)) && (done = false); v[j] = new; end
            solves += 1; worst = max(worst, it)
            done && return y
        end
        error("Newton's method did not end at t = $t")
    end
    f!(dx, x, p, t) = (dx .= net.Einv * (Z * network(x, t)); nothing)
    integ = init(ODEProblem{true}(ODEFunction{true,SciMLBase.FullSpecialize}(f!), zeros(nx), (0.0, tend)), Tsit5(); reltol=1e-8, abstol=1e-8, dtmax=1e-4, save_everystep=false, maxiters=typemax(Int))
    while integ.t < tend; step!(integ); end
    return copy(integ.u), network(integ.u, tend), solves / calls, worst
end
if abspath(PROGRAM_FILE) == @__FILE__
    x, y, mean, worst = smooth(Net([part(:V, 1, 0; k=1), part(:R, 1, 2, 1.0), part(:C, 3, 4, 100e-6), part(:R, 3, 4, 100.0), part(:R, 4, 0, 1e3)]), [(2, 3), (0, 3), (4, 2), (4, 0)], (u, t) -> (u[1] = 20sin(2pi * 50t)), 0.055)
    println("bridge ", x[1], "      (V; ", round(mean; digits=1), " Newton steps per evaluation, at most ", worst, ")")
    x, y, = smooth(Net([part(:V, 1, 0; k=1), part(:R, 1, 2, 1e3), part(:R, 2, 3, 100.0), part(:L, 3, 0, 0.1)]), [(2, 0), (0, 2)], (u, t) -> (u[1] = 5sin(2pi * 200t)), 0.0112)
    println("limiter ", y[2], " ", x[1], "      (V, A)")
end
