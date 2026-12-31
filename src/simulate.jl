# The hybrid run loop. Continuous integration is delegated to OrdinaryDiffEq between boundaries;
# boundaries (ticks, source events, output instants, end time) are integers on one exact time base.

struct EventRecord
    t::Float64
    kind::String
    block::String
    message::String
end

mutable struct RunOptions
    t0::Float64
    t1::Float64
    solver::Symbol
    reltol::Float64
    abstol::Float64
    dt::Float64
    dtmax::Float64
    outdt::Float64
    limits::Symbol        # :auto :all :none — log left and right limits at boundaries
    seed::Int
    maxevents::Int
end

const SOLVERS = Dict("auto" => "Automatic — Tsit5, and Rodas5P where the model is stiff",
    "tsit5" => "Tsit5 — adaptive explicit 5(4)",
    "rk4" => "RK4 — fixed step", "euler" => "Euler — fixed step, first order",
    "rodas5p" => "Rodas5P — adaptive implicit, for stiff models")
const FIXED = (:rk4, :euler)
const QUIET = DEVerbosity(SciMLLogging.None())

function runoptions(ex::AbstractDict)
    num(k, def) = (v = get(ex, k, def);
        v isa Real && !(v isa Bool) && isfinite(v) ? Float64(v) :
        fail("bad-setting", "Run setting \"$k\" must be a finite number."))
    t0, t1 = num("tStart", 0), num("tStop", 10)
    t1 > t0 || fail("bad-setting", "The stop time must be later than the start time.")
    sol = string(get(ex, "solver", "auto"))
    haskey(SOLVERS, sol) || fail("bad-setting", "Unknown solver \"$sol\".";
        hint = "Available: $(join(sort!(collect(keys(SOLVERS))), ", ")).")
    outdt = num("outputInterval", (t1 - t0) / 500)
    outdt > 0 || fail("bad-setting", "The output interval must be positive.")
    (t1 - t0) / outdt <= 5e7 ||
        fail("bad-setting", "That output interval would record more than 50 million samples.")
    dt = num("dt", 0)
    Symbol(sol) in FIXED && dt <= 0 &&
        fail("bad-setting", "Solver $sol needs a positive fixed step (\"dt\").")
    rt, at = num("reltol", 1e-8), num("abstol", 1e-10)
    (0 < rt < 1 && at > 0) ||
        fail("bad-setting", "Tolerances must be positive, and the relative tolerance below 1.")
    return RunOptions(t0, t1, Symbol(sol), rt, at, dt, num("dtmax", 0),
        outdt, Symbol(get(ex, "limits", "auto")),
        Int(num("seed", 1)), Int(num("maxEvents", 100_000)))
end

mutable struct RunResult
    status::Symbol                     # :success :cancelled :failed :infeasible
    message::String
    t::Vector{Float64}
    data::Vector{Float64}              # nsignals × length(t), column major
    signals::Vector{SignalInfo}
    index::Dict{String, Int}
    ticks::Vector{Vector{Float64}}     # sample instants per clock
    tickdata::Vector{Vector{Float64}}  # values of that clock's discrete signals at each instant
    tickcols::Vector{Vector{Int}}
    events::Vector{EventRecord}
    ledger::Dict{String, Any}
    warnings::Vector{String}
    xend::Vector{Float64}
    meta::Dict{String, Any}
end

nsig(r::RunResult) = length(r.signals)

"""
    result["block.port"]

The recorded trace of a signal, on `result.t`.
"""
Base.getindex(r::RunResult, name::AbstractString) = r.data[signalindex(r, name):nsig(r):end]
Base.haskey(r::RunResult, name::AbstractString) = haskey(r.index, name)
function signalindex(r, name)
    get(r.index, String(name)) do
        throw(KeyError("$name — available: $(join(first(sort!(collect(keys(r.index))), 12), ", "))…"))
    end
end

"`(times, values)` of a sampled signal at its own ticks."
function samples(r::RunResult, name::AbstractString)
    k = signalindex(r, name)
    c = r.signals[k].clock
    c > 0 || throw(ArgumentError("$name is not a sampled signal"))
    j = findfirst(==(k), r.tickcols[c])
    return r.ticks[c], r.tickdata[c][j:length(r.tickcols[c]):end]
end

function Base.show(io::IO, r::RunResult)
    print(io, "RunResult(", r.status, ", ", length(r.t), " samples × ", nsig(r),
        " signals, t = ", isempty(r.t) ? "–" : "$(r.t[1])…$(r.t[end]) s", ")")
end

const MAX_JUMPS = 20_000      # so many switchings are recorded with both sides, then only the output instants

struct KernelEnv
    seed::Int
    path::String
    events::Vector{EventRecord}
end

function rundata(cm::Compiled, opts::RunOptions, events)
    ks = Any[cm.insts[i].def.kernel(cm.insts[i], KernelEnv(opts.seed, cm.insts[i].path, events))
             for i in cm.kernels]
    ub = [zeros(sum(length(v) for v in values(cm.insts[i].src); init = 0))
          for i in cm.kernels]
    return RunData(copy(cm.p), copy(cm.z0), fill(false, length(cm.clocks)),
        cm.idx, cm.tabs, ks, ub, zeros(8), Any[LibraryUnit(cm.insts[i]) for i in cm.units],
        fill(false, length(ks)), nothing, Inf)
end

