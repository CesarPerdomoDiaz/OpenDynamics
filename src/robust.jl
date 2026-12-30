# Questions asked on top of verdicts: would these checks notice a mistake, what moves a failing value, how do
# results change over a range, and which settings meet every check best.

# ---------------------------------------------------------------- would the checks notice?

"Typical modelling mistakes, applied one at a time. Each is a description and a changed model."
function mutants(m::Model)
    out = Tuple{String, String, Model}[]
    add(path, text, set...) =
        try
            push!(out, (path, text,
                withparams(m, Dict{String, Any}(path * "." * k => v for (k, v) in set))))
        catch
        end
    for (prefix, g) in levels(m)
        for id in sort!(collect(keys(g.blocks)))
            b = g.blocks[id]
            path = joinpathid(prefix, id)
            dd = blockdef(b.type)
            dd === nothing && continue
            prm = resolveparams(dd, b, path, m.basedir, Diagnostic[])
            has(k) = haskey(prm, k)
            if b.type == "control.sum"
                s = prm[:signs]
                for i in eachindex(s)
                    add(path,
                        "sign of input $i of $(b.name) reversed",
                        "signs" =>
                            string(s[1:(i - 1)], s[i] == '+' ? '-' : '+', s[(i + 1):end]))
                end
            elseif b.type == "control.gain"
                add(path, "sign of $(b.name) reversed", "K" => -prm[:K])
                add(path, "$(b.name) ten times too large", "K" => 10prm[:K])
                add(path, "$(b.name) ten times too small", "K" => prm[:K] / 10)
            elseif b.type == "control.saturation"
                add(path, "limits of $(b.name) left out", "lower" => -1e12, "upper" => 1e12)
            elseif b.type in ("control.pid", "control.discrete_pid")
                prm[:upper] < 1e5 &&
                    add(path, "output limits of $(b.name) left out", "lower" => -1e12, "upper" =>
                        1e12)
                prm[:upper] < 1e5 && prm[:antiwindup] != "none" &&
                    add(path, "anti-windup of $(b.name) switched off", "antiwindup" => "none")
                prm[:Ki] != 0 &&
                    add(path, "integral action of $(b.name) left out", "Ki" => 0.0)
                add(path, "sign of $(b.name) reversed", "Kp" => -prm[:Kp],
                    "Ki" => -prm[:Ki], "Kd" => -prm[:Kd])
                add(path, "gains of $(b.name) ten times too large",
                    "Kp" => 10prm[:Kp], "Ki" => 10prm[:Ki], "Kd" => 10prm[:Kd])
            elseif b.type == "control.step"
                prm[:initial] != prm[:final] &&
                    add(path, "the step of $(b.name) never happens", "final" =>
                        prm[:initial])
            elseif b.type in ("control.state_feedback", "control.matrix_gain")
                add(path, "sign of $(b.name) reversed", "K" => -prm[:K])
            elseif islibrary(dd)
                if has(:lower) && has(:upper) && prm[:upper] < 1e5 &&
                   get(prm, :limit, "") != "none" &&
                   get(prm, :limited, true)
                    add(path, "limits of $(b.name) left out", "lower" => -1e12, "upper" =>
                        1e12)
                end
                if has(:gain) && prm[:gain] != 0
                    add(path, "$(b.name) with ten times the gain", "gain" => 10prm[:gain])
                    add(path, "$(b.name) with a tenth of the gain", "gain" =>
                        prm[:gain] / 10)
                end
                has(:sampling_frequency) &&
                    add(path, "$(b.name) sampled five times slower",
                        "sampling_frequency" =>
                            prm[:sampling_frequency] / 5)
            end
            has(:Ts) && add(path, "$(b.name) sampled five times slower", "Ts" => 5prm[:Ts])
            has(:etad) && has(:etac) && min(prm[:etad], prm[:etac]) < 1 &&
                add(path, "converter losses of $(b.name) left out", "etad" => 1.0, "etac" =>
                    1.0)
            dd.role === :device && has(:scale) &&
                add(path, "$(b.name) left out", "scale" => 0.0)
            # a slip between W and kW, ms and s and so on, in anything the author typed
            for q in dd.params
                q.kind === :real && !isempty(q.unit) && !(q.unit in ("1", "1/s")) &&
                haskey(b.params, String(q.name)) && prm[q.name] != 0 || continue
                for (f, w) in ((1e3, "1000 times too large"), (
                    1e-3, "1000 times too small"))
                    f < 1 &&
                        (q.name in (:Ts, :Tf, :tau) || islibrary(dd) && q.unit == "s") &&
                        continue        # only makes the run longer, hardly changes it
                    f > 1 && islibrary(dd) && q.unit == "Hz" && continue        # so do a thousand times as many pulses
                    v = prm[q.name] * f
                    q.min <= v <= q.max &&
                        add(path, "$(b.name): $(plainlabel(q.label)) $w (a unit slip)", String(q.name) =>
                            v)
                end
            end
        end
        for w in sort!(collect(values(g.wires)); by = w -> w.id)
            to = get(g.blocks, w.to[1], nothing)
            to === nothing && continue
            dd = blockdef(to.type)
            dd === nothing && continue
            k = findfirst(q -> String(q.name) == w.to[2],
                dd.ports(resolveparams(dd, to, "", m.basedir, Diagnostic[]))[1])
            k === nothing && continue
            q = dd.ports(resolveparams(dd, to, "", m.basedir, Diagnostic[]))[1][k]
            q.kind === :signal && q.optional || continue
            path = joinpathid(prefix, w.to[1])
            m2 = withparams(m, Dict{String, Any}())
            m2 = Model(m.id, m.name, m.description, deepcopy(m.graph),
                m.layout, m.experiment, m.extra, m.basedir)
            delete!(graphat(m2, prefix).wires, w.id)
            push!(out, (path, "$(q.label) of $(to.name) left unconnected", m2))
        end
    end
    return out
