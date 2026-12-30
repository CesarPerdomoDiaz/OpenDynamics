# Fitting: which parameter values make the model reproduce recorded data, how sure can one be of them, and does
# the model explain the data at all? Weighted least squares with a Levenberg-Marquardt search from several starts.

struct Recording
    t::Vector{Float64}
    names::Vector{String}
    units::Vector{String}
    cols::Vector{Vector{Float64}}       # NaN where a reading is missing
    notes::Vector{String}
end

"One line of a CSV file as fields. Quotes may hold separators; two quotes in a row stand for one."
function csvfields(line, sep)
    out, buf, quoted, was = String[], IOBuffer(), false, false
    for c in line
        if c == '"'
            quoted && (was = true)
            quoted || (was && print(buf, '"'); was = false)
            quoted = !quoted
        elseif c == sep && !quoted
            push!(out, strip(String(take!(buf))))
            was = false
        else
            print(buf, c)
            was = false
        end
    end
    push!(out, strip(String(take!(buf))))
    return out
end

"""
    readrecording(text)

Read measured data from CSV text. The first line names the columns, the first column is the time: seconds, a time of
day or a date and time. A unit may follow a name in brackets, as in `speed [rpm]`. Lines starting with `#` are skipped.
Columns are separated by commas, or by semicolons or tabs, in which case numbers may have a decimal comma. Empty fields
are missing readings. Times that go back are an error. Of a repeated time, as an export writes it at a jump, the last line
counts, and the result says so.
"""
function readrecording(text::AbstractString)
    bad(msg; hint = "") = fail("bad-data", msg; hint)
    lines = [String(strip(l, ['\ufeff', ' ', '\r'])) for l in eachsplit(String(text), '\n')]
    filter!(l -> !isempty(l) && !startswith(l, '#'), lines)
    length(lines) >= 3 ||
        bad("The data need a line of names and at least two lines of numbers.")
    sep = occursin(';', lines[1]) ? ';' :
          occursin(',', lines[1]) ? ',' :
          occursin('\t', lines[1]) ? '\t' :
          bad("The first line does not name several columns separated by commas, semicolons or tabs.")
    head = csvfields(lines[1], sep)
    all(h -> tryparse(Float64, h) !== nothing, head) &&
        bad("The first line must name the columns."; hint = "For example: time,speed [rpm],current")
    split_(h) = (q = match(r"^(.*\S)\s*\[([^\[\]]*)\]$", h);
        q === nothing || (tryparse(Int, q[2]) !== nothing) ? (h, "") :
        (String(q[1]), String(q[2])))      # x[2] is an element, not a unit
    names, units = first.(split_.(head)), last.(split_.(head))
    allunique(names) ||
        bad("Two columns have the same name: $(first(n for n in names if count(==(n), names) > 1)).")
    number(s) = tryparse(Float64, sep != ',' && !occursin('.', s) ? replace(s, ',' => '.') :
                                  s)
    t, cols, stamps, again = Float64[], [Float64[] for _ in names[2:end]], false, 0
    for (k, l) in enumerate(lines[2:end])
        f = csvfields(l, sep)
        length(f) == length(head) ||
            bad("Line $(k + 1) of the data has $(length(f)) fields, the first line has $(length(head)).")
        x = number(f[1])
        x === nothing && (stamps = true; x = try
            parsetime(f[1])
        catch err
            err isa ArgumentError || rethrow()
            bad("\"$(f[1])\" in line $(k + 1) is not a time.")
        end)
        isfinite(x) || bad("Line $(k + 1) has no time.")
        isempty(t) || x >= t[end] ||
            bad("The times must increase: \"$(f[1])\" in line $(k + 1) lies before the one above it.")
        if !isempty(t) && x == t[end]
            again += 1
            pop!(t)
            foreach(pop!, cols)
        end
        push!(t, x)
        for (j, s) in enumerate(f[2:end])
            v = isempty(s) || lowercase(s) in ("nan", "na", "null") ? NaN : number(s)
            v === nothing &&
                bad("\"$s\" in line $(k + 1), column $(names[j+1]), is not a number.")
            push!(cols[j], v)
        end
    end
    stamps ? (t .-= t[1]) :
    isempty(units[1]) || (t .*= try
        unitfactor(units[1], "s")
    catch err
        err isa ArgumentError || rethrow()
        bad("The time is given in \"$(units[1])\", which is no unit of time.")
    end)
    length(t) >= 2 || bad("The data hold fewer than two different times.")
    return Recording(t,
        names[2:end],
        units[2:end],
        cols,
        again == 0 ? String[] :
        ["$again times are repeated in the data. The last reading of each was used."])
