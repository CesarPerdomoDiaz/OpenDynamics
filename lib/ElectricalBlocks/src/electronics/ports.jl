# A linear network that is known by its S-parameters, as a sum of poles.
#
# Each port has an incoming wave a = (v + Z i) / (2 √Z) and an outgoing one b = (v − Z i) / (2 √Z),
# where i flows into the port and Z is the reference resistance. The fit says
#
#     b = S(s) a,   S(s) = D + Σ R_k / (s − p_k).
#
# With one group of states for each pole this is x' = A x + B a, b = C x + D a. Without the waves,
# the current of the ports is i = Y v − J, where the conductances Y = (I − D) (I + D)⁻¹ / Z do not
# change, and J depends on the states alone. So the ports are resistors, controlled sources and
# current sources, and nothing has to wait for itself.

"The states of a network with ports: x' = A x + B v, and the currents −J = C x."
struct PortStates <: SignalBlock
    rates::Matrix{Float64}              # A
    from_voltage::Matrix{Float64}       # B
    to_current::Matrix{Float64}         # C
    conductance::Matrix{Float64}        # Y, for the parts of the network
end
function settings(::Type{PortStates})
    [Setting(name, :table, zeros(1, 1); help)
     for (name, help) in (
        "rates" => "Rate of each state from each state",
        "from_voltage" => "Rate of each state from the voltage of each port",
        "to_current" => "Current into each port from each state",
        "conductance" => "Current into each port from the voltage of each port")]
end
function inports(b::PortStates)
    [Port("voltage"; size = (size(b.from_voltage, 2),), unit = "V", help = "Voltage of each port")]
end
function outports(b::PortStates)
    [Port("source_current"; size = (size(b.to_current, 1),), unit = "A",
        help = "Current into each port that comes from what the network has stored")]
end
feedthrough(::PortStates) = [false]
initial_continuous(b::PortStates) = zeros(size(b.rates, 1))
function outputs!(y, b::PortStates, x, z, u, t)
    for j in axes(b.to_current, 1)
        y[1][j] = sum(k -> b.to_current[j, k] * x[k], axes(b.to_current, 2); init = zero(eltype(x)))
    end
    return nothing
end
function derivatives!(dx, b::PortStates, x, z, u, t)
    for j in axes(b.rates, 1)
        dx[j] = sum(k -> b.rates[j, k] * x[k], axes(b.rates, 2); init = zero(eltype(dx))) +
                sum(k -> b.from_voltage[j, k] * u[1][k], axes(b.from_voltage, 2))
    end
    return nothing
end

"The power that the ports give to the sources. What is stored and what is heat cannot be told apart."
function balance(b::PortStates, x, z, u, t)
    power = sum(
        j -> u[1][j] *
             sum(k -> b.to_current[j, k] * x[k], axes(b.to_current, 2); init = zero(eltype(x))),
        axes(b.to_current, 1))
    return (; supplied = power, lost = power, stored = zero(power))
end

"The matrices A, B and C of S-parameters. A pole with an imaginary part stands for a pair."
function realisation(n, real_, imaginary, residues_real, residues_imaginary)
    pairs_ = imaginary .> 0
    m = n * sum(1 .+ pairs_; init = 0)
    A, B, C = zeros(m, m), zeros(m, n), zeros(n, m)
    at_ = 0
    for k in eachindex(real_)
        size_ = hypot(real_[k], imaginary[k])          # so that the states are as large as the waves
        part(table) = permutedims(reshape(table[k, :], n, n)) / size_
        for j in 1:n
            A[at_ + j, at_ + j] = real_[k]
            B[at_ + j, j] = size_
        end
        if !pairs_[k]
            C[:, (at_ + 1):(at_ + n)] = part(residues_real)
            at_ += n
            continue
        end
        for j in 1:n                                    # real part, then imaginary part
            A[at_ + n + j, at_ + n + j] = real_[k]
            A[at_ + j, at_ + n + j], A[at_ + n + j, at_ + j] = -imaginary[k], imaginary[k]
        end
        C[:, (at_ + 1):(at_ + n)] = 2part(residues_real)
        C[:, (at_ + n + 1):(at_ + 2n)] = -2part(residues_imaginary)
        at_ += 2n
    end
    return A, B, C
