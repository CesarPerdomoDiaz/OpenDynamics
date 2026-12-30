# Operating points and linearisation of the supported smooth subset.

struct Linearization
    A::Matrix{Float64}
    B::Matrix{Float64}
    C::Matrix{Float64}
    D::Matrix{Float64}
    states::Vector{String}
    input::String
    output::String
    t::Float64
    x::Vector{Float64}
    residual::Float64
    warnings::Vector{String}
end

"""
    operatingpoint(model; at)

The state at which to linearise: `:initial`, `:steady` (solve dx/dt = 0 from the initial state) or a
time, reached by simulating the model.
"""
function operatingpoint(cm::Compiled, at)
    R = rundata(cm, runoptions(cm.model.experiment), EventRecord[])
    nx = length(cm.x0) - length(cm.meters)
    t = at isa Real ? Float64(at) : runoptions(cm.model.experiment).t0
    xv = copy(cm.x0)
    fill!(R.due, true)
    if at isa Real && at > runoptions(cm.model.experiment).t0
        ending = Ref{Any}(nothing)
        r = simulate(cm, merge(cm.model.experiment, Dict{String, Any}("tStop" => t));
            record = false, state = ending)
        r.status === :success ||
            fail("operating-point", "The run to t = $t s did not finish: $(r.message)")
        xv = r.xend
        copylibrary!(cm, R, ending[][2])
        cm.prog.src(zeros(1), xv, R, t)
        cm.prog.act(0, xv, R, t)
        cm.prog.tick(zeros(1), xv, R, t)
    else
        firstvalues!(cm, R, xv, t)
        cm.prog.tick(zeros(1), xv, R, t)
        rememberconditions!(cm, R, xv, t)
        settlelibrary!(cm, R, xv, nextfloat(t))
    end
    if at === :steady
        # Sources are taken at the end of the run so that a step has already happened.
        t = runoptions(cm.model.experiment).t1
        cm.prog.src(zeros(1), xv, R, t)
        settlelibrary!(cm, R, xv, t)
        rounds = 0
        @label again
        rounds += 1
        f!(dx, z) = (cm.prog.rhs(dx, z, R, t); dx)
        dx = similar(xv)
        for _ in 1:60
            f!(dx, xv)
            norm(dx[1:nx]) <= 1e-12 * (1 + norm(xv[1:nx])) && break
            J = jacobian(f!, xv, nx)
            step = pinv(J) * dx[1:nx]
            λ = 1.0
            n0 = norm(dx[1:nx])
            while λ > 1e-4
                trial = copy(xv)
                trial[1:nx] .-= λ .* step
                f!(dx, trial)
                if norm(dx[1:nx]) < n0
                    xv = trial
                    break
                end
                λ /= 2
            end
            λ <= 1e-4 && break
        end
        # a library block may have reached a limit on the way, and then the equilibrium is another one
        rounds < 20 && settlelibrary!(cm, R, xv, t) && @goto again
    end
    return xv, R, t
end

"Take over what library blocks remember from the state vector of a run."
function copylibrary!(cm::Compiled, R::RunData, z)
    for i in cm.units
        b = cm.insts[i]
        for k in (b.doff + 1):(b.doff + b.nd)
            R.z[k] = z[k]
        end
    end
    copyto!(R.z, cm.woff + 1, z, cm.woff + 1, cm.nwatch)
    return nothing
end
"Events of library blocks that are due in this state. Returns whether there were any."
function settlelibrary!(cm::Compiled, R::RunData, x, t)
    return libraryevents!(cm, R, x, t, zeros(length(cm.units)), zeros(cm.nwatch), false)
end

"""
    unsmooth(compiled, R, x, t) -> pulsing, idle

Library blocks that a linear model cannot describe in this state: those that change at times of their own, such as a
modulator, and those whose outputs follow no small change, because they are at a limit or only switch.
"""
function unsmooth(cm::Compiled, R::RunData, x, t)
    pulsing, idle = String[], String[]
    cm.nwatch == 0 && return pulsing, idle
    cm.prog.con(zeros(cm.nwatch), x, R, t)       # also hands every such block its inputs
    for i in cm.units
        b, w = cm.insts[i], R.units[cm.insts[i].unit]
        (isempty(w.on) || isempty(b.ins)) && continue
        xv, zv = x[(b.xoff + 1):(b.xoff + b.nx)], R.z[(b.doff + 1):(b.doff + b.nd)]
        if knowsedges(w.block) && EB.next_edge(w.block, xv, zv, w.u, t) < Inf
            push!(pulsing, b.name)
        elseif !follows(w, xv, zv, t)
            push!(idle, b.name)
        end
    end
    return pulsing, idle
