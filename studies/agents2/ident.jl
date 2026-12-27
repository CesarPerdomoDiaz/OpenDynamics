# Synthetic measurement for the identification task, and a proof that one candidate only explains it.
include("figures.jl"); using .Reference2, Random, Printf
const TRUE = (:C, 4, 0.62)
scale(nm, j, f) = (v = float.(copy(getfield(NET, nm))); v[j] *= f; NamedTuple{(nm,)}((v,)))
obs(r) = [r.v[1, 1:4:end] r.v[2, 1:4:end] r.v[5, 1:4:end] r.is[1, 1:4:end]]           # every 0.2 ms
rng = Xoshiro(20261227); s = [0.05 0.05 0.05 0.2]
D = obs(net(; scale(TRUE...)...)); D = D .+ s .* randn(rng, size(D)...)
if !isempty(ARGS)
    open(ARGS[1], "w") do io; println(io, "time,v_bus1,v_bus2,v_bus5,i_rectifier"); for k in axes(D, 1); @printf(io, "%.4f,%.3f,%.3f,%.3f,%.2f\n", (k - 1) * 2e-4, D[k, :]...); end; end
end
chi(kw) = (r = net(; h=2e-5, every=10, kw...); r.ok ? sum(abs2, ([r.v[1, :] r.v[2, :] r.v[5, :] r.is[1, :]] .- D) ./ s) / length(D) : 1e9)
println("unchanged model: ", chi((;)), "  true value: ", chi(scale(TRUE...)))
for (nm, js) in ((:C, 1:5), (:L, 1:4), (:R, 1:4), (:Rs, 1:2), (:Ls, 1:2), (:tau, 1:2), (:Rd, 1:2)), j in js
    g = range(log(0.25), log(4.0); length=13); y = [chi(scale(nm, j, exp(f))) for f in g]; k = argmin(y); a, b = g[max(1, k - 1)], g[min(end, k + 1)]
    for _ in 1:14; c, d = b - 0.618 * (b - a), a + 0.618 * (b - a); chi(scale(nm, j, exp(c))) < chi(scale(nm, j, exp(d))) ? (b = d) : (a = c); end
    x = exp((a + b) / 2); println(nm, j, " factor ", round(x; digits=3), " chi² ", round(chi(scale(nm, j, x)); digits=4))
end
