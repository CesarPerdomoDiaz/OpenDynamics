# Tables as smooth curves, for laws and for behaviours.

"""
    Curve(x, y)

A curve through points with growing `x`, given by a cubic between each two of them (F. N. Fritsch,
R. E. Carlson, Monotone Piecewise Cubic Interpolation, SIAM Journal on Numerical Analysis 17,
1980). It rises where the points rise and falls where they fall, never overshoots, and has no
corners, so a solver needs no event at the points. Beyond the ends it goes on straight.

    value, slope = Curve([0.0, 1.0, 2.0], [0.0, 1.0, 10.0])(1.5)
"""
struct Curve
    x::Vector{Float64}
    y::Vector{Float64}
    slopes::Vector{Float64}
    function Curve(x, y)
        n = length(x)
        n == length(y) >= 2 ||
            throw(ArgumentError("a curve needs two points or more, with as many values"))
        all(i -> x[i] < x[i + 1], 1:(n - 1)) ||
            throw(ArgumentError("the places of a curve have to grow"))
        h = diff(x)
        d = diff(y) ./ h
        m = zeros(n)
        for i in 2:(n - 1)
            # the weighted harmonic mean of Fritsch and Butland, 0 at a turn
            d[i - 1] * d[i] > 0 || continue
            a, b = 2h[i] + h[i - 1], h[i] + 2h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
        end
        # At an end a parabola through three points, kept from turning round.
        function ending(h1, h2, d1, d2)
            s = ((2h1 + h2) * d1 - h1 * d2) / (h1 + h2)
            s * d1 <= 0 && return 0.0
            return d1 * d2 <= 0 && abs(s) > 3abs(d1) ? 3d1 : s
        end
        m[1] = n == 2 ? d[1] : ending(h[1], h[2], d[1], d[2])
        m[n] = n == 2 ? d[1] : ending(h[n - 1], h[n - 2], d[n - 1], d[n - 2])
        return new(collect(Float64, x), collect(Float64, y), m)
    end
end
function (c::Curve)(q)
    x, y, m = c.x, c.y, c.slopes
    q <= x[1] && return y[1] + m[1] * (q - x[1]), m[1] + zero(q)
    q >= x[end] && return y[end] + m[end] * (q - x[end]), m[end] + zero(q)
    i = clamp(searchsortedlast(x, q), 1, length(x) - 1)        # also for q that is no number
    h = x[i + 1] - x[i]
    t, d = (q - x[i]) / h, (y[i + 1] - y[i]) / h
    a, b = 3d - 2m[i] - m[i + 1], m[i] + m[i + 1] - 2d
    return y[i] + h * t * (m[i] + t * (a + t * b)), m[i] + t * (2a + 3t * b)
end
rises(c::Curve) = all(i -> c.y[i] <= c.y[i + 1], 1:(length(c.y) - 1))