"""
    firstvalues!(compiled, R, x, t)

Source levels, modes and, for blocks of the electrical library, their first states. `R.due` says which sampled blocks
have a sample at this time. Those states may depend on modes, and modes on them, so both are found again until they agree.
"""
function firstvalues!(cm::Compiled, R::RunData, x, t)
    pr, none = cm.prog, zeros(1)
    pr.src(none, x, R, t)
    pr.act(0, x, R, t)
    isempty(cm.units) && return nothing
    for _ in 1:20
        before = copy(x), copy(R.z)
        pr.start(none, x, R, t)
        pr.act(0, x, R, t)
        isequal(before, (x, R.z)) && return nothing
    end
    fail("no-start", "The first values at t = $t s depend on each other in a circle.";
        hint = "Give one of the blocks in that loop a start value of its own, or put a lag into the loop.")
end
"What holds now counts as handled."
function rememberconditions!(cm::Compiled, R::RunData, x, t)
    now = zeros(cm.nwatch)
    cm.prog.con(now, x, R, t)
    copyto!(R.z, cm.woff + 1, now, 1, cm.nwatch)
    return nothing
end
"The first condition that is not as it was, or 0."
function changedcondition(now, z, woff)
    for i in eachindex(now)
        (now[i] > 0.5) == (z[woff + i] > 0.5) || return i
    end
    return 0
end
"""
    libraryevents!(compiled, R, x, t, counts, now, ticking)

Events of the library blocks at one instant: one for each condition that changed, until nothing changes. At a sample
(`ticking`) the due outputs are found again after each round, because they may depend on what an event has changed. The
next discrete states come afterwards, from the final values. Returns whether anything happened.
"""
function libraryevents!(cm::Compiled, R::RunData, x, t, counts, now, ticking)
    cm.nwatch == 0 && return false
    pr = cm.prog
    for round in 1:101
        pr.con(now, x, R, t)
        k = changedcondition(now, R.z, cm.woff)
        k == 0 && return round > 1
        if round == 101
            b = cm.insts[cm.units[findlast(i -> cm.insts[i].woff - cm.woff < k, cm.units)]]
            throw(UnitRefusal(b.name, String(split(b.path, '#')[end]),
                EB.Refusal(:events, "events at t = $t s keep triggering each other.",
                    "Add hysteresis or a delay.", Int[])))
        end
        pr.evt(counts, x, R, t)
        ticking && pr.tick(now, x, R, t)
    end
end
"`f(args...)`, which a library block may refuse. Its reason is then kept in `R`, and the answer is `refused`."
function attempt(f::F, R::RunData, refused, args::Vararg{Any, N}) where {F, N}
    try
        return f(args...)
    catch e
        e isa UnitRefusal || rethrow()
        R.refused = e
        return refused
    end
end
"Is a condition of a library block at `t`, within the last step, no longer as it was?"
function haschanged(cm::Compiled, R::RunData, integ, xs, now, t)
    x = t == integ.t ? integ.u : (integ(xs, t); xs)
    cm.prog.con(now, x, R, t)
    return changedcondition(now, R.z, cm.woff) > 0
end
"The first moment from `a` to `b` at which a condition of a library block has changed, or `Inf`."
function firstchange(cm::Compiled, R::RunData, integ, xs, now, a, b)
    haschanged(cm, R, integ, xs, now, b) || return Inf
    while b - a > 1e-13 * max(1.0, abs(b))
        mid = a + (b - a) / 2
        a < mid < b || break
        haschanged(cm, R, integ, xs, now, mid) ? (b = mid) : (a = mid)
    end
    return b
end

"""
    simulate(model; tStop, solver, reltol, ..., cancel, progress)

Run a model and return a [`RunResult`](@ref). Keywords override the model's experiment settings for
this run only. A run that stops early is returned with a status other than `:success`.
"""
function simulate(m::Model; cancel = Threads.Atomic{Bool}(false),
        progress = nothing, keep = nothing, dense::Int = 0, kw...)
    ex = merge(m.experiment, Dict{String, Any}(String(k) => (v isa Symbol ? String(v) : v)
    for (k, v) in kw))
    prepare(m)
    get(ex, "solver", "") == "rodas5p" && needpackages("stiff solver")
    get(ex, "mode", "dynamic") == "dispatch" &&
        return Base.invokelatest(dispatch, m; experiment = ex, cancel, progress)
    return Base.invokelatest(simulate, compile(m), ex; cancel, progress, keep, dense)
end

"""
    simulate(compiled, experiment; keep, dense)

`keep` lists the signals to record; `nothing` records all. With `dense = n` the run records `n` points inside
every solver step and both sides of every jump, instead of one point per output interval, so that nothing
between plot samples goes unseen. With `at` (increasing times) it records exactly those times and nothing else;
at a jump the value after it counts.
"""
function simulate(cm::Compiled, ex::AbstractDict = cm.model.experiment;
        cancel = Threads.Atomic{Bool}(false), progress = nothing,
        record = true, keep = nothing, dense::Int = 0,
        state::Union{Nothing, Ref{Any}} = nothing, at::Vector{Float64} = Float64[])
    opts = runoptions(ex)
    alg = algorithm(Val(opts.solver))
    kept = keep === nothing ? collect(1:length(cm.signals)) :
           unique!(Int[get(
                           () -> fail("unknown-signal", "There is no signal \"$k\".";
                               hint = didyoumean(k, keys(cm.index))),
                           cm.index,
                           String(k)) for k in keep])
    return runloop(alg, cm, opts, cancel, progress, record, kept, dense, nothing, state, at)
end

