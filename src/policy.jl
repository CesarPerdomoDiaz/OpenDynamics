# Energy-management policies. The same decision function serves the sampled supervisor of the dynamic
# model and the interval loop of the dispatch model, so a comparison never mixes two implementations.

struct Managed
    path::String
    name::String
    kind::Symbol          # :load :generator :grid :storage :drive
    speed::Symbol         # storage only: :slow :fast :manual
    priority::Int
    usable::Float64       # energy between the limits, J
    start::Float64        # usable energy at the start of the run, J
    etad::Float64
    etac::Float64
    pmax::Float64
    prm::Dict{Symbol, Any}
end

function usableenergy(type, prm)
    type == "microgrid.battery" ?
    (c = running(prm[:ocv]);
        charge(prm) .*
        (ocvarea(prm[:ocv], c, prm[:socmax]) - ocvarea(prm[:ocv], c, prm[:socmin]),
            ocvarea(prm[:ocv], c, prm[:soc0]) - ocvarea(prm[:ocv], c, prm[:socmin]))) :
    type == "microgrid.supercapacitor" ?
    0.5 * prm[:C] .* (prm[:Vmax]^2 - prm[:Vmin]^2, prm[:V0]^2 - prm[:Vmin]^2) :
    type == "microgrid.store" ?
    prm[:energy] * KWH .* (prm[:socmax] - prm[:socmin], prm[:soc0] - prm[:socmin]) :
    (NaN, NaN)
end

function managed(info, assignments, id)
    path, name, def, prm = info
    kind = def.traits[:kind]
    role = get(assignments, id, "auto")
    sp = get(def.traits, :speed, :slow)
    speed = role == "auto" ? (sp === :param ? Symbol(prm[:speed]) : sp) : Symbol(role)
    usable, start = kind === :storage ? usableenergy(def.type, prm) : (0.0, 0.0)
    return Managed(path, name, kind, speed, get(prm, :priority, 1), usable, start,
        get(prm, :etad, 1.0), get(prm, :etac, 1.0), get(prm, :Pmax, Inf), prm)
end

mutable struct Supervisor
    devs::Vector{Managed}
    policy::Symbol
    prm::Dict{Symbol, Any}
    events::Vector{EventRecord}
    path::String
    Vref::Float64
    Cbus::Float64
    dt::Float64
    lp::Float64                      # filtered demand
    plan::Vector{Float64}            # planned power per device
    nextplan::Float64
    fallback::Bool
    history::Vector{NTuple{2, Float64}}   # interval averages of (demand, generation) so far
    acc::NTuple{3, Float64}
    tstop::Float64
    solves::Vector{Dict{String, Any}}
    dis::Vector{Float64}
    ch::Vector{Float64}
end
const NAMELESS = EventRecord[]
function Supervisor(prm::Dict{Symbol, Any}, env)
    Supervisor(prm[:managed], Symbol(prm[:policy]), prm, env.events, env.path,
        prm[:Vref] > 0 ? prm[:Vref] : prm[:businfo][:Vnom], prm[:businfo][:C], prm[:Ts],
        NaN, zeros(length(prm[:managed])), -Inf, false,
        NTuple{2, Float64}[], (0.0, 0.0, 0.0), Inf, Dict{String, Any}[],
        zeros(length(prm[:managed])), zeros(length(prm[:managed])))
end

struct Decision
    need::Float64
    slow::Float64
    fast::Float64
    unmet::Float64
    status::Float64
end

# Split `total` over members of a group in proportion to what each can do. The result never exceeds a limit.
function split!(out, total, devs, dis, ch, member)
    cap = 0.0
    for k in eachindex(devs)
        member(k) && (cap += total >= 0 ? dis[k] : ch[k])
    end
    for k in eachindex(devs)
        member(k) && (out[k] = cap > 0 ? total * (total >= 0 ? dis[k] : ch[k]) / cap : 0.0)
    end
end

