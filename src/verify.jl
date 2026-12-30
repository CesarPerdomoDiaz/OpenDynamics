# Engineering verification. An experiment states what a model must do: fixed run settings, scenarios and
# checks. The verdict on each check carries its margin and an estimate of the numerical uncertainty, and a
# check passes only when the margin is the larger of the two. A run that fails, a signal that does not
# exist and a run that ends early can never pass.

const EXPERIMENT_FORMAT = "opendynamics-experiment"
const RESULT_FORMAT = "opendynamics-result"

"What each kind of check demands. The table also writes the reference that people and agents read."
const CHECKKINDS = [
    (; kind = :maximum, needs = ["signal", "limit"],
        optional = String[], doc = "The signal never exceeds `limit`."),
    (; kind = :minimum, needs = ["signal", "limit"], optional = String[],
        doc = "The signal never falls below `limit`."),
    (; kind = :magnitude, needs = ["signal", "limit"], optional = String[],
        doc = "The absolute value of the signal never exceeds `limit`."),
    (; kind = :between, needs = ["signal", "lower", "upper"], optional = String[],
        doc = "The signal stays between `lower` and `upper`."),
    (; kind = :variation,
        needs = ["signal", "limit"],
        optional = String[],
        doc = "Within the window the signal varies by at most `limit`: its largest value minus its smallest. For a signal that must be steady, start the window after it has settled."),
    (; kind = :reach, needs = ["signal", "limit"], optional = String[],
        doc = "The signal reaches `limit` or more at least once."),
    (; kind = :final, needs = ["signal", "target", "tolerance"], optional = String[],
        doc = "At the end of the window the signal is `target` ± `tolerance`."),
    (; kind = :settling,
        needs = ["signal", "target", "tolerance", "limit"],
        optional = String[],
        doc = "Within `limit` seconds of `from` the signal enters `target` ± `tolerance` and stays there to the end of the window."),
    (; kind = :overshoot,
        needs = ["signal", "target", "limit"],
        optional = String[],
        doc = "The signal passes `target` by at most `limit` percent of the change from its value at `from` to `target`."),
    (; kind = :rise,
        needs = ["signal", "target", "limit"],
        optional = String[],
        doc = "The signal goes from 10 % to 90 % of the way to `target` within `limit` seconds."),
    (; kind = :rms,
        needs = ["signal"],
        optional = ["limit", "lower", "upper"],
        doc = "The root mean square over the window is at most `limit`, or between `lower` and `upper`."),
    (; kind = :mean,
        needs = ["signal"],
        optional = ["limit", "lower", "upper"],
        doc = "The time average over the window is at most `limit`, or between `lower` and `upper`."),
    (; kind = :integral,
        needs = ["signal"],
        optional = ["limit", "lower", "upper"],
        doc = "The time integral over the window is at most `limit`, or between `lower` and `upper`."),
    (; kind = :reference,
        needs = ["signal", "data", "limit"],
        optional = String[],
        doc = "The signal never differs from the recorded trace `data` ({\"t\": [...], \"v\": [...]}) by more than `limit`."),
    (; kind = :energy,
        needs = ["quantity"],
        optional = ["limit", "lower", "upper"],
        doc = "An entry of the energy balance over the whole run: `unserved`, `curtailed`, `loss`, `input`, `served`, `export`, `storedChange`, or `block.stored` for one store. Units of energy, for example kWh."),
    (; kind = :energy_balance,
        needs = String[],
        optional = ["limit"],
        doc = "The part of the energy that the balance cannot account for, relative to all energy handled, is at most `limit` (1e-6 unless stated)."),
    (; kind = :events, needs = ["limit"], optional = ["match"],
        doc = "At most `limit` events happen whose block or text contains `match`."),
    (; kind = :stable,
        needs = String[],
        optional = ["limit", "at"],
        doc = "Small disturbances die out at the operating point `at` (\"steady\", \"initial\" or a time; the end of the run unless stated). Continuous models: every pole lies left of −`limit`. Sampled models: every multiplier over one full clock cycle is below 1 − `limit`. Undecided while a limiter or controller is at its limit there."),
    (; kind = :phase_margin,
        needs = ["signal", "limit"],
        optional = ["at"],
        doc = "The loop opened at this signal has a phase margin of at least `limit` degrees. Continuous models only."),
    (; kind = :gain_margin,
        needs = ["signal", "limit"],
        optional = ["at"],
        doc = "The loop opened at this signal has a gain margin of at least `limit` dB. Continuous models only.")]
const KINDOF = Dict(q.kind => q for q in CHECKKINDS)
const CHECKCOMMON = ["id", "kind", "title", "from", "to", "unit", "where"]
const SCENARIOKEYS = ["id", "title", "set", "run"]
const EXPERIMENTKEYS = [
    "format", "formatVersion", "name", "description", "model", "run", "tunable",
    "protected", "scenarios", "vary", "samples", "corners", "seed", "checks", "objective"]

experimenterror(msg; hint = "", at = "") = fail("bad-experiment", msg; hint, port = at)
function strictkeys(d, allowed, what)
    for k in keys(d)
        k in allowed || experimenterror("$what has an unknown field \"$k\".";
            hint = (s = didyoumean(k, allowed);
                isempty(s) ? "Allowed: $(join(allowed, ", "))." : s))
    end
end
function realfield(d, k, what)
    (v = d[k];
        v isa Real && !(v isa Bool) && isfinite(v) ? Float64(v) :
        experimenterror("$what: \"$k\" must be a number."))
end