algorithm(::Val{:auto}) = Tsit5()                # to begin with
algorithm(::Val{:tsit5}) = Tsit5()
algorithm(::Val{:rk4}) = RK4()
algorithm(::Val{:euler}) = Euler()
function algorithm(::Val)
    fail("solver-missing",
        "The stiff solver package is not loaded.";
        hint = "Add OrdinaryDiffEqRosenbrock to the environment and run `using OrdinaryDiffEqRosenbrock`.")
end

# ---------------------------------------------------------------- the choice of the solver

# A stiff model has something that dies out much faster than anything of interest. An explicit solver has to follow it
# with tiny steps as long as the run lasts, only to stay stable. An implicit one does more work in each step but may take
# long ones. "Automatic" begins with the explicit solver and watches how close its steps are to the limit of stability.
# All that decides is counted, never timed, so a run gives the same result every time.
const STABLE = 3.5068                       # largest |step · eigenvalue| for Tsit5 (Tsitouras 2011)
const LASTSTAGES = (0.09646076681806523 - 5.86145544294642, 0.01 + 12.92096931784711,
    0.4798896504144996 - 8.159367898576159, 1.379008574103742 + 0.071584973281401,
    -3.290069515436081 + 0.02826905039406838, 2.324710524099774)

"""
What the choice of the solver is based on. `WATCHED` steps are counted at a time: how many were at the limit of
stability, how far they went, and how many evaluations of the model they took.
"""
mutable struct Choice
    automatic::Bool
    implicit::Bool
    steps::Int                 # in this count
    limited::Int
    t::Float64                 # where the count began
    calls::Int
    pace::Float64              # simulated time for each evaluation, of the explicit solver when it was given up
    worthwhile::Float64        # so many steps must be left for a change
    used::Vector{Pair{Float64, String}}      # which solver from when on
end
Choice(automatic, name, t) = Choice(automatic, false, 0, 0, t, 0, 0.0, 2000.0, [t => name])
const WATCHED = 60

"Was the step that a Tsit5 solver has just made as long as stability allows? The last two of its stages, both at the end of the step, show it."
function atlimit(integ, scale)
    k = integ.k
    num = den = 0.0
    @inbounds for i in eachindex(integ.u)
        d = 0.0
        for j in 1:6
            d += LASTSTAGES[j] * k[j][i]
        end
        w = scale[i] + abs(integ.u[i])
        num += abs2((k[7][i] - k[6][i]) / w)
        den += abs2(d / w)
    end
    return num > abs2(0.7 * STABLE) * den             # h·ρ with ρ = |k7 − k6| / |g7 − g6| and g7 − g6 = h·d
end

"Count a step from `integ.tprev`. Returns whether the other solver should go on."
function changes!(c::Choice, integ, scale, t1)
    c.steps += 1
    c.implicit || (c.limited += atlimit(integ, scale))
    c.steps < WATCHED && return false
    pace = (integ.t - c.t) / max(1, integ.stats.nf - c.calls)
    left = (t1 - integ.t) / max(floatmin(), (integ.t - c.t) / c.steps)
    change = c.implicit ? pace < c.pace : c.limited > WATCHED ÷ 2 && left > c.worthwhile
    change && !c.implicit && (c.pace = pace)
    change && c.implicit && (c.worthwhile *= 10)          # that was no gain: be slower to try again
    c.steps, c.limited, c.t, c.calls = 0, 0, integ.t, integ.stats.nf
    return change
end

# ---------------------------------------------------------------- exact boundaries

struct TimeBase
    den::Int64
end
ticksof(tb::TimeBase, r::Rational{Int64}) = Int64(numerator(r) * (tb.den ÷ denominator(r)))
seconds(tb::TimeBase, n::Int64) = n / tb.den

function timebase(rs, span)
    den = Int64(1)
    for r in rs
        g = gcd(den, denominator(r))
        f = denominator(r) ÷ g
        (widen(den) * f) * max(1, ceil(Int, abs(span))) < 2^53 || fail("time-base",
            "The clock periods and event times share no practical common time base.";
            hint = "Use times that are multiples of a common step, for example whole microseconds.")
        den *= f
    end
    return TimeBase(den)
end

