include("figures.jl"); using .Figures, .Reference2, JSON
const F = Figures
f(x) = round.(x; digits=3)
l = line(; F.GAINS...); println("today ", f(F.ratios(l)))
a, b = F.motor3(1.0), F.motor3(F.SCALE); println("motor a ", f(F.ratios(a)), "  b ", f(F.ratios(b)), " factor ", F.SCALE)
viol(r) = ["R$k" for k in 1:5 if F.ratios(r)[k] > 1]
for C in F.LIST; println("charger ", round(C * 1e6), " ", [f(F.chargerratios(F.charger(C, 14e3; c...))) for c in F.NCASES]); end
C6 = F.LIST[findfirst(C -> F.good(C, 14e3), F.LIST)]; Pm = F.largest(C6); n = F.charger(C6, 14e3); w = findall(>=(0.05), n.t)
i4 = maximum(maximum(abs, (r = F.charger(C6, 14e3; c...); r.ic[4, findall(>=(0.05), r.t)])) for c in F.NCASES)
println("C6 ", C6, " largest ", Pm, " at the limit ", [f(F.chargerratios(F.charger(C6, Pm; c...))) for c in F.NCASES])
truth = Dict("audit" => (; peak_T3=maximum(l.T[3, :]), peak_i2=maximum(abs, l.i[2, :]), lowest_T2=minimum(l.T[2, :])),
    "motor" => (; factor_b=F.SCALE, peak_current_3_a=maximum(abs, a.i[3, :]), peak_current_3_b=maximum(abs, b.i[3, :]), violated_a=viol(a), violated_b=viol(b), recommended="a"),
    "charger" => (; capacitor_uF=round(C6 * 1e6), lowest_v6=minimum(n.v[6, w]), highest_i4=i4, largest_power_kW=Pm / 1000))
open(io -> JSON.print(io, truth, 1), joinpath(@__DIR__, "truth.json"), "w"); JSON.print(stdout, truth, 1)