end

"""
    strength(model, experiment)

Apply typical mistakes to the model one at a time and see whether the checks notice. Mistakes that change no
signal are set aside. For each one missed, the report names the signal that changed most, which is where a
check is needed. A high score is no proof that the checks are complete; a low one proves that they are not.
"""
function strength(
        m::Model, e; most = 200, cancel = Threads.Atomic{Bool}(false), progress = nothing)
    e = parseexperiment(e)
    plain = merge(e,
        Dict{String, Any}(
            "protected" => Dict{String, Any}(), "tunable" => Dict{String, Any}(),
            "vary" => Dict{String, Any}(), "samples" => 0))
    base = verify(m, plain; refine = :near)
    base["status"] == "passed" || return Dict{String, Any}("status" => "invalid",
        "message" => "Strength is measured on a model that passes its checks. This one does not: $(base["summary"])",
        "caught" => 0,
        "missed" => Any[],
        "score" => nothing)
    list = first(mutants(m), most)
    s0 = plain["scenarios"]
    run(mm, s) =
        try
            ex = merge(m.experiment, e["run"], s["run"])
            simulate(withparams(mm, s["set"]); (Symbol(k) => v for (k, v) in ex)...)
        catch err
            err isa Union{ModelError, ArgumentError} || rethrow()
            nothing
        end
    refs = [run(m, s) for s in s0]
    slots = Vector{Any}(nothing, length(list))
    done = Threads.Atomic{Int}(0)
    overthreads(length(list)) do i
        cancel[] && return
        path, text, mm = list[i]
        v = Base.invokelatest(verify, mm, plain; refine = :none)
        by = [c["id"] for c in v["checks"] if c["status"] != "passed"]
        changed = isempty(by) ?
                  Base.invokelatest(biggestchange, refs, [run(mm, s) for s in s0]) : nothing
        slots[i] = Dict{String, Any}("block" => path, "mistake" => text, "by" => by,
            "caught" => !isempty(by) || !isempty(v["problems"]), "changed" => changed)
        n = Threads.atomic_add!(done, 1) + 1
        progress === nothing || progress(n / length(list))
    end
    rows = filter(!isnothing, slots)
    silent = [r for r in rows if !r["caught"] && r["changed"] === nothing]
    missed = [r for r in rows if !r["caught"] && r["changed"] !== nothing]
    caught = [r for r in rows if r["caught"]]
    sort!(missed; by = r -> -r["changed"]["relative"])
    judged = length(caught) + length(missed)
    idle = [c["id"] for c in e["checks"] if !any(r -> c["id"] in r["by"], caught)]
    return Dict{String, Any}("status" => cancel[] ? "cancelled" : "completed",
        "tried" => length(rows), "caught" => length(caught),
        "missed" => missed, "noEffect" => [r["mistake"] for r in silent],
        "caughtList" =>
            [Dict{String, Any}("mistake" => r["mistake"], "by" => r["by"]) for r in caught], "score" =>
            judged == 0 ? nothing : length(caught) / judged, "idleChecks" => idle,
        "message" =>
            judged == 0 ? "No typical mistake applies to this model." :
            "The checks notice $(length(caught)) of $judged typical mistakes that change the result." *
            (isempty(missed) ? "" :
             " Not noticed, for example: $(missed[1]["mistake"]); it changes $(missed[1]["changed"]["signal"]) most."),
        "model" => mathdigest(m), "experiment" => experimentdigest(e))
