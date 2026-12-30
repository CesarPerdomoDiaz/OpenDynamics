# Converters against exact solutions, rectifiers against textbook formulas. The exact solutions
# are written by hand from the equations of each interval, without the package.

"x' = A x + b after the time h"
function after(A, b, x, h)
    n = length(x)
    return (exp([A b; zeros(1, n + 1)] * h) * [x; 1.0])[1:n]
end
function pulses(T, D, N)
    return t -> [mod(t, T) < D * T],
    sort!([k * T for k in 0:N] ∪ [(k + D) * T for k in 0:N])
end
"A switched interval that ends early when the current x[1] reaches zero; `rest` continues without it."
function untilzero(A, b, x, h, rest)
    after(A, b, x, h)[1] >= 0 && return after(A, b, x, h)
    lo, hi = 0.0, h
    for _ in 1:90
        m = (lo + hi) / 2
        after(A, b, x, m)[1] > 0 ? (lo = m) : (hi = m)
    end
    return rest(after(A, b, x, lo), h - lo)
end

function buck(; V = 48.0, L = 100e-6, C = 100e-6, R = 4.0, Rs = 0.01, Rd = 0.02, Vf = 0.7,
        T = 2e-5, D = 0.4, N = 400)
    c = Circuit([source("V1", 1, 0; input = 1), switch("S1", 1, 2; gate = 1, r = Rs),
        diode("D1", 0, 2; r = Rd, vf = Vf), inductor("L1", 2, 3, L),
        capacitor("C1", 3, 0, C), resistor("R1", 3, 0, R)])
    x = zeros(2)
    for _ in 1:N
        x = after([-Rs/L -1/L; 1/C -1/(R * C)], [V / L, 0], x, D * T)
        x = untilzero([-Rd/L -1/L; 1/C -1/(R * C)], [-Vf / L, 0], x, (1 - D) * T,
            (y, h) -> [0.0, y[2] * exp(-h / (R * C))])
    end
    return c, constant(V), pulses(T, D, N)..., N * T, x
end

function inverter(; Vdc = 600.0, R = 5.0, L = 5e-3, r = 0.0)
    ps = [source("Vdc", 1, 0; input = 1)]
    for j in 1:3
        push!(ps, switch("SH$j", 1, 1 + j; gate = 2j - 1, r),
            switch("SL$j", 1 + j, 0; gate = 2j, r), diode("DH$j", 1 + j, 1; r),
            diode("DL$j", 0, 1 + j; r), inductor("L$j", 1 + j, 4 + j, L),
            resistor("R$j", 4 + j, 8, R))
    end
    return Circuit(ps)
end

