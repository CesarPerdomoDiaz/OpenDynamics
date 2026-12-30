# Local stability, for continuous and for sampled models, and margins of a loop.

"""
    stabilityof(compiled, experiment, at, limit)

Returns the slowest mode relative to the stability limit (negative: disturbances die out), its uncertainty, the
time of the operating point and a sentence. Without clocks these are the poles of the linearised model. With clocks the
state after a sample is carried through one full cycle of all clocks, between-sample motion included, and the
eigenvalues of that map must lie inside the unit circle. `final` is the state at the end of a run already made.
"""
function stabilityof(cm::Compiled, ex, at, limit, final = nothing)
    nx = length(cm.x0) - length(cm.meters)
    t1 = runoptions(ex).t1
    if isempty(cm.clocks)
        nx > 0 ||
            throw(Unevaluated("inconclusive", "the model has no states, so there is nothing to be stable"))
        sym = at isa AbstractString ? Symbol(at) : at === nothing ? t1 : Float64(at)
        sym isa Symbol && !(sym in (:steady, :initial)) &&
            throw(Unevaluated("invalid", "\"at\" must be \"steady\", \"initial\" or a time"))
        c2 = withsettings(cm, ex)
        xop, R, t = operatingpoint(c2, sym)
        nopulses(c2, xop, R, t)
        A = jacobian((dx, z) -> (c2.prog.rhs(dx, z, R, t); dx), xop, nx)
        A = withoutidle(A, 0.0)
        λ, u = maximum(real, eigvals(A)), max(1e-9, 1e-7 * balancednorm(A))
        λ + limit < u && nolimitactive(c2, xop, R, t)         # with a frozen integral the pole sits at zero
        return λ + limit, u,
        t,
        "the largest real part among the poles is $(short(λ)) 1/s; it must be below $(short(0.0 - limit)) 1/s"
    end
    any(i -> !(cm.insts[i].def.type == "control.noise"), cm.kernels) &&
        throw(Unevaluated("inconclusive",
            "the energy-management block keeps internal memory that cannot be linearised; judge its behaviour with limits on signals instead"))
    at isa AbstractString && throw(Unevaluated("invalid",
        "a sampled model is judged at a time, so give \"at\" as a number of seconds or leave it out"))
    ta = at === nothing ? t1 : Float64(at)
    H = reduce(lcm, (c[1] for c in cm.clocks))
    sum(Float64(H / c[1]) for c in cm.clocks) <= 20_000 ||
        throw(Unevaluated("inconclusive",
            "the clocks share no short common period, so one full cycle is too long to analyse"))
    fine = merge(ex, Dict{String, Any}("reltol" => 1e-10, "abstol" => 1e-12, "tStop" => ta))
    x0, z0 = at === nothing && final !== nothing ? final : finalstate(cm, fine)
    if !isempty(cm.units)
        R = rundata(cm, runoptions(cm.model.experiment), EventRecord[])
        copyto!(R.z, z0)
        nopulses(cm, x0, R, ta)
    end
    # a continuous library block keeps in its discrete states only when it started
    slots = sort!(unique!(Int[k for b in cm.insts if b.unit == 0 || b.clock > 0
                              for (o, n) in ((o => b.outw[q] for (q, o) in b.hoff)..., b.doff =>
        b.nd) for k in (o + 1):(o + n)]))
    cycle = merge(fine,
        Dict{String, Any}("tStart" => ta, "tStop" => ta + Float64(H), "outputInterval" =>
            Float64(H)))
    n = nx + length(slots)
    n <= 200 ||
        throw(Unevaluated("inconclusive", "the model has $n states and samples, too many for this analysis"))
    flow(s) = (x = copy(x0); z = copy(z0); x[1:nx] .= s[1:nx]; z[slots] .= s[(nx + 1):end];
        (a, b) = finalstate(cm, cycle, (x, z)); [a[1:nx]; b[slots]])
    s0 = [x0[1:nx]; z0[slots]]
    M = zeros(n, n)
    for j in 1:n
        h = 1e-4 * max(1.0, abs(s0[j]))
        a, b = copy(s0), copy(s0)
        a[j] += h
        b[j] -= h
        M[:, j] .= (flow(a) .- flow(b)) ./ (a[j] - b[j])
    end
    M = withoutidle(M, 1.0)
    ρ = maximum(abs, eigvals(M))
    if ρ < 1 - limit + 1e-5
        R = rundata(cm, runoptions(cm.model.experiment), EventRecord[])
        copyto!(R.z, z0)
        nolimitactive(cm, x0, R, ta)
    end
    return ρ - (1 - limit), 1e-5,
    ta,
    "over one cycle of $(short(Float64(H))) s the slowest deviation is multiplied by $(short(ρ)); it must be below $(short(1 - limit))"
end
"""
The norm of a matrix after its states have been scaled to one another. The scale of a state, such as volts or per unit,
changes the norm but neither the poles nor how well they are known.
"""
function balancednorm(A)
    B = copy(A)
    LAPACK.gebal!('S', B)
    return opnorm(B, 1)
end
"""
Leave out states that nothing acts on and that act on nothing, such as the derivative filter of a PI controller. They
stay where they are for ever (`stay`: 0 on the diagonal of a derivative matrix, 1 on that of a map) and are no mode of the loop.
"""
function withoutidle(A, stay)
    s = 1e-12 * max(1.0, opnorm(A, 1))
    idle(j) = abs(A[j, j] - stay) <= s &&
              all(i -> i == j || (abs(A[i, j]) <= s && abs(A[j, i]) <= s), axes(A, 1))
    keep = [j for j in axes(A, 1) if !idle(j)]
    return isempty(keep) ? A : A[keep, keep]
end