end

"The signal that differs most between two sets of runs, relative to its own size. Nothing when none does."
function biggestchange(refs, runs)
    best = nothing
    for (a, b) in zip(refs, runs)
        a === nothing && continue
        b === nothing &&
            return Dict{String, Any}("signal" => "", "relative" => Inf, "at" => nothing,
                "from" => nothing, "to" => nothing)
        n = min(length(a.t), length(b.t))
        for q in a.signals
            haskey(b, q.name) || continue
            x, y = a[q.name], b[q.name]
            size_ = max(maximum(abs, x), 1e-9)
            # runs whose events fall at other times have other time points: compare on a common grid
            ts = range(a.t[1], min(a.t[end], b.t[end]); length = 400)
            d, k = findmax(abs(sampleat(a.t, x, t) - sampleat(b.t, y, t)) for t in ts)
            rel = d / size_
            rel > 1e-4 && (best === nothing || rel > best["relative"]) &&
                (best = Dict{String, Any}(
                    "signal" => q.name, "relative" => rel, "at" => ts[k],
                    "from" => sampleat(a.t, x, ts[k]), "to" => sampleat(b.t, y, ts[k])))
        end
    end
    return best
end
function sampleat(t, v, x)
    j = searchsortedlast(t, x)
    j < 1 && return v[1]
    j >= length(t) && return v[end]
    return t[j + 1] == t[j] ? v[j + 1] :
           v[j] + (v[j + 1] - v[j]) * (x - t[j]) / (t[j + 1] - t[j])
end

# ---------------------------------------------------------------- what moves a value?

"""
    explaincheck(model, experiment, id)

How far a measured value moves when each adjustable parameter changes by five percent, in the scenario that
comes closest to breaking the check. Parameters come from `tunable`, or from all scalar numbers in the model.
"""
function explaincheck(m::Model, e, id::AbstractString; most = 12)
    e = parseexperiment(e)
    j = findfirst(c -> c["id"] == id, e["checks"])
    j === nothing && fail("unknown-check", "There is no check \"$id\".";
        hint = didyoumean(id, [c["id"] for c in e["checks"]]))
    c = e["checks"][j]
    r = verify(m,
        merge(e,
            Dict{String, Any}("checks" => [c], "protected" => Dict{String, Any}(),
                "tunable" => Dict{String, Any}())))
    row = r["checks"][1]
    row["measured"] === nothing &&
        return Dict{String, Any}("check" => row, "influences" => Any[], "message" =>
            row["message"])
    s = only(filter(q -> q["id"] == row["scenario"], expandscenarios(m, e)))
    names = isempty(e["tunable"]) ? scalarparams(m) : sort!(collect(keys(e["tunable"])))
    one = merge(e, Dict{String, Any}("checks" => [c], "scenarios" => [s]))
    rows = Vector{Any}(nothing, length(names))
    prepare(m)
    overthreads(length(names)) do i
        k = names[i]
        v = try
            haskey(s["set"], k) ? Float64(s["set"][k]) : paramat(m, k)
        catch
            return
        end
        h = v == 0 ? 1e-3 : 0.05v
        val(x) = Base.invokelatest(judge,
            m,
            one,
            merge(s, Dict{String, Any}("set" =>
                merge(s["set"], Dict{String, Any}(k => x)))),
            :none)["checks"][1]
        up, dn = val(v + h), val(v - h)
        a, b = up["measured"], dn["measured"]
        (a === nothing || b === nothing) && return
        d = (up["margin"] - dn["margin"]) / 2
        rows[i] = Dict{String, Any}("parameter" => k,
            "value" => v,
            "step" => h,
            "change" => (a - b) / 2,
            "marginChange" => d,
            "helps" =>
                abs(d) < 1e-9 * max(1, abs(row["margin"])) ? "neither" :
                d > 0 ? "increase" : "decrease")
    end
    found = sort!(Any[q for q in rows if q !== nothing && q["helps"] != "neither"];
        by = q -> -abs(q["marginChange"]))
    return Dict{String, Any}("check" => row,
        "influences" => first(found, most),
        "message" =>
            isempty(found) ? "None of these parameters changes the value." :
            "$(row["message"]) $(capital(found[1]["helps"])) $(found[1]["parameter"]) first: 5 % moves the margin by $(short(abs(found[1]["marginChange"]))).")
