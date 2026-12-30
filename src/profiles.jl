# Time profiles: interval data held or interpolated between timestamps, optionally repeated.

"""
    Profile(t, v; interp=:zoh, period=0)

`t` in seconds, strictly increasing. With `:zoh`, `v[i]` holds on `[t[i], t[i+1])`, the natural reading
of interval-averaged power. A positive `period` repeats the profile.
"""
struct Profile
    t::Vector{Float64}
    v::Vector{Float64}
    interp::Symbol
    period::Float64
    source::String
    digest::String
    unit::String        # unit of `v` when the data state one
end
function Profile(t, v; interp = :zoh, period = 0.0, source = "inline", unit = "")
    length(t) == length(v) && !isempty(t) ||
        throw(ArgumentError("a profile needs matching, non-empty times and values"))
    all(isfinite, t) && all(isfinite, v) ||
        throw(ArgumentError("a profile may not contain NaN or infinite values"))
    all(>(0), diff(t)) || throw(ArgumentError("profile timestamps must increase strictly"))
    interp in (:zoh, :linear) || throw(ArgumentError("interpolation must be zoh or linear"))
    period == 0 || period > t[end] - t[1] ||
        (interp === :linear && period >= t[end] - t[1]) ||
        throw(ArgumentError("the repeat period must exceed the profile span"))
    T, V = Float64.(t), Float64.(v)
    return Profile(T, V, Symbol(interp), Float64(period), source,
        digest(string(T, V, interp, period)), String(unit))
end

function resolveprofile(raw, unit, basedir)
    raw isa Profile && return raw
    raw isa Real && return Profile([0.0], [Float64(raw)])
    raw isa AbstractDict || throw(ArgumentError("expected a profile"))
    interp = Symbol(get(raw, "interp", "zoh"))
    period = Float64(get(raw, "period", 0))
    if haskey(raw, "path")
        rel = String(raw["path"])
        (isabspath(rel) || occursin("..", rel) || occursin(':', rel)) &&
            throw(ArgumentError("profile paths must be relative to the model file: $rel"))
        file = joinpath(basedir, rel)
        isfile(file) || throw(ArgumentError("profile file not found: $rel"))
        filesize(file) > 64 * 2^20 &&
            throw(ArgumentError("profile files above 64 MiB are refused"))
        bytes = read(file)
        want = get(raw, "sha256", nothing)
        got = bytes2hex(sha256(bytes))
        want === nothing || want == got ||
            throw(ArgumentError("profile $rel changed since the model was saved (digest mismatch)"))
        pr = readprofile(String(bytes); column = get(raw, "column", nothing), fallback = raw)
        return Profile(pr.t, pr.v .* unitfactor(pr.unit, isempty(unit) ? pr.unit : unit);
            interp = pr.interp, period, source = rel,
            unit = isempty(unit) ? pr.unit : unit)
    end
    (haskey(raw, "t") && haskey(raw, "v")) ||
        throw(ArgumentError("a profile needs \"t\" and \"v\", or \"path\""))
    k = isempty(unit) ? 1.0 : unitfactor(string(get(raw, "unit", unit)), unit)
    return Profile(
        Float64[tofloat(e) for e in raw["t"]], Float64[tofloat(e) for e in raw["v"]] .* k;
        interp, period, unit = isempty(unit) ? string(get(raw, "unit", "")) : unit)
end

@inline function phase(t, t1, period)
    period > 0 || return t
    τ = t1 + mod(t - t1, period)
    # An event time a rounding error below a boundary belongs to the next interval.
    return τ
end

"Evaluate a zero-order-hold profile stored as [t...] [v...], `period` as used by generated code."
@inline function zohlookup(ts::Vector{Float64}, vs::Vector{Float64}, period::Float64, t::Float64)
    @inbounds begin
        τ = phase(t, ts[1], period)
        tol = 1e-9 * max(1.0, abs(t))
        period > 0 && τ > ts[1] + period - tol && (τ = ts[1])
        k = searchsortedlast(ts, τ + tol)
        return k == 0 ? vs[1] : vs[k]
    end