end
"Data given in place: {\"t\": [...], \"columns\": {\"speed\": [...]}, \"units\": {\"speed\": \"rpm\"}}. `null` is a missing reading."
function inlinerecording(d)
    bad(msg) = fail("bad-data",
        msg;
        hint = "Give {\"t\": [0, 1], \"columns\": {\"speed\": [0, 5]}}, or the path of a CSV file.")
    strictkeys(d, ["t", "columns", "units"], "The data")
    list(v, what) = v isa AbstractVector &&
                    all(x -> x === nothing || x isa Real && !(x isa Bool), v) ?
                    Float64[x === nothing ? NaN : Float64(x) for x in v] :
                    bad("$what must be a list of numbers.")
    t, c, u = list(get(d, "t", nothing), "\"t\""), get(d, "columns", nothing),
    asdict(get(d, "units", nothing))
    c isa AbstractDict && !isempty(c) || bad("The data have no columns.")
    length(t) >= 2 && all(isfinite, t) && all(>(0), diff(t)) ||
        bad("\"t\" needs two or more increasing times.")
    ks = sort!(String.(collect(keys(c))))
    cols = [list(c[k], "\"$k\"") for k in ks]
    all(v -> length(v) == length(t), cols) ||
        bad("Every column needs as many values as there are times.")
    return Recording(t, ks, String[string(get(u, k, "")) for k in ks], cols, String[])
end

# ---------------------------------------------------------------- the search

"""
Least squares by Levenberg and Marquardt inside the unit box. `f` takes a list of points and returns the list of their
residual vectors, computed side by side, `nothing` where the model cannot run. `step[j](z)` is the step for the derivative.
Returns the point, its residuals and the derivatives there.
"""
function leastsquares(f, z0, step, stop; most = 40)
    cost(r) = r === nothing || !all(isfinite, r) ? Inf : sum(abs2, r)
    n, z = length(z0), copy(z0)
    r = only(f([z]))
    c, λ = cost(r), 1e-3
    J = zeros(0, n)
    isfinite(c) || return z, r, J
    moved(j, d) = (q = copy(z); q[j] = clamp(q[j] + d, 0.0, 1.0); q)
    function slopes()
        hs = [step[j](z[j]) for j in 1:n]
        up, dn = [moved(j, hs[j]) for j in 1:n], [moved(j, -hs[j]) for j in 1:n]
        rs = f([up; dn])
        A = zeros(length(r), n)
        for j in 1:n
            a, b = (rs[j] === nothing ? r : rs[j]), (rs[n + j] === nothing ? r : rs[n + j])
            d = (rs[j] === nothing ? z[j] : up[j][j]) -
                (rs[n + j] === nothing ? z[j] : dn[j][j])
            d == 0 || (A[:, j] .= (a .- b) ./ d)
        end
        return A
    end
    for _ in 1:most
        J = slopes()
        g = J' * r
        free = [j for j in 1:n if !(z[j] <= 0 && g[j] >= 0 || z[j] >= 1 && g[j] <= 0)]
        (isempty(free) || stop()) && return z, r, J
        H = J[:, free]' * J[:, free]
        D = Diagonal(max.(diag(H), 1e-12 * max(maximum(diag(H)), 1e-300)))
        better, small = false, false
        while !better && λ < 1e12 && !stop()
            λs = λ .* (0.1, 10.0, 1e3)
            trials = map(λs) do l
                q = copy(z)
                q[free] .-= (H + l * D) \ g[free]
                clamp.(q, 0.0, 1.0)
            end
            rs = f(collect(trials))
            k = argmin(cost.(rs))
            c2 = cost(rs[k])
            if c2 < c
                small = c - c2 <= 1e-10 * c && maximum(abs, trials[k] .- z) < 1e-6
                z, r, c, λ, better = trials[k], rs[k], c2, max(λs[k], 1e-12), true
            else
                λ *= 1e5
            end
        end
        (!better || small || c == 0) && return z, r, slopes()
    end
    return z, r, slopes()