end
"Numbers a designer could change: every scalar outside the sources. In a large model, only those the author set and those of controllers and plants."
function scalarparams(m::Model)
    all_, main_ = String[], String[]
    for (prefix, g) in levels(m), (id, b) in g.blocks

        dd = blockdef(b.type)
        (dd === nothing || dd.category == "Sources") && continue
        for q in dd.params
            (q.kind === :real || (q.kind === :vector && q.name === :K)) && !q.structural ||
                continue
            key = string(joinpathid(prefix, id), ".", q.name)
            push!(all_, key)
            (haskey(b.params, String(q.name)) ||
             dd.category in ("Plants", "Controllers")) && push!(main_, key)
        end
    end
    return sort!(length(all_) <= 80 ? all_ : main_)
end

# ---------------------------------------------------------------- sweeps

"A scenario or variation that sets a parameter wins over a search in the same parameter, which would then change nothing, or only half of the runs."
function needfree(e, ks)
    for k in ks
        haskey(e["vary"], k) && fail("bad-experiment",
            "\"$k\" is one of the variations of this experiment, so it cannot be searched as well.";
            hint = "Take it out of \"vary\" for this search.")
        by = [s["id"] for s in e["scenarios"] if haskey(s["set"], k)]
        isempty(by) || fail("bad-experiment",
            "Scenario \"$(by[1])\" sets \"$k\", so a search in it would have no effect there.";
            hint = "Leave it out of the scenarios for this search.")
    end
end

"""
    sweep(model, experiment, over)

Evaluate the checks on a grid. `over` maps parameters to lists of values. Returns one row per combination with
the measured value and status of every check, worst scenario first.
"""
function sweep(m::Model, e, over::AbstractDict;
        cancel = Threads.Atomic{Bool}(false), progress = nothing)
    e = parseexperiment(e)
    ks = sort!(String.(collect(keys(over))))
    isempty(ks) && fail("bad-sweep", "Name at least one parameter to vary.")
    lists = [Float64[tofloat(v) for v in over[k]] for k in ks]
    foreach(k -> paramat(m, k), ks)
    needfree(e, ks)
    n = prod(length, lists)
    0 < n <= 100_000 || fail("bad-sweep", "That sweep has $n runs; the limit is 100000.")
    points = vec([Dict{String, Any}(ks[i] => p[i] for i in eachindex(ks))
                  for p in Iterators.product(lists...)])
    rows = evaluatepoints(m, e, points; refine = :near, cancel, progress)
    return Dict{String, Any}("parameters" => ks,
        "values" => lists,
        "checks" => [Dict{String, Any}("id" => c["id"], "kind" => c["kind"], "title" =>
             get(c, "title", "")) for c in e["checks"]],
        "rows" => rows,
        "count" => n,
        "passing" => count(r -> r !== nothing && r["status"] == "passed", rows), "model" =>
            mathdigest(m), "experiment" => experimentdigest(e))
end
function evaluatepoints(
        m, e, points; refine, cancel = Threads.Atomic{Bool}(false), progress = nothing)
    scen = expandscenarios(m, e)
    prepare(m)
    rows = Vector{Any}(nothing, length(points))
    done = Threads.Atomic{Int}(0)
    overthreads(length(points)) do i
        cancel[] && return
        rows[i] = Base.invokelatest(pointrow, m, e, scen, points[i], refine)
        n = Threads.atomic_add!(done, 1) + 1
        progress === nothing || (n % 10 == 0 && progress(n / length(points)))
    end
    return rows
end
function pointrow(m, e, scen, set, refine)
    rs = [judge(m, e, merge(s, Dict{String, Any}("set" => merge(set, s["set"]))), refine)
          for s in scen]
    cs = [(
              k = argmax(
                  r -> (STATUSORDER[r["checks"][j]["status"]],
                      -something(r["checks"][j]["relativeMargin"], -Inf)),
                  rs);
              k["checks"][j]) for j in eachindex(e["checks"])]
    return Dict{String, Any}("set" => set, "status" => worst([c["status"] for c in cs]),
        "measured" => [c["measured"] for c in cs], "statuses" => [c["status"] for c in cs],
        "relativeMargin" => [c["relativeMargin"] for c in cs])