end
@inline function linlookup(ts::Vector{Float64}, vs::Vector{Float64}, period::Float64, t::Float64)
    @inbounds begin
        n = length(ts)
        τ = phase(t, ts[1], period)
        τ <= ts[1] && return vs[1]
        if τ >= ts[n]
            period > 0 || return vs[n]
            w = ts[1] + period - ts[n]
            return w <= 0 ? vs[1] : vs[n] + (vs[1] - vs[n]) * (τ - ts[n]) / w
        end
        k = searchsortedlast(ts, τ)
        return vs[k] + (vs[k + 1] - vs[k]) * (τ - ts[k]) / (ts[k + 1] - ts[k])
    end
end
function value(pr::Profile, t)
    pr.interp === :zoh ? zohlookup(pr.t, pr.v, pr.period, Float64(t)) :
    linlookup(pr.t, pr.v, pr.period, Float64(t))
end

function profilebreaks(pr::Profile, t0, t1)
    pr.period > 0 || return Float64[τ for τ in pr.t if t0 < τ <= t1]
    out = Float64[]
    k = floor(Int, (t0 - pr.t[1]) / pr.period)
    while true
        base = pr.t[1] + k * pr.period
        base > t1 && break
        for τ in pr.t
            tt = base + (τ - pr.t[1])
            t0 < tt <= t1 && push!(out, tt)
        end
        k += 1
    end
    return out
end

"Exact integral of a profile over [a, b]."
function integral(pr::Profile, a, b)
    b <= a && return 0.0
    cuts = [a; filter(τ -> a < τ < b, profilebreaks(pr, a, b)); b]
    acc = 0.0
    for i in 1:(length(cuts) - 1)
        l, r = cuts[i], cuts[i + 1]
        mid = (l + r) / 2
        acc += value(pr, mid) * (r - l)     # exact for both hold and linear segments
    end
    return acc
end
average(pr::Profile, a, b) = integral(pr, a, b) / (b - a)

# ---------------------------------------------------------------- CSV import

struct ProfileData
    t::Vector{Float64}
    v::Vector{Float64}
    unit::String
    interp::Symbol
    notes::Vector{String}
end

const CLOCKTIME = r"^(\d{1,2}):([0-5]\d)(?::([0-5]\d(?:\.\d+)?))?$"
"Seconds, a time of day such as 07:45 (24:00 is allowed), or a date and time."
function parsetime(s)
    x = tryparse(Float64, s)
    x === nothing || return x
    m = match(CLOCKTIME, strip(s))
    m === nothing && return parsestamp(s)
    return 3600parse(Int, m[1]) + 60parse(Int, m[2]) +
           (m[3] === nothing ? 0.0 : parse(Float64, m[3]))
end
function parsestamp(s)
    str = strip(s)
    off = 0.0
    m = match(r"^(.*?)(Z|[+-]\d{2}:?\d{2})$", str)
    hastz = m !== nothing && occursin(':', m[1])
    if hastz
        str = m[1]
        if m[2] != "Z"
            digits = replace(m[2][2:end], ":" => "")
            off = (parse(Int, digits[1:2]) * 3600 + parse(Int, digits[3:4]) * 60) *
                  (m[2][1] == '-' ? -1 : 1)
        end
    end
    str = replace(strip(str), ' ' => 'T')
    dt = tryparse(DateTime, str)
    dt === nothing && throw(ArgumentError("cannot read timestamp \"$s\""))
    return datetime2unix(dt) - off
end

