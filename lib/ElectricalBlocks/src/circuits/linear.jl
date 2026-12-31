# Linear algebra for numbers of very different size, for any kind of number.

const STRUCTURE = 1e-9            # zero for numbers made of ones, turns ratios and gains only

"""
Powers of two for the rows and columns of A that bring its entries near one. A matrix that is
symmetric apart from signs gets the same for both.
"""
function balanced(A)
    m, n = size(A)
    rows, cols = ones(m), ones(n)
    for _ in 1:12
        r, c = zeros(m), zeros(n)
        for j in 1:n, i in 1:m

            v = Float64(abs(A[i, j])) * rows[i] * cols[j]
            r[i], c[j] = max(r[i], v), max(c[j], v)
        end
        all(v -> v == 0 || 0.25 <= v <= 4, r) && all(v -> v == 0 || 0.25 <= v <= 4, c) &&
            break
        for (f, s) in ((r, rows), (c, cols)), i in eachindex(f)

            f[i] > 0 && (s[i] *= 2.0^round(-log2(f[i]) / 2))
        end
    end
    return rows, cols
end

"""
All y with A y = 0, as the columns of a matrix, the columns of A that are independent, and the largest
number that counted as zero: anything below `zero_`, where all rows and columns have the size one.
Whole numbers stay exact, so what is zero by structure is zero in the answer.
"""
function kernel(A::AbstractMatrix{T}; zero_ = STRUCTURE) where {T}
    m, n = size(A)
    rows, cols = balanced(A)
    B = T[A[i, j] * rows[i] * cols[j] for i in 1:m, j in 1:n]
    order, rank, left = collect(1:n), 0, 0.0      # columns in the order in which they were chosen
    while rank < min(m, n)
        k = rank + 1
        big, at = zero(T), (k, k)
        for j in k:n, i in k:m

            abs(B[i, j]) > 1.001big && ((big, at) = (abs(B[i, j]), (i, j)))
        end
        big > zero_ || (left = Float64(big); break)
        i, j = at
        if i != k
            for l in 1:n
                B[i, l], B[k, l] = B[k, l], B[i, l]
            end
        end
        if j != k
            for l in 1:m
                B[l, j], B[l, k] = B[l, k], B[l, j]
            end
            order[j], order[k] = order[k], order[j]
        end
        p = B[k, k]
        for l in k:n
            B[k, l] /= p
        end
        for l in (k + 1):n
            f = B[k, l]
            iszero(f) && continue
            for i in 1:m
                i == k || (B[i, l] -= B[i, k] * f)
            end
        end
        for i in 1:m
            i == k || (B[i, k] = zero(T))
        end
        rank = k
    end
    K = zeros(T, n, n - rank)
    for (c, l) in enumerate((rank + 1):n)
        K[order[l], c] = one(T)
        for i in 1:rank
            abs(B[i, l]) > 1e-12 && (K[order[i], c] = -B[i, l])       # else what rounding left
        end
        K[:, c] .*= cols
        s = maximum(abs, view(K, :, c))
        K[:, c] ./= T(2.0^round(log2(Float64(s))))
    end
    return K, sort!(order[1:rank]), left
end

"A·B, where what only rounding has left over is zero."
function product(A, B)
    C, size_ = A * B, abs.(A) * abs.(B)
    C[abs.(C) .< STRUCTURE .* size_] .= 0
    return C
end

"""
The solution X of A X = B, and how wrong it may be. The first `nodes` rows of A add up currents and
their unknowns are potentials; the next ones, up to `n`, add up voltages and their unknowns are
currents. The error of a column is relative to the largest potential, or current, that it has or
that is added up anywhere. It is infinite if there is no solution.
"""
function solved(A::Matrix{T}, B, nodes, n) where {T}
    size(A, 1) == 0 && return Matrix{T}(B), 0.0
    rows, cols = balanced(A)
    S, R = T.(A .* rows .* cols'), T.(B .* rows)
    F = lu(S; check = false)
    issuccess(F) || return zeros(T, size(B)), Inf
    X = F \ R
    # One step of refinement has the size of the error that rounding has left.
    D = F \ (R - S * X)
    X += D
    X .*= cols
    D .*= cols
    all(isfinite, X) || return X, Inf
    terms = abs.(A) * abs.(X) + abs.(B)
    most(Y, rows, j) = maximum(abs, view(Y, rows, j); init = zero(T))
    both = ((1:nodes, (nodes + 1):n), ((nodes + 1):n, 1:nodes))
    sizes = [max(most(X, own, j), most(terms, other, j))
             for (own, other) in both, j in axes(X, 2)]
    # what is zero but for rounding is compared with a small part of the rest
    sizes = max.(sizes, maximum(sizes; init = zero(T)) / 10^6)
    worst = 0.0
    for (g, (own, _)) in enumerate(both), j in axes(X, 2)

        sizes[g, j] > 0 && (worst = max(worst, Float64(most(D, own, j) / sizes[g, j])))
    end
    return X, worst
end
inverse(A) = isempty(A) ? copy(A) : inv(A)      # Julia 1.10 cannot invert an empty matrix