"""
    parseexperiment(dict)

Check an experiment document and fill in what may be left out. Unknown fields are errors, so that a
misspelt limit cannot silently disappear.
"""
function parseexperiment(doc)
    doc isa AbstractDict || experimenterror("An experiment must be an object.")
    d = asdict(doc)
    haskey(d, "format") && d["format"] != EXPERIMENT_FORMAT &&
        experimenterror("This is not an experiment (format is \"$(d["format"])\").")
    v = get(d, "formatVersion", 1)
    v == 1 || experimenterror("Experiment format $v is not supported by this release.")
    strictkeys(d, EXPERIMENTKEYS, "The experiment")
    checks = get(d, "checks", Any[])
    checks isa AbstractVector || experimenterror("\"checks\" must be a list.")
    seen, out = Set{String}(), Dict{String, Any}[]
    for (i, raw) in enumerate(checks)
        raw isa AbstractDict || experimenterror("Check $i is not an object.")
        c = asdict(raw)
        kind = Symbol(get(c, "kind", ""))
        haskey(KINDOF, kind) || experimenterror("Check $i has no known kind (\"$kind\").";
            hint = (s = didyoumean(kind, [q.kind for q in CHECKKINDS]);
                isempty(s) ? "Kinds: $(join([q.kind for q in CHECKKINDS], ", "))." : s))
        spec = KINDOF[kind]
        id = string(get(c, "id", "$(kind)_$i"))
        what = "Check \"$id\""
        id in seen && experimenterror("Two checks are called \"$id\".")
        push!(seen, id)
        strictkeys(c, [CHECKCOMMON; spec.needs; spec.optional], what)
        for k in spec.needs
            haskey(c, k) || experimenterror("$what ($kind) needs \"$k\"."; hint = spec.doc)
        end
        for k in ("limit", "lower", "upper", "target", "tolerance", "from", "to")
            haskey(c, k) && (c[k] = realfield(c, k, what))
        end
        kind in (:rms, :mean, :integral, :energy) &&
            !any(k -> haskey(c, k), ("limit", "lower", "upper")) &&
            experimenterror("$what needs \"limit\", \"lower\" or \"upper\".")
        haskey(c, "limit") && haskey(c, "upper") &&
            experimenterror("$what: \"limit\" and \"upper\" mean the same here; give one.")
        get(c, "tolerance", 1.0) > 0 ||
            experimenterror("$what: \"tolerance\" must be positive.")
        haskey(c, "lower") && haskey(c, "upper") && c["lower"] >= c["upper"] &&
            experimenterror("$what: \"lower\" must be below \"upper\".")
        haskey(c, "from") && haskey(c, "to") && c["from"] >= c["to"] &&
            experimenterror("$what: the window is empty.")
        haskey(c, "unit") && !knownunit(string(c["unit"])) &&
            experimenterror("$what: unknown unit \"$(c["unit"])\".")
        c["id"], c["kind"] = id, String(kind)
        push!(out, c)
    end
    d["checks"] = out
    scen = Dict{String, Any}[]
    for (i, raw) in enumerate(get(d, "scenarios", Any[]))
        s = asdict(raw)
        strictkeys(s, SCENARIOKEYS, "Scenario $i")
        s["id"] = string(get(s, "id", "scenario-$i"))
        s["set"] = asdict(get(s, "set", nothing))
        s["run"] = asdict(get(s, "run", nothing))
        any(q -> q["id"] == s["id"], scen) &&
            experimenterror("Two scenarios are called \"$(s["id"])\".")
        push!(scen, s)
    end
    isempty(scen) && push!(scen,
        Dict{String, Any}("id" => "nominal", "set" => Dict{String, Any}(), "run" =>
            Dict{String, Any}()))
    d["scenarios"] = scen
    for k in ("run", "tunable", "vary", "protected")
        d[k] = asdict(get(d, k, nothing))
    end
    for (k, r) in d["tunable"]
        r isa AbstractVector && length(r) == 2 && all(q -> q isa Real, r) && r[1] < r[2] ||
            experimenterror("The range of \"$k\" must be [lowest, highest].")
    end
    for (k, r) in d["vary"]
        q = asdict(r)
        haskey(q, "relative") || (haskey(q, "min") && haskey(q, "max")) ||
            experimenterror("The variation of \"$k\" needs \"relative\", or \"min\" and \"max\".")
    end
    # A scenario that sets a parameter which is also varied would silently widen the range: 30 % of a value already 30 % higher.
    for s in scen, k in keys(s["set"])

        haskey(d["vary"], k) && experimenterror(
            "\"$k\" is set by scenario \"$(s["id"])\" and also varied, so its range would be applied twice.";
            hint = "Leave it to \"vary\", which includes the extremes, or list the values as scenarios.")
    end
    n = get(d, "samples", 0)
    n isa Integer && 0 <= n <= 100_000 ||
        experimenterror("\"samples\" must be a whole number up to 100000.")
    return d
end
function loadexperiment(path::AbstractString)
    isfile(path) || fail("missing-file", "No such file: $path")
    return parseexperiment(parsejson(read(path, String)))
end
"The checks stored inside a model document, or nothing."
function modelchecks(m::Model)
    (c = get(m.extra, "checks", nothing); c isa AbstractDict ? parseexperiment(c) : nothing)
end
function experimentdigest(e)
    digest(canonical(Dict{String, Any}(k => v
    for (k, v) in e if !(k in ("name", "description", "model", "format", "formatVersion")))))
end

# ---------------------------------------------------------------- parameters of a scenario

"A copy of the model with some parameters replaced. Only the blocks concerned are copied."
function withparams(m::Model, set)
    isempty(set) && return m
    out = Model(m.id, m.name, m.description, copygraph(m.graph),
        m.layout, m.experiment, m.extra, m.basedir)
    fresh = Set{String}()
    for (key, v) in set
        path, name = splitport(String(key))
        parts = split(path, '/')
        g = out.graph
        for k in 1:(length(parts) - 1)
            at = join(parts[1:k], "/")
            b = get(g.blocks, String(parts[k]), nothing)
            b isa Block && b.graph !== nothing ||
                fail("unknown-block", "There is no subsystem \"$at\".")
            at in fresh || (
                b =  g.blocks[b.id] = Block(b.id, b.type, b.version, b.name,
                    copy(b.params), copygraph(b.graph), b.extra) ;
                push!(fresh, at))
            g = b.graph
        end
        b = get(g.blocks, String(parts[end]), nothing)
        b === nothing &&
            fail("unknown-block", "There is no block \"$path\"."; hint = didyoumean(parts[end], keys(g.blocks)))
        path in fresh || (
            b =  g.blocks[b.id] = Block(
                b.id, b.type, b.version, b.name, copy(b.params), b.graph, b.extra) ;
            push!(fresh, path))
        dd = blockdef(b.type)
        dd === nothing || any(q -> String(q.name) == name, dd.params) ||
            fail("unknown-parameter", "$path ($(b.type)) has no parameter \"$name\".";
                block = path, hint = didyoumean(name, [q.name for q in dd.params]))
        b.params[name] = paramvalue(v)
    end
    return out
end
copygraph(g::Graph) = Graph(copy(g.blocks), copy(g.wires))

"The present value of a scalar parameter in the unit its block declares."
function paramat(m::Model, key)
    path, name = splitport(String(key))
    b = blockat(m, path)
    dd = blockdef(b.type)
    dd === nothing && fail("unknown-block", "Block type $(b.type) is not installed.")
    i = findfirst(q -> String(q.name) == name, dd.params)
    i === nothing && fail("unknown-parameter", "$path has no parameter \"$name\".";
        block = path, hint = didyoumean(name, [q.name for q in dd.params]))
    v = convertparam(dd.params[i], get(b.params, name, dd.params[i].default), dd.params[i].unit, m.basedir)
    v isa AbstractVector && length(v) == 1 && (v = v[1])
    v isa Real ||
        fail("bad-experiment", "$key is not a single number, so it cannot be varied.")
    return Float64(v)
end