end

# ---------------------------------------------------------------- the limits of one parameter

"A range as a search sees it, from 0 to 1. Wide positive ranges are searched by factors rather than by steps."
struct Span
    lo::Float64
    hi::Float64
    log::Bool
end
Span(lo, hi) = Span(lo, hi, lo > 0 && hi / lo >= 20)
function inside(s::Span, q)
    (q = clamp(q, 0.0, 1.0);
        q == 0 ? s.lo :
        q == 1 ? s.hi :
        s.log ? exp(log(s.lo) + q * (log(s.hi) - log(s.lo))) : s.lo + q * (s.hi - s.lo))
end
function place(s::Span, v)
    (v = clamp(v, s.lo, s.hi);
        s.log ? (log(v) - log(s.lo)) / (log(s.hi) - log(s.lo)) : (v - s.lo) / (s.hi - s.lo))
end
function paramspec(m::Model, key)
    path, name = splitport(String(key))
    dd = blockdef(blockat(m, path).type)
    return dd.params[findfirst(q -> String(q.name) == name, dd.params)]
end

"""
    findlimits(model, experiment, parameter, (lowest, highest); points=17)

Where in a range of one parameter does every check pass in every scenario? The range is sampled at `points` values, and
every place where the verdict changes between two of them is then narrowed down to a hundred-thousandth of the range, or to
five digits where the range is searched by factors. Each limit returned was
itself judged with refined integration, and passes. What fails just beyond it is reported with it.

A value that cannot be decided counts as not passing. A part of the range narrower than the distance between two samples
can go unseen, which the result says.
"""
function findlimits(m::Model, e, key::AbstractString, range; points::Int = 17,
        cancel = Threads.Atomic{Bool}(false), progress = nothing)
    e = parseexperiment(e)
    isempty(e["checks"]) &&
        fail("no-checks", "Limits need checks: they say what is acceptable.")
    length(range) == 2 && all(v -> v isa Real && isfinite(v), range) &&
    range[1] < range[2] ||
        fail("bad-argument", "Give the range of $key as [lowest, highest].")
    3 <= points <= 1000 || fail("bad-argument", "\"points\" must lie between 3 and 1000.")
    now, spec = paramat(m, key), paramspec(m, key)
    needfree(e, [key])
    whole = spec.kind === :int
    lo, hi = Float64.(range)
    whole && ((lo, hi) = (ceil(lo), floor(hi)))
    lo < hi || fail("bad-argument", "There are no two whole numbers in this range.")
    span = Span(lo, hi)
    snap(x) = whole ? round(x) : x
    grid = sort!(unique!(Float64[[snap(inside(span, q))
                                  for q in Base.range(0, 1; length = points)];
                                 lo <= now <= hi ? now : lo]))
    e1 = merge(e, Dict{String, Any}("protected" => Dict{String, Any}(), "tunable" =>
        Dict{String, Any}()))
    used = Threads.Atomic{Int}(0)
    with(x) = Dict{String, Any}(key => whole ? Int(x) : x)
    ok(r) = r !== nothing && r["status"] == "passed"
    judgeall(xs) = (Threads.atomic_add!(used, length(xs));
        evaluatepoints(m, e1, [with(x) for x in xs]; refine = :near, cancel))
    say(f) = progress === nothing || progress(f)
    rows = judgeall(grid)
    say(0.4)
    good = ok.(rows)
    # from `a`, which passes, towards `b`, which does not: the last value that passes and the first that does not
    function edge(a, b)
        local k
        while !cancel[] && !(whole ? abs(b - a) <= 1 :
                abs(b - a) <=
                max(2e-6 * max(abs(a), abs(b)), span.log ? 0.0 : 1e-5 * (hi - lo)))
            xs = filter!(x -> x != a && x != b, unique!([snap(a + (b - a) * k / 5)
                                                         for k in 1:4]))
            isempty(xs) && break
            k = findfirst(!ok, judgeall(xs))
            k === nothing ? (a = xs[end]) : (b = xs[k]; k > 1 && (a = xs[k - 1]))
        end
        return a, b
    end
    full(x) = verify(withparams(m, with(x)), e1)
    failing(x) = (r = full(x);
        Dict{String, Any}("value" => x,
            "status" => r["status"],
            "checks" => [Dict{String, Any}("id" => c["id"], "status" => c["status"],
                 "message" => c["message"], "scenario" => c["scenario"])
             for c in r["checks"] if c["status"] != "passed"]))
    notes = String[]
    # the limit in at most five digits, rounded to the side that passes, and judged as it is reported
    function settle(a, other, up)
        whole && return a
        local r
        r = up ? floor(a; sigdigits = 5) : ceil(a; sigdigits = 5)
        for x in ((up ? r > other : r < other) ? (r, a) : (a,))
            full(x)["status"] == "passed" && return x
        end
        push!(notes,
            "The limit near $(short(a)) could not be confirmed with tighter tolerances. Keep some distance from it.")
        return a
    end
    parts, k = Dict{String, Any}[], 1
    while k <= length(grid) && !cancel[]
        good[k] || (k += 1; continue)
        j = k
        while j < length(grid) && good[j + 1]
            j += 1
        end
        part = Dict{String, Any}("from" => grid[k], "to" => grid[j], "below" => nothing, "above" =>
            nothing)
        if k > 1
            a, b = edge(grid[k], grid[k - 1])
            part["from"], part["below"] = settle(a, grid[j], false), failing(b)
        end
        if j < length(grid)
            a, b = edge(grid[j], grid[j + 1])
            part["to"], part["above"] = settle(a, part["from"], true), failing(b)
        end
        push!(parts, part)
        say(0.4 + 0.6 * j / length(grid))
        k = j + 1
    end
    U = isempty(spec.unit) || spec.unit == "1" ? "" : " " * spec.unit
    reason(q) = isempty(q["checks"]) ? "nothing fails with tighter tolerances" :
                "$(q["checks"][1]["id"]) $(q["checks"][1]["status"] == "failed" ? "fails" : q["checks"][1]["status"] == "invalid" ? "cannot be judged" : "can no longer be decided"): $(first(split(q["checks"][1]["message"], " The margin of ")))"
    text(q) = "from $(short(q["from"]))$(q["below"] === nothing ? " (the end of the range)" : "") to $(short(q["to"]))$U$(q["above"] === nothing ? " (the end of the range)" : "")"
    all_ = length(parts) == 1 && parts[1]["below"] === nothing &&
           parts[1]["above"] === nothing
    status = cancel[] ? "cancelled" :
             isempty(parts) ? "none-pass" : all_ ? "all-pass" : "found"
    message = if status == "cancelled"
        "Cancelled."
    elseif isempty(parts)
        k = argmax(
            i -> (r = rows[i];
                r === nothing ? -Inf :
                -sum(mg === nothing ? 10.0 :
                     max(0.0, min(10.0, -mg)) + (st == "passed" ? 0.0 : 0.01)
                for (st, mg) in zip(r["statuses"], r["relativeMargin"]))),
            eachindex(grid))
        "None of the $(length(grid)) values tried for $key between $(short(lo)) and $(short(hi))$U passes every check. The closest is $(short(grid[k])): $(reason(failing(grid[k])))"
    elseif all_
        "Every check passes at all $(length(grid)) values tried for $key, from $(short(lo)) to $(short(hi))$U. The limits lie outside this range."
    else
        "Every check passes for $key $(join(text.(parts), ", and again "))." *
        join((q[s] === nothing ? "" :
              " $(s == "above" ? "Above $(short(q["to"]))" : "Below $(short(q["from"]))"), $(reason(q[s]))"
        for q in parts for s in ("below", "above")))
    end
    length(parts) > 1 && push!(notes,
        "The permitted values are not one range. Check whether you may pass through the part between them.")
    lo <= now <= hi && !isempty(parts) && !any(q -> q["from"] <= now <= q["to"], parts) &&
        push!(notes, "The present value, $(short(now)), does not pass.")
    isempty(parts) || push!(notes,
        whole && length(grid) == hi - lo + 1 ?
        "Every whole number in the range was tried." :
        "The range was sampled at $(length(grid)) values. An exception narrower than the distance between them would go unseen.")
    return Dict{String, Any}(
        "status" => status, "parameter" => String(key), "unit" => spec.unit,
        "range" => [lo, hi], "now" => now, "parts" => parts,
        "message" => message, "notes" => notes, "evaluations" => used[],
        "tried" => [Dict{String, Any}("value" => grid[i],
             "status" => rows[i] === nothing ? "cancelled" : rows[i]["status"])
         for i in eachindex(grid)], "model" => mathdigest(m), "experiment" =>
            experimentdigest(e))
