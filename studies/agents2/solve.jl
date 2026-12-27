# A solution of the retuning task, found with the reference alone.
include("figures.jl"); using .Figures, Random, Base.Threads, JSON
const G = Figures.GAINS; const HI = [fill(log(2.0), 10); fill(log(4.0), 8)]
gains(z) = (Kp=G.Kp .* exp.(z[1:5]), Ki=G.Ki .* exp.(z[6:10]), Kpt=G.Kpt .* exp.(z[11:14]), Kit=G.Kit .* exp.(z[15:18]))
worst(z; h=0.0025) = (R = Figures.product(gains(z); h); maximum(maximum, R))
score(z) = (W = reduce((a, b) -> max.(a, b), Figures.product(gains(z); h=0.0025)); maximum(W) + 0.02 * sum(max.(W .- 0.9, 0)))
function es(seed)
    rng = Xoshiro(seed); z = zeros(18); s = score(z); σ = 0.4
    for _ in 1:220; c = clamp.(z .+ σ .* randn(rng, 18), -HI, HI); v = score(c); v < s ? ((z, s) = (c, v); σ *= 1.3) : (σ *= 0.95); end
    return s, z
end
R = Vector{Any}(undef, 15); @threads for k in 1:15; R[k] = es(k); end
println("best ratios ", sort!([round(r[1]; digits=3) for r in R])); s, z = R[argmin(first.(R))]; z = round.(z; digits=3)
println("solution at 1 ms: ", worst(z; h=0.001), "  today's gains ", worst(zeros(18)))
for a in (1.5, 2.0), b in (1.0, 2.0, 4.0); print("speed x$a tension x$b ", round(worst([fill(log(a), 10); fill(log(b), 8)]); digits=3), "  "); end; println()
open(io -> JSON.print(io, gains(z)), "solution.json", "w")