"All runs an experiment asks for: its scenarios, and around each the corners and random samples of `vary`."
function expandscenarios(m::Model, e)
    vary = sort!(collect(e["vary"]); by = first)
    isempty(vary) && return e["scenarios"]
    out = Dict{String, Any}[]
    rng = Xoshiro(Int(get(e, "seed", 1)))
    for s in e["scenarios"]
        push!(out, s)
        base = withparams(m, s["set"])
        ranges = [(k,
                      haskey(r, "relative") ?
                      (v = paramat(base, k);
                          d = abs(v) * Float64(r["relative"]); (v - d, v + d)) :
                      (Float64(r["min"]), Float64(r["max"]))) for (k, r) in vary]
        make(id, vals) = merge(s,
            Dict{String, Any}("id" => string(s["id"], "/", id),
                "set" => merge(s["set"], Dict{String, Any}(ranges[i][1] => vals[i]
                for i in eachindex(ranges)))))
        if get(e, "corners", length(ranges) <= 5) && length(ranges) <= 10
            for c in 0:(2 ^ length(ranges) - 1)
                push!(out,
                    make(
                        "corner-" * join((c >> (i - 1)) & 1 == 1 ? "+" : "-"
                        for i in eachindex(ranges)),
                        [ranges[i][2][((c >> (i - 1)) & 1) + 1] for i in eachindex(ranges)]))
            end
        end
        for k in 1:Int(get(e, "samples", 0))
            push!(out, make("sample-$k", [a + rand(rng) * (b - a) for (_, (a, b)) in ranges]))
        end
    end
    return out
end

# ---------------------------------------------------------------- what a model may not change

"A digest of each block as the solver sees it, and of the wires among them, so that rewriting 20 ms as 0.02 s is no change."
function protectdigests(m::Model, paths)
    out = Dict{String, Any}()
    for p in sort!(String.(collect(paths)))
        b = try
            blockat(m, p)
        catch
            nothing
        end
        out[p] = b === nothing ? "missing" : first(digest(blocktext(m, b, p)), 16)
    end
    inside = Set(keys(out))
    ws = String[]
    for (prefix, g) in levels(m)
        for w in values(g.wires)
            a, c = joinpathid(prefix, w.from[1]), joinpathid(prefix, w.to[1])
            # wires into a protected block belong to it: feeding the load a different signal changes the load
            c in inside && push!(ws, string(a, ".", w.from[2], ">", c, ".", w.to[2]))
        end
    end
    out["(wires)"] = first(digest(join(sort!(ws), "\n")), 16)
    return out
end
"Every level of the diagram with its path, outermost first."
function levels(m::Model)
    out = Tuple{String, Graph}[("", m.graph)]
    k = 1
    while k <= length(out)
        prefix, g = out[k]
        for id in sort!(collect(keys(g.blocks)))
            b = g.blocks[id]::Block
            b.graph === nothing || push!(out, (joinpathid(prefix, id), b.graph))
        end
        k += 1
    end
    return out
end
function blocktext(m, b::Block, path)
    dd = blockdef(b.type)
    vals = if dd === nothing
        canonical(b.params)
    else
        prm = resolveparams(dd, b, path, m.basedir, Diagnostic[])
        join(
            (string(q.name, "=", (v = prm[q.name]; v isa Profile ? v.digest : repr(v)))
            for q in dd.params),
            ";")
    end
    inner = b.graph === nothing ? "" :
            join(
        (blocktext(m, b.graph.blocks[k], path * "/" * k)
        for k in sort!(collect(keys(b.graph.blocks)))),
        "|") *
            join(sort!([string(w.from, w.to) for w in values(b.graph.wires)]), "|")
    return string(b.type, "{", vals, "}", inner)
end

# ---------------------------------------------------------------- signals and formulas

struct Unevaluated <: Exception
    status::String             # invalid or inconclusive
    message::String
end

struct Probe
    names::Vector{String}      # recorded signals it needs
    expr::Any                  # nothing for a plain signal
    unit::String
end

"The longest name of a signal that starts at `i`, or nothing. A name never ends in the middle of a word."
function nameat(txt, i, index)
    m = match(r"\G[A-Za-z0-9_\-]+(?:/[A-Za-z0-9_\-]+)*\.[A-Za-z0-9_]+(?:\[\d+\])?", txt, i)
    m === nothing && return nothing
    s = String(m.match)
    haskey(index, s) && return s
    t = replace(s, r"\[\d+\]$" => "")
    return haskey(index, t) ? t : nothing
end

"""
    markpaths(formula, where, index)

Signals inside subsystems are written `drive2/to_v.y`, which ordinary arithmetic would read as a division. Replace every
name of a signal by a placeholder and return the text and the meaning of the placeholders. A text that can be read both
ways is refused rather than guessed. With spaces around it, a `/` always divides.
"""
function markpaths(txt::AbstractString, where, index)
    marks, out, i = Dict{Symbol, String}(), IOBuffer(), firstindex(txt)
    bare(s) = haskey(where, s) || s in ("pi", "t") || tryparse(Float64, s) !== nothing
    stem = "path_"
    while occursin(stem, txt)
        stem *= "_"
    end
    while i <= ncodeunits(txt)
        s = nameat(txt, i, index)
        if s === nothing
            # Not a signal from here on. A misspelt path deserves better than a remark about its first word.
            m = match(r"\G[A-Za-z0-9_]+(?:/[A-Za-z0-9_]+)+\.[A-Za-z0-9_]+", txt, i)
            m === nothing || bare(split(m.match, '/')[1]) || return nothing, String(m.match)
            m = match(r"\G(?:[A-Za-z0-9_.]+|.)"s, txt, i)
            print(out, m.match)
            i += ncodeunits(m.match)
            continue
        end
        for k in findall(in(('/', '-')), s)
            all(bare, split(s[1:(k - 1)], ('/', '-'))) && haskey(index, s[(k + 1):end]) &&
                fail("ambiguous-formula",
                    "\"$s\" in the formula \"$txt\" is the name of a signal, and could also mean $(s[1:k-1]) $(s[k]) $(s[k+1:end]).";
                    hint = "To calculate, put spaces around the sign. To mean the signal, name it: \"where\": {\"x\": \"$s\"}.")
        end
        n = Symbol(stem, length(marks) + 1)
        marks[n] = s
        print(out, ' ', n, ' ')
        i += ncodeunits(s)
    end
    return String(take!(out)), marks