end
"Does an output follow a small change of a state or of an input that acts at once?"
function follows(w::LibraryUnit, x, z, t)
    out(x, u) = (y = map(similar, w.y); EB.outputs!(y, w.block, x, z, u, t); y)
    at_rest = out(x, w.u)
    for k in eachindex(x), side in (1, -1)

        v = copy(x)
        v[k] += side * 1e-6 * max(1, abs(v[k]))
        isequal(out(v, w.u), at_rest) || return true
    end
    direct = EB.feedthrough(w.block)
    for k in eachindex(w.u), e in eachindex(w.u[k]), side in (1, -1)
        direct[k] || continue
        u = deepcopy(w.u)
        u[k][e] += side * 1e-6 * max(1, abs(u[k][e]))
        isequal(out(x, u), at_rest) || return true
    end
    return false
end
function pulsetext(names)
    return "$(join(names, " and ")) $(length(names) == 1 ? "changes" : "change") at times of $(length(names) == 1 ? "its" : "their") own, as pulses or once in a period"
end

# Central differences with a step scaled to each state: exact up to rounding for linear models.
function jacobian(f!, xv, nx)
    J = zeros(nx, nx)
    a, b = similar(xv), similar(xv)
    for j in 1:nx
        h = cbrt(eps()) * max(1.0, abs(xv[j]))
        w = copy(xv)
        w[j] += h
        up = w[j]
        f!(a, w)
        w[j] = xv[j] - h
        dn = w[j]
        f!(b, w)
        J[:, j] .= (a[1:nx] .- b[1:nx]) ./ (up - dn)
    end
    return J
end

"""
    linearize(model, input, output; at=:initial, openloop=false)

Linear model from an input added to the signal `input` ("block.port") to the signal `output`. With
`openloop=true` the signal is cut and replaced by the input, which gives the loop transfer function.
"""
function linearize(m::Model, input::AbstractString, output::AbstractString;
        at = :initial, openloop::Bool = false)
    base = compile(m)
    warnings = String[]
    isempty(base.clocks) || fail("not-smooth",
        "This diagram contains sampled blocks, so it has no single continuous linear model.";
        hint = "Linearise the continuous plant alone, or replace the sampled controller by its continuous counterpart.")
    xop, Rop, top = Base.invokelatest(operatingpoint, base, at)
    pulsing, idle = Base.invokelatest(unsmooth, base, Rop, xop, top)
    isempty(pulsing) ||
        fail("not-smooth", "$(pulsetext(pulsing)), so this diagram has no linear model.";
            hint = "Linearise the plant and the controller without the modulator, with averaged voltages.")
    append!(warnings,
        ["$q is at a limit or only switches: its output does not follow small changes at this operating point."
         for q in idle])
    for q in (input, output)
        haskey(base.index, q) ||
            fail("unknown-signal", "There is no signal \"$q\"."; hint = didyoumean(q, keys(base.index)))
    end
    cm = compile(m; inject = [base.signals[base.index[input]].name], cut = openloop)
    return Base.invokelatest(
        linearize_at, base, cm, xop, Rop.z, input, output, at, openloop, warnings)
end

function linearize_at(base, cm, xop, zop, input, output, at, openloop, warnings)
    nx = length(cm.x0) - length(cm.meters)
    nx = max(nx, 0)
    _, R0, t = operatingpoint(base, at isa Real ? at : :initial)
    at === :steady && (t = runoptions(base.model.experiment).t1)
    R = rundata(cm, runoptions(cm.model.experiment), EventRecord[])
    cm.prog.src(zeros(1), xop, R, t)
    cm.prog.act(0, xop, R, t)
    copylibrary!(cm, R, zop)
    copylibrary!(base, R0, zop)
    base.prog.src(zeros(1), xop, R0, t)
    yb = zeros(length(base.signals) + length(base.stores))
    base.prog.sig(yb, xop, R0, t)
    u0 = openloop ? yb[base.index[input]] : 0.0
    R.inj[1] = u0
    # active constraints make the derivative one-sided
    if !isempty(cm.guards)
        g = zeros(length(cm.guards))
        cm.prog.grd(g, xop, R, t)
        for (k, (path, gd)) in enumerate(cm.guards)
            abs(g[k]) < 1e-7 && push!(warnings,
                "$(cm.flat.names[path]) is exactly at a switching point ($(gd.label)); the linear model holds on one side only.")
        end
    end
    for b in cm.insts
        b.def.type in ("control.saturation", "control.pid") || continue
        a, c = b.def.type == "control.pid" ? ("v", "u") : ("", "")
        if b.def.type == "control.pid"
            v = yb[base.index[b.path * ".v"]]
            (v > b.prm[:upper] || v < b.prm[:lower]) && push!(warnings,
                "$(b.name) is saturated at the operating point, so it has zero small-signal gain.")
        elseif haskey(base.index, b.path * ".y")
            v = yb[base.index[b.path * ".y"]]
            (v >= b.prm[:upper] || v <= b.prm[:lower]) && push!(warnings,
                "$(b.name) is saturated at the operating point, so it has zero small-signal gain.")
        end
    end
    f!(dx, z) = (cm.prog.rhs(dx, z, R, t); dx)
    ny = length(cm.signals) + length(cm.stores)
    k = cm.index[output]
    outv(z) = (w = zeros(ny); cm.prog.sig(w, z, R, t); w[k])
    dx = similar(xop)
    f!(dx, xop)
    resid = nx == 0 ? 0.0 : norm(dx[1:nx], Inf)
    resid > 1e-6 * (1 + norm(xop[1:nx], Inf)) && push!(warnings,
        "The operating point is not an equilibrium: the largest state derivative is $(round(resid; sigdigits=3)).")
    A = jacobian(f!, xop, nx)
    C = zeros(1, nx)
    for j in 1:nx
        h = cbrt(eps()) * max(1.0, abs(xop[j]))
        a, b = copy(xop), copy(xop)
        a[j] += h
        b[j] -= h
        C[1, j] = (outv(a) - outv(b)) / (a[j] - b[j])
    end
    h = cbrt(eps()) * max(1.0, abs(u0))
    d1, d2 = similar(xop), similar(xop)
    R.inj[1] = u0 + h
    f!(d1, xop)
    y1 = outv(xop)
    R.inj[1] = u0 - h
    f!(d2, xop)
    y2 = outv(xop)
    R.inj[1] = u0
    B = reshape((d1[1:nx] .- d2[1:nx]) ./ (2h), nx, 1)
    D = fill((y1 - y2) / (2h), 1, 1)
    tidy(M) = (s = maximum(abs, M; init = 0.0);
        map(v -> abs(v) < 1e-9 * max(s, 1e-3) ? 0.0 : v, M))
    return Linearization(tidy(A), tidy(B), tidy(C), tidy(D), cm.xnames[1:nx],
        String(input), String(output), t, xop[1:nx], resid, warnings)