end

"Half the width of a 95 % interval in standard deviations, for this many degrees of freedom (Cornish-Fisher expansion)."
function student(ν)
    (x = 1.959964;
        x + (x^3 + x) / 4ν + (5x^5 + 16x^3 + 3x) / (96ν^2) +
        (3x^7 + 19x^5 + 17x^3 - 15x) / (384ν^3))
end

"Share of what remains that follows a pattern: the correlation of each difference with the next one."
function patterned(r)
    length(r) >= 8 || return 0.0
    m = sum(r) / length(r)
    s = sum(abs2, r .- m)
    return s == 0 ? 0.0 : sum((r[k] - m) * (r[k + 1] - m) for k in 1:(length(r) - 1)) / s
end

"All that stays the same during one fit. Kept apart from the functions below so that runs side by side share nothing they write to."
struct Fitting
    model::Model
    settings::Dict{String, Any}
    t::Vector{Float64}
    keys::Vector{String}
    spans::Vector{Span}
    columns::Vector{String}
    shown::Vector{String}               # signal or formula of each column
    probes::Vector{Probe}
    record::Vector{String}
    rows::Vector{Vector{Int}}           # readings present in each column
    obs::Vector{Vector{Float64}}
    noise::Vector{Float64}              # known, or the spread of the column to start with
    spread::Vector{Float64}
    known::Bool
    cancel::Threads.Atomic{Bool}
    used::Threads.Atomic{Int}
    trouble::Vector{String}
    guard::ReentrantLock
end
struct Solution
    idx::Vector{Int}
    z::Vector{Float64}
    r::Vector{Float64}
    J::Matrix{Float64}
    noise::Vector{Float64}
    values::Vector{Float64}
end
rms(x) = sqrt(sum(abs2, x) / length(x))
sumsq(r) = r === nothing || !all(isfinite, r) ? Inf : sum(abs2, r)
readings(F::Fitting) = sum(length, F.obs)
"The part of a residual vector that belongs to column `c`."
function column(F::Fitting, r, c)
    (a = sum(length, @view F.obs[1:(c - 1)]; init = 0);
        @view r[(a + 1):(a + length(F.obs[c]))])
end

"The compared signals at the times of the readings for one set of values, or nothing where the model cannot run."
function shown(F::Fitting, values)
    Threads.atomic_add!(F.used, 1)
    note(msg) = (lock(() -> (empty!(F.trouble); push!(F.trouble, msg)), F.guard); nothing)
    try
        r = Base.invokelatest(
            simulate, Base.invokelatest(compile, withparams(F.model, values)),
            F.settings; keep = F.record, at = F.t, cancel = F.cancel)
        r.status === :success && length(r.t) == length(F.t) || return note(r.message)
        return Vector{Float64}[Base.invokelatest(evaluate, F.probes[c], r)[F.rows[c]]
                               for c in eachindex(F.probes)]
    catch err
        err isa ModelError || rethrow()
        return note(err.diagnostics[1].message)
    end
end
function stack(F::Fitting, y, noise)
    reduce(vcat, [(y[c] .- F.obs[c]) ./ noise[c] for c in eachindex(F.obs)])
end
function residuals(F::Fitting, points, idx, noise)
    found = Vector{Any}(nothing, length(points))
    overthreads(length(points)) do i
        F.cancel[] && return
        y = shown(F,
            Dict{String, Any}(F.keys[idx[j]] => inside(F.spans[idx[j]], points[i][j])
            for j in eachindex(idx)))
        y === nothing || (found[i] = stack(F, y, noise))
    end
    return found
end
"A change of a thousandth of the value itself, whatever the range, as a fraction of the range."
function derivativestep(s::Span)
    z -> s.log ? 1e-3 / log(s.hi / s.lo) :
         max(1e-3 * abs(inside(s, z)), 1e-6 * (s.hi - s.lo)) / (s.hi - s.lo)