end
"A signal or a formula of signals, read against anything that has `index` and `signals`: a compiled model or a run."
function probe(txt::AbstractString, where, cm)
    haskey(cm.index, txt) || (txt = strip(txt))
    haskey(cm.index, txt) &&
        return Probe([String(txt)], nothing, cm.signals[cm.index[txt]].unit)
    names = String[]
    slot(n) = (
        i = findfirst(==(n), names); i === nothing ? (push!(names, n); length(names)) : i)
    function known(n)
        haskey(cm.index, n) || fail("unknown-signal",
            "There is no signal \"$n\".";
            hint = (s = didyoumean(n, keys(cm.index));
                isempty(s) ?
                "Signals: $(join(first(sort!(collect(keys(cm.index))), 20), ", "))." :
                s))
        return slot(n)
    end
    text, marks = markpaths(txt, where, cm.index)
    text === nothing && known(marks)
    ex = try
        Meta.parse(text)
    catch
        nothing
    end
    (ex isa Expr && ex.head !== :. ||
     ex isa Symbol && (haskey(marks, ex) || haskey(where, String(ex)))) || known(txt)
    function go(e)
        e isa Real && return Float64(e)
        if e isa Symbol
            e === :pi && return Float64(pi)
            e === :t && return :t
            haskey(marks, e) && return known(marks[e])
            haskey(where, String(e)) && return known(string(where[String(e)]))
            fail("bad-experiment",
                "\"$e\" in the formula \"$txt\" is neither a signal nor named under \"where\".";
                hint = "Write signals as block.port, inside a subsystem as subsystem/block.port, or name them: \"where\": {\"$e\": \"block.port\"}.")
        end
        e isa Expr && e.head === :. &&
            return known(string(e.args[1], ".", e.args[2] isa QuoteNode ? e.args[2].value :
                                                e.args[2]))
        e isa Expr && e.head === :call && haskey(SAFE_CALLS, e.args[1]) &&
            return Any[SAFE_CALLS[e.args[1]], go.(e.args[2:end])...]
        fail("bad-experiment", "The formula \"$txt\" contains something other than arithmetic on signals.")
    end
    return Probe(names, go(ex), "")
end
function evaluate(q::Probe, r::RunResult)
    q.expr === nothing && return r[q.names[1]]
    cols = [r[n] for n in q.names]
    val(e, j) = e isa Float64 ? e :
                e === :t ? r.t[j] :
                e isa Int ? cols[e][j] : e[1]((val(a, j) for a in @view e[2:end])...)
    return Float64[val(q.expr, j) for j in eachindex(r.t)]
end

"The recorded points of a window, with the ends interpolated in. Repeated times mark jumps and are kept."
function window(t, v, a, b)
    i, j = searchsortedfirst(t, a), searchsortedlast(t, b)
    at(x, k) = t[k + 1] == t[k] ? v[k + 1] :
               v[k] + (v[k + 1] - v[k]) * (x - t[k]) / (t[k + 1] - t[k])
    # at a jump exactly on the left edge, the value after the jump counts
    while i < length(t) && t[i] == a && t[i + 1] == a
        i += 1
    end
    ts, vs = t[i:j], v[i:j]
    i > 1 && (isempty(ts) || ts[1] > a) && (pushfirst!(ts, a); pushfirst!(vs, at(a, i - 1)))
    j < length(t) && (isempty(ts) || ts[end] < b) && (push!(ts, b); push!(vs, at(b, j)))
    return ts, vs
end
function trapezoid(t, v)
    sum(((t[k + 1] - t[k]) * (v[k] + v[k + 1]) / 2 for k in 1:(length(t) - 1)); init = 0.0)
end
function crossing(t, v, k, level)
    v[k + 1] == v[k] ? t[k + 1] :
    t[k] + (t[k + 1] - t[k]) * (level - v[k]) / (v[k + 1] - v[k])
end

"The measured value of a trace check, and when it occurs."
function measure(kind::Symbol, c, t, v, a, b)
    ts, vs = window(t, v, a, b)
    length(ts) >= 2 ||
        throw(Unevaluated("invalid", "the window $(a)–$(b) s contains no data"))
    any(isnan, vs) &&
        throw(Unevaluated("invalid", "the signal has no numerical value in part of the window"))
    if kind === :maximum || kind === :reach
        k = argmax(vs)
        return vs[k], ts[k]
    elseif kind === :minimum
        k = argmin(vs)
        return vs[k], ts[k]
    elseif kind === :magnitude
        k = argmax(abs.(vs))
        return abs(vs[k]), ts[k]
    elseif kind === :between
        lo, hi = c["lower"], c["upper"]
        k = argmin(min.(vs .- lo, hi .- vs))
        return vs[k], ts[k]
    elseif kind === :variation
        i, k = argmin(vs), argmax(vs)
        return vs[k] - vs[i], ts[max(i, k)]
    elseif kind === :final
        return vs[end], ts[end]
    elseif kind === :rms
        # exact for the piecewise linear trace
        return sqrt(sum(
            ((ts[k + 1] - ts[k]) * (vs[k]^2 + vs[k] * vs[k + 1] + vs[k + 1]^2) / 3
            for k in 1:(length(ts) - 1));
            init = 0.0) / (ts[end] - ts[1])),
        ts[end]
    elseif kind === :mean
        return trapezoid(ts, vs) / (ts[end] - ts[1]), ts[end]
    elseif kind === :integral
        return trapezoid(ts, vs), ts[end]
    elseif kind === :settling
        g, w = c["target"], c["tolerance"]
        k = findlast(x -> abs(x - g) > w, vs)
        k === nothing && return 0.0, ts[1]
        k == length(vs) && return Inf, ts[end]
        level = vs[k] > g ? g + w : g - w
        x = crossing(ts, vs, k, level)
        return x - ts[1], x
    elseif kind === :overshoot
        y0, g = vs[1], c["target"]
        abs(g - y0) > 1e-12 * max(1.0, abs(g)) || throw(Unevaluated("invalid",
            "the signal already equals the target at t = $(short(ts[1])) s, so there is no change to overshoot; start the window earlier"))
        past = (vs .- g) .* sign(g - y0)
        k = argmax(past)
        return max(0.0, 100past[k] / abs(g - y0)), ts[k]
    elseif kind === :rise
        y0, g = vs[1], c["target"]
        abs(g - y0) > 1e-12 * max(1.0, abs(g)) || throw(Unevaluated("invalid",
            "the signal already equals the target at t = $(short(ts[1])) s, so there is no rise"))
        z = (vs .- y0) ./ (g - y0)
        k1, k2 = findfirst(>=(0.1), z), findfirst(>=(0.9), z)
        k2 === nothing && return Inf, ts[end]
        x1, x2 = crossing(ts, z, max(k1 - 1, 1), 0.1), crossing(ts, z, max(k2 - 1, 1), 0.9)
        return x2 - x1, x2
    elseif kind === :reference
        d = asdict(c["data"])
        rt, rv = Float64.(d["t"]), Float64.(d["v"])
        length(rt) == length(rv) >= 2 ||
            throw(Unevaluated("invalid", "the reference trace needs as many values as times"))
        inside = findall(x -> a <= x <= b, rt)
        isempty(inside) &&
            throw(Unevaluated("invalid", "the reference trace has no points in the window"))
        worst, wt = -1.0, a
        for k in inside       # compared at the reference's own times; at a jump the nearer side counts
            i, j = searchsortedfirst(ts, rt[k]), searchsortedlast(ts, rt[k])
            y = i <= j ? argmin(x -> abs(x - rv[k]), @view vs[i:j]) :
                vs[j] + (vs[i] - vs[j]) * (rt[k] - ts[j]) / (ts[i] - ts[j])
            e = abs(y - rv[k])
            e > worst && ((worst, wt) = (e, rt[k]))
        end
        return worst, wt
    end
    error("no measure for $kind")