"""
    decide!(out, sup, meas, t, dt) -> Decision

`meas` is `[v, (p, dis, ch, e) for each device]`. Writes one power per device to `out`: bus power for
storage and grid, shed power for loads, curtailed power for generators. Priorities are fixed:

* deficit — storage, then grid import, then shedding (highest order number first), then unmet;
* surplus — storage, then export, then curtailment in device order, then unmet.

Ties are shared in proportion to capability.
"""
function decide!(out::Vector{Float64}, sup::Supervisor, meas, t::Float64, dt::Float64)
    devs, dis, ch = sup.devs, sup.dis, sup.ch
    n = length(devs)
    fill!(out, 0.0)
    demand = generation = Dslow = Cslow = Dfast = Cfast = Efast = Ecap = 0.0
    @inbounds for k in 1:n
        q, o = devs[k], 4k - 2
        pw, dis[k], ch[k] = meas[o], max(0.0, meas[o + 1]), max(0.0, meas[o + 2])
        if q.kind === :load
            demand -= pw
        elseif q.kind === :generator
            pw >= 0 ? (generation += pw) : (demand -= pw)
        elseif q.kind === :drive || (q.kind === :storage && q.speed === :manual)
            pw >= 0 ? (generation += pw) : (demand -= pw)
        elseif q.kind === :storage && q.speed === :fast
            Dfast += dis[k]
            Cfast += ch[k]
            Efast += meas[o + 3]
            Ecap += isnan(q.usable) ? 0.0 : q.usable
        elseif q.kind === :storage
            Dslow += dis[k]
            Cslow += ch[k]
        end
    end
    need = demand - generation
    v = meas[1]
    # Bring the bus back when no storage has room to regulate it.
    restore = isnan(v) ? 0.0 : 0.5 * sup.Cbus * (sup.Vref^2 - v^2) / max(1.0, 10dt)
    need += restore
    if sup.policy === :rule || Dfast + Cfast == 0 || Dslow + Cslow == 0
        D, C = Dslow + Dfast, Cslow + Cfast
        if sup.policy === :predictive
            planned!(sup, meas, demand, generation, t, dt)
        end
        total = sup.policy === :predictive && !sup.fallback ?
                sum((sup.plan[k] for k in 1:n if storage(devs[k])); init = 0.0) : need
        if sup.policy === :predictive && !sup.fallback
            # Follow the plan; the grid covers the difference, then storage covers what the grid cannot.
            G, X = gridlimits(devs, dis, ch)
            total = clamp(total, need - G, need + X)
        end
        total = clamp(total, -C, D)
        split!(out, total, devs, dis, ch, k -> storage(devs[k]))
        slow, fast = Dfast + Cfast == 0 ? (total, 0.0) : (0.0, total)
        if Dfast + Cfast > 0 && Dslow + Cslow > 0
            slow = sum(out[k] for k in 1:n if storage(devs[k]) && devs[k].speed === :slow)
            fast = total - slow
        end
    else
        if sup.policy === :predictive
            planned!(sup, meas, demand, generation, t, dt)
        end
        if sup.policy === :predictive && !sup.fallback
            target = sum(
                (sup.plan[k]
                for k in 1:n if storage(devs[k]) && devs[k].speed === :slow); init = 0.0)
        else
            Tf = sup.prm[:Tf]
            sup.lp = isnan(sup.lp) ? need :
                     sup.lp + (Tf > 0 ? 1 - exp(-dt / Tf) : 1.0) * (need - sup.lp)
            sup.lp = clamp(sup.lp, -Cslow, Dslow)            # anti-windup
            target = sup.lp + (sup.prm[:target] * Ecap - Efast) / sup.prm[:Trec]
        end
        slow = clamp(target, -Cslow, Dslow)
        fast = clamp(need - slow, -Cfast, Dfast)
        slow = clamp(need - fast, -Cslow, Dslow)             # redistribution
        split!(out, slow, devs, dis, ch, k -> storage(devs[k]) && devs[k].speed === :slow)
        split!(out, fast, devs, dis, ch, k -> storage(devs[k]) && devs[k].speed === :fast)
    end
    rest = need - slow - fast
    tol = 1e-9 * max(1.0, demand, generation)
    status = 0.0
    if rest > tol
        for k in 1:n
            devs[k].kind === :grid || continue
            out[k] = min(rest, dis[k])
            rest -= out[k]
        end
        for k in shedorder(devs)
            rest > tol || break
            out[k] = min(rest, dis[k])
            rest -= out[k]
            out[k] > tol && (status = 1.0)
        end
        rest = max(0.0, rest - pos(restore))      # a bus left slightly low is not unserved demand
        rest > max(tol, 1e-3) && (status = 3.0)
    elseif rest < -tol
        for k in 1:n
            devs[k].kind === :grid || continue
            out[k] = -min(-rest, ch[k])
            rest -= out[k]
        end
        for k in 1:n
            (devs[k].kind === :generator && rest < -tol) || continue
            out[k] = min(-rest, ch[k])
            rest += out[k]
            out[k] > tol && (status = 2.0)
        end
        rest = min(0.0, rest + neg(restore))
        rest < -max(tol, 1e-3) && (status = 3.0)
    end
    abs(rest) <= tol && (rest = 0.0)
    sup.policy === :predictive && sup.fallback && status != 3.0 && (status = 4.0)
    return Decision(need, slow, fast, rest, status)