end

# ---------------------------------------------------------------- tuning

"""
    tune(model, experiment; evaluations=600, seed=1)

Search the `tunable` ranges for the settings that meet every check in every scenario and, among those, make the
measured value of the check named by `objective` (`{"minimize": id}` or `{"maximize": id}`) best. Without an
objective the smallest margin is made as large as possible. The search uses covariance matrix adaptation.

The result is then judged afresh: with refined integration, and on `holdout` random variations that the search
never saw. The proposal is returned for review; the model is not changed.
"""
function tune(m::Model, e; evaluations::Int = 600, seed::Int = 1, holdout::Int = 20,
        cancel = Threads.Atomic{Bool}(false), progress = nothing)
    e = parseexperiment(e)
    isempty(e["tunable"]) &&
        fail("bad-experiment", "Tuning needs \"tunable\": the parameters it may change, with their ranges.")
    ks = sort!(collect(keys(e["tunable"])))
    needfree(e, ks)
    spans = [Span(Float64(e["tunable"][k][1]), Float64(e["tunable"][k][2])) for k in ks]
    decode(z) = Dict{String, Any}(ks[i] => inside(spans[i], z[i]) for i in eachindex(ks))
    goal = asdict(get(e, "objective", nothing))
    dir = haskey(goal, "minimize") ? 1.0 : haskey(goal, "maximize") ? -1.0 : 0.0
    j = dir == 0 ? 0 :
        something(
        findfirst(
            c -> c["id"] ==
                 something(get(goal, "minimize", nothing), get(goal, "maximize", nothing)),
            e["checks"]),
        0)
    dir != 0 && j == 0 &&
        fail("bad-experiment", "The objective names a check that does not exist.";
            hint = "Checks: $(join((c["id"] for c in e["checks"]), ", ")).")
    start = Float64[paramat(m, k) for k in ks]
    outside = [ks[i] for i in eachindex(ks) if !(spans[i].lo <= start[i] <= spans[i].hi)]
    e1 = merge(e, Dict{String, Any}("tunable" => Dict{String, Any}(), "protected" =>
        Dict{String, Any}()))
    before = verify(m, e1)
    scale = j == 0 ? 1.0 : max(abs(something(before["checks"][j]["measured"], 1.0)), 1e-12)
    function cost(r)
        r === nothing && return 1e9
        viol = sum(
            ((s in ("passed",) ? 0.0 :
              mg === nothing ? 10.0 : 0.01 + max(0.0, min(10.0, -mg)))
            for (s, mg) in zip(r["statuses"], r["relativeMargin"]));
            init = 0.0)
        viol > 0 && return 1e3 + 1e3 * viol
        j == 0 && return -minimum(r["relativeMargin"])
        x = r["measured"][j]
        return x === nothing ? 1e6 : dir * x / scale
    end
    used, bestz, bestc, trail = Ref(0), Float64[], Inf, Float64[]
    function population(zs)
        rows = evaluatepoints(m, e1, [decode(z) for z in zs]; refine = :none, cancel)
        used[] += length(zs)
        # outside the box: evaluate at the edge and add the distance, so the search is pushed back
        cs = [cost(r) + 10sum(abs2, z .- clamp.(z, 0, 1)) for (r, z) in zip(rows, zs)]
        k = argmin(cs)
        cs[k] < bestc && ((bestc, bestz) = (cs[k], clamp.(zs[k], 0, 1)))
        push!(trail, bestc)
        progress === nothing || progress(min(1.0, used[] / evaluations))
        return cs
    end
    z0 = place.(spans, start)
    population([z0])
    rng = Xoshiro(seed)
    cmaes(population, z0, 0.3, rng, () -> used[] >= evaluations || cancel[])
    best = decode(bestz)
    tuned = withparams(m, best)
    after = verify(tuned, e1)
    # variations the search never saw
    vary = isempty(e["vary"]) ? Dict{String, Any}() : e["vary"]
    held = nothing
    if holdout > 0 && !isempty(vary)
        held = verify(tuned,
            merge(e1,
                Dict{String, Any}("samples" => holdout, "corners" => false,
                    "seed" => Int(get(e, "seed", 1)) + 7919));
            refine = :near)
    end
    value(r) = j == 0 ? minimum(something(c["relativeMargin"], -1.0) for c in r["checks"]) :
               r["checks"][j]["measured"]
    edge = [ks[i] for i in eachindex(ks) if bestz[i] < 1e-3 || bestz[i] > 1 - 1e-3]
    ok = after["status"] == "passed" && (held === nothing || held["status"] == "passed")
    notes = String[]
    if after["status"] != "passed"
        push!(notes,
            "No values were found that pass every check. This is no proof that none exist." *
            (isempty(edge) ?
             " Try more evaluations or another seed, and question each demand: does its time window start where it should?" :
             " $(join(edge, ", ")) ended at the edge of the permitted range: widen it and search again before concluding anything."))
        push!(notes,
            "Closest result: " *
            join((c["message"] for c in after["checks"] if c["status"] != "passed"), " "))
    elseif !isempty(edge)
        push!(notes,
            "$(join(edge, ", ")) ended at the edge of the permitted range; a wider range might do better.")
    end
    held === nothing && push!(notes,
        "The experiment states no variation (\"vary\"), so the result was judged only on the scenarios it was tuned for.")
    held !== nothing && after["status"] == "passed" && held["status"] != "passed" &&
        push!(notes,
            "The tuned settings do not pass all $holdout variations kept back from the search: $(held["counterexample"] === nothing ? held["summary"] : held["counterexample"]["message"])")
    isempty(outside) ||
        push!(notes, "$(join(outside, ", ")) started outside the permitted range.")
    return Dict{String, Any}(
        "status" =>
            cancel[] ? "cancelled" :
            ok ? "passed" : after["status"] == "passed" ? "not-robust" : "no-solution",
        "set" => best,
        "start" => Dict{String, Any}(ks[i] => start[i] for i in eachindex(ks)),
        "objective" =>
            j == 0 ? "largest smallest margin" :
            (dir > 0 ? "smallest " : "largest ") * e["checks"][j]["id"], "valueBefore" =>
            value(before), "valueAfter" => value(after),
        "before" => before, "after" => after, "holdout" => held,
        "evaluations" => used[], "progress" => trail, "notes" => notes, "seed" => seed)