end

short(x) = x isa Real && isfinite(x) ? string(round(x; sigdigits = 5)) : string(x)
# distance to the nearest limit, positive while the demand is met
function margin(kind::Symbol, c, x)
    kind === :stable && return -x
    kind in (:minimum, :reach, :phase_margin, :gain_margin) && return x - c["limit"]
    kind === :final && return c["tolerance"] - abs(x - c["target"])
    lo, hi = get(c, "lower", -Inf), get(c, "upper", get(c, "limit", Inf))
    return min(x - lo, hi - x)
end

"Every second point inside the solver steps, keeping step ends and jumps: shows what coarser sampling would have missed."
function thinned(t, v)
    keep = [i == 1 || i == length(t) || isodd(i) || t[i] == t[i - 1] || t[i] == t[i + 1]
            for i in eachindex(t)]
    return t[keep], v[keep]
end

const TRACEKINDS = (:maximum, :minimum, :magnitude, :between, :variation, :reach, :final,
    :settling, :overshoot, :rise, :rms, :mean, :integral, :reference)
const DENSE = 4

function refinedsettings(ex, r)
    haskey(r.meta, "dtmax") || return nothing        # interval energy balance: nothing to refine
    get(ex, "solver", "tsit5") in ("rk4", "euler") &&
        return merge(ex, Dict{String, Any}("dt" => r.meta["dt"] / 2))
    return merge(ex,
        Dict{String, Any}("reltol" => max(1e-12, r.meta["reltol"] * 1e-2),
            "abstol" => r.meta["abstol"] * 1e-2, "dtmax" => r.meta["dtmax"] / 2))
end

"""
    verify(model, experiment; refine=:always, detail=false)

Run every scenario of an experiment and judge every check. Returns the result document as a dictionary.

Each scenario is run twice, the second time with a hundredth of the tolerance and half the longest step.
The difference between the two, together with what half as many points would have shown, is the numerical
uncertainty of a measured value. `refine=:near` skips the second run where the margin is wide.
"""
function verify(m::Model, e; refine::Symbol = :always, detail::Bool = false,
        cancel = Threads.Atomic{Bool}(false), progress = nothing)
    e = parseexperiment(e)
    t0 = time_ns()
    problems = Dict{String, Any}[]
    problem(code, msg; block = "") = push!(
        problems, Dict{String, Any}("code" => code, "message" => msg, "block" => block))
    isempty(e["checks"]) &&
        problem("no-checks", "The experiment contains no checks, so nothing can be shown.")
    if !isempty(e["protected"])
        now = protectdigests(m, [k for k in keys(e["protected"]) if k != "(wires)"])
        for (k, d) in sort!(collect(e["protected"]); by = first)
            now[k] == d && continue
            problem("protected-changed",
                k == "(wires)" ?
                "The connections into the protected blocks differ from the ones the experiment was written for." :
                now[k] == "missing" ? "The protected block \"$k\" is missing." :
                "The protected block \"$k\" was changed.";
                block = k == "(wires)" ? "" : k)
        end
    end
    for (k, r) in e["tunable"]
        v = try
            paramat(m, k)
        catch err
            err isa Union{ModelError, ArgumentError} || rethrow()
            problem("tunable", "The adjustable parameter \"$k\" does not exist in this model.")
            continue
        end
        r[1] <= v <= r[2] || problem("out-of-range",
            "$k is $(short(v)), outside the permitted range $(short(r[1]))–$(short(r[2])).",
            ;
            block = splitport(k)[1])
    end
    scen = Dict{String, Any}[]
    if isempty(problems)
        all = expandscenarios(m, e)
        slots = Vector{Any}(nothing, length(all))
        prepare(m)
        done = Threads.Atomic{Int}(0)
        overthreads(length(all)) do i
            cancel[] || (slots[i] = Base.invokelatest(judge, m, e, all[i], refine))
            n = Threads.atomic_add!(done, 1) + 1
            progress === nothing || progress(n / length(all))
        end
        cancel[] &&
            problem("cancelled", "The verification was cancelled before every scenario had run.")
        scen = Dict{String, Any}[s for s in slots if s !== nothing]
    end
    return result(m, e, scen, problems, detail, (time_ns() - t0) / 1e9)
end

"Run `f(1:n)` on all worker threads, in order of index as far as possible. Errors surface as on one thread."
function overthreads(f, n)
    k = min(n, Threads.nthreads(:default))
    k <= 1 && return foreach(f, 1:n)
    next = Threads.Atomic{Int}(1)
    tasks = [Threads.@spawn :default while true
                 i = Threads.atomic_add!(next, 1)
                 i > n && break
                 f(i)
             end for _ in 1:k]
    for t in tasks
        try
            wait(t)
        catch err
            throw(err isa TaskFailedException ? current_exceptions(err.task)[1].exception :
                  err)
        end
    end
end

