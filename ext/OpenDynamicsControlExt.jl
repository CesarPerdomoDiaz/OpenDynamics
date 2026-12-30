module OpenDynamicsControlExt

using OpenDynamics, ControlSystemsBase, LinearAlgebra
const OD = OpenDynamics

pairs2(v) = [[real(q), imag(q)] for q in v]
opt(v) = isfinite(v) ? v : nothing

"Poles, zeros, margins and response data for a linearisation, as plain arrays for the editor."
function OD.analysis(l::OD.Linearization; frequencies = nothing)
    A, B, C, D, names = OD.reduced(l)
    n = size(A, 1)
    sys = ss(A, B, C, D)
    ps, zs = ComplexF64.(poles(sys)), n == 0 ? ComplexF64[] : ComplexF64.(tzeros(sys))
    mags = filter(q -> q > 1e-9, abs.([ps; zs]))
    lo, hi = isempty(mags) ? (0.01, 100.0) : (minimum(mags) / 100, maximum(mags) * 100)
    w = frequencies === nothing ? exp10.(range(log10(lo), log10(hi); length = 600)) :
        Float64.(frequencies)
    G = [n == 0 ? complex(D[1]) : (C * ((1im * q * I - A) \ B) + D)[1] for q in w]
    phase = rad2deg.(unwrapped(angle.(G)))
    gm = Dict{String, Any}("gm" => nothing, "wgm" => nothing, "pm" => nothing, "wpm" =>
        nothing)
    if n > 0 && any(!=(0), G)
        wg, g, wp, pm = margin(sys; allMargins = false)
        gm["gm"], gm["wgm"] = opt(first(g)), opt(first(wg))
        gm["pm"], gm["wpm"] = opt(first(pm)), opt(first(wp))
        gm["gm"] === nothing && (gm["wgm"] = nothing)
        gm["pm"] === nothing && (gm["wpm"] = nothing)
    end
    stable = all(q -> real(q) < 0, ps)
    slow = filter(q -> real(q) < -1e-9, ps)
    tend = isempty(slow) ? 10.0 : min(1e5, 8 / minimum(-real.(slow)))
    stable || (g = maximum(real.(ps)); g > 1e-9 && (tend = min(tend, 8 / g)))
    ts = collect(range(0, tend; length = 600))
    y, _, _ = step(sys, ts)
    return Dict{String, Any}("A" => OD.jsonable(A), "B" => OD.jsonable(B),
        "C" => OD.jsonable(C), "D" => OD.jsonable(D), "states" => names,
        "x" => l.x, "t" => l.t, "residual" => l.residual,
        "warnings" => l.warnings, "poles" => pairs2(ps), "zeros" => pairs2(zs), "stable" =>
            stable,
        "w" => w, "mag" => 20 .* log10.(max.(abs.(G), 1e-300)),
        "phase" => phase, "nyquist" => pairs2(G),
        "margins" => gm, "step" => Dict("t" => ts, "y" => vec(y)),
        "rlocus" => n == 0 ? nothing : locus(A, B, C, D, ps),
        "uncontrollable" => pairs2(n == 0 ? [] : OD.unreachablemodes(l.A, l.B)), "unobservable" =>
            pairs2(n == 0 ? [] : OD.unobservablemodes(l.A, l.C)))
end

function unwrapped(p)
    q = copy(p)
    for i in 2:length(q)
        q[i] -= 2pi * round((q[i] - q[i - 1]) / 2pi)
    end
    # start the branch as close to zero as the data allow
    return isempty(q) ? q : q .- 2pi * round(q[1] / 2pi)
end

# Closed-loop poles for negative feedback u = -K y, joined into continuous branches.
function locus(A, B, C, D, ps)
    scale = max(1e-6, opnorm(A)) / max(1e-9, opnorm(B) * opnorm(C))
    Ks = [0.0; exp10.(range(log10(scale) - 4, log10(scale) + 4; length = 400))]
    prev = collect(ps)
    roots = Vector{Vector{Vector{Float64}}}()
    for K in Ks
        r = ComplexF64.(eigvals(A - B * (K / (1 + K * D[1])) * C))
        order = similar(r)
        left = collect(r)
        for (i, q) in enumerate(prev)
            j = argmin(abs.(left .- q))
            order[i] = left[j]
            deleteat!(left, j)
        end
        prev = order
        push!(roots, pairs2(order))
    end
    return Dict("K" => Ks, "roots" => roots)
end

end