@testset "converters against exact solutions" begin
    let (c, s, gate, ts, tend, x) = buck()
        q = travel(c, s, gate, ts, tend)
        record("E01", "buck converter with losses, 400 periods from rest",
            maximum(abs.(q.x - x) ./ abs.(x)), 1e-9)
    end
    let V = 12.0, L = 10e-6, C = 200e-6, R = 50.0, T = 1e-5, D = 0.4, N = 300
        idle(y, h) = [0.0, y[2] * exp(-h / (R * C))]
        x = [0.0, 20.0]
        for _ in 1:N
            on = [x[1] + V / L * D * T, idle(x, D * T)[2]]
            x = untilzero([0 -1/L; 1/C -1/(R * C)], [V / L, 0], on, (1 - D) * T, idle)
        end
        c = Circuit([source("V1", 1, 0; input = 1), inductor("L1", 1, 2, L),
            switch("S1", 2, 0; gate = 1), diode("D1", 2, 3),
            capacitor("C1", 3, 0, C; x0 = 20.0), resistor("R1", 3, 0, R)])
        s = travel(c, constant(V), pulses(T, D, N)..., N * T)
        record("E02", "boost converter whose current reaches zero, ideal parts",
            abs(s.x[2] - x[2]) / x[2], 1e-8)
    end
    let V = 24.0, Lm = 50e-6, n = 2.0, C = 100e-6, R = 10.0, T = 2e-5, D = 0.45, N = 400
        idle(y, h) = [0.0, y[2] * exp(-h / (R * C))]
        x = zeros(2)
        for _ in 1:N
            on = [x[1] + V / Lm * D * T, idle(x, D * T)[2]]
            x = untilzero([0 -n/Lm; n/C -1/(R * C)], zeros(2), on, (1 - D) * T, idle)
        end
        rest = [switch("S1", 2, 0; gate = 1), diode("D1", 3, 4), capacitor("C1", 4, 0, C),
            resistor("R1", 4, 0, R)]
        c = Circuit([source("V1", 1, 0; input = 1); inductor("Lm", 1, 2, Lm);
                     transformer("T1", 1, 2, 0, 3, n); rest])
        s = travel(c, constant(V), pulses(T, D, N)..., N * T)
        record("E03", "flyback converter with an ideal transformer",
            abs(s.x[2] - x[2]) / x[2], 1e-8)
        # Two coils with 98 % coupling instead: with the second one open, only the first counts.
        # Its leakage has no path when the switch opens, so the run is refused.
        c = Circuit(
            [source("V1", 1, 0; input = 1); inductor("L1", 1, 2, Lm);
             inductor("L2", 0, 3, Lm / n^2); rest];
            coupled = [("L1", "L2") => 0.98Lm / n])
        record("E04", "current slope of coupled coils",
            abs(Position(c, [true, false]).B[1, 1] * Lm - 1), 1e-12)
        e = refusal(() -> travel(c, constant(V), pulses(T, D, 2)..., 2T))
        @test says(e, "L1", "S1", "J")
    end
    let Vdc = 600.0, R = 5.0, L = 5e-3, f = 50.0, T = 1e-4, N = 200
        duty(j, n) = 0.5 + 0.4sin(2pi * f * n * T - 2pi * (j - 1) / 3)
        function high(j, t)
            n = floor(Int, t / T + 1e-9)
            return abs(t - (n + 0.5) * T) < duty(j, n) * T / 2
        end
        gates(t) = [high(j, t) == upper for j in 1:3 for upper in (true, false)]
        ts = [(n + 0.5 + s * duty(j, n) / 2) * T for n in 0:(N - 1) for j in 1:3
              for s in (-1, 1)]
        ts = sort!([ts; [n * T for n in 0:N]])
        x = zeros(3)
        for k in 1:(length(ts) - 1)
            h = ts[k + 1] - ts[k]
            v = [high(j, (ts[k] + ts[k + 1]) / 2) for j in 1:3]
            v = Vdc .* (v .- sum(v) / 3)
            x = v ./ R .+ (x .- v ./ R) .* exp(-R * h / L)
        end
        s = travel(inverter(), constant(Vdc), gates, ts, N * T)
        record("E05", "three-phase inverter, 6 switches and 6 diodes, 10 kHz",
            maximum(abs.(s.x - x)) / maximum(abs, x), 1e-11)
        @test s.positions <= 9                   # the start and the 8 that occur
    end
end

@testset "rectifiers against textbook formulas" begin
    Vll, w, L, Id = 400.0, 2pi * 50, 2e-3, 20.0
    waves(shift) = Waves([0, 0, 0, Id], [fill(Vll * sqrt(2 / 3), 3); 0], [w, w, w, 0],
        [shift, shift - 2pi / 3, shift + 2pi / 3, 0])
    function bridge(valve)
        ps = Part[]
        for j in 1:3
            push!(ps, source("V$j", j, 0; input = j),
                inductor("L$j", j, 3 + j, L; x0 = (0.0, -Id, Id)[j]),
                valve("T$j", 3 + j, 7, j), valve("T$(3 + j)", 8, 3 + j, 3 + j))
        end
        return Circuit([currentsource("Id", 7, 8; input = 4); ps]; steady = [4])
    end
    lost = 3w * L / pi * Id                      # by the overlap of two conducting valves
    s = travel(bridge((n, a, b, k) -> diode(n, a, b)), waves(0.0), t -> Bool[], Float64[],
        0.06; mean = 1, from = 0.04)
    record("E06", "diode bridge with overlap, mean voltage",
        abs(s.mean / (3sqrt(2) / pi * Vll - lost) - 1), 1e-9)
    # Valve j of the upper row is fired at 30° + (j−1)·120° + α of the first voltage, the lower
    # ones 180° later, each with a second pulse 60° after the first. The pulses are short, so
    # the thyristors have to go on by themselves.
    c = bridge((n, a, b, k) -> thyristor(n, a, b; gate = k))
    for (id, degrees) in (("E07", 30), ("E08", 75), ("E09", 120))
        at(k) = pi / 6 + deg2rad(degrees) + (k <= 3 ? k - 1 : k - 2.5) * 2pi / 3
        pulse(t) = [any(q -> mod(w * t - at(k) - q, 2pi) < 0.05, (0, pi / 3)) for k in 1:6]
        ts = [(at(k) + q + d + 2pi * n) / w for k in 1:6 for q in (0, pi / 3)
              for d in (0, 0.05) for n in -2:4]
        start = at(1) / w                        # T1 takes over from T3 while T5 conducts
        s = travel(c, waves(at(1)), t -> pulse(t + start), sort!(ts) .- start, 0.06;
            mean = 1, from = 0.04, z0 = initialmemory(c; conducting = ["T3", "T5"]))
        record(id, "thyristor bridge fired at $(degrees)°, mean voltage",
            abs(s.mean - (3sqrt(2) / pi * Vll * cosd(degrees) - lost)) / Vll, 1e-9)
    end