"One scenario: simulate, refine and judge."
function judge(m, e, s, refine)
    out = Dict{String, Any}(
        "id" => s["id"], "set" => s["set"], "simulation" => "completed",
        "message" => "", "checks" => Dict{String, Any}[])
    checks = e["checks"]
    broken(status, sim, msg) = (out["simulation"] = sim; out["message"] = msg;
        for c in checks
            push!(out["checks"], verdict(c, status, "message" => msg))
        end; out)
    local cm, ex, mm
    try
        mm = withparams(m, s["set"])
        ex = merge(m.experiment, e["run"], s["run"])
        get(ex, "mode", "dynamic") == "dispatch" || (cm = compile(mm))
    catch err
        err isa Union{ModelError, ArgumentError} || rethrow()
        return broken("invalid",
            "refused",
            err isa ModelError ?
            join(
                (d.message * (isempty(d.hint) ? "" : " " * d.hint)
                for d in err.diagnostics if d.severity === :error),
                " ") : err.msg)
    end
    dispatching = get(ex, "mode", "dynamic") == "dispatch"
    probes = Dict{String, Any}()
    if !dispatching
        for c in checks
            haskey(c, "signal") && Symbol(c["kind"]) in TRACEKINDS || continue
            probes[c["id"]] = try
                probe(string(c["signal"]), asdict(get(c, "where", nothing)), cm)
            catch err
                err isa ModelError || rethrow()
                d = err.diagnostics[1]
                Unevaluated("invalid", d.message * (isempty(d.hint) ? "" : " " * d.hint))
            end
        end
    end
    names = unique!(String[n for q in values(probes) if q isa Probe for n in q.names])
    r1 = r2 = nothing
    final = Ref{Any}(nothing)             # where a stability check starts from
    try
        r1 = dispatching ? simulate(mm; (Symbol(k) => v for (k, v) in ex)...) :
             simulate(cm, ex; keep = names, dense = DENSE, state = final)
        if dispatching
            for c in checks
                haskey(c, "signal") || continue
                probes[c["id"]] = try
                    probe(string(c["signal"]), asdict(get(c, "where", nothing)), r1)
                catch err
                    err isa ModelError || rethrow()
                    Unevaluated("invalid",
                        err.diagnostics[1].code == "unknown-signal" ?
                        "the energy-dispatch level does not compute \"$(c["signal"])\"; use the dynamic level for it" :
                        err.diagnostics[1].message)
                end
            end
        end
    catch err
        err isa ModelError || rethrow()
        return broken("invalid", "refused", join((d.message for d in err.diagnostics), " "))
    end
    r1.status === :success ||
        return broken("failed", String(r1.status), "The simulation did not finish: $(r1.message)")
    fine = refinedsettings(ex, r1)
    near(c) = (
        q = judgeone(mm, c, probes, r1, nothing, ex, dispatching ? nothing : cm, final[]);
        q["status"] != "passed" || q["relativeMargin"] < 0.05)
    if fine !== nothing && (refine === :always || (refine === :near && any(near, checks)))
        r2 = simulate(cm, fine; keep = names, dense = DENSE)
        r2.status === :success || return broken("failed", String(r2.status),
            "With tighter tolerances the simulation did not finish: $(r2.message)")
    end
    for c in checks
        push!(out["checks"], judgeone(
            mm, c, probes, r1, r2, ex, dispatching ? nothing : cm, final[]))
    end
    out["solver"] = Dict{String, Any}(k => get(r1.meta, k, nothing)
    for k in ("solver", "reltol", "abstol", "dt", "tStart", "tStop", "seed"))
    out["refined"] = r2 !== nothing
    return out
end

function verdict(c, status::String, @nospecialize(more...))
    d = Dict{String, Any}(
        "id" => c["id"], "kind" => c["kind"], "title" => get(c, "title", ""),
        "status" => status, "message" => "", "measured" => nothing,
        "margin" => nothing, "relativeMargin" => nothing,
        "uncertainty" => nothing, "at" => nothing, "unit" => get(c, "unit", ""),
        "signal" => get(c, "signal", ""), "blocks" => String[], "events" => Any[])
    for k in ("limit", "lower", "upper", "target", "tolerance")
        haskey(c, k) && (d[k] = c[k])
    end
    for (k, v) in more
        d[k::String] = v
    end
    return d
end

function judgeone(mm, c, probes, r1, r2, ex, cm, final)
    kind = Symbol(c["kind"])
    best = something(r2, r1)
    t0, t1 = r1.meta["tStart"], r1.meta["tStop"]
    a, b = get(c, "from", t0), get(c, "to", t1)
    try
        (a < t0 || b > t1) && throw(Unevaluated("invalid",
            "the window $(short(a))–$(short(b)) s reaches beyond the run, $(short(t0))–$(short(t1)) s"))
        if kind in TRACEKINDS
            q = probes[c["id"]]
            q isa Unevaluated && throw(q)
            unit = get(c, "unit", "")
            timelike = kind in (:settling, :rise)
            k = 1.0
            if !isempty(unit) && !isempty(q.unit) && kind !== :integral
                k = try
                    unitfactor(q.unit, string(unit))
                catch err
                    err isa ArgumentError || rethrow()
                    throw(Unevaluated("invalid", "the check is in $unit but $(c["signal"]) is in $(q.unit)"))
                end
            end
            take(r) = (v = evaluate(q, r); k == 1 ? v : v .* k)
            x, at = measure(kind, c, best.t, take(best), a, b)
            u = 0.0
            if r2 !== nothing || !(r1.meta["solver"] == "energy balance")
                y, _ = measure(kind, c, thinned(best.t, take(best))..., a, b)
                u = max(u, spread(x, y))
            end
            r2 === nothing ||
                (u = max(u, spread(x, measure(kind, c, r1.t, take(r1), a, b)[1])))
            shown = timelike ? "s" :
                    kind === :overshoot ? "%" :
                    isempty(unit) ? (kind === :integral ? "" : q.unit) : unit
            kind === :variation ||
                return conclude(mm, c, kind, x, 2u, at, shown, best, cm, (a, b))
            lo, hi = extrema(window(best.t, take(best), a, b)[2])
            return conclude(mm, c, kind, x, 2u, at, shown, best, cm, (a, b);
                note = "$(short(lo)) to $(short(hi))", size = max(abs(lo), abs(hi)))
        elseif kind === :energy
            unit = string(get(c, "unit", "J"))
            dimension(unit) == "energy" ||
                throw(Unevaluated("invalid", "an energy check needs a unit of energy, not $unit"))
            f(r) = ledgerquantity(r, string(c["quantity"])) * unitfactor("J", unit)
            return conclude(
                mm, c, kind, f(best), r2 === nothing ? 0.0 : 2spread(f(r2), f(r1)),
                nothing, unit, best, cm, (a, b))
        elseif kind === :energy_balance
            haskey(best.ledger, "relativeResidual") || throw(Unevaluated("invalid",
                "no block in this model exchanges energy, so there is no balance to check"))
            c2 = haskey(c, "limit") ? c : merge(c, Dict{String, Any}("limit" => 1e-6))
            return conclude(mm, c2, kind, best.ledger["relativeResidual"],
                0.0, nothing, "", best, cm, (a, b))
        elseif kind === :events
            pat = lowercase(string(get(c, "match", "")))
            hits = [q
                    for q in best.events
                    if a <= q.t <= b && occursin(pat, lowercase(q.block * " " * q.message))]
            n1 = count(
                q -> a <= q.t <= b &&
                     occursin(pat, lowercase(q.block * " " * q.message)), r1.events)
            return conclude(mm,
                c,
                kind,
                Float64(length(hits)),
                Float64(abs(n1 - length(hits))),
                isempty(hits) ? nothing :
                hits[min(end, max(1, Int(floor(c["limit"])) + 1))].t,
                "",
                best,
                cm,
                (a, b))
        elseif kind === :stable
            cm === nothing &&
                throw(Unevaluated("inconclusive", "the energy-dispatch level has no dynamics to judge"))
            x, u, at, note = stabilityof(
                cm, ex, get(c, "at", nothing), get(c, "limit", 0.0), final)
            return conclude(mm, c, kind, x, u, at, "", best, cm, (a, b); note)
        else
            cm === nothing &&
                throw(Unevaluated("inconclusive", "the energy-dispatch level has no dynamics to judge"))
            return conclude(mm, c, kind,
                loopmargin(mm, ex, kind, string(c["signal"]), get(c, "at", "steady")),
                0.0, nothing, kind === :phase_margin ? "deg" : "dB", best, cm, (a, b))
        end
    catch err
        err isa Unevaluated &&
            return verdict(c, err.status, "message" => stopped(capital(err.message)))
        err isa ModelError && return verdict(c,
            "invalid",
            "message" =>
                err.diagnostics[1].message *
                (isempty(err.diagnostics[1].hint) ? "" : " " * err.diagnostics[1].hint))
        rethrow()
    end