end

"Fit the parameters `idx` together, from the best of the points already `seen` as (point, sum of squares)."
function solve(F::Fitting, idx, seen)
    steps, stop = [derivativestep(F.spans[j]) for j in idx], () -> F.cancel[]
    starts = Vector{Float64}[]
    for (z, c) in sort(seen; by = last)            # the best starts that are not next to each other
        isfinite(c) || break
        all(s -> maximum(abs, s .- z) > 0.12, starts) && push!(starts, z)
        length(starts) == (length(idx) == 1 ? 2 : 3) && break
    end
    isempty(starts) && return nothing
    noise = copy(F.noise)
    found = [leastsquares(q -> residuals(F, q, idx, noise), s, steps, stop) for s in starts]
    z, r, J = found[argmin([sumsq(q[2]) for q in found])]
    isfinite(sumsq(r)) || return nothing
    if !F.known && length(F.obs) > 1             # the noise of a column is what remains of it: weigh the columns accordingly
        for _ in 1:8
            now_ = [max(rms(column(F, r, c)) * noise[c], 1e-7 * F.spread[c])
                    for c in eachindex(F.obs)]
            all(abs.(now_ ./ noise .- 1) .< 0.01) && break
            noise = now_
            weights = copy(now_)
            z, r, J = leastsquares(q -> residuals(F, q, idx, weights), z, steps, stop)
            isfinite(sumsq(r)) || return nothing
        end
    end
    return Solution(
        idx, z, r, J, noise, [inside(F.spans[idx[j]], z[j]) for j in eachindex(idx)])
end
"Size of the remaining differences: relative to the noise where it is known, else to the spread of each column."
function misfit(F::Fitting, s::Solution)
    F.known ? rms(s.r) :
    exp(sum(length(F.obs[c]) *
            log(max(rms(column(F, s.r, c)) * s.noise[c] / F.spread[c], 1e-300))
    for c in eachindex(F.obs)) / readings(F))
end

"How sure one can be of a solution, and how well it explains each column."
function describe(F::Fitting, s::Solution)
    p, dof = length(s.idx), max(readings(F) - length(s.idx), 1)
    s2 = F.known ? 1.0 : sum(abs2, s.r) / dof
    A = svd(s.J)
    smax = maximum(A.S; init = 0.0)
    weak = [k for k in 1:p if A.S[k] <= 1e-4 * smax || smax == 0]
    C = A.V * Diagonal([k in weak ? 0.0 : s2 / A.S[k]^2 for k in 1:p]) * A.V'
    blind = [j
             for j in 1:p
             if smax == 0 || norm(@view s.J[:, j]) <= 1e-9 * max(smax, norm(s.r))]
    loose = [j for j in 1:p if j in blind || any(k -> abs(A.V[j, k]) > 0.1, weak)]
    half = Union{Nothing, Float64}[]
    for j in 1:p
        sp, v = F.spans[s.idx[j]], s.values[j]
        h = (F.known ? 1.959964 : student(dof)) * sqrt(max(C[j, j], 0.0)) *
            (sp.log ? abs(v) * log(sp.hi / sp.lo) : sp.hi - sp.lo)
        push!(half, j in loose ? nothing : h)
        j in loose || h < (sp.log ? abs(v) : (sp.hi - sp.lo) / 2) || push!(loose, j)      # so wide that it says nothing either
    end
    columns = map(eachindex(F.obs)) do c
        d = column(F, s.r, c) .* s.noise[c]
        share, few, tiny = patterned(d), max(0.3, 4 / sqrt(length(d))),
        rms(d) <= 1e-3 * F.spread[c]
        Dict{String, Any}("column" => F.columns[c], "signal" => F.shown[c],
            "unit" => F.probes[c].unit, "points" => length(d), "rms" => rms(d),
            "noise" => F.known ? s.noise[c] : nothing, "spread" => F.spread[c],
            "pattern" => share, "explained" =>
                tiny ||
                (F.known ? (rms(d) / s.noise[c])^2 <= max(1.25, 1 + 5sqrt(2 / length(d))) :
                 share <= few))
    end
    return (; half, loose = sort!(loose), blind, columns,
        explained = all(c -> c["explained"], columns), cov = C)