end

@testset "a thyristor goes on without its gate until its current ends" begin
    Vm, R, L, w = 325.0, 10.0, 30e-3, 2pi * 50
    phi, Z = atan(w * L, R), hypot(R, w * L)
    c = Circuit([source("V1", 1, 0; input = 1), thyristor("T1", 1, 2; gate = 1),
        resistor("R1", 2, 3, R), inductor("L1", 3, 0, L)])
    worst = 0.0
    for degrees in (20, 60, 90, 150)
        a = deg2rad(degrees)
        # The current ends where this is zero (Rashid, Power Electronics, single-phase
        # controlled rectifier).
        f(b) = sin(b - phi) - sin(a - phi) * exp(-(b - a) / tan(phi))
        lo, hi = max(a + 1e-3, phi), 2pi
        for _ in 1:80
            m = (lo + hi) / 2
            f(m) > 0 ? (lo = m) : (hi = m)
        end
        # one short pulse at the angle a
        until(b) = travel(c, Waves([0.0], [Vm], [w], [0.0]), t -> [a < w * t < a + 0.01],
            [a / w, (a + 0.01) / w], b / w)
        s = until(4pi)
        worst = max(worst, abs(until(a + 0.5).x[1] / (Vm / Z) - f(a + 0.5)))
        # off, on, off; and it stays off in the next positive half-wave
        @test s.changes == 3 && abs(s.x[1]) < 1e-7
        @test isclosed(c, 1, until(lo - 1e-6).z) && !isclosed(c, 1, until(lo + 1e-6).z)
    end
    record("E10", "thyristor with a coil, current half a radian after firing", worst, 1e-12)
    c = Circuit([source("V1", 1, 0; input = 1), source("V2", 2, 0; input = 2),
        thyristor("T1", 1, 3; gate = 1), thyristor("T2", 2, 3; gate = 2),
        resistor("R1", 3, 0, 2.0)])
    z, x = initialmemory(c), Float64[]
    now(u, gates) = (commutate!(x, z, c, u, gates); [isclosed(c, 1, z), isclosed(c, 2, z)])
    @test now([-10.0, 20.0], [true, false]) == [0, 0]      # not against its direction
    @test now([10.0, 20.0], [false, false]) == [0, 0]      # not without its gate
    @test now([10.0, 20.0], [true, false]) == [1, 0]
    @test now([10.0, 20.0], [false, false]) == [1, 0]      # the pulse ends, the current does not
    # Without coils the current passes to a valve with a higher voltage at once: firing the
    # second one puts out the first.
    @test now([10.0, 20.0], [false, true]) == [0, 1]
    @test branch(c, 5, x, z, [10.0, 20.0]) == (20.0, 10.0)
    @test now([10.0, -20.0], [false, false]) == [0, 0]
    @test now([10.0, 20.0], [false, false]) == [0, 0]
end

@testset "a current that only fades away ends as well" begin
    # The thyristor discharges a capacitor into another one. Its current never turns negative,
    # but a hundred time constants later it is off, and a later pulse of the source finds it so.
    c = Circuit(
        [source("V1", 1, 0; input = 1), capacitor("C1", 1, 2, 1e-6; x0 = -10.0),
            thyristor("T1", 2, 3; gate = 1, r = 1.0), capacitor("C2", 3, 0, 1e-6)];
        steady = [1])
    s = travel(c, constant(0.0), t -> [t < 1e-7], [1e-7], 1e-4)
    @test s.x ≈ [-5, 5] && !isclosed(c, 1, s.z)
    x, z = copy(s.x), copy(s.z)
    commutate!(x, z, c, [20.0], [false])
    @test !isclosed(c, 1, z) && x == s.x
end

@testset "what an ideal circuit leaves open" begin
    c = Circuit([source("V1", 1, 0; input = 1), switch("S1", 1, 2; gate = 1),
        switch("S2", 2, 0; gate = 2)])
    record("E11", "two open switches in series share the voltage",
        abs(branch(c, 2, Float64[], [0.0], [10.0])[1] - 5), 1e-12)
    c = Circuit([source("V1", 1, 0; input = 1), resistor("R1", 1, 2, 1.0),
        switch("S1", 2, 0; gate = 1), switch("S2", 2, 0; gate = 2)])
    record("E12", "two closed switches in parallel share the current",
        abs(branch(c, 3, Float64[], [3.0], [10.0])[2] - 5), 1e-12)
end