function checkfixed(opts, tb, clocks, breaks)
    h = exacttime(opts.dt)
    bad(r) = denominator(r // h) != 1
    offending = [r for (pr, off) in clocks for r in (pr, off) if bad(r)]
    append!(offending, [b for b in breaks if bad(b - exacttime(opts.t0))])
    bad(exacttime(opts.t1) - exacttime(opts.t0)) &&
        push!(offending, exacttime(opts.t1) - exacttime(opts.t0))
    isempty(offending) && return
    g = reduce(gcd, [offending; [pr for (pr, _) in clocks]; h])
    n = ceil(Int, h / g)
    fail("fixed-step",
        "A fixed step of $(opts.dt) s does not land on every clock tick, source event and the stop time.";
        hint = "Use dt = $(Float64(g)) s, which divides all of them, or an adaptive solver.")
end

# ---------------------------------------------------------------- the loop

function runloop(@nospecialize(alg), cm::Compiled, opts::RunOptions, cancel, progress,
        record::Bool, kept::Vector{Int}, dense::Int,
        start::Union{Nothing, Tuple{Vector{Float64}, Vector{Float64}}} = nothing,
        state::Union{Nothing, Ref{Any}} = nothing, at::Vector{Float64} = Float64[])
    # `start` continues from the state after a sample, `state` receives the one at the end
    wall0 = time_ns()
    pr = cm.prog
    record = record && isempty(at)
    events, warnings = EventRecord[], String[]
    R = rundata(cm, opts, events)
    r0, r1 = exacttime(opts.t0), exacttime(opts.t1)
    brk = Rational{Int64}[]
    dtmax = opts.dtmax > 0 ? opts.dtmax : (opts.t1 - opts.t0) / 50
    for b in cm.insts
        append!(brk, exacttime.(b.def.breaks(b, opts.t0, opts.t1)))
        dtmax = min(dtmax, b.def.maxstep(b))
    end
    filter!(q -> r0 < q <= r1, sort!(unique!(brk)))
    rout = exacttime(opts.outdt)
    tb = timebase(
        Iterators.flatten((
            (r0, r1, rout), brk, (q for c in cm.clocks for q in c))), opts.t1)
    fixed = opts.solver in FIXED
    fixed && checkfixed(opts, tb, cm.clocks, brk)
    n1 = ticksof(tb, r1)
    nbrk = [ticksof(tb, q) for q in brk]
    per = [ticksof(tb, c[1]) for c in cm.clocks]
    nextick = [begin
                   off, k0 = ticksof(tb, c[2]), ticksof(tb, r0)
                   off +
                   per[i] * max(0, start === nothing ? cld(k0 - off, per[i]) :
                          fld(k0 - off, per[i]) + 1)
               end
               for (i, c) in enumerate(cm.clocks)]
    ndout = ticksof(tb, rout)
    ngrid::Int64 = ticksof(tb, r0)
    all_ = length(kept) == length(cm.signals)

    ns, nst, ng = length(cm.signals), length(cm.stores), length(cm.guards)
    ybuf, gnow, gnew, gmid = zeros(ns + nst), zeros(ng), zeros(ng), zeros(ng)
    dummy = zeros(1)
    nboundary = length(nbrk) +
                sum(fld(n1 - nextick[i], per[i]) + 1 for i in eachindex(per); init = 0)
    limits = record && (dense > 0 || opts.limits === :all ||
              (opts.limits === :auto && nboundary <= 5000))
    tlog, dlog = Float64[], Float64[]
    if record && dense == 0
        sizehint!(tlog, Int(cld(n1 - ngrid, ndout)) + 2 + (limits ? 2nboundary : 0))
        sizehint!(dlog, length(kept) *
                        (Int(cld(n1 - ngrid, ndout)) + 2 + (limits ? 2nboundary : 0)))
    end
    tickcols = [Int[k for k in kept if cm.signals[k].discrete && cm.signals[k].clock == c]
                for c in eachindex(per)]
    ticktimes, tickdata = [Float64[] for _ in per], [Float64[] for _ in per]

    logpoint!(t, xv) = begin
        record || return nothing
        pr.sig(ybuf, xv, R, t)
        push!(tlog, t)
        if all_
            append!(dlog, @view ybuf[1:ns])
        else
            for k in kept
                push!(dlog, ybuf[k])
            end
        end
        return nothing
    end

    # Values at the times asked for. Those strictly inside a step are interpolated, those at a boundary are read after it.
    ia = Ref(1)
    function sample!(t, xv)
        pr.sig(ybuf, xv, R, t)
        push!(tlog, at[ia[]])
        foreach(k -> push!(dlog, ybuf[k]), all_ ? (1:ns) : kept)      # with every signal kept, a result has them in their own order
        ia[] += 1
        return nothing
    end

    # Initial conditions: exogenous levels, then modes, then controllers sampling at the start time.
    xv = start === nothing ? copy(cm.x0) : copy(start[1])
    t = opts.t0
    start === nothing || copyto!(R.z, start[2])
    status::Symbol, message::String = :success, ""

    # Blocks of the electrical library: which of their conditions hold, how often one began to, and their next edge.
    library = !isempty(cm.units)
    now, began, edge = zeros(cm.nwatch), zeros(length(cm.units)), zeros(1)
    jumps = Ref(0)
    # A library block may refuse to go on. The run then ends with its reason.
    function refused(tn)
        R.refused === nothing && return false
        status, message = :failed,
        "Stopped at t = $(round(tn; sigdigits = 8)) s. $(sprint(showerror, R.refused))"
        return true
    end
    function events!(tn, xq, ticking = false)
        happened = attempt(libraryevents!, R, true, cm, R, xq, tn, began, now, ticking)
        refused(tn)
        return happened
    end
    # Both sides of a jump, until there are so many that they would fill the memory.
    function logjump!(tn, xq)
        record || return nothing
        dense > 0 || opts.limits === :all ||
            opts.limits === :auto && jumps[] < 2MAX_JUMPS || return nothing
        jumps[] += 1
        jumps[] == 2MAX_JUMPS && dense == 0 && opts.limits === :auto &&
            push!(warnings,
                "There are more than $MAX_JUMPS switchings. From t = $(round(tn; sigdigits = 6)) s on, the record has only the output instants, so pulses between them are not shown. The calculation is not affected.")
        return logpoint!(tn, xq)
    end

    function setdue!(n)
        anydue = false
        for c in eachindex(per)
            R.due[c] = nextick[c] == n
            anydue |= R.due[c]
        end
        return anydue
    end
    function dotick!(n, tn, xq, first = false)
        setdue!(n) || return false
        pr.tick(dummy, xq, R, tn)
        if library
            first || events!(tn, xq, true)
            pr.commit(dummy, xq, R, tn)
            fill!(R.stepped, false)
        end
        pr.sig(ybuf, xq, R, tn)
        for c in eachindex(per)
            R.due[c] || continue
            push!(ticktimes[c], tn)
            for k in tickcols[c]
                push!(tickdata[c], ybuf[k])
            end
            nextick[c] += per[c]
        end
        return true
    end

    # Fire guards whose sign changed instantaneously. Returns true when the run must stop.
    function settle!(tn, xq)
        ng == 0 && return false
        for iter in 1:101
            pr.grd(gnew, xq, R, tn)
            fired = 0
            for k in 1:ng
                if crossed(gnow[k], gnew[k], cm.guards[k][2].dir)
                    fired = k
                    break
                end
            end
            for k in 1:ng
                (fired == 0 || k == fired) &&
                    (gnow[k] = passed(gnow[k], gnew[k], k == fired))
            end
            fired == 0 && return false
            iter == 101 && (status = :failed;
                message = "Events at t = $tn s keep triggering each other ($(cm.flat.names[cm.guards[fired][1]])). Add hysteresis.";
                return true)
            fire!(fired, tn, xq) && return true
        end
        return false
    end
    function fire!(k, tn, xq)
        path, g = cm.guards[k]
        if g.kind === :stop
            status, message = :infeasible,
            string(get(cm.flat.names, path, path), ": ", g.label)
            push!(events, EventRecord(tn, "stop", path, g.label))
            return true
        end
        if !isempty(g.actions)
            pr.act(k, xq, R, tn)
            push!(events, EventRecord(tn, String(g.kind), path, g.label))
        elseif length(events) < 10_000
            push!(events, EventRecord(tn, String(g.kind), path, g.label))
        end
        return false
    end

    if start === nothing
        n0 = ticksof(tb, r0)
        setdue!(n0)
        try
            firstvalues!(cm, R, xv, t)
            dotick!(n0, t, xv, true)
            if library                  # what is due at the start happens just after it
                rememberconditions!(cm, R, xv, t)
                libraryevents!(cm, R, xv, nextfloat(t), began, now, false)
            end
        catch e
            e isa UnitRefusal || rethrow()
            fail("refused", "At the start, $(sprint(showerror, e))"; block = e.path)
        end
    end
    ng > 0 && pr.grd(gnow, xv, R, t)
    for k in 1:ng          # a stop condition already violated at the start
        g = cm.guards[k][2]
        if g.kind === :stop && ((g.dir < 0 && gnow[k] < 0) || (g.dir > 0 && gnow[k] > 0))
            fire!(k, t, xv)
        end
    end
    pr.sig(ybuf, xv, R, t)
    store0 = ybuf[(ns + 1):end]
    logpoint!(t, xv)
    while ia[] <= length(at) && at[ia[]] <= t
        sample!(t, xv)
    end
    ngrid = dense > 0 ? typemax(Int64) : ngrid + ndout        # dense runs follow the solver, not the grid

    f = ODEFunction{true, SciMLBase.FullSpecialize}(pr.rhs)
    function integrator(alg, x, t)
        prob = ODEProblem{true}(f, x, (t, opts.t1), R)
        fixed &&
            return init(prob, alg; adaptive = false, dt = opts.dt, save_everystep = false,
                save_start = false, save_end = false, dense = false,
                calck = true, maxiters = typemax(Int), verbose = QUIET)
        return init(prob, alg; abstol = opts.abstol .* cm.xnom, reltol = opts.reltol,
            dtmax = dtmax, save_everystep = false, save_start = false,
            save_end = false, dense = false, calck = true, resume_dt_after_tstop = true,
            maxiters = typemax(Int), verbose = QUIET)
    end
    choice = Choice(opts.solver === :auto, solvername(alg), opts.t0)
    choice.automatic &= !isempty(xv)
    # Guards after a jump that library blocks have made, and what these guards do to library blocks in turn.
    function follow!(tn, xq)
        ng == 0 && return status !== :success
        for _ in 1:100
            settle!(tn, xq) && return true
            library && events!(tn, xq) || return status !== :success
            status === :success || return true
        end
        status, message = :failed,
        "Events at t = $tn s keep triggering each other. Add hysteresis."
        return true
    end
    near(tn) = 2e-14 * max(1.0, abs(tn))
    # Where the next step has to end: at the boundary `tn` or at an edge that a library block knows in advance. An edge
    # that is closer than the solver can step takes place at once; one that close to the boundary belongs to it.
    function nextstop!(integ, tn)
        for _ in 1:1000
            R.last = Inf
            pr.edg(edge, integ.u, R, integ.t)
            e = edge[1]
            e > integ.t + near(integ.t) && return e < tn - near(tn) ? e : tn
            logjump!(integ.t, integ.u)
            events!(e, integ.u) || return tn
            follow!(integ.t, integ.u) && return tn
            logjump!(integ.t, integ.u)
            SciMLBase.derivative_discontinuity!(integ, true)
        end
        status, message = :failed,
        "At t = $(integ.t) s, pulses follow each other faster than time can be counted."
        return tn
    end
    xs = similar(xv)
    ib::Int, steps::Int, nkink::Int, lastkink::Float64 = 1, 0, 0, -Inf
    lastprogress::Float64 = time()
    # Go on until the run ends, or until another solver should take over: then the answer is `true`.
    function advance!(integ)
        done = status !== :success
        while !done
            nb = n1
            ib <= length(nbrk) && (nb = min(nb, nbrk[ib]))
            for c in eachindex(per)
                nb = min(nb, nextick[c])
            end
            tn = seconds(tb, nb)
            if integ.t < tn
                tn < opts.t1 && add_tstop!(integ, tn)
                while integ.t < tn
                    target = cm.edges ? nextstop!(integ, tn) : tn
                    if cm.edges
                        while SciMLBase.has_tstop(integ) &&
                              SciMLBase.first_tstop(integ) < tn
                            SciMLBase.pop_tstop!(integ)
                        end
                        target < tn && add_tstop!(integ, target)
                    end
                    library && (R.last = prevfloat(target))
                    tprev = integ.t
                    status === :success && attempt(step!, R, nothing, integ)
                    (refused(tprev) || status !== :success) && (done = true; break)
                    steps += 1
                    rc = integ.sol.retcode
                    if !(SciMLBase.successful_retcode(rc) ||
                         rc === SciMLBase.ReturnCode.Default) || !all(isfinite, integ.u)
                        status, message = :failed,
                        "The solver stopped at t = $(round(integ.t; sigdigits=8)) s ($(all(isfinite, integ.u) ? string(rc) : "a state became infinite or undefined")).$(runaway(cm, R, integ.uprev, integ.tprev))"
                        done = true
                        break
                    end
                    if integ.t == tprev || (!fixed && integ.t < tn &&
                        integ.t - tprev < 1e-14 * max(1.0, abs(integ.t)))
                        status, message = :failed,
                        "The step size collapsed at t = $(round(integ.t; sigdigits=8)) s.$(runaway(cm, R, integ.uprev, integ.tprev)) An instability can do this, a singular model$(choice.automatic ? "" : ", or one stiff enough to need the solver \"auto\" or \"rodas5p\"")."
                        done = true
                        break
                    end
                    change = choice.automatic && changes!(choice, integ, cm.xnom, opts.t1)
                    # locate the first zero crossing inside the step
                    hit, thit = 0, integ.t        # hit is the number of a guard, or -1 for a condition of a library block
                    if ng > 0 || cm.nwatch > 0
                        tl = tprev
                        for q in 1:4
                            tq = q == 4 ? integ.t : tprev + (integ.t - tprev) * q / 4
                            if q == 4
                                pr.grd(gnew, integ.u, R, tq)
                            else
                                integ(xs, tq)
                                pr.grd(gnew, xs, R, tq)
                            end
                            for k in 1:ng
                                crossed(gnow[k], gnew[k], cm.guards[k][2].dir) || continue
                                a, b = tl, hit == 0 ? tq : thit
                                ga = gnow[k]
                                # keep the bracket whose right end is past the root
                                integ(xs, b)
                                pr.grd(gmid, xs, R, b)
                                crossed(ga, gmid[k], cm.guards[k][2].dir) || continue
                                while true
                                    mid = a + (b - a) / 2
                                    (mid <= a || mid >= b ||
                                     b - a <= 1e-13 * max(1.0, abs(b))) && break
                                    integ(xs, mid)
                                    pr.grd(gmid, xs, R, mid)
                                    crossed(ga, gmid[k], cm.guards[k][2].dir) ? (b = mid) :
                                    (a = mid)
                                end
                                (hit == 0 || b < thit) && (hit = k; thit = b)
                            end
                            if cm.nwatch > 0
                                tc = attempt(firstchange, R, tl, cm, R, integ,
                                    xs, now, tl, hit == 0 ? tq : thit)
                                (hit == 0 ? tc < Inf : tc < thit) && (hit = -1; thit = tc)
                            end
                            hit != 0 && break
                            for k in 1:ng
                                gnew[k] != 0 && (gnow[k] = gnew[k])
                            end
                            tl = tq
                        end
                    end
                    refused(tprev) && (done = true; break)
                    landed = hit == 0 && target < tn && integ.t >= target        # an edge known in advance is an event too
                    # regular output instants strictly before the boundary (or the event)
                    tend = hit != 0 ? thit : integ.t
                    if dense > 0
                        for q in 1:dense
                            tg = q == dense ? tend : tprev + (tend - tprev) * q / dense
                            if tg == integ.t
                                logpoint!(tg, integ.u)
                            else
                                integ(xs, tg)
                                logpoint!(tg, xs)
                            end
                        end
                    end
                    while ia[] <= length(at) && at[ia[]] < tend
                        integ(xs, at[ia[]])
                        sample!(at[ia[]], xs)
                    end
                    while ngrid < nb
                        tg = seconds(tb, ngrid)
                        (tg < tend || (tg == tend && hit == 0 && !landed)) || break
                        if record
                            if tg == integ.t
                                logpoint!(tg, integ.u)
                            else
                                integ(xs, tg)
                                logpoint!(tg, xs)
                            end
                        end
                        ngrid += ndout
                    end
                    if landed || hit < 0
                        if thit < integ.t
                            SciMLBase.change_t_via_interpolation!(integ, thit)
                            thit < tn && add_tstop!(integ, tn)
                        end
                        logjump!(thit, integ.u)
                        R.last = Inf
                        events!(thit, integ.u)
                        if status !== :success || follow!(thit, integ.u)
                            done = true
                            break
                        end
                        logjump!(thit, integ.u)
                        SciMLBase.derivative_discontinuity!(integ, true)
                        if hit < 0
                            nkink = thit - lastkink < 1e-9 * (opts.t1 - opts.t0) ?
                                    nkink + 1 : 0
                            lastkink = thit
                            if nkink > 200
                                k = findmax(began)[2]
                                status, message = :failed,
                                "$(cm.insts[cm.units[k]].name) switches endlessly near t = $(round(thit; sigdigits=8)) s (chattering). Add hysteresis or a small time constant."
                                done = true
                                break
                            end
                        end
                    elseif hit > 0
                        if thit < integ.t
                            SciMLBase.change_t_via_interpolation!(integ, thit)
                            # the solver forgets a stop once it lands on it, the end of the run included
                            thit < tn && add_tstop!(integ, tn)
                        end
                        R.last = Inf
                        g = cm.guards[hit][2]
                        acts = !isempty(g.actions) || g.kind === :stop
                        acts && limits && logpoint!(thit, integ.u)
                        if fire!(hit, thit, integ.u)
                            done = true
                            break
                        end
                        pr.grd(gnew, integ.u, R, thit)
                        for k in 1:ng
                            (k == hit || !crossed(gnow[k], gnew[k], cm.guards[k][2].dir)) &&
                                (gnow[k] = passed(gnow[k], gnew[k], k == hit))
                        end
                        if (acts || library) && follow!(thit, integ.u)
                            done = true
                            break
                        end
                        acts && limits && logpoint!(thit, integ.u)
                        SciMLBase.derivative_discontinuity!(integ, true)
                        nkink = thit - lastkink < 1e-9 * (opts.t1 - opts.t0) ? nkink + 1 : 0
                        lastkink = thit
                        if nkink > 200 || length(events) > opts.maxevents
                            status = :failed
                            message = "$(cm.flat.names[cm.guards[hit][1]]) switches endlessly near t = $(round(thit; sigdigits=8)) s (chattering). Add hysteresis or a small time constant."
                            done = true
                            break
                        end
                    end
                    if cancel[]
                        status, message = :cancelled,
                        "Cancelled at t = $(round(integ.t; sigdigits=6)) s."
                        done = true
                        break
                    end
                    if progress !== nothing && time() - lastprogress > 0.1
                        lastprogress = time()
                        progress((integ.t - opts.t0) / (opts.t1 - opts.t0), tlog, dlog, ns)
                    end
                    change && integ.t < tn && return true
                end
                done && break
            end
            # ---- boundary at nb
            isbreak = ib <= length(nbrk) && nbrk[ib] == nb
            istick = any(==(nb), nextick)
            (isbreak || istick) && limits && dense == 0 && logpoint!(tn, integ.u)
            R.last = Inf
            if isbreak
                pr.src(dummy, integ.u, R, tn)
                ib += 1
                if settle!(tn, integ.u)
                    break
                end
            end
            ticked = dotick!(nb, tn, integ.u)
            jumped = library && !ticked && events!(tn, integ.u)
            if status !== :success || (ticked || jumped) && follow!(tn, integ.u)
                break
            end
            ongrid = ngrid == nb
            if ongrid || ((isbreak || istick) && limits) || nb == n1
                logpoint!(tn, integ.u)
                ongrid && (ngrid += ndout)
            end
            while ia[] <= length(at) && at[ia[]] <= tn
                sample!(tn, integ.u)
            end
            nb == n1 && break
            (isbreak || ticked || jumped) &&
                SciMLBase.derivative_discontinuity!(integ, true)
        end
        return false
    end
    integ = integrator(alg, xv, opts.t0)
    accepted = rejected = calls = 0
    while true
        change = Base.invokelatest(advance!, integ)::Bool
        accepted += integ.stats.naccept
        rejected += integ.stats.nreject
        calls += integ.stats.nf
        change || break
        integ = Base.invokelatest(otherintegrator, choice, integrator, integ, warnings)
    end
    tend::Float64, xend::Vector{Float64} = integ.t, integ.u
    state === nothing || (state[] = (copy(xend), copy(R.z)))
    status in (:cancelled, :failed, :infeasible) && record &&
        (isempty(tlog) || tlog[end] < tend) && all(isfinite, xend) &&
        logpoint!(tend, xend)
    pr.sig(ybuf, xend, R, tend)
    ledger = buildledger(cm, xend, store0, ybuf[(ns + 1):end])
    meta = Dict{String, Any}(
        "modelId" => cm.model.id, "modelDigest" => all_ ? modeldigest(cm) : "",
        "program" => first(cm.key, 16),
        "solver" => String(opts.solver), "reltol" => opts.reltol,
        "abstol" => opts.abstol, "dt" => opts.dt, "dtmax" => dtmax, "tStart" => opts.t0, "tStop" =>
            opts.t1,
        "tEnd" => tend, "outputInterval" => opts.outdt, "seed" => opts.seed,
        "steps" => steps, "accepted" => accepted, "rejected" => rejected, "rhsCalls" =>
            calls,
        "solvers" =>
            [Dict{String, Any}("from" => t, "name" => n) for (t, n) in choice.used],
        "ticks" => length.(ticktimes), "events" => length(events),
        "clocks" =>
            [Dict("period" => Float64(c[1]), "offset" => Float64(c[2])) for c in cm.clocks],
        "profiles" => profiledigests(cm), "scopes" => scopemap(cm), "devices" =>
            devicemeta(cm.insts),
        "solves" => solvelog(R.kernels), "assembleSeconds" => cm.timing["assemble"],
        "compileSeconds" => cm.timing["native"], "structuralCacheHit" => cm.cachehit,
        "runSeconds" => (time_ns() - wall0) / 1e9, "versions" => versions())
    library && (meta["switchings"] = Dict{String, Any}(
        cm.insts[i].path => Int(n) for (i, n) in zip(cm.units, began) if n > 0))
    all_ && return RunResult(status, message, tlog, dlog, cm.signals, cm.index, ticktimes,
        tickdata, tickcols, events, ledger, warnings, copy(xend), meta)
    place = Dict(k => i for (i, k) in enumerate(kept))
    return RunResult(
        status, message, tlog, dlog, cm.signals[kept], keptindex(cm, kept, place),
        ticktimes, tickdata, [[place[k] for k in c] for c in tickcols],
        events, ledger, warnings, copy(xend), meta)
