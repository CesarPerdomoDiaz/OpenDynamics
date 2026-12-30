# Spectra against the series with Bessel functions in D. G. Holmes and T. A. Lipo, Pulse Width
# Modulation for Power Converters, 2003, chapter 3, and chapter 11 for modules in series.

"Bessel function of the first kind and whole order, from its integral over one turn."
function bessel(n, x)
    N = 1024
    return sum(cospi(2n * k / N) * cos(x * sinpi(2k / N)) +
               sinpi(2n * k / N) * sin(x * sinpi(2k / N))
    for k in 0:(N - 1)) / N
end

"""
The harmonic h of a leg that switches between -1 and 1, as a complex amplitude, for the
reference `M cos(w t)` and p periods of the triangle in one of the reference. The pulses lie in
the middle of the periods, so the triangle of the book is turned by half a turn. Sampling delays
the reference by half a period on average if done once, by a quarter if done twice.
"""
function published(h, M, p, sampling; most = 25)
    late = Dict("natural" => 0.0, "once" => pi / p, "twice" => pi / 2p)[sampling]
    total = zero(ComplexF64)
    function add(m, n)
        abs(m * p + n) == h || return
        q = sampling == "natural" ? m : m + n / p
        a = q == 0 ? (abs(n) == 1 ? M : 0.0) :
            4 / (pi * q) * bessel(n, q * pi / 2 * M) *
            sin(((sampling == "once" ? q : m) + n) * pi / 2)
        phase = -m * pi - n * late
        total += a * cis(m * p + n == h ? phase : -phase)
    end
    add(0, h)
    foreach(m -> (add(m, h - m * p); add(m, -h - m * p)), 1:most)
    return total
end
"The harmonic h of a signal that jumps by `s` at the times t, given in parts of the period."
harmonic(h, jumps) = sum(s * cispi(-2h * t) for (t, s) in jumps) / (im * pi * h)

"The jumps of a gate in the reference period after `t0`, each from off (-1) to on (1)."
function jumps(e, t0, T)
    return [[((t - t0) / T, 2.0) for t in e.rises if t0 < t <= t0 + T]
            [((t - t0) / T, -2.0) for t in e.falls if t0 < t <= t0 + T]]
end

@testset "spectrum of a leg" begin
    f0, p = 50.0, 21
    for sampling in ("natural", "once", "twice")
        worst = 0.0
        for M in (0.3, 0.9)
            b = BridgeModulator(; phases = 1, frequency = p * f0, sampling)
            r = run_model(["m" => b], [], 1.1 / f0; start = -0.1 / f0,
                inputs = ["m.reference" => t -> [M * cospi(2 * f0 * t)]])
            e = jumps(edges_of(r, "m.gates")[1], 0.0, 1 / f0)
            worst = max(worst, maximum(1:130) do h
                abs(harmonic(h, e) - published(h, M, p, sampling))
            end)
        end
        record("SC04", "sampling $sampling: 130 harmonics against the published series", worst, 1e-10)
    end
end

@testset "spectrum of modules in series" begin
    f0, p, M, N = 50.0, 15, 0.85, 3
    b = ModuleModulator(; phases = 1, modules = N, frequency = p * f0, sampling = "natural")
    r = run_model(["m" => b], [], 1.1 / f0; start = -0.1 / f0,
        inputs = ["m.reference" => t -> [M * cospi(2 * f0 * t)]])
    e = edges_of(r, "m.gates")
    # the voltage of the chain: the first leg of each module less the second, 1 for all on
    chain = reduce(vcat,
        [(t, (isodd(k) ? s : -s) / 2N) for (t, s) in jumps(e[2k - 1], 0.0, 1 / f0)]
        for k in 1:2N)
    # the same series, of which only the multiples of 2N and the odd sidebands remain
    function series(h)
        total = h == 1 ? complex(M) : zero(ComplexF64)
        for m in (2N) .* (1:4), n in (h - m * p, -h - m * p)

            isodd(n) || continue
            a = 4 / (pi * m) * bessel(n, m * pi / 2 * M) * sin((m + n) * pi / 2)
            total += a * cispi(m * p + n == h ? -m : m)
        end
        return total
    end
    record("SC05", "three full bridges in series: 250 harmonics against the series",
        maximum(h -> abs(harmonic(h, chain) - series(h)), 1:250), 1e-10)
    record("SC05", "  largest harmonic from the 2nd to the 60th",
        maximum(h -> abs(harmonic(h, chain)), 2:60), 1e-10)
end
