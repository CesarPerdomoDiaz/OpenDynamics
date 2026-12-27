# Reference for the second agent study: a web line with five driven rollers and a DC network.
# Plain fixed-step Runge-Kutta in Julia, written from SPEC.md. Shares no code with OpenDynamics or with the Python model given to the agents.
module Reference2
export LINE, line, NET, net

# ------------------------------------------------------------------ web line
const LINE = (
    r=[0.10, 0.12, 0.15, 0.12, 0.10], J=[0.15, 0.30, 0.60, 0.30, 0.15], b=[0.05, 0.06, 0.10, 0.06, 0.05],
    k=[1.2, 1.2, 1.5, 1.2, 1.2], R=[0.8, 0.8, 0.6, 0.8, 0.8], L=[8e-3, 8e-3, 6e-3, 8e-3, 8e-3],
    Kp=[4.0, 6.0, 8.0, 6.0, 4.0], Ki=[40.0, 50.0, 60.0, 50.0, 40.0], Vmax=60.0, Ts=0.005, gear=ones(5), Jm=zeros(5),
    len=[1.5, 4.0, 3.0, 1.5], EA=30000.0, Tset=[100.0, 60.0, 90.0, 120.0], T0=80.0, T5=(110.0, 140.0), t5=9.0,
    tauf=[0.05, 0.05, 0.05, 0.05], Kpt=[1.0e-4, 2.0e-4, 1.5e-4, 1.0e-4], Kit=[1.0e-4, 1.5e-4, 1.2e-4, 1.0e-4], trim=0.05, Tst=0.02,
    vline=2.0, tramp=(1.0, 5.0), tstop=14.0)
pi_step(e, I, Kp, Ki, Ts, lim) = begin
    v = Kp * e + I
    (v > lim && e > 0) || (v < -lim && e < 0) || (I += Ki * Ts * e)
    clamp(v, -lim, lim), I
end
"All signals every `h` seconds. gear: motor speed over roller speed; J is at the roller, Jm at the motor shaft."
function line(; h=0.001, kw...)
    q = merge(LINE, kw)
    n = 5; Jt = q.J .+ q.Jm .* q.gear .^ 2; kt = q.k .* q.gear
    x = [zeros(10); q.Tset; q.Tset]                      # i, w, T, filtered T
    vref(t) = q.vline * clamp((t - q.tramp[1]) / (q.tramp[2] - q.tramp[1]), 0, 1)
    u = zeros(5); I = zeros(5); It = zeros(4); trim = zeros(4)
    function f!(d, x, T5)
        @inbounds for j in 1:5
            up = j == 1 ? q.T0 : x[9+j]; dn = j == 5 ? T5 : x[10+j]
            d[j] = (u[j] - q.R[j] * x[j] - kt[j] * x[5+j]) / q.L[j]
            d[5+j] = (kt[j] * x[j] - q.b[j] * x[5+j] + q.r[j] * (dn - up)) / Jt[j]
        end
        @inbounds for s in 1:4
            va = q.r[s] * x[5+s]; vb = q.r[s+1] * x[6+s]; up = s == 1 ? q.T0 : x[9+s]
            d[10+s] = (q.EA * (vb - va) + va * up - vb * x[10+s]) / q.len[s]
            d[14+s] = (x[10+s] - x[14+s]) / q.tauf[s]
        end
        return d
    end
    N = round(Int, q.tstop / h); m = round(Int, q.Ts / h); mt = round(Int, q.Tst / h)
    a, b, c, d, y = (zeros(18) for _ in 1:5); X = zeros(18, N + 1); U = zeros(5, N + 1); TR = zeros(4, N + 1); V = zeros(N + 1)
    for s in 0:N
        t = s * h
        if s % mt == 0; for j in 1:4; trim[j], It[j] = pi_step(q.Tset[j] - x[14+j], It[j], q.Kpt[j], q.Kit[j], q.Tst, q.trim); end; end
        if s % m == 0; for j in 1:5; u[j], I[j] = pi_step((vref(t) + sum(@view trim[1:j-1]; init=0.0)) / q.r[j] - x[5+j], I[j], q.Kp[j], q.Ki[j], q.Ts, q.Vmax); end; end
        X[:, s+1] = x; U[:, s+1] = u; TR[:, s+1] = trim; V[s+1] = vref(t)
        s == N && break
        T5 = t >= q.t5 - 1e-9 ? q.T5[2] : q.T5[1]
        f!(a, x, T5); @. y = x + h / 2 * a; f!(b, y, T5); @. y = x + h / 2 * b; f!(c, y, T5); @. y = x + h * c; f!(d, y, T5)
        @. x += h / 6 * (a + 2b + 2c + d)
        any(!isfinite, x) && break
    end
    return (; t=range(0; step=h, length=N + 1), i=X[1:5, :], w=X[6:10, :], T=X[11:14, :], Tf=X[15:18, :], u=U, trim=TR, vref=V, v=q.r .* X[6:10, :], q)