end
stopped(s) = endswith(s, r"[.?!]") ? s : s * "."
capital(s) = isempty(s) ? s : uppercase(first(s)) * s[nextind(s, 1):end]
spread(a, b) = isfinite(a) && isfinite(b) ? abs(a - b) : a == b ? 0.0 : Inf

function ledgerquantity(r, q)
    isempty(r.ledger) &&
        throw(Unevaluated("invalid", "no block in this model exchanges energy"))
    q in ("unserved", "curtailed", "loss", "input", "served", "export", "storedChange") &&
        return Float64(r.ledger[q])
    if endswith(q, ".stored")
        rows = [s["change"] for s in r.ledger["stores"] if s["block"] == q[1:(end - 7)]]
        isempty(rows) || return sum(rows)
    end
    throw(Unevaluated("invalid",
        "there is no energy quantity \"$q\"; use unserved, curtailed, loss, input, served, export, storedChange, or one of $(join(unique(s["block"] * ".stored" for s in r.ledger["stores"]), ", "))"))
end

function conclude(mm, c, kind, x, u, at, unit, r, cm, win; note = "", size = 0.0)
    mg = margin(kind, c, x)
    # Rounding: a value computed from numbers of this size cannot be known better than this. A value that sits
    # on its limit to within rounding meets it, as when a controller limited to 24 V must not exceed 24 V.
    # An infinite value, such as the settling time of a signal that never settles, has no rounding to allow for.
    ulp = !isfinite(x) ? 0.0 :
          64eps(Float64) * (abs(x) + size +
           maximum(abs(get(c, k, 0.0)) for k in ("limit", "lower", "upper", "target")))
    status = isnan(mg) ? "invalid" :
             kind !== :stable && abs(mg) <= ulp && u <= ulp ? "passed" :
             mg > u ? "passed" : mg < -u ? "failed" : "inconclusive"
    kind in (:events, :energy_balance) || (u = max(u, isfinite(x) ? ulp : 0.0))
    span = kind === :between ? (c["upper"] - c["lower"]) / 2 :
           kind === :final ? c["tolerance"] :
           max(abs(get(c, "limit", get(c, "upper", get(c, "lower", 0.0)))), 1e-300)
    blocks, evs = String[], Any[]
    if status != "passed"
        cm === nothing || isempty(get(c, "signal", "")) ||
            (blocks = upstream(cm, string(c["signal"]), asdict(get(c, "where", nothing))))
        if at !== nothing
            w = 0.05 * (win[2] - win[1])
            near = [q for q in r.events if at - w <= q.t <= at + w / 10]
            evs = [Dict{String, Any}("t" => q.t, "block" => q.block, "message" =>
                       q.message) for q in last(near, 5)]
        end
    end
    return verdict(c, status, "measured" => finite(x), "margin" => finite(mg),
        "relativeMargin" => isfinite(mg) ? mg / span : -1.0, "uncertainty" => finite(u),
        "at" => at, "unit" => unit, "blocks" => blocks, "events" => evs,
        "message" => sentence(kind, c, x, mg, u, at, unit, status, note))
end

function sentence(kind, c, x, mg, u, at, unit, status, note)
    s = get(c, "signal", "")
    U = isempty(unit) ? "" : unit == "%" ? " %" : " " * unit
    T = at === nothing ? "" : " at t = $(short(at)) s"
    lim = get(c, "limit", get(c, "upper", nothing))
    body = kind === :maximum ? "$s peaks at $(short(x))$U$T; the limit is $(short(lim))$U" :
           kind === :minimum ?
           "$s falls to $(short(x))$U$T; it must stay above $(short(lim))$U" :
           kind === :magnitude ?
           "|$s| reaches $(short(x))$U$T; the limit is $(short(lim))$U" :
           kind === :between ?
           "$s comes closest to a limit$T with $(short(x))$U; the range is $(short(c["lower"]))–$(short(c["upper"]))$U" :
           kind === :variation ?
           "$s varies by $(short(x))$U, from $note$U; $(short(lim))$U is allowed" :
           kind === :reach ?
           "$s reaches at most $(short(x))$U$T; it has to reach $(short(lim))$U" :
           kind === :final ?
           "$s ends at $(short(x))$U; the target is $(short(c["target"])) ± $(short(c["tolerance"]))$U" :
           kind === :settling ?
           (isfinite(x) ?
            "$s settles within $(short(c["tolerance"])) of $(short(c["target"])) after $(short(x)) s; $(short(lim)) s are allowed" :
            "$s is still outside $(short(c["target"])) ± $(short(c["tolerance"])) at the end of the window") :
           kind === :overshoot ?
           "$s overshoots its target by $(short(x)) %$T; $(short(lim)) % is allowed" :
           kind === :rise ?
           (isfinite(x) ? "$s rises in $(short(x)) s; $(short(lim)) s are allowed" :
            "$s never covers 90 % of the way to $(short(c["target"]))") :
           kind === :reference ?
           "$s differs from the reference by at most $(short(x))$U$T; $(short(lim))$U is allowed" :
           kind === :energy ? "$(c["quantity"]) is $(short(x))$U" * bounds(c, U) :
           kind === :energy_balance ?
           "$(short(x)) of the energy handled is unaccounted for; $(short(lim)) is allowed" :
           kind === :events ? "$(Int(x)) matching events; $(short(lim)) are allowed" :
           kind === :stable ?
           (status == "passed" ? "disturbances die out: " :
            "disturbances do not die out as required: ") * note :
           kind === :phase_margin ?
           "the phase margin at $s is $(short(x))°; at least $(short(lim))° is required" :
           kind === :gain_margin ?
           "the gain margin at $s is $(short(x)) dB; at least $(short(lim)) dB is required" :
           "the $(kind === :rms ? "RMS value" : String(kind)) of $s is $(short(x))$U" *
           bounds(c, U)
    tail = status == "inconclusive" ?
           " The margin of $(short(mg)) is smaller than the numerical uncertainty of $(short(u)), so this cannot be decided. Tighten the tolerances, or question a design that depends on it." :
           ""
    return (startswith(body, s) && !isempty(s) ? body : capital(body)) * "." * tail
