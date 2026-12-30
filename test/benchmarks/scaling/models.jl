# The families of growing models used by native.jl, with their exact solutions.
using LinearAlgebra
# n first-order stages in a chain, dy_i/dt = (y_{i-1} - y_i)/tau_i, unit step at the input
function chainmatrix(n)
    (tau = [0.5 + 0.1 * mod(i, 7) for i in 1:n];
        (Matrix(Bidiagonal(-1 ./ tau, 1 ./ tau[2:end], :L)),
            [1 / tau[1]; zeros(n - 1)], tau))
end
# RLC ladder: n sections of series R, L and shunt C, driven by a 1 V step behind the first resistor
const LADDER = (R = 0.1, L = 1e-3, C = 1e-3, G = 0.01)
function laddermatrix(n)
    A = zeros(2n, 2n)
    b = zeros(2n)
    for k in 1:n          # i_k = x[2k-1], v_k = x[2k]
        A[2k - 1, 2k - 1] = -LADDER.R / LADDER.L
        A[2k - 1, 2k] = -1 / LADDER.L
        k > 1 ? (A[2k - 1, 2k - 2] = 1 / LADDER.L) : (b[1] = 1 / LADDER.L)
        A[2k, 2k - 1] = 1 / LADDER.C
        A[2k, 2k] = -LADDER.G / LADDER.C
        k < n && (A[2k, 2k + 1] = -1 / LADDER.C)
    end
    return A, b
end
"Exact response of x' = A x + b, x(0) = 0, at the given times."
exactstep(A, b, ts) = (xs = -(A \ b); [xs .- exp(A * t) * xs for t in ts])