end

solvername(alg) = String(nameof(typeof(alg)))
"The other solver, from where `integ` is now. Without the package for stiff models, the explicit one goes on."
function otherintegrator(choice::Choice, integrator, integ, warnings)
    implicit = !choice.implicit
    if implicit
        try
            needpackages("stiff solver")
        catch e
            e isa ModelError || rethrow()
            choice.automatic = false
            push!(warnings,
                "The model is stiff, so the run takes more steps than it needs. The solver for stiff models, OrdinaryDiffEqRosenbrock, is not installed here.")
            return integrator(Tsit5(), integ.u, integ.t)
        end
    end
    alg = implicit ? Base.invokelatest(algorithm, Val(:rodas5p)) : Tsit5()
    choice.implicit = implicit
    choice.calls = 0
    push!(choice.used, integ.t => solvername(alg))
    return Base.invokelatest(integrator, alg, copy(integ.u), integ.t)
end

"Where a shortened record has each signal, other names included if the model has any."
function keptindex(cm, kept, place)
    index = Dict{String, Int}(cm.signals[k].name => place[k] for k in kept)
    length(cm.index) == length(cm.signals) && return index
    for (n, k) in cm.index
        i = get(place, k, 0)
        i == 0 || (index[n] = i)
    end
    return index
end