"""
    readprofile(text; column, unit, sign, kind, missing_policy, timezone)

Read a timestamped CSV. Lines starting with `#` may carry `key: value` metadata (`unit`, `kind`,
`sign`, `missing`, `timezone`, `interp`), which the keywords override. `fallback` applies only to what the
file does not declare itself: a model must not reinterpret a file that states its unit. `kind` is `power` for interval
averages or `cumulative` for meter readings, which are differenced and divided by the elapsed time.
Returned times start at zero. Problems that would corrupt energy are errors, never repaired silently.
"""
function readprofile(text::AbstractString; column = nothing, unit = nothing,
        sign = nothing, kind = nothing, missing_policy = nothing,
        timezone = nothing, interp = nothing, fallback = Dict{String, Any}())
    meta = Dict{String, String}()
    rows = Vector{SubString{String}}[]
    for line in eachsplit(String(text), r"\r?\n")
        l = strip(line)
        isempty(l) && continue
        if startswith(l, '#')
            m = match(r"^#\s*([\w-]+)\s*:\s*(.*)$", l)
            m === nothing || (meta[lowercase(m[1])] = strip(m[2]))
            continue
        end
        push!(rows, strip.(split(l, ',')))
    end
    length(rows) >= 2 ||
        throw(ArgumentError("the CSV needs a header and at least one data row"))
    header = String.(rows[1])
    col = column === nothing ? 2 :
          (c = findfirst(==(String(column)), header);
        c === nothing ?
        throw(ArgumentError("no column \"$column\"; found $(join(header, ", "))")) : c)
    pick(kw, key, def) = kw === nothing ? get(meta, key, string(get(fallback, key, def))) :
                         string(kw)
    un = pick(unit, "unit", "W")
    knownunit(un) || throw(ArgumentError("unknown unit \"$un\""))
    sg = lowercase(pick(sign, "sign", "positive"))
    kd = lowercase(pick(kind, "kind", "power"))
    miss = lowercase(pick(missing_policy, "missing", "error"))
    tz = pick(timezone, "timezone", "")
    kd in ("power", "cumulative") ||
        throw(ArgumentError("kind must be power or cumulative"))
    miss in ("error", "hold", "zero") ||
        throw(ArgumentError("missing must be error, hold or zero"))
    notes = String[]
    ts, vs = Float64[], Float64[]
    textual = tryparse(Float64, rows[2][1]) === nothing && !occursin(CLOCKTIME, rows[2][1])      # a time of day has no date to be ambiguous about
    if textual && !occursin(r"(Z|[+-]\d{2}:?\d{2})$", rows[2][1]) && !(tz in ("UTC", "utc"))
        throw(ArgumentError("timestamps carry no UTC offset, so daylight-saving changes are ambiguous; add offsets or declare \"# timezone: UTC\""))
    end
    for (i, r) in enumerate(rows[2:end])
        length(r) >= col || throw(ArgumentError("row $(i + 1) has too few columns"))
        t = parsetime(r[1])
        v = tryparse(Float64, r[col])
        if v === nothing || !isfinite(v)
            (isempty(r[col]) || lowercase(r[col]) in ("nan", "na", "null")) ||
                throw(ArgumentError("row $(i + 1): \"$(r[col])\" is not a number"))
            miss == "error" &&
                throw(ArgumentError("row $(i + 1) has no value; choose a missing-value policy (hold or zero) to continue"))
            v = miss == "zero" ? 0.0 :
                isempty(vs) ? throw(ArgumentError("the first row has no value to hold")) :
                vs[end]
            push!(notes, "row $(i + 1): missing value filled ($miss)")
        end
        isempty(ts) || t > ts[end] ||
            throw(ArgumentError(t == ts[end] ?
                                "row $(i + 1): duplicated timestamp $(r[1])" :
                                "row $(i + 1): timestamps go backwards"))
        push!(ts, t)
        push!(vs, v)
    end
    if length(ts) > 2
        dt = diff(ts)
        med = sort(dt)[(length(dt) + 1) ÷ 2]
        for i in findall(>(1.5med), dt)
            push!(notes,
                "gap of $(round(dt[i]; sigdigits=6)) s after row $(i + 1) (typical spacing $(round(med; sigdigits=6)) s)")
        end
    end
    s0 = sg in ("negative", "-1", "-") ? -1.0 : 1.0
    if kd == "cumulative"
        dimension(un) == "energy" ||
            throw(ArgumentError("cumulative readings need an energy unit, got \"$un\""))
        length(ts) >= 2 ||
            throw(ArgumentError("cumulative readings need at least two rows"))
        dv = diff(vs)
        bad = findfirst(<(0), dv)
        bad === nothing ||
            throw(ArgumentError("meter reading falls from $(vs[bad]) to $(vs[bad+1]) at row $(bad + 2); an unexplained reset cannot be converted to power"))
        w = dv .* unitfactor(un, "J") ./ diff(ts)
        # A closing zero ends the last metered interval so that energy is preserved.
        return ProfileData(ts .- ts[1], s0 .* [w; 0.0], "W", :zoh, notes)
    end
    ip = Symbol(pick(interp, "interp", "zoh"))
    return ProfileData(ts .- ts[1], s0 .* vs, un, ip, notes)