end

"""
Where a fit gives more energy than it takes: the frequency in rad/s, and how much larger the outgoing
waves can be than the incoming ones. `nothing` if it does so nowhere.

The largest singular value of S crosses `limit` only at frequencies that are imaginary eigenvalues of
a Hamiltonian matrix. So one look between each two of them is enough.
"""
function gain_of_waves(A, B, C, D; limit = 1 + 1e-6)
    one_ = one(D)
    size_at(w) = isfinite(w) ? opnorm(D + C * ((im * w * one(A) - A) \ B)) : opnorm(D)
    size_at(Inf) > limit && return Inf, size_at(Inf)
    isempty(A) && return nothing
    scale = maximum(abs, A)
    a, b = A / scale, B / scale
    R, S = D' * D - limit^2 * one_, D * D' - limit^2 * one_
    M = [a-b * (R \ (D' * C)) -limit * b * (R \ b');
         limit * C' * (S \ C) -a'+C' * D * (R \ b')]
    # Eigenvalues that are not quite imaginary do no harm here: they only add a look.
    marks = sort!([0.0; abs.(imag.(eigvals(M)))])
    push!(marks, 2marks[end] + 1)
    size_of(w) = size_at(w * scale)
    worst, top = size_of(0.0), 0.0
    for (low, high) in zip(marks[1:(end - 1)], marks[2:end])
        high > low && size_of((low + high) / 2) > limit || continue
        # In this piece the limit is exceeded everywhere. Where is it worst?
        looks = range(low, high; length = 41)
        k = argmax(size_of.(looks))
        l, r = looks[max(k - 1, 1)], looks[min(k + 1, 41)]
        for _ in 1:60
            m1, m2 = l + (r - l) / 3, r - (r - l) / 3
            size_of(m1) < size_of(m2) ? (l = m1) : (r = m2)
        end
        w = size_of(looks[k]) > size_of((l + r) / 2) ? looks[k] : (l + r) / 2
        size_of(w) > worst && ((worst, top) = (size_of(w), w))
    end
    return worst > limit ? (top * scale, worst) : nothing
end

"""
A linear network with several ports, given by poles and residues of its S-parameters.
"""
struct ScatteringNetwork <: TerminalBlock
    ports::Int
    reference_resistance::Float64
    poles_real::Vector{Float64}
    poles_imaginary::Vector{Float64}
    residues_real::Matrix{Float64}
    residues_imaginary::Matrix{Float64}
    direct::Matrix{Float64}
    inside::PortStates
end
function ScatteringNetwork(ports, Z, real_, imaginary, residues_real, residues_imaginary, D)
    no(text, help...) = refuse(ScatteringNetwork, text, help...)
    m = length(real_)
    length(imaginary) == m ||
        no("\"poles_real\" and \"poles_imaginary\" need the same number of values.")
    for (name, table) in (
        ("residues_real", residues_real), ("residues_imaginary", residues_imaginary))
        size(table) == (m, ports^2) ||
            no("\"$name\" has $(size(table, 1)) rows and $(size(table, 2)) columns. It needs $m rows, one for each pole, and $(ports^2) columns, one for each pair of ports.")
    end
    size(D) == (ports, ports) ||
        no("\"direct\" has $(size(D, 1)) rows and $(size(D, 2)) columns, but there are $ports ports.")
    all(<(0), real_) ||
        no("the real part of every pole has to be below 0, or the network grows by itself.")
    for k in 1:m
        imaginary[k] == 0 && any(!iszero, residues_imaginary[k, :]) &&
            no("pole $k is real, so its residues cannot have an imaginary part.")
    end
    A, B, C = realisation(ports, real_, imaginary, residues_real, residues_imaginary)
    found = gain_of_waves(A, B, C, D)
    if found !== nothing
        w, size_ = found
        where_ = isfinite(w) ? "at $(round(w / 2pi; sigdigits = 4)) Hz" :
                 "at very high frequencies"
        no(
            "the fit gives energy: $where_ the outgoing waves can be $(round(size_; sigdigits = 6)) times as large as the incoming ones.",
            "Use a fit that is made passive. Then no run with it can grow without end.")
    end
    one_ = one(D)
    abs(minimum(abs, eigvals(one_ + D))) > 1e-9 ||
        no(
            "at very high frequencies a port is a short circuit, and then its current is not given by voltages.",
            "Put a small resistance into the fit.")
    Y = (one_ - D) / (one_ + D) / Z
    # b = C x + D a and v = √Z (a + b) give a = (I + D)⁻¹ (v / √Z − C x)
    back = inv(one_ + D)
    inside = PortStates(A - B * back * C, B * back / sqrt(Z), -2 / sqrt(Z) * back * C, Y)
    return ScatteringNetwork(
        ports, Z, real_, imaginary, residues_real, residues_imaginary, D, inside)