"Names the state that was changing fastest for its size when a run broke down."
function runaway(cm, R, x, t)
    nx = length(cm.x0) - length(cm.meters)
    (nx < 1 || !all(isfinite, x)) && return ""
    dx = similar(x)
    cm.prog.rhs(dx, x, R, t)
    v, k = findmax(i -> isfinite(dx[i]) ? abs(dx[i]) / (abs(x[i]) + cm.xnom[i]) : Inf, 1:nx)
    return v == 0 ? "" :
           " The state changing fastest was $(cm.xnames[k]), at $(round(x[k]; sigdigits=4))."
end

# Sign bookkeeping: a guard sitting exactly on zero after it fired counts as being on the far side.
@inline passed(old, new, fired) = new != 0 ? new : fired ? -sign(old) * floatmin() : old
# While it stays exactly there it does not cross again: a signal may rest on a limit.
@inline crossed(a, b, dir) = !(b == 0 && abs(a) <= floatmin()) &&
                             ((a < 0 && b >= 0 && dir >= 0) ||
                              (a > 0 && b <= 0 && dir <= 0))

function profiledigests(cm)
    Dict{String, Any}(b.path * "." * String(k) =>
                          Dict("source" => v.source, "digest" => v.digest) for b in cm.insts
    for (k, v) in b.prm if v isa Profile)