end
function bounds(c, U)
    haskey(c, "lower") && haskey(c, "upper") ?
    "; it must lie in $(short(c["lower"]))–$(short(c["upper"]))$U" :
    haskey(c, "lower") ? "; it must be at least $(short(c["lower"]))$U" :
    "; the limit is $(short(get(c, "limit", get(c, "upper", 0.0))))$U"
end

"Blocks that feed a signal, nearest first."
function upstream(cm::Compiled, signal, where = Dict{String, Any}(); most = 8)
    names = try
        probe(signal, where, cm).names
    catch err
        err isa ModelError ? String[] : rethrow()
    end
    starts = unique(cm.signals[cm.index[n]].path for n in names)
    feeds = Dict{String, Vector{String}}()
    for ((path, _), (sp, _)) in cm.flat.driver
        push!(get!(feeds, path, String[]), sp)
    end
    out, queue, seen = String[], collect(String, starts), Set{String}()
    while !isempty(queue) && length(out) < most
        p = popfirst!(queue)
        (p in seen || startswith(p, "circuit#")) && continue
        push!(seen, p)
        (startswith(p, "shaft#") || startswith(p, "node#")) || push!(out, p)          # shafts and nodes are made by the compiler: look through them
        append!(queue, sort(unique(get(feeds, p, String[]))))
    end
    return out
end

# ---------------------------------------------------------------- the result document

const STATUSORDER = Dict("invalid" => 4, "failed" => 3, "inconclusive" => 2, "passed" => 1)
worst(statuses) = isempty(statuses) ? "invalid" : argmax(s -> STATUSORDER[s], statuses)

function result(m, e, scen, problems, detail, seconds)
    allchecks = [c for s in scen for c in s["checks"]]
    status = !isempty(problems) ?
             (any(p -> p["code"] == "cancelled", problems) ? "cancelled" : "invalid") :
             worst([c["status"] for c in allchecks])
    rows = Dict{String, Any}[]
    for (j, c) in enumerate(e["checks"])
        isempty(scen) &&
            (push!(rows, verdict(c, "invalid", "message" => "Not evaluated.")); continue)
        # the scenario that comes closest to breaking the check, or breaks it most
        k = argmax(
            i -> (q = scen[i]["checks"][j];
                (STATUSORDER[q["status"]], -something(q["relativeMargin"], -Inf))),
            eachindex(scen))
        push!(rows,
            merge(scen[k]["checks"][j],
                Dict{String, Any}("scenario" => scen[k]["id"], "set" => scen[k]["set"],
                    "passedIn" => count(s -> s["checks"][j]["status"] == "passed", scen),
                    "of" => length(scen))))
    end
    counter = nothing
    if status in ("failed", "inconclusive", "invalid") && !isempty(scen)
        r = argmax(q -> (STATUSORDER[q["status"]], -something(q["relativeMargin"], -Inf)), rows)
        s = scen[findfirst(q -> q["id"] == r["scenario"], scen)]
        r["status"] == "passed" || (counter = Dict{String, Any}(
            "check" => r["id"], "scenario" => s["id"], "set" => s["set"],
            "message" => r["message"], "at" => r["at"]))
    end
    summary = !isempty(problems) ? join((p["message"] for p in problems), " ") :
              "$(count(r -> r["status"] == "passed", rows)) of $(length(rows)) checks pass in $(length(scen) == 1 ? "the scenario" : "all $(length(scen)) scenarios")."
    d = Dict{String, Any}("format" => RESULT_FORMAT, "formatVersion" => 1,
        "status" => status, "summary" => summary, "problems" => problems,
        "checks" => rows, "counterexample" => counter,
        "model" =>
            Dict{String, Any}("id" => m.id, "name" => m.name, "digest" => mathdigest(m)), "experiment" =>
            Dict{String, Any}("name" => get(e, "name", ""), "digest" =>
                experimentdigest(e)),
        "scenarios" => length(scen), "versions" => versions(), "seconds" => seconds)
    d["evidence"] = first(
        digest(string(d["model"]["digest"], d["experiment"]["digest"], canonical(d["versions"]))),
        16)
    detail && (d["detail"] = scen)
    return d
end

"Does a result still describe this model and experiment? Returns the reasons why not."
function stale(res, m::Model, e = nothing)
    why = String[]
    res["model"]["digest"] == mathdigest(m) || push!(why, "the model has changed since")
    e === nothing || res["experiment"]["digest"] == experimentdigest(parseexperiment(e)) ||
        push!(why, "the checks have changed since")
    get(res["versions"], "OpenDynamics", "") == versions()["OpenDynamics"] ||
        push!(why, "it was produced by another version")
    return why
end

"What was loosened, removed or added between two experiments. A reviewer sees this next to any claimed improvement."
function compareexperiments(old, new)
    a, b = parseexperiment(old), parseexperiment(new)
    ca, cb = Dict(c["id"] => c for c in a["checks"]),
    Dict(c["id"] => c for c in b["checks"])
    out = Dict{String, Any}[]
    note(id, change, msg) = push!(out, Dict{String, Any}("check" => id, "change" => change, "message" =>
        msg))
    for id in sort!(collect(keys(ca)))
        haskey(cb, id) || (note(id, "removed", "The check \"$id\" was removed."); continue)
        p, q = ca[id], cb[id]
        p == q && continue
        ks = sort!([k
                    for k in union(keys(p), keys(q))
                    if get(p, k, nothing) != get(q, k, nothing) && k != "title"])
        isempty(ks) && continue
        looser = p["kind"] != q["kind"] || get(p, "signal", "") != get(q, "signal", "") ?
                 "changed" : loosened(p, q)
        note(id,
            looser,
            "The check \"$id\" was $looser: " *
            join(
                ("$k from $(short(get(p, k, "none"))) to $(short(get(q, k, "none")))"
                for k in ks), ", ") * ".")
    end
    for id in sort!(collect(keys(cb)))
        haskey(ca, id) || note(id, "added", "The check \"$id\" was added.")
    end
    for k in ("run", "scenarios", "vary", "tunable", "protected", "samples")
        get(a, k, nothing) == get(b, k, nothing) ||
            note("", "changed", "\"$k\" was changed.")
    end
    return out
end
function loosened(p, q)
    kind = Symbol(p["kind"])
    up = kind in (:minimum, :reach, :phase_margin, :gain_margin) ? -1 : 1
    votes = Int[]
    function d(k, s)
        x, y = get(p, k, nothing), get(q, k, nothing)
        x isa Real && y isa Real && x != y ? push!(votes, sign(y - x) * s) :
        (x === nothing) != (y === nothing) && push!(votes, 0)
    end
    d("limit", up)
    d("upper", 1)
    d("lower", -1)
    d("tolerance", 1)
    d("from", 1)
    d("to", -1)
    get(p, "target", 0) == get(q, "target", 0) || push!(votes, 0)
    return !isempty(votes) && all(>(0), votes) ? "loosened" :
           !isempty(votes) && all(<(0), votes) ? "tightened" : "changed"
end
