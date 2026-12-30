# Energy dispatch: the same diagram read as an interval energy balance. Bus voltage, currents and
# converter dynamics are discarded and listed in the result; blocks without a dispatch meaning are errors.

interval(ex) = Float64(get(ex, "dispatchInterval", 60.0))
const DISCARDS = Dict("microgrid.bus" => "bus voltage and capacitor energy",
    "microgrid.battery" => "current, series resistance and polarisation losses, response time",
    "microgrid.supercapacitor" => "current, series resistance and leakage losses, response time",
    "microgrid.store" => "response time and taper", "microgrid.grid" => "response time", "microgrid.ems" => "bus regulator")

function dispatch(m::Model; experiment = m.experiment, cancel = Threads.Atomic{Bool}(false), progress = nothing)
    wall0 = time_ns()
    ex = experiment
    flat = flatten(m)
    diags = flat.diags
    haserrors(diags) && throw(ModelError(diags))
    ems = filter(i -> i.def.role === :ems, flat.insts)
    length(ems) == 1 || fail("dispatch-ems",
        isempty(ems) ?
        "The energy-dispatch level needs an Energy Management block to share out power." :
        "The energy-dispatch level handles one Energy Management block per model.";
        hint = "Connect one Energy Management block to the bus, or run at the dynamic level.")
    e = ems[1]
    devs = e.prm[:managed]::Vector{Managed}
    insts = [flat.byid[q.path] for q in devs]
    for i in insts
        unsupported = i.def.type in ("microgrid.drive", "microgrid.converter") ||
                      !startswith(i.def.type, "microgrid.") ||
                      get(i.prm, :source, "profile") == "signal" ||
                      get(i.prm, :behaviour, "power") == "resistance"
        unsupported && fail("no-reduction",
            "$(i.name) has no energy-dispatch equivalent.";
            block = i.path,
            hint = "Use a packaged Battery, Supercapacitor or Energy Store, and loads or generators driven by a power profile, or run at the dynamic level.")
    end
    any(q -> q.speed === :manual, devs) && fail("no-reduction",
        "Storage set to manual follows a signal, which the energy-dispatch level does not simulate.";
        block = e.path)
    t0, t1, dt = Float64(get(ex, "tStart", 0.0)), Float64(get(ex, "tStop", 86400.0)),
    interval(ex)
    dt > 0 && t1 > t0 ||
        fail("bad-setting", "The interval and the duration must be positive.")
    N = round(Int, (t1 - t0) / dt)
    abs(N * dt - (t1 - t0)) < 1e-6 * dt && N >= 1 ||
        fail("bad-setting", "The run length is not a whole number of dispatch intervals of $dt s.")
    N <= 5_000_000 || fail("bad-setting", "That is more than 5 million intervals.")
    prm = e.prm
    if prm[:policy] == "predictive"
        ratio = prm[:step] / dt
        abs(ratio - 1) < 1e-9 || fail("bad-setting",
            "At the energy-dispatch level the planning interval ($(prm[:step]) s) must equal the dispatch interval ($dt s).";
            block = e.path)
    end
    events, warnings = EventRecord[], String[]
    sup = Supervisor(prm, KernelEnv(0, e.path, events))
    sup.tstop = t1
    n = length(devs)

    signals, cols = SignalInfo[], Dict{String, Int}()
    addsig(i, port, label, unit) = (
        push!(signals, SignalInfo(
            "$(i.path).$port", "$(i.name) · $label", i.path, port, unit, 0, false, true));
        cols["$(i.path).$port"] = length(signals))
    for (q, i) in zip(devs, insts)
        addsig(i, "p", "bus power", "W")
        q.kind === :storage && (addsig(i, "e", "stored energy", "J");
            addsig(i,
                "soc",
                i.def.type == "microgrid.supercapacitor" ? "usable level" :
                "state of charge",
                "1");
            addsig(i, "loss", "losses", "W"))
        q.kind === :load && (addsig(i, "demand", "demand", "W");
            addsig(i, "unserved", "unserved power", "W"))
        q.kind === :generator && (addsig(i, "available", "available power", "W");
            addsig(i, "curtailed", "curtailed power", "W"))
    end
    for (pt, l, un) in (("need", "power needed", "W"), ("unmet", "unmet power", "W"),
        ("status", "status", ""), ("cost", "cost so far", ""))
        addsig(e, pt, l, un)
    end
    ns = length(signals)
    data = zeros(ns, N + 1)
    energy = [q.kind === :storage ? q.start : 0.0 for q in devs]
    e0 = copy(energy)
    sums = zeros(n, 5)                   # p⁺, p⁻, loss, unserved, curtailed
    meas = zeros(1 + 4n)
    meas[1] = NaN
    out = zeros(n)
    cost, excess = 0.0, 0.0
    status, message = :success, ""
    limited = Dict{String, Float64}()
    i_type = [i.def.type for i in insts]
    kend = N
    last = time()
    for k in 1:N
        a, b = t0 + (k - 1) * dt, t0 + k * dt
        fill!(view(meas, 2:(1 + 4n)), 0.0)
        for (j, q) in enumerate(devs)
            o = 4j - 2
            if q.kind === :load
                dem = q.prm[:scale] * average(q.prm[:profile], a, b)
                dem >= 0 || fail("negative-load",
                    "$(q.name) has negative demand between $a and $b s.";
                    block = q.path,
                    hint = "Use a Signed Generator for power that flows both ways.")
                meas[o], meas[o + 1] = -dem, q.prm[:sheddable] * dem
            elseif q.kind === :generator
                av = q.prm[:scale] * average(q.prm[:profile], a, b)
                meas[o], meas[o + 2] = av, q.prm[:curtailable] ? pos(av) : 0.0
            elseif q.kind === :grid
                on = average(q.prm[:available], a, b)
                meas[o + 1], meas[o + 2] = on * q.prm[:importmax], on * q.prm[:exportmax]
            else
                meas[o + 1] = min(q.pmax, energy[j] * q.etad / dt)
                meas[o + 2] = min(q.pmax, (q.usable - energy[j]) / (q.etac * dt))
                meas[o + 3] = energy[j]
            end
        end
        dcs = decide!(out, sup, meas, a, dt)
        # Demand nothing can supply is not served, whatever the shedding rules say; it is reported as such.
        short, over = pos(dcs.unmet), neg(dcs.unmet)
        demandall = sum(
            (-meas[4j - 2] - out[j] for (j, q) in enumerate(devs) if q.kind === :load);
            init = 0.0) + sum(
            (neg(meas[4j - 2])
            for (j, q) in enumerate(devs) if q.kind === :generator); init = 0.0)
        for (j, q) in enumerate(devs)
            o = 4j - 2
            pw = 0.0
            if q.kind === :load
                dem = -meas[o]
                un = out[j] + (demandall > 0 ? short * (dem - out[j]) / demandall : 0.0)
                pw = -(dem - un)
                sums[j, 4] += un * dt
                data[cols["$(q.path).demand"], k],
                data[cols["$(q.path).unserved"], k] = dem, un
            elseif q.kind === :generator
                av = meas[o]
                un = av < 0 && demandall > 0 ? short * neg(av) / demandall : 0.0
                pw = av >= 0 ? av - out[j] : av + un
                sums[j, 4] += un * dt
                sums[j, 5] += (av >= 0 ? out[j] : 0.0) * dt
                data[cols["$(q.path).available"], k],
                data[cols["$(q.path).curtailed"], k] = av, av >= 0 ? out[j] : 0.0
            elseif q.kind === :grid
                pw = out[j]
                cost += (pos(pw) * average(q.prm[:price], a, b) -
                         neg(pw) * average(q.prm[:feedin], a, b)) * dt / KWH
            else
                pw = out[j]
                loss = todevice(pw, q.etad, q.etac)
                data[cols["$(q.path).e"], k], data[cols["$(q.path).soc"], k],
                data[cols["$(q.path).loss"], k] = energy[j],
                stateofcharge(i_type[j], q, energy[j]), loss - pw
                energy[j] = clamp(energy[j] - loss * dt, 0.0, q.usable)
                sums[j, 3] += (loss - pw) * dt
            end
            sums[j, 1] += pos(pw) * dt
            sums[j, 2] += neg(pw) * dt
            data[cols["$(q.path).p"], k] = pw
        end
        excess += over * dt
        data[cols["$(e.path).need"], k], data[cols["$(e.path).unmet"], k],
        data[cols["$(e.path).status"], k], data[cols["$(e.path).cost"], k] = dcs.need,
        dcs.unmet, dcs.status, cost
        shedtotal = sum((out[j] for (j, q) in enumerate(devs) if q.kind === :load); init = 0.0)
        if short + shedtotal > 1e-6
            binding = bindings(devs, meas, out)
            limited[binding] = get(limited, binding, 0.0) + (short + shedtotal) * dt
            length(events) < 10_000 && push!(events,
                EventRecord(a,
                    "shortfall",
                    e.path,
                    "$(round(short + shedtotal; sigdigits=6)) W of demand not served; $binding"))
        end
        if over > 1e-6
            status, message, kend = :infeasible,
            "Between $a and $b s, $(round(over; sigdigits=6)) W of generation can be neither stored, exported nor curtailed.",
            k
            break
        end
        if cancel[]
            status, message, kend = :cancelled, "Cancelled at t = $b s.", k
            break
        end
        if progress !== nothing && time() - last > 0.1
            last = time()
            progress(k / N, Float64[], Float64[], ns)
        end
    end
    # last column repeats the final interval, with the final energies
    data[:, kend + 1] = data[:, kend]
    for (j, q) in enumerate(devs)
        q.kind === :storage || continue
        data[cols["$(q.path).e"], kend + 1],
        data[cols["$(q.path).soc"], kend + 1] = energy[j],
        stateofcharge(i_type[j], q, energy[j])
    end
    rows, stores = Dict{String, Any}[], Dict{String, Any}[]
    row(q, name, role, v) = push!(rows,
        Dict{String, Any}("block" => q.path, "name" => name, "role" => role, "energy" => v))
    for (j, q) in enumerate(devs)
        if q.kind === :load
            row(q, "served", "served", sums[j, 2])
            row(q, "unserved", "unserved", sums[j, 4])
        elseif q.kind === :generator
            row(q, "generation", "input", sums[j, 1])
            row(q, "motoring", "served", sums[j, 2])
            row(q, "curtailed", "curtailed", sums[j, 5])
            row(q, "motoring not served", "unserved", sums[j, 4])
        elseif q.kind === :grid
            row(q, "import", "input", sums[j, 1])
            row(q, "export", "export", sums[j, 2])
        else
            row(q, "conversion loss", "loss", sums[j, 3])
            row(q, "bus throughput", "info", sums[j, 1] + sums[j, 2])
            push!(stores,
                Dict{String, Any}(
                    "block" => q.path, "name" => "stored", "initial" => e0[j],
                    "final" => energy[j], "change" => energy[j] - e0[j]))
        end
    end
    for (why, en) in limited
        push!(warnings, "$(round(en / KWH; sigdigits=6)) kWh of demand was not served: $why.")
    end
    discarded = ["$(i.name): $(DISCARDS[i.def.type])"
                 for i in flat.insts if haskey(DISCARDS, i.def.type)]
    append!(discarded,
        ["$(i.name): not part of the energy balance, so not simulated"
         for i in flat.insts
         if !(i.def.role in (:bus, :device, :ems, :regulator)) &&
            i.def.type != "control.scope"])
    idx = aliases!(Dict(s.name => k for (k, s) in enumerate(signals)), flat)
    scopes = Dict{String, Any}(i.path => [nm for q in i.ins
                                for r in (get(flat.driver, (i.path, q.name), nothing),)
                                if r !== nothing
                                for nm in ("$(r[1]).$(r[2])",) if haskey(idx, nm)]
    for i in flat.insts if i.def.type == "control.scope")
    meta = Dict{String, Any}(
        "modelId" => m.id, "modelDigest" => mathdigest(m), "level" => "dispatch",
        "solver" => "energy balance", "dt" => dt, "tStart" => t0,
        "tStop" => t1, "tEnd" => t0 + kend * dt, "steps" => kend,
        "events" => length(events), "ticks" => Int[], "clocks" => [],
        "discarded" => discarded, "scopes" => scopes, "seed" => 0, "cost" => cost,
        "solves" => solvesummary(sup), "devices" => devicemeta(flat.insts),
        "structuralCacheHit" => true, "compileSeconds" => 0.0, "outputInterval" => dt,
        "profiles" => Dict{String, Any}(i.path * "." * String(k) =>
                              Dict("source" => v.source, "digest" => v.digest)
        for i in insts for (k, v) in i.prm if v isa Profile), "versions" => versions(), "runSeconds" =>
            (time_ns() - wall0) / 1e9)
    return RunResult(status, message, [t0 + (k - 1) * dt for k in 1:(kend + 1)],
        vec(data[:, 1:(kend + 1)]), signals, idx, Vector{Float64}[], Vector{Float64}[],
        Vector{Int}[], events, closeledger(rows, stores), warnings, energy, meta)