end

function solvelog(ks)
    (k = findfirst(q -> q isa Supervisor && !isempty(q.solves), ks);
        k === nothing ? nothing : solvesummary(ks[k]))
end

# Which signals each scope shows, by input.
function scopemap(cm)
    Dict{String, Any}(b.path => [cm.signals[k].name for q in b.ins
                       for k in b.src[q.name] if k > 0]
    for b in cm.insts if b.def.type == "control.scope")
end

const VERSIONS = Ref{Union{Nothing, Vector{Pair{String, Any}}}}(nothing)
const VERSIONS_LOCK = ReentrantLock()
"Versions recorded with every run. Returns a new dictionary: runs on other threads ask at the same time."
function versions()
    list = lock(VERSIONS_LOCK) do
        VERSIONS[] === nothing && (VERSIONS[] = Pair{String, Any}[
            "julia" => string(VERSION), "os" => string(Sys.KERNEL, " ", Sys.MACHINE),
            "OpenDynamics" => string(pkgversion(@__MODULE__)), "OrdinaryDiffEqTsit5" => string(pkgversion(OrdinaryDiffEqTsit5))])
        VERSIONS[]
    end
    return Dict{String, Any}(list)
end

# ---------------------------------------------------------------- energy ledger

function buildledger(cm::Compiled, xe, e0, e1)
    isempty(cm.meters) && isempty(cm.stores) && return Dict{String, Any}()
    nx = length(cm.x0) - length(cm.meters)
    rows = [Dict{String, Any}("block" => pth, "name" => mt.name,
                "role" => String(mt.role), "energy" => xe[nx + j])
            for (j, (pth, mt)) in enumerate(cm.meters)]
    stored = [Dict{String, Any}("block" => cm.stores[k][1], "name" => cm.stores[k][2],
                  "initial" => e0[k], "final" => e1[k], "change" => e1[k] - e0[k])
              for k in eachindex(cm.stores)]
    return closeledger(rows, stored)
end

"""
Close the balance: inputs − served − exports − losses − change in storage. Flows are boundary
crossings only, so internal transfers are not counted twice.
"""
function closeledger(rows, stored)
    total(role) = sum((r["energy"] for r in rows if r["role"] == role); init = 0.0)
    input, served, exported, loss = total("input"), total("served"), total("export"),
    total("loss")
    ds = sum((s["change"] for s in stored); init = 0.0)
    mismatch = input - served - exported - loss - ds
    throughput = abs(input) + abs(served) + abs(exported) + abs(loss) + total("passed") +
                 sum((abs(s["change"]) for s in stored); init = 0.0)
    return Dict{String, Any}(
        "flows" => rows, "stores" => stored, "input" => input, "served" => served,
        "export" => exported, "loss" => loss, "storedChange" => ds,
        "unserved" => total("unserved"), "curtailed" => total("curtailed"),
        "mismatch" => mismatch, "throughput" => throughput,
        "relativeResidual" => abs(mismatch) / max(1.0, throughput))
end