end

"""
    fitdata(model, data, ranges; signals, noise, set, settings, each=false, seed=1)

Find parameter values with which the model reproduces recorded data. `data` is CSV text or a dictionary with "t" and
"columns"; `ranges` maps parameters to `[lowest, highest]`, or lists parameters, which then may change by a factor of 5
either way. `signals` maps a column to a signal or a formula; columns named like a signal need no entry. `noise` maps
every column to the standard deviation of its noise, in the unit of the column, where it is known.

The result gives each value with a 95 % interval, says whether the data determine it, and whether the model explains the
data: whether the remaining differences are no larger than the noise, or, where that is not known, follow no pattern.
With `each=true` every parameter is fitted alone, all others as in the model, and the parameters are ranked: which single
change explains the data?

The interval holds for a right model and independent random noise. The model is not changed.
"""
function fitdata(m::Model, data, ranges; signals = Dict{String, Any}(),
        noise = Dict{String, Any}(), set = Dict{String, Any}(),
        settings = Dict{String, Any}(), each::Bool = false, seed::Int = 1,
        traces::Bool = false, cancel = Threads.Atomic{Bool}(false), progress = nothing)
    rec = data isa Recording ? data :
          data isa AbstractDict ? inlinerecording(data) : readrecording(data)
    m = withparams(m, asdict(set))
    F = fitting(m, rec, ranges, asdict(signals), asdict(noise),
        merge(m.experiment, asdict(settings)), each, cancel)
    n = length(F.keys)
    start = Float64[paramat(m, k) for k in F.keys]
    report(f) = progress === nothing || progress(f)
    "Sums of squares at many points, side by side: (parameters, point) pairs."
    function survey(jobs, share)
        sums = Vector{Float64}(undef, length(jobs))
        overthreads(length(jobs)) do i
            sums[i] = F.cancel[] ? Inf :
                      sumsq(only(residuals(F, [jobs[i][2]], jobs[i][1], F.noise)))
            i % 10 == 0 && report(share * i / length(jobs))
        end
        return sums
    end
    notes = copy(rec.notes)
    before = shown(F, Dict{String, Any}())
    lost = sum(length(F.t) - length(i) for i in F.rows)
    lost > 0 && push!(notes, "$lost missing readings were left out.")
    outside = [F.keys[j] for j in 1:n if !(F.spans[j].lo <= start[j] <= F.spans[j].hi)]
    isempty(outside) ||
        push!(notes, "$(join(outside, ", ")) started outside the range given.")
    base = Dict{String, Any}(
        "start" => Dict{String, Any}(F.keys[j] => start[j] for j in 1:n),
        "readings" => readings(F), "model" => mathdigest(m), "seed" => seed)
    if each
        jobs = [([j], [z]) for j in 1:n
                for z in [range(0.02, 0.98; length = 12); place(F.spans[j], start[j])]]
        costs = survey(jobs, 0.6)
        slots, done = Vector{Any}(nothing, n), Threads.Atomic{Int}(0)
        overthreads(n) do j
            slots[j] = F.cancel[] ? nothing :
                       solve(F, [j], [(jobs[i][2], costs[i])
                                      for i in eachindex(jobs) if jobs[i][1] == [j]])
            report(0.6 + 0.4 * (Threads.atomic_add!(done, 1) + 1) / n)
        end
        have = sort!(Solution[s for s in slots if s !== nothing]; by = s -> misfit(F, s))
    else
        points = Vector{Float64}[place.(F.spans, start)]
        if n == 1
            append!(points, [[q] for q in 0.02:0.08:0.98])
        else            # every range is covered evenly in each parameter
            rng, count_ = Xoshiro(seed), clamp(8n, 16, 64)
            orders = [randperm(rng, count_) for _ in 1:n]
            append!(points, [[(orders[j][k] - rand(rng)) / count_ for j in 1:n]
                             for k in 1:count_])
        end
        all_ = collect(1:n)
        costs = survey([(all_, z) for z in points], 0.4)
        s = solve(F, all_, collect(zip(points, costs)))
        have = s === nothing ? Solution[] : [s]
    end
    if isempty(have) || F.cancel[]
        return merge(base,
            Dict{String, Any}("status" => F.cancel[] ? "cancelled" : "no-run",
                "message" =>
                    F.cancel[] ? "Cancelled." :
                    "The model could not run with any of the values tried: $(join(F.trouble))",
                "set" => Dict{String, Any}(),
                "notes" => notes,
                "evaluations" => F.used[],
                "edits" => Any[]))
    end
    best = have[1]
    d = describe(F, best)
    said = each ? rankingtext(F, have, d, start, notes) : solutiontext(F, best, d, notes)
    F.known || push!(notes,
        "The noise was estimated from what remains. If you know it, state it: only then can the size of the remaining differences be judged.")
    d.explained ||
        push!(notes, "The intervals are too narrow when the model does not explain the data.")
    for (c, row) in enumerate(d.columns)
        row["rmsBefore"] = before === nothing ? nothing : rms(before[c] .- F.obs[c])
    end
    values = Dict{String, Any}(F.keys[best.idx[j]] => best.values[j]
    for j in eachindex(best.idx))
    out = merge(base,
        said,
        Dict{String, Any}("set" => values,
            "uncertainty" => Dict{String, Any}(F.keys[best.idx[j]] => d.half[j]
            for j in eachindex(best.idx)),
            "columns" => d.columns,
            "explained" => d.explained,
            "misfit" => misfit(F, best), "misfitBefore" =>
                before === nothing || !F.known ? nothing : rms(stack(F, before, F.noise)),
            "notes" => notes,
            "edits" => [Dict{String, Any}("op" => "set", "param" => k, "value" =>
                 round(v; sigdigits = 6))
             for (k, v) in sort!(collect(values); by = first)]))
    if traces
        after = shown(F, values)
        thin(x) = x[1:max(1, cld(length(x), 1500)):end]
        out["traces"] = [Dict{String, Any}(
                             "column" => F.columns[c], "unit" => F.probes[c].unit,
                             "t" => thin(F.t[F.rows[c]]), "measured" => thin(F.obs[c]),
                             "before" => before === nothing ? nothing : thin(before[c]),
                             "after" => after === nothing ? nothing : thin(after[c]))
                         for c in eachindex(F.obs)]
    end
    out["evaluations"] = F.used[]
    report(1.0)
    return out