end

"Covariance matrix adaptation evolution strategy (Hansen), with the standard settings."
function cmaes(f, mean0, σ, rng, stop)
    n = length(mean0)
    λ = max(8, 4 + floor(Int, 3log(n)))
    μ = λ ÷ 2
    w = [log((λ + 1) / 2) - log(i) for i in 1:μ]
    w ./= sum(w)
    μe = 1 / sum(abs2, w)
    cc, cs = (4 + μe / n) / (n + 4 + 2μe / n), (μe + 2) / (n + μe + 5)
    c1 = 2 / ((n + 1.3)^2 + μe)
    cμ = min(1 - c1, 2(μe - 2 + 1 / μe) / ((n + 2)^2 + μe))
    damp = 1 + 2max(0, sqrt((μe - 1) / (n + 1)) - 1) + cs
    χ = sqrt(n) * (1 - 1 / 4n + 1 / 21n^2)
    mean, C, pc, ps, gen = copy(mean0), Matrix(1.0I, n, n), zeros(n), zeros(n), 0
    while !stop()
        gen += 1
        E = eigen(Symmetric(C))
        d = sqrt.(max.(E.values, 1e-20))
        ys = [E.vectors * (d .* randn(rng, n)) for _ in 1:λ]
        order = sortperm(f([mean .+ σ .* y for y in ys]))
        step = sum(w[i] * ys[order[i]] for i in 1:μ)
        mean = clamp.(mean .+ σ .* step, 0.0, 1.0)
        ps = (1 - cs) * ps +
             sqrt(cs * (2 - cs) * μe) * (E.vectors * ((E.vectors' * step) ./ d))
        h = norm(ps) / sqrt(1 - (1 - cs)^(2gen)) < (1.4 + 2 / (n + 1)) * χ
        pc = (1 - cc) * pc + h * sqrt(cc * (2 - cc) * μe) * step
        C = (1 - c1 - cμ) * C + c1 * (pc * pc' + (h ? 0.0 : cc * (2 - cc)) * C) +
            cμ * sum(w[i] * ys[order[i]] * ys[order[i]]' for i in 1:μ)
        σ *= exp(min(1.0, cs / damp * (norm(ps) / χ - 1)))
        (σ * maximum(d) < 1e-7 || σ > 1e3) && break
    end
    return mean
end