end
storage(q::Managed) = q.kind === :storage && q.speed !== :manual
function shedorder(devs)
    sort!([k for k in eachindex(devs) if devs[k].kind === :load]; by = k -> (
        -devs[k].priority, k))
end
function gridlimits(devs, dis, ch)
    (sum((dis[k] for k in eachindex(devs) if devs[k].kind === :grid); init = 0.0),
        sum((ch[k] for k in eachindex(devs) if devs[k].kind === :grid); init = 0.0))
end

# One supervisor sample in the dynamic model: set-points, regulator shares and regulator headroom.
function kernelstep!(sup::Supervisor, y, meas, t)
    n = length(sup.devs)
    base = Vector{Float64}(undef, n)
    q = decide!(base, sup, meas, t, sup.dt)
    y[1], y[2], y[3], y[4], y[5] = q.need, q.slow, q.fast, q.unmet, q.status
    dis, ch, devs = sup.dis, sup.ch, sup.devs
    room(k) = min(dis[k] - base[k], ch[k] + base[k])
    # Fast storage regulates while it has room in both directions; otherwise the others join in.
    usefast = sup.policy !== :rule &&
              sum(
                  (max(0.0, room(k))
                  for k in 1:n if storage(devs[k]) && devs[k].speed === :fast); init = 0.0) >
              0.1 * sum(
                  (devs[k].pmax
                  for k in 1:n if storage(devs[k]) && devs[k].speed === :fast); init = 0.0) >
              0
    member(k) = storage(devs[k]) && (!usefast || devs[k].speed === :fast)
    total = sum((dis[k] + ch[k] for k in 1:n if member(k)); init = 0.0)
    if total < 1.0          # no storage: the grid regulates, if there is one
        member = k -> devs[k].kind === :grid
        total = sum((dis[k] + ch[k] for k in 1:n if member(k)); init = 0.0)
    end
    lo, hi = -Inf, Inf
    for k in 1:n
        w = member(k) && total > 0 ? (dis[k] + ch[k]) / total : 0.0
        y[5 + k], y[5 + n + k] = base[k], w
        if w > 1e-9
            hi = min(hi, max(0.0, (dis[k] - base[k]) / w))
            lo = max(lo, min(0.0, -(ch[k] + base[k]) / w))
        end
    end
    y[6 + 2n], y[7 + 2n] = isfinite(lo) ? lo : 0.0, isfinite(hi) ? hi : 0.0
    return nothing
end

# ---------------------------------------------------------------- predictive planning

"The optimisation handed to the solver: powers in W, energies in J, prices per kWh."
Base.@kwdef struct PlanProblem
    dt::Float64
    must::Vector{Float64}             # demand that may not be shed
    shed::Vector{Float64}             # demand that may be shed at `shedprice`
    fixedgen::Vector{Float64}         # generation that cannot be curtailed
    freegen::Vector{Float64}          # generation that can
    e0::Vector{Float64}
    cap::Vector{Float64}
    pdis::Vector{Float64}
    pch::Vector{Float64}
    etad::Vector{Float64}
    etac::Vector{Float64}
    slow::Vector{Bool}
    efinal::Float64                   # required total energy at the end of the plan
    hardfinal::Bool
    finalprice::Float64
    imp::Vector{Float64}
    exp::Vector{Float64}
    price::Vector{Float64}
    feedin::Vector{Float64}
    cycling::Float64
    peak::Float64
    shedprice::Float64
    timelimit::Float64
end
"Solve a plan. Returns a Dict with `status`, first-interval powers `p`, and the whole plan. Provided by the optimiser extension."
function solveplan end
function warmplanner end