end

"Energy-preserving resampling onto uniform intervals of `dt` seconds."
function resample(pr::Profile, dt; tstop = pr.t[end])
    n = ceil(Int, (tstop - pr.t[1]) / dt - 1e-9)
    edges = [min(pr.t[1] + k * dt, tstop) for k in 0:n]
    return Profile([edges[1:(end - 1)]; tstop],
        [[average(pr, edges[i], edges[i + 1]) for i in 1:n]; 0.0];
        period = 0.0, source = pr.source)
end

# ---------------------------------------------------------------- Open Power System Data

const OPSD_CREDIT = "Open Power System Data. 2020. Data Package Household Data. Version 2020-04-15. https://data.open-power-system-data.org/household_data/2020-04-15/. (Primary data from various sources, for a complete list see URL)."

"""
    importopsd(source, target; column, from, days=1)

Cut one column out of a household file that you downloaded from Open Power System Data and write it as a
small profile file with its unit, attribution and licence. Nothing is downloaded. The meters are
cumulative kWh, so the profile keeps the measured energy. Rows that the publisher filled in are counted
and named in the file.
"""
function importopsd(source::AbstractString, target::AbstractString;
        column::AbstractString, from::AbstractString, days::Real = 1)
    ispath(target) && throw(ArgumentError("$target already exists"))
    day = something(tryparse(DateTime, from), tryparse(Date, from), missing)
    day === missing &&
        throw(ArgumentError("cannot read the start \"$from\"; write it as 2016-06-01"))
    t0 = datetime2unix(DateTime(day))
    t1 = t0 + 86400days
    kept, filled = Tuple{String, String}[], 0
    open(source) do io
        header = split(readline(io), ',')
        (length(header) > 3 && header[1] == "utc_timestamp" && "interpolated" in header) ||
            throw(ArgumentError("this is not a household_data_…_singleindex.csv file from Open Power System Data"))
        c = findfirst(==(column), header)
        c === nothing &&
            throw(ArgumentError("no column \"$column\"; found $(join(header[4:end], ", "))"))
        mark = findfirst(==("interpolated"), header)
        for line in eachline(io)
            r = split(line, ',')
            # both 2016-06-01T00:00:00Z and the documented 2016-06-01T000000Z
            stamp = replace(r[1], r"T(\d\d):?(\d\d):?(\d\d)Z" => s"T\1:\2:\3Z")
            t = parsestamp(stamp)
            t < t0 && continue
            t > t1 && break
            isempty(r[c]) &&
                throw(ArgumentError("$column has no value at $stamp; choose another start or fewer days"))
            push!(kept, (stamp, String(r[c])))
            occursin(lowercase(column), lowercase(r[mark])) && (filled += 1)
        end
    end
    length(kept) >= 2 || throw(ArgumentError("the file has no rows for $column from $from"))
    text = string("# source: ",
        OPSD_CREDIT,
        "\n# license: Creative Commons Attribution (https://creativecommons.org/licenses/by/4.0/)\n# change: one column and $(days) day(s) were cut out; the readings are unchanged\n",
        "# interpolated: $filled of $(length(kept)) readings were filled in by the publisher\n# unit: kWh\n# kind: cumulative\nutc_timestamp,$column\n", join(
            (string(a, ",", b) for (a, b) in kept), "\n"), "\n")
    readprofile(text)                  # refuse resets and gaps now rather than when the model runs
    write(target, text)
    return target, length(kept), filled
end