"Pulses have no small deviations that could die out: an edge comes a little earlier or later instead."
function nopulses(cm, x, R, t)
    names = unsmooth(cm, R, x, t)[1]
    isempty(names) || throw(Unevaluated("inconclusive",
        "$(pulsetext(names)), and such a model has no operating point whose stability could be judged; use averaged voltages instead of the modulator, or limits on signals after a disturbance"))
end

# At an active limit small changes no longer pass, so the loop is open there. What remains may well be stable, but it is
# not the loop that was asked about.
function nolimitactive(cm, x, R, t)
    y = zeros(length(cm.signals) + length(cm.stores))
    cm.prog.sig(y, x, R, t)
    names = unsmooth(cm, R, x, t)[2]
    for (k, s) in enumerate(cm.signals)
        b = get(cm.flat.byid, s.path, nothing)
        b === nothing && continue
        ty = b.def.type
        lo, hi = get(b.prm, :lower, -Inf), get(b.prm, :upper, Inf)
        eps_ = 1e-9 * (hi - lo)
        ((ty in ("control.pid", "control.discrete_pid") && s.port == "v" &&
          (y[k] > hi + eps_ || y[k] < lo - eps_)) ||
         (ty == "control.saturation" && (y[k] >= hi - eps_ || y[k] <= lo + eps_))) &&
            push!(names, b.name)
    end
    isempty(names) || throw(Unevaluated("inconclusive",
        "$(join(unique(names), " and ")) is at its limit at t = $(short(t)) s, so the loop behind it is open there and its stability cannot be judged; choose another time with \"at\", or test with a disturbance that does not reach the limit"))
end
function withsettings(cm, ex)
    (m = cm.model;
        Compiled(
            Model(m.id, m.name, m.description, m.graph, m.layout, ex, m.extra, m.basedir),
            (getfield(cm, f) for f in fieldnames(Compiled)[2:end])...))
end

"State after the last sample of a run, optionally started from such a state."
function finalstate(cm, ex, start = nothing)
    opts = runoptions(ex)
    box = Ref{Any}(nothing)
    r = runloop(algorithm(Val(opts.solver)), cm, opts,
        Threads.Atomic{Bool}(false), nothing, false, Int[], 0, start, box)
    r.status === :success ||
        throw(Unevaluated("inconclusive", "the run to the operating point did not finish: $(r.message)"))
    return box[]
end

"""
    loopgain(model, signal; at)

State-space matrices of the loop broken at a signal, for negative feedback. A small test input added there
shows up as 1/(1 + L), from which L follows without having to know where the loop closes.
"""
function loopgain(m::Model, signal::AbstractString; at = :steady)
    l = linearize(m, signal, signal; at)
    D = l.D[1]
    abs(D) > 1e-9 || fail("no-loop", "The loop at $signal has no finite return path.")
    return l.A - l.B * l.C / D, l.B / D, -l.C / D, fill(1 / D - 1, 1, 1), l
end

function loopmargin(m, ex, kind, signal, at)
    m2 = Model(m.id, m.name, m.description, m.graph, m.layout, ex, m.extra, m.basedir)
    isempty(compile(m2; native = false).clocks) || throw(Unevaluated("inconclusive",
        "margins are computed for continuous models; this one samples. Use a \"stable\" check, or a limit on overshoot"))
    A, B, C, D, l = Base.invokelatest(
        loopgain, m2, signal; at = at isa AbstractString ? Symbol(at) : Float64(at))
    all(iszero, C) && all(iszero, D) &&
        throw(Unevaluated("invalid", "$signal is not part of a feedback loop"))
    any(q -> real(q) >= 0, eigvals(l.A)) && return kind === :phase_margin ? -180.0 : -Inf
    q = margins(A, B, C, D)
    return kind === :phase_margin ? q.pm : q.gm
end

"Smallest phase margin in degrees and gain margin in dB, with the frequencies at which they occur. Infinite when there is no crossing."
function margins(A, B, C, D)
    n = size(A, 1)
    F = hessenberg(A)
    Bq, Cq = F.Q' * B, C * F.Q
    G(w) = n == 0 ? complex(D[1]) : (Cq * ((1im * w * I - F.H) \ complex.(Bq)))[1] + D[1]
    mags = filter(>(1e-9), abs.(n == 0 ? [1.0] : eigvals(A)))
    lo, hi = isempty(mags) ? (1e-4, 1e4) : (minimum(mags) * 1e-4, maximum(mags) * 1e4)
    # include the gain crossing even when it lies far from every pole
    while abs(G(hi)) > 0.1 && hi < 1e12
        hi *= 10
    end
    ws = exp10.(range(log10(lo), log10(hi); length = 4000))
    g = G.(ws)
    root(f, a, b) = (
        fa = f(a); for _ in 1:80
            c = sqrt(a * b)
            fc = f(c)
            (fa < 0) == (fc < 0) ? ((a, fa) = (c, fc)) : (b = c)
        end; sqrt(a * b))
    pm, wp, gm, wg = Inf, NaN, Inf, NaN
    for k in 1:(length(ws) - 1)
        if (abs(g[k]) - 1) * (abs(g[k + 1]) - 1) < 0
            w = root(x -> abs(G(x)) - 1, ws[k], ws[k + 1])
            v = abs(mod(rad2deg(angle(G(w))) + 180 + 180, 360) - 180)
            v < pm && ((pm, wp) = (v, w))
        end
        if imag(g[k]) * imag(g[k + 1]) < 0 && real(g[k]) < 0 && real(g[k + 1]) < 0
            w = root(x -> imag(G(x)), ws[k], ws[k + 1])
            v = abs(20log10(abs(G(w))))
            v < gm && ((gm, wg) = (v, w))
        end
    end
    return (; pm, wp, gm, wg)
end