function planned!(sup, meas, demand, generation, t, dt)
    prm = sup.prm
    a, b, w = sup.acc
    step = max(prm[:step], dt)
    if t < sup.nextplan - 1e-9 * step
        sup.acc = (a + demand * dt, b + generation * dt, w + dt)
        return nothing
    end
    w > 0 && push!(sup.history, (a / w, b / w))
    sup.acc = (demand * dt, generation * dt, dt)
    sup.nextplan = (sup.nextplan == -Inf ? t : sup.nextplan) + step
    H = prm[:horizon]
    isfinite(sup.tstop) && (H = max(1, min(H, ceil(Int, (sup.tstop - t) / step - 1e-9))))
    devs = sup.devs
    must, shed, fixedgen, freegen = zeros(H), zeros(H), zeros(H), zeros(H)
    for h in 1:H
        t0, t1 = t + (h - 1) * step, t + h * step
        if prm[:forecast] == "perfect"
            for q in devs
                q.kind in (:load, :generator) || continue
                pw = q.prm[:scale] * average(q.prm[:profile], t0, t1)
                if q.kind === :load
                    f = q.prm[:sheddable]
                    must[h] += (1 - f) * pw
                    shed[h] += f * pw
                else
                    must[h] += neg(pw)
                    q.prm[:curtailable] ? (freegen[h] += pos(pw)) : (fixedgen[h] += pos(pw))
                end
            end
            continue
        end
        d, g = demand, generation
        if prm[:forecast] == "periodic"
            np = max(1, round(Int, prm[:period] / step))
            i = length(sup.history) + h - np            # same phase, one period earlier
            while i > length(sup.history)
                i -= np
            end
            i >= 1 && ((d, g) = sup.history[i])
        end
        fs = sum((q.prm[:sheddable] for q in devs if q.kind === :load); init = 0.0) /
             max(1, count(q -> q.kind === :load, devs))
        must[h], shed[h] = (1 - fs) * d, fs * d
        all(q -> q.kind !== :generator || q.prm[:curtailable], devs) ? (freegen[h] = g) :
        (fixedgen[h] = g)
    end
    ks = [k for k in eachindex(devs) if storage(devs[k])]
    gs = [k for k in eachindex(devs) if devs[k].kind === :grid]
    val(q, name, h) = average(q.prm[name], t + (h - 1) * step, t + h * step)
    cap(name) = [sum((devs[k].prm[name] * val(devs[k], :available, h) for k in gs); init = 0.0)
                 for h in 1:H]
    price(name) = [isempty(gs) ? 0.0 : val(devs[gs[1]], name, h) for h in 1:H]
    e0 = [clamp(meas[4k + 1], 0.0, usable(devs[k], meas[4k + 1])) for k in ks]
    start = sum((isnan(devs[k].start) ? e0[j] : devs[k].start for (j, k) in enumerate(ks)); init = 0.0)
    pb = PlanProblem(; dt = step, must, shed, fixedgen, freegen, e0,
        cap = [usable(devs[k], meas[4k + 1]) for k in ks],
        pdis = [devs[k].pmax for k in ks], pch = [devs[k].pmax for k in ks],
        etad = [devs[k].etad for k in ks], etac = [devs[k].etac for k in ks],
        slow = [devs[k].speed === :slow for k in ks],
        efinal = min(prm[:terminal] * start, sum(
            usable(devs[k], meas[4k + 1])
            for k in ks; init = 0.0)),
        hardfinal = false, finalprice = prm[:terminalprice], imp = cap(:importmax), exp = cap(:exportmax),
        price = price(:price), feedin = price(:feedin), cycling = prm[:cycling],
        peak = prm[:peak], shedprice = prm[:shedprice], timelimit = prm[:timelimit])
    r = try
        solveplan(pb)
    catch e
        e isa InterruptException && rethrow()
        Dict{String, Any}("status" => "error: " * first(sprint(showerror, e), 200),
            "ok" => false, "seconds" => 0.0)
    end
    push!(sup.solves,
        merge(Dict{String, Any}("t" => t),
            Dict{String, Any}(k => r[k]
            for k in ("status", "seconds", "ok", "objective", "exclusive") if haskey(r, k))))
    sup.fallback = !r["ok"]
    if sup.fallback
        push!(sup.events,
            EventRecord(t,
                "fallback",
                sup.path,
                "no usable plan ($(r["status"])); the $(any(q -> storage(q) && q.speed === :fast, devs) ? "hybrid" : "rule-based") policy decides until the next plan"))
    else
        for (j, k) in enumerate(ks)
            sup.plan[k] = r["p"][j]
        end
    end
    return nothing
end
usable(q::Managed, e) = isnan(q.usable) ? max(e, 0.0) : q.usable
