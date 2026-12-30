# Transforms: back to the start, power, and against matrices written down from their definitions.

"The matrix of a linear block, from its answers to unit vectors."
matrix(b, n, more...) = reduce(hcat, evaluate(b, Float64.(1:n .== k), more...) for k in 1:n)
"Columns for n quantities without a pattern."
values_for(n) = [3sin(7.3k + 1.1n) for k in 1:n]

const SCALED = [(T, kw, n, angle)
                for (T, kw, n, angle) in (
    (ClarkeTransform, (;), 3, false), (ParkTransform, (;), 3, true),
    (MultiphaseTransform, (; system = "five phases", second_turns = 3), 5, true),
    (MultiphaseTransform, (; system = "two stars", second_turns = -7), 6, true),
    (MultiphaseTransform, (; system = "six phases"), 6, true))]

@testset "forward and back" begin
    worst = power = 0.0
    for (T, kw, n, turns) in SCALED, scale in ("amplitude", "power"),
        angle in (0.0, 0.8, -40.0)
        more = turns ? (angle,) : ()
        there, back = T(; kw..., scale), T(; kw..., scale, inverse = true)
        @test check(there) && check(back)
        v, i = values_for(n), reverse(values_for(n)) .+ 0.4
        a, b = evaluate(there, v, more...), evaluate(there, i, more...)
        worst = max(worst, maximum(abs, evaluate(back, a, more...) - v))
        scale == "power" && (power = max(power, abs(dot(a, b) - dot(v, i))))
    end
    for angle in (0.8, -40.0)
        v = values_for(3)
        there, back = AxesRotation(), AxesRotation(inverse = true)
        @test check(there) && check(back)
        a = evaluate(there, evaluate(ClarkeTransform(), v), angle)
        worst = max(worst, maximum(abs, a - evaluate(ParkTransform(), v, angle)),
            maximum(abs, evaluate(ClarkeTransform(inverse = true), evaluate(back, a, angle)) -
                         v))
        there, back = SymmetricalComponents(), SymmetricalComponents(inverse = true)
        @test check(there) && check(back)
        worst = max(worst,
            maximum(abs,
                reduce(vcat, evaluate(back, evaluate(there, v, 2v .+ 1)...)) - [v; 2v .+ 1]))
    end
    record("SC14", "transforms that return to the start", worst, 1e-13)
    record("SC14", "  power, with the scale that keeps it", power, 1e-13)
end

@testset "against their matrices" begin
    c(degrees) = cosd(degrees)
    s(degrees) = sind(degrees)
    # for two stars the published one, with the rows alpha, beta, z1, z2, o1, o2 and the
    # columns a1, b1, c1, a2, b2, c2
    stars = [c(0) c(120) c(240) c(30) c(150) c(270)
             s(0) s(120) s(240) s(30) s(150) s(270)
             c(0) c(240) c(120) c(150) c(30) c(270)
             s(0) s(240) s(120) s(150) s(30) s(270)
             1 1 1 0 0 0
             0 0 0 1 1 1] / 3
    five = [[c(72k) for _ in 1:1, k in 0:4]; [s(72k) for _ in 1:1, k in 0:4]
            [c(216k) for _ in 1:1, k in 0:4]; [s(216k) for _ in 1:1, k in 0:4]
            fill(0.5, 1, 5)] * 2 / 5
    clarke3 = [2 -1 -1; 0 sqrt(3) -sqrt(3); 1 1 1] / 3
    worst = 0.0
    for (b, back, wanted, more) in (
        (ClarkeTransform(), ClarkeTransform(inverse = true), clarke3, ()),
        (MultiphaseTransform(), MultiphaseTransform(inverse = true), five, (0.0,)),
        (MultiphaseTransform(system = "two stars"),
        MultiphaseTransform(system = "two stars", inverse = true), stars, (0.0,)))
        n = size(wanted, 1)
        worst = max(worst, maximum(abs, matrix(b, n, more...) - wanted),
            maximum(abs, matrix(back, n, more...) - inv(wanted)))
    end
    a = cispi(2 / 3)
    fortescue = [1 a a^2; 1 a^2 a; 1 1 1] / 3
    v = [1.0 + 2im, -3.0, 0.5im]
    re, im_ = evaluate(SymmetricalComponents(), real(v), imag(v))
    worst = max(worst, maximum(abs, complex.(re, im_) - fortescue * v))
    record("SC15", "transforms against matrices from the literature", worst, 1e-14)
end

@testset "harmonics and their planes" begin
    # A harmonic of the phases has to appear in one place only, constant in axes that follow it.
    at5, at2, at6 = 0:72:288, [0, 120, 240, 30, 150, 270], 0:60:300
    worst = 0.0
    for (system, places, order, turns, wanted) in (
            ("five phases", at5, 1, 0, 1), ("five phases", at5, 3, 3, 3),
            ("five phases", at5, 5, 0, 5), ("two stars", at2, 1, 0, 1), (
            "two stars", at2, 5, 5, 3),
            ("two stars", at2, 7, -7, 3), ("six phases", at6, 1, 0, 1), (
            "six phases", at6, 2, 2, 3),
            ("six phases", at6, 3, 0, 6)),
        angle in (0.3, 2.0, 5.1)

        b = MultiphaseTransform(; system, second_turns = turns)
        found = evaluate(b, [cos(order * (angle - deg2rad(p))) for p in places], angle)
        exact = zeros(length(places))
        exact[wanted] = wanted >= 5 ? cos(order * angle) : 1.0
        worst = max(worst, maximum(abs, found - exact))
    end
    record("SC16", "harmonics of five and six phases in their planes", worst, 1e-13)
end
