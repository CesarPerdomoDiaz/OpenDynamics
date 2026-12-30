module OpenDynamicsDispatchExt

import OpenDynamics, HiGHS
using JuMP
using PrecompileTools: @setup_workload, @compile_workload
const OD = OpenDynamics

# Rolling-horizon dispatch as a linear program. Charging and discharging at once is only ever useful to
# burn energy, so the relaxation is solved first and binaries are added only if it is violated.
function OD.solveplan(q::OD.PlanProblem)
    t0 = time()
    r = attempt(q, false, q.timelimit)
    if r["ok"] && !r["exclusive"]
        r = attempt(q, true, max(1e-3, q.timelimit - (time() - t0)))
    end
    r["seconds"] = time() - t0
    if r["ok"] && r["seconds"] > q.timelimit * 1.5
        r["ok"], r["status"] = false, "late: $(round(r["seconds"]; digits=3)) s"
    end
    return r
end

function attempt(q, binary, limit)
    H, S = length(q.must), length(q.e0)
    m = JuMP.Model(HiGHS.Optimizer; add_bridges = false)
    set_silent(m)
    set_time_limit_sec(m, limit)
    set_attribute(m, "threads", 1)
    k = q.dt / OD.KWH * 1e3                    # kW held for one interval, in kWh
    kw(v) = v / 1e3
    @variable(m, 0 <= c[s = 1:S, h = 1:H] <= kw(q.pch[s]))
    @variable(m, 0 <= d[s = 1:S, h = 1:H] <= kw(q.pdis[s]))
    @variable(m, 0 <= e[s = 1:S, h = 0:H] <= q.cap[s] / OD.KWH)
    @variable(m, 0 <= gi[h = 1:H] <= kw(q.imp[h]))
    @variable(m, 0 <= gx[h = 1:H] <= kw(q.exp[h]))
    @variable(m, 0 <= sh[h = 1:H] <= kw(q.shed[h]))
    @variable(m, 0 <= cu[h = 1:H] <= kw(q.freegen[h]))
    @variable(m, miss >= 0)
    @variable(m, peak >= 0)
    for s in 1:S
        fix(e[s, 0], min(q.e0[s], q.cap[s]) / OD.KWH; force = true)
        for h in 1:H
            @constraint(m,
                e[s, h] == e[s, h - 1] + k * (q.etac[s] * c[s, h] - d[s, h] / q.etad[s]))
            q.slow[s] && q.peak > 0 && @constraint(m, c[s, h] + d[s, h] <= peak)
            if binary
                z = @variable(m, binary = true)
                @constraint(m, c[s, h] <= kw(q.pch[s]) * z)
                @constraint(m, d[s, h] <= kw(q.pdis[s]) * (1 - z))
            end
        end
    end
    for h in 1:H
        @constraint(m,
            sum(d[s, h] - c[s, h] for s in 1:S; init = AffExpr(0.0)) + gi[h] - gx[h] -
            cu[h] + sh[h] == kw(q.must[h] + q.shed[h] - q.fixedgen[h] - q.freegen[h]))
        if binary && q.feedin[h] >= q.price[h] && q.imp[h] > 0 && q.exp[h] > 0
            z = @variable(m, binary = true)
            @constraint(m, gi[h] <= kw(q.imp[h]) * z)
            @constraint(m, gx[h] <= kw(q.exp[h]) * (1 - z))
        end
    end
    S > 0 && @constraint(m, sum(e[s, H] for s in 1:S) + miss >= q.efinal / OD.KWH)
    q.hardfinal && fix(miss, 0.0; force = true)
    @objective(m, Min,
        k *
        sum(q.price[h] * gi[h] - q.feedin[h] * gx[h] + q.shedprice * sh[h] + 1e-6 * cu[h]
        for h in 1:H) + q.finalprice * miss + q.peak * peak +
        (S == 0 ? 0.0 :
         k * sum((q.slow[s] ? q.cycling : 0.1 * q.cycling) * (c[s, h] + d[s, h])
        for s in 1:S, h in 1:H)))
    optimize!(m)
    st = termination_status(m)
    ok = st == OPTIMAL && primal_status(m) == FEASIBLE_POINT
    r = Dict{String, Any}("status" => lowercase(string(st)), "ok" => ok,
        "exclusive" => true, "binary" => binary)
    ok || return r
    tol = 1e-6 * max(1.0, maximum(kw, q.pdis; init = 1.0))
    r["exclusive"] = all(min(value(c[s, h]), value(d[s, h])) <= tol
    for s in 1:S, h in 1:H) && all(min(value(gi[h]), value(gx[h])) <= tol for h in 1:H)
    r["p"] = [1e3 * (value(d[s, 1]) - value(c[s, 1])) for s in 1:S]
    r["import"] = 1e3 .* value.(gi)
    r["export"] = 1e3 .* value.(gx)
    r["shedding"] = 1e3 .* value.(sh)
    r["curtailment"] = 1e3 .* value.(cu)
    r["storage"] = [1e3 * (value(d[s, h]) - value(c[s, h])) for s in 1:S, h in 1:H]
    r["energy"] = [OD.KWH * value(e[s, h]) for s in 1:S, h in 0:H]
    r["objective"] = objective_value(m)
    return r
end

# Compiling the optimiser takes far longer than solving a plan. It happens at install time, and once more
# in small before a run starts, so that the first plan of a run is judged on its solving time alone.
function OD.warmplanner()
    q(exp) = OD.PlanProblem(;
        dt = 3600.0, must = [0.0, 100.0], shed = [10.0, 0.0], fixedgen = [200.0, 0.0],
        freegen = [10.0, 0.0], e0 = [1.8e6, 0.0], cap = [3.6e6, 3.6e6], pdis = [1e3, 1e3],
        pch = [1e3, 1e3], etad = [0.5, 0.9], etac = [0.5, 0.9], slow = [true, false],
        efinal = 1e5, hardfinal = false, finalprice = 0.1, imp = [1e3, 1e3],
        exp = fill(exp, 2), price = [1.0, 1.0], feedin = [0.0, 0.0],
        cycling = 0.1, peak = 0.1, shedprice = 10.0, timelimit = 60.0)
    OD.solveplan(q(0.0))
    attempt(q(100.0), true, 60.0)
    return nothing
end
@setup_workload begin
    @compile_workload OD.warmplanner()
end

end