end

"Check a request and put together what stays the same during the fit."
function fitting(m, rec, ranges, chosen, given, ex, each, cancel)
    get(ex, "mode", "dynamic") == "dispatch" &&
        fail("bad-setting", "Fitting needs the dynamic level; this model is set to energy dispatch.")
    wanted = Tuple{String, Span}[]
    if ranges isa AbstractDict
        for (k, r) in sort!(collect(ranges); by = q -> String(q.first))
            r isa AbstractVector && length(r) == 2 &&
            all(q -> q isa Real && isfinite(q), r) && r[1] < r[2] ||
                fail("bad-argument", "The range of \"$k\" must be [lowest, highest].")
            push!(wanted, (String(k), Span(Float64(r[1]), Float64(r[2]))))
        end
    else
        for k in unique(String.(ranges))
            v = paramat(m, k)
            v == 0 &&
                fail("bad-argument", "$k is 0, so a factor of 5 either way means nothing.";
                    hint = "Give its range.")
            push!(wanted, (k, Span(minmax(v / 5, 5v)..., v > 0)))
        end
    end
    isempty(wanted) && fail("bad-argument", "Name at least one parameter to fit.")
    for (k, _) in wanted
        paramat(m, k)
        paramspec(m, k).kind === :int && fail("bad-argument",
            "$k takes whole numbers only, which cannot be fitted by small steps.";
            hint = "Compare the few possible values with sweep or simulate.")
    end
    prepare(m)
    cm = Base.invokelatest(compile, m)
    for k in keys(chosen)
        k in rec.names || fail("bad-argument",
            "The data have no column \"$k\".";
            hint = (s = didyoumean(k, rec.names);
                isempty(s) ? "Columns: $(join(first(rec.names, 20), ", "))." : s))
    end
    use = [j
           for j in eachindex(rec.names)
           if haskey(chosen, rec.names[j]) ||
        (isempty(chosen) && haskey(cm.index, rec.names[j]))]
    isempty(use) && fail("bad-argument",
        "None of the columns is named like a signal of the model.";
        hint = "Say which signal each column shows, for example {\"$(rec.names[1])\": \"block.port\"}. Columns: $(join(first(rec.names, 20), ", ")).")
    names = rec.names[use]
    shows = String[string(get(chosen, k, k)) for k in names]
    probes = Probe[probe(s, Dict{String, Any}(), cm) for s in shows]
    factor = map(use, probes) do j, q
        isempty(rec.units[j]) || isempty(q.unit) ? 1.0 :
        try
            unitfactor(rec.units[j], q.unit)
        catch err
            err isa ArgumentError || rethrow()
            fail("bad-argument",
                "The column \"$(rec.names[j])\" is in $(rec.units[j]), the signal in $(q.unit).")
        end
    end
    rows = [findall(isfinite, rec.cols[j]) for j in use]
    for (k, i) in zip(names, rows)
        length(i) >= 2 || fail("bad-data", "The column \"$k\" has fewer than two readings.")
    end
    obs = Vector{Float64}[rec.cols[j][i] .* f for (j, i, f) in zip(use, rows, factor)]
    sum(length, obs) > (each ? 1 : length(wanted)) ||
        fail("bad-data", "There are only $(sum(length, obs)) readings for $(length(wanted)) parameters.")
    for k in keys(given)
        k in names || fail("bad-argument",
            "Noise is given for \"$k\", which is not among the compared columns.";
            hint = "Compared: $(join(names, ", ")).")
    end
    known = !isempty(given)
    known && for k in names
        get(given, k, nothing) isa Real && isfinite(given[k]) && given[k] > 0 ||
            fail("bad-argument",
                "Give the noise of \"$k\" as a positive standard deviation, or leave the noise out for every column.")
    end
    spread_ = [(a = maximum(abs, y); s = rms(y .- sum(y) / length(y));
                   s > 1e-9 * a ? s : a > 0 ? a : 1.0) for y in obs]      # a column that never moves is weighed by its size, one of zeros by its unit
    # the run that is compared: to the last reading, recorded at the times of the readings
    t0, last_ = Float64(get(ex, "tStart", 0)), rec.t[end]
    rec.t[1] >= t0 - 1e-12 * abs(t0) || fail("bad-data",
        "The data begin at $(short(rec.t[1])) s, before the run does at $(short(t0)) s.";
        hint = "Shift the times of the data, or set tStart.")
    last_ > t0 || fail("bad-data", "The data end before the run begins.")
    stop = get(ex, "solver", "") in ("rk4", "euler") && get(ex, "dt", 0) > 0 ?
           t0 + ceil((last_ - t0) / ex["dt"] - 1e-9) * ex["dt"] :
           max(last_, ceil(last_; sigdigits = 6))
    return Fitting(m, merge(ex, Dict{String, Any}("tStop" => stop)), rec.t,
        first.(wanted), last.(wanted), names, shows, probes,
        unique!(String[q for p in probes for q in p.names]), rows, obs,
        known ? Float64[given[k] * f for (k, f) in zip(names, factor)] : copy(spread_), spread_, known, cancel, Threads.Atomic{Int}(0), String[], ReentrantLock())