end

"The state of charge that belongs to a usable energy, as the dynamic level reports it. A supercapacitor has none; its usable level is given."
function stateofcharge(type, q::Managed, e)
    q.usable > 0 || return 0.0
    r = clamp(e / q.usable, 0.0, 1.0)
    type == "microgrid.supercapacitor" && return r
    lo, hi = q.prm[:socmin], q.prm[:socmax]
    type == "microgrid.battery" || return lo + r * (hi - lo)
    v = q.prm[:ocv]
    c = running(v)
    want = ocvarea(v, c, lo) + e / charge(q.prm)          # energy grows with the area under the open-circuit voltage
    for _ in 1:60
        z = (lo + hi) / 2
        ocvarea(v, c, z) < want ? (lo = z) : (hi = z)
    end
    return (lo + hi) / 2
end

# Name the limits that left demand unserved in this interval.
function bindings(devs, meas, out)
    why = String[]
    for (j, q) in enumerate(devs)
        o = 4j - 2
        if q.kind === :grid
            push!(why,
                meas[o + 1] == 0 ? "$(q.name) is islanded" :
                "$(q.name) is at its import limit of $(round(meas[o+1]; sigdigits=5)) W")
        elseif q.kind === :storage
            push!(why,
                meas[o + 1] < q.pmax * (1 - 1e-9) ? "$(q.name) is empty" :
                "$(q.name) is at its power rating")
        end
    end
    return isempty(why) ? "no storage or grid is connected" : join(why, " and ")