end
behaviour(b::ScatteringNetwork) = b.inside
function settings(::Type{<:ScatteringNetwork})
    [
        Setting("ports", :whole, 2; help = "Number of ports", smallest = 1, largest = 16),
        Setting("reference_resistance", :number, 50.0; unit = "Ω", POSITIVE...,
            help = "Resistance to which the S-parameters refer, the same for all ports"),
        Setting("poles_real", :numbers, [-1000.0]; unit = "1/s",
            help = "Real part of each pole, below 0"),
        Setting("poles_imaginary", :numbers, [0.0]; unit = "rad/s", NONNEGATIVE...,
            help = "Imaginary part of each pole. Of a pair only the one above 0 is given, and it stands for both"),
        Setting("residues_real", :table, [625.0 625.0 625.0 625.0]; unit = "1/s",
            help = "Real part of the residues, a row for each pole. The columns are S11, S12 and so on, then S21, S22 and so on"),
        Setting("residues_imaginary", :table, [0.0 0.0 0.0 0.0]; unit = "1/s",
            help = "Imaginary part of the residues, in the same order"),
        Setting("direct", :table, [-0.25 0.0; 0.0 -0.25];
            help = "The S-parameters at very high frequencies, a row and a column for each port")]
end
function about(::Type{<:ScatteringNetwork})
    About("Network from S-parameters"; group = "Passive parts",
        help = "A linear network with several ports, such as a filter, a plug or a board, given by a sum of poles that was fitted to its S-parameters. A fit that gives energy at some frequency is refused. The energy that it stores is counted as heat. The example is two resistors of 30 Ω with a capacitor of 25 µF between them.",
        source = "B. Gustavsen, A. Semlyen, Fast Passivity Assessment for S-Parameter Rational Models Via a Half-Size Test Matrix, IEEE Transactions on Microwave Theory and Techniques 56 (2008) 12: poles and residues, and the frequencies at which a fit begins to give energy",
        symbol = "scattering_network")
end
about(::Type{PortStates}) = about(ScatteringNetwork)
terminals(b::ScatteringNetwork) = [q * string(k) for k in 1:(b.ports) for q in ("p", "n")]
function parts(b::ScatteringNetwork)
    q, n, Y = Assembly(b), b.ports, b.inside.conductance
    for k in 1:n
        ammeter!(q, "current$k", 2k - 1)                 # its node is 2n + k
    end
    for j in 1:n
        a, c = 2n + j, 2j
        add!(q, Circuits.currentsource("source$j", a, c; input = j))
        Y[j, j] > 0 && add!(q, Circuits.resistor("own$j", a, c, 1 / Y[j, j]))
        for k in 1:n
            k == j || iszero(Y[j, k]) ||
                add!(q,
                    Circuits.voltage_to_current("from$(j)_$k", a, c, 2k - 1, 2k, Y[j, k]))
        end
    end
    return q.list
end
function measures(b::ScatteringNetwork)
    [
        "voltage" => ([at(b, "source$k") for k in 1:(b.ports)], :v,
            "Voltage of each port from p to n"),
        "current" => (collect(1:(b.ports)), :i, "Current into the terminal p of each port")]
end