end

# ------------------------------------------------------------------ DC network
const NET = (
    V0=[385.0, 385.0], Rd=[0.10, 0.20], tau=[2e-3, 4e-3], at=[1, 4],                                  # rectifier at bus 1, battery at bus 4
    from=[1, 2, 3, 2], to=[2, 3, 4, 5], R=[0.04, 0.05, 0.06, 0.05], L=[60e-6, 80e-6, 90e-6, 70e-6],   # cables
    Rs=[0.02, 0.03], Ls=[50e-6, 60e-6],                                                               # source filters
    C=[2.0e-3, 1.5e-3, 1.2e-3, 1.5e-3, 1.0e-3],
    P0=[0.0, 8e3, 0.0, 6e3, 5e3], P1=[0.0, 16e3, 0.0, 6e3, 12e3], ts=[0.0, 0.10, 0.0, 0.0, 0.20], G=[0.0, 0.0, 1 / 60, 0.0, 0.0],
    Ppv=9e3, tpv=0.30, Ppv1=2e3, taupv=3e-3, tstop=0.4)
function net(; h=1e-5, every=5, x0=nothing, warm=0.3, kw...)
    q = merge(NET, kw); nb = length(q.C); nc = length(q.R); ns = 2
    # x: bus voltages, cable currents, source currents, source voltages, PV power
    ib(j) = j; ic(j) = nb + j; is(j) = nb + nc + j; ie(j) = nb + nc + ns + j; ip = nb + nc + 2ns + 1; nx = ip
    P = copy(q.P0); pv = Ref(q.Ppv)
    function f!(d, x)
        for j in 1:nb; d[j] = -(P[j] / x[j] + q.G[j] * x[j]); end
        d[3] += x[ip] / x[3]
        for j in 1:nc
            local fr, to, i = q.from[j], q.to[j], x[ic(j)]
            d[ic(j)] = (x[fr] - x[to] - q.R[j] * i) / q.L[j]; d[fr] -= i; d[to] += i
        end
        for j in 1:ns
            local i, to = x[is(j)], q.at[j]
            d[is(j)] = (x[ie(j)] - x[to] - q.Rs[j] * i) / q.Ls[j]; d[to] += i
            d[ie(j)] = (q.V0[j] - q.Rd[j] * i - x[ie(j)]) / q.tau[j]
        end
        for j in 1:nb; d[j] /= q.C[j]; end
        d[ip] = (pv[] - x[ip]) / q.taupv
        return d
    end
    a, b, c, d, y = (zeros(nx) for _ in 1:5)
    rk!(x) = (f!(a, x); (@. y = x + h / 2 * a); f!(b, y); (@. y = x + h / 2 * b); f!(c, y); (@. y = x + h * c); f!(d, y); (@. x += h / 6 * (a + 2b + 2c + d)); x)
    x = x0 === nothing ? [fill(380.0, nb); zeros(nc); zeros(ns); q.V0; q.Ppv] : copy(x0)
    N = round(Int, q.tstop / h); X = zeros(nx, N ÷ every + 1); ok = true
    for s in 0:N
        t = s * h
        for j in 1:nb; P[j] = t >= q.ts[j] - 1e-12 ? q.P1[j] : q.P0[j]; end
        pv[] = t >= q.tpv - 1e-12 ? q.Ppv1 : q.Ppv
        s % every == 0 && (X[:, s÷every+1] = x)
        s == N && break
        rk!(x)
        if any(!isfinite, x) || minimum(@view x[1:nb]) < 50; ok = false; X = X[:, 1:s÷every+1]; break; end
    end
    return (; ok, t=(0:size(X, 2)-1) .* (h * every), v=X[1:nb, :], ic=X[nb+1:nb+nc, :], is=X[nb+nc+1:nb+nc+ns, :], e=X[nb+nc+ns+1:nb+nc+2ns, :], pv=X[ip, :], q)
end
end