end

function solvesummary(sup)
    isempty(sup.solves) ? nothing :
    Dict{String, Any}(
        "count" => length(sup.solves), "failed" => count(q -> !q["ok"], sup.solves),
        "maxSeconds" => maximum(q["seconds"] for q in sup.solves),
        "totalSeconds" => sum(q["seconds"] for q in sup.solves), "statuses" =>
            sort!(unique(string(q["status"]) for q in sup.solves)),
        "forecast" => sup.prm[:forecast], "first" => first(sup.solves, 20))
end

# What a report needs to know about the devices in a run.
function devicemeta(insts)
    [Dict{String, Any}("path" => i.path, "name" => i.name, "type" => i.def.type,
         "Vnom" => get(i.prm, :Vnom, nothing), "low" => get(i.prm, :low, nothing),
         "high" => get(i.prm, :high, nothing), "policy" => get(i.prm, :policy, nothing),
         "forecast" => get(i.prm, :policy, "") == "predictive" ? i.prm[:forecast] : nothing)
     for i in insts if startswith(i.def.type, "microgrid.") && i.def.role !== :regulator]
end

# ---------------------------------------------------------------- comparison report

"""
    microgridreport(result)

Figures for comparing policies. Energies and RMS values come from quantities integrated by the solver;
peaks and extremes come from recorded samples and are labelled so.
"""
function microgridreport(r::RunResult)
    rows, values, notes = Dict{String, Any}[], Dict{String, Any}(), String[]
    add(key, label, unit, v) = (
        push!(rows, Dict{String, Any}("key" => key, "label" => label, "unit" => unit));
        values[key] = v isa Real && isfinite(v) ? Float64(v) : nothing)
    devs = get(r.meta, "devices", [])
    isempty(devs) &&
        return Dict{String, Any}("rows" => rows, "values" => values, "notes" => notes)
    T = r.meta["tEnd"] - r.meta["tStart"]
    flow(path, name) = sum(
        (q["energy"] for q in r.ledger["flows"] if q["block"] == path && q["name"] == name);
        init = 0.0)
    dynamic = get(r.meta, "level", "dynamic") != "dispatch"
    for q in devs
        pth, ty, nm = q["path"], q["type"], q["name"]
        if ty == "microgrid.bus" && dynamic
            v = r["$pth.v"]
            add("$pth.vmin", "$nm lowest voltage", "V", minimum(v))
            add("$pth.vmax", "$nm highest voltage", "V", maximum(v))
            add("$pth.out", "$nm time outside $(q["low"])–$(q["high"]) pu", "s", flow(pth, "time outside band"))
        elseif ty in ("microgrid.battery", "microgrid.supercapacitor") && dynamic
            add("$pth.ipk", "$nm peak current", "A", maximum(abs, r["$pth.i"]))
            add("$pth.irms", "$nm RMS current", "A", sqrt(max(0.0, flow(pth, "current squared") /
                                                                   T)))
        end
        if ty in ("microgrid.battery", "microgrid.supercapacitor", "microgrid.store")
            add("$pth.thr", "$nm bus throughput", "kWh", flow(pth, "bus throughput") / KWH)
            st = only(s
            for s in r.ledger["stores"] if s["block"] == pth && s["name"] == "stored")
            add("$pth.dE", "$nm change in stored energy", "kWh", st["change"] / KWH)
        end
    end
    L = r.ledger
    add("stored", "Total change in stored energy", "kWh", L["storedChange"] / KWH)
    add("loss", "Losses", "kWh", L["loss"] / KWH)
    add("unserved", "Demand not served", "kWh", L["unserved"] / KWH)
    add("curtailed", "Generation curtailed", "kWh", L["curtailed"] / KWH)
    haskey(r.meta, "cost") && add("cost", "Energy cost", "", r.meta["cost"])
    dynamic && push!(notes,
        "Peaks and voltage extremes are read from samples every $(round(r.meta["outputInterval"]; sigdigits=3)) s and at events; energies and RMS values are integrated by the solver.")
    any(q -> q["forecast"] == "perfect", devs) && push!(notes,
        "The predictive policy was given the future profile exactly. Treat it as an offline bound, not as a controller that could be built.")
    abs(L["storedChange"]) > 1e-9 && push!(notes,
        "Runs that end with different stored energy are not directly comparable: energy drawn from storage hides demand that still has to be met.")
    s = get(r.meta, "solves", nothing)
    s === nothing || push!(notes,
        "Optimiser: $(s["count"]) plans, $(s["failed"]) without a usable result, longest solve $(round(1e3 * s["maxSeconds"]; sigdigits=3)) ms.")
    return Dict{String, Any}("rows" => rows, "values" => values, "notes" => notes)
end