end

"Keep only states that the input reaches or the output sees, by structure."
function reduced(l::Linearization)
    n = size(l.A, 1)
    reach(M, seed) = (
        r = copy(seed); while true
            q = r .| [any(M[i, j] != 0 && r[j] for j in 1:n) for i in 1:n]
            q == r && return r
            r = q
        end)
    ctr = reach(l.A, [any(!=(0), l.B[i, :]) for i in 1:n])
    obs = reach(permutedims(l.A), [any(!=(0), l.C[:, i]) for i in 1:n])
    k = findall(ctr .& obs)
    return l.A[k, k], l.B[k, :], l.C[:, k], l.D, l.states[k]
end

"Controllability or observability by the PBH test on each eigenvalue; returns the failing modes."
function unreachablemodes(A, B)
    n = size(A, 1)
    s = max(opnorm(A), opnorm(B), 1e-300)
    return [λ for λ in eigvals(A) if svdvals([A - λ * I B])[n] < 1e-9 * s]
end
unobservablemodes(A, C) = unreachablemodes(permutedims(A), permutedims(C))

"""
    lqr(A, B, Q, R)

State-feedback gain for u = −K x, from the stable invariant subspace of the Hamiltonian matrix.
Returns the gain, the Riccati solution and its residual.
"""
function lqr(A, B, Q, R)
    n, m = size(B)
    size(A) == (n, n) && size(Q) == (n, n) && size(R) == (m, m) ||
        fail("lqr", "The matrix sizes do not agree.")
    (issymmetric(Q) && issymmetric(R)) || fail("lqr", "Q and R must be symmetric.")
    minimum(eigvals(Symmetric(Q))) >= -1e-12 * max(1, opnorm(Q)) ||
        fail("lqr", "Q must be positive semidefinite.")
    minimum(eigvals(Symmetric(R))) > 0 || fail("lqr", "R must be positive definite.")
    bad = [λ for λ in unreachablemodes(A, B) if real(λ) >= -1e-9]
    isempty(bad) || fail("lqr-uncontrollable",
        "No stabilising gain exists: the mode at $(join([modetext(λ) for λ in bad], ", ")) is unstable and the input cannot influence it.";
        hint = "Check the actuator connection and the state order.")
    H = [A -B*(R \ B'); -Q -A']
    F = schur(complex(H))
    sel = real.(F.values) .< 0
    count(sel) == n || fail("lqr",
        "The Riccati equation has no stabilising solution; Q may leave an undamped mode unobserved.")
    F = ordschur(F, sel)
    U = F.Z[:, 1:n]
    X = real(U[(n + 1):2n, :] / U[1:n, :])
    X = (X + X') / 2
    K = R \ (B' * X)
    res = norm(A' * X + X * A - X * B * K + Q) / max(1.0, norm(X))
    return (; K, X, residual = res, poles = eigvals(A - B * K))
end
function modetext(λ)
    abs(imag(λ)) < 1e-12 * max(1, abs(λ)) ? string(round(real(λ); sigdigits = 4)) :
    string(round(real(λ); sigdigits = 4), " ± ", round(abs(imag(λ)); sigdigits = 4), "i")
end

"Observer gain placing the error dynamics by duality with LQR."
function observergain(A, C, Qn, Rn)
    r = lqr(permutedims(A), permutedims(C), Qn, Rn)
    return (; L = permutedims(r.K), r.X, r.residual, r.poles)
end