end

function unitafter(F::Fitting, j)
    (u = paramspec(F.model, F.keys[j]).unit; isempty(u) || u == "1" ? "" : " " * u)
end
function plusminus(v, h)
    h === nothing ? short(v) : "$(short(v)) ± $(string(round(h; sigdigits=2)))"
end
atedge(z) = z < 1e-4 || z > 1 - 1e-4
function whynot(F::Fitting, columns)
    join(
        (begin
             size_ = "$(short(c["rms"]))$(isempty(c["unit"]) ? "" : " " * c["unit"])"
             F.known ?
             "$(c["column"]) still differs by $size_ RMS, its noise is $(short(c["noise"]))." :
             "$(round(Int, 100 * clamp(c["pattern"], 0, 1))) % of what remains of $(c["column"]) ($size_ RMS) follows a pattern, so it is not noise."
         end
        for c in columns if !c["explained"]),
        " ")
end

"Status and message of a fit of all parameters together. Adds to the notes what limits its value."
function solutiontext(F::Fitting, s::Solution, d, notes)
    n, key = length(s.idx), F.keys
    message = join(
                  ("$(key[j]) = $(plusminus(s.values[j], d.half[j]))$(unitafter(F, j))"
                  for j in 1:n), ", ") * "." *
              (isempty(d.loose) ? "" :
               " The data do not determine $(join(key[d.loose], " and ")).") *
              (d.explained ?
               " With $(n == 1 ? "it" : "them") the model explains the data." :
               " The model does not explain the data fully: $(whynot(F, d.columns))")
    isempty(d.blind) || push!(notes,
        "$(join(key[d.blind], ", ")) $(length(d.blind) == 1 ? "has" : "have") no influence on the compared signals.")
    together = setdiff(d.loose, d.blind)
    length(together) > 1 && push!(notes,
        "Other values of $(join(key[together], " and ")) together give the same signals. Fix one of them, or record a signal or a manoeuvre that tells them apart.")
    for a in 1:n, b in (a + 1):n

        (a in d.loose || b in d.loose || d.cov[a, a] <= 0 || d.cov[b, b] <= 0) && continue
        ρ = d.cov[a, b] / sqrt(d.cov[a, a] * d.cov[b, b])
        abs(ρ) > 0.95 && push!(notes,
            "The errors of $(key[a]) and $(key[b]) go together (correlation $(round(ρ; digits=3))): the data determine a combination of them much better than either one.")
    end
    edge = [key[j] for j in 1:n if atedge(s.z[j])]
    isempty(edge) ||
        push!(notes, "$(join(edge, ", ")) ended at the edge of the range; a wider range might do better.")
    return Dict{String, Any}(
        "status" =>
            !isempty(d.loose) ? "undetermined" : d.explained ? "fitted" : "unexplained",
        "message" => message)
