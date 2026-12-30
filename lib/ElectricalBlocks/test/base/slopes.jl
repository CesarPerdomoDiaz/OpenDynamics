# Implicit solvers look for the slopes of all rates, many of them with numbers that carry their
# own derivative. A block that converts its states to Float64 stops them, and one that takes a
# short cut, such as a ratio at zero, gives them a wrong slope. So every block is asked with such
# numbers, and the answer is compared with differences.

"A number and its derivative."
struct Slope <: Real
    v::Float64
    d::Float64
end
Base.convert(::Type{Slope}, a::Real) = Slope(a, 0.0)
Base.convert(::Type{Slope}, a::Slope) = a
Slope(a::Real) = convert(Slope, a)
Slope(a::Slope) = a
Base.promote_rule(::Type{Slope}, ::Type{<:Real}) = Slope
Base.zero(::Type{Slope}) = Slope(0.0, 0.0)
Base.one(::Type{Slope}) = Slope(1.0, 0.0)
Base.float(a::Slope) = a
Base.:+(a::Slope, b::Slope) = Slope(a.v + b.v, a.d + b.d)
Base.:-(a::Slope, b::Slope) = Slope(a.v - b.v, a.d - b.d)
Base.:-(a::Slope) = Slope(-a.v, -a.d)
Base.:*(a::Slope, b::Slope) = Slope(a.v * b.v, a.v * b.d + a.d * b.v)
Base.:/(a::Slope, b::Slope) = Slope(a.v / b.v, (a.d - a.v / b.v * b.d) / b.v)
Base.:^(a::Slope, n::Integer) = Slope(a.v^n, n * a.v^(n - 1) * a.d)
Base.:^(a::Slope, n::Slope) = exp(n * log(a))
Base.sincos(a::Slope) = (sin(a), cos(a))
function Base.atan(a::Slope, b::Slope)
    Slope(atan(a.v, b.v), (b.v * a.d - a.v * b.d) / (a.v^2 + b.v^2))
end
function Base.hypot(a::Slope, b::Slope)
    r = hypot(a.v, b.v)
    return Slope(r, r == 0 ? 0.0 : (a.v * a.d + b.v * b.d) / r)
end
for (f, slope) in ((:sin, :(cos(v))), (:cos, :(-sin(v))), (:exp, :(exp(v))),
    (:expm1, :(exp(v))), (:log, :(1 / v)), (:sqrt, :(1 / 2sqrt(v))), (:abs, :(sign(v))),
    (:abs2, :(2v)))
    @eval Base.$f(a::Slope) = (v = a.v; Slope($f(v), $slope * a.d))
end
for f in (:<, :<=, :(==), :isless)
    @eval Base.$f(a::Slope, b::Slope) = $f(a.v, b.v)
end
Base.min(a::Slope, b::Slope) = b.v < a.v ? b : a
Base.max(a::Slope, b::Slope) = b.v > a.v ? b : a
Base.copysign(a::Slope, b::Slope) = signbit(a.v) == signbit(b.v) ? a : -a
Base.rem(a::Slope, b::Slope) = Slope(rem(a.v, b.v), a.d)
Base.mod(a::Slope, b::Slope) = Slope(mod(a.v, b.v), a.d)
# What only jumps has no slope.
for f in (:sign, :round, :floor, :isfinite, :isnan, :signbit)
    @eval Base.$f(a::Slope) = $f(a.v)
end
Base.floor(T::Type{<:Integer}, a::Slope) = floor(T, a.v)
Base.round(T::Type{<:Integer}, a::Slope) = round(T, a.v)
Base.round(a::Slope, r::RoundingMode) = round(a.v, r)

"The largest difference between both kinds of slopes of all rates and outputs, relative to their size."
function slope_error(b)
    x, z = initial_continuous(b), copy(initial_discrete(b))
    k, t, on = 0, 1e-9, fill(false, condition_count(b))
    u = Tuple(map!(_ -> 1 + 0.7sin(1.7(k += 1)), zeros(p.size), zeros(p.size))
    for p in inports(b))
    start!(x, z, b, u, 0.0)
    for _ in 1:10
        conditions!(on, b, x, z, u, t)
        foreach(j -> event!(x, b, j, on[j], z, u, t), eachindex(on))
    end
    function answers(x)
        dx, y = similar(x), Tuple(zeros(eltype(x), p.size) for p in outports(b))
        derivatives!(dx, b, x, z, u, t)
        outputs!(y, b, x, z, u, t)
        return reduce(vcat, (vec(collect(q)) for q in y); init = dx)
    end
    worst = 0.0
    # at the start, where many states are zero, and a little beside it, away from every bend
    for shift in (0.0, 3e-4), j in eachindex(x)

        p = x .+ shift .* (1 .+ abs.(x))
        exact = [q.d for q in answers([Slope(v, i == j) for (i, v) in enumerate(p)])]
        h = 1e-5 * max(1, abs(p[j]))
        sides = [answers([i == j ? v + s * h : v for (i, v) in enumerate(p)])
                 for s in (1, -1)]
        rough = (sides[1] - sides[2]) / 2h
        shift == 0 && !(sides[1] + sides[2] ≈ 2answers(p)) && continue       # a bend or a jump
        worst = max(worst, maximum(abs, exact - rough) / (1 + maximum(abs, rough)))
    end
    return worst
end

@testset "slopes for implicit solvers" begin
    types = filter(T -> T <: SignalBlock && !isempty(initial_continuous(T())), blocks())
    errors = fetch.([Threads.@spawn slope_error(T()) for T in types])
    record("BA06", "slopes of $(length(types)) blocks with states against differences",
        maximum(errors), 1e-5)
    foreach((T, e) -> e > 1e-5 && println("      ", T, ": ", e), types, errors)
end