end
"Status, message and table of parameters fitted one at a time, best first."
function rankingtext(F::Fitting, have, d, start, notes)
    best = have[1]
    # by how much less likely the data are than under the best one: twice the difference of the log-likelihoods
    behind(s) = F.known ? sum(abs2, s.r) - sum(abs2, best.r) :
                2readings(F) * log(misfit(F, s) / misfit(F, best))
    rows = map(have) do s
        j, q = s.idx[1], s === best ? d : describe(F, s)
        Dict{String, Any}(
            "parameter" => F.keys[j], "value" => s.values[1], "start" => start[j],
            "unit" => paramspec(F.model, F.keys[j]).unit, "uncertainty" => q.half[1],
            "misfit" => misfit(F, s), "behind" => behind(s),
            "explained" => q.explained, "atEdge" => atedge(s.z[1]))
    end
    rivals = [q["parameter"] for q in rows[2:end] if q["behind"] < 9]
    rows[1]["atEdge"] &&
        push!(notes, "$(rows[1]["parameter"]) ended at the edge of its range; a wider range might do better.")
    j = best.idx[1]
    message = "$(F.keys[j]) = $(plusminus(best.values[1], d.half[1]))$(unitafter(F, j)), now $(short(start[j])), explains the data best of $(length(F.keys)) parameters tried one at a time$(length(rows) > 1 ? "; the next is $(rows[2]["parameter"])" : "")." *
              (isempty(rivals) ? "" :
               " The data cannot tell it from $(join(first(rivals, 5), ", ")).") *
              (isempty(d.loose) ? "" : " The data do not determine its value.") *
              (d.explained ? "" :
               " But none of them alone explains the data fully: $(whynot(F, d.columns))")
    return Dict{String, Any}(
        "status" =>
            !isempty(rivals) || !isempty(d.loose) ? "undetermined" :
            d.explained ? "fitted" : "unexplained",
        "message" => message,
        "ranking" => rows)
end
