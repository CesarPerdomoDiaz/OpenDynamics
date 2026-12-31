# The induction machine from tables.
#
# Its rotor is round, so no direction of a current is better than another. Tables over the currents d
# and q would have to know a direction, and at the start, or while the valves of an inverter block, no
# current shows one. So these tables count only the sizes of two currents: the magnetising
# current, the sum of the currents of stator and rotor, and that of the rotor. The main flux linkage has the
# direction of the first one, and the leakage flux linkage of the rotor that of the second. That holds for
# every transient, and for a cage as well as for slip rings.

"An induction machine whose main flux and rotor leakage flux come from tables."
struct InductionTableMachine <: SignalBlock
    rotor::String
    resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    magnetising_current::Vector{Float64}
    rotor_current_size::Vector{Float64}
    main_flux::Matrix{Float64}
    rotor_leakage_flux::Matrix{Float64}
    allowed_mismatch::Float64
    turns_ratio::Float64
    pole_pairs::Int
    connection::String
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
    table::FluxTable
end
# A synthetic machine: slopes of 10e-3 m^2/2 + 3e-3 r^2/2 + 3.75 sqrt(1 + (m/5)^2 + (r/30)^2) over the
# magnetising current m and the rotor current r.
const SIZES_M = [0.0, 3, 6, 12, 24]
const SIZES_R = [0.0, 10, 25, 60]
size_root(m, r) = sqrt(1 + (m / 5)^2 + (r / 30)^2)
const MAIN_FLUX = [round(10e-3m + 3.75m / 25 / size_root(m, r); digits = 6)
                   for m in SIZES_M, r in SIZES_R]
const LEAKAGE_FLUX = [round(3e-3r + 3.75r / 900 / size_root(m, r); digits = 6)
                      for m in SIZES_M, r in SIZES_R]
function settings(::Type{<:InductionTableMachine})
    all_ = settings(InductionMachine)
    of(name) = all_[findfirst(s -> s.name == name, all_)]
    [of("rotor"), of("resistance"), of("rotor_resistance"), of("leakage_inductance"),
        Setting("magnetising_current", :numbers, SIZES_M; unit = "A", NONNEGATIVE...,
            help = "Magnetising currents of the tables, rising from zero: peak values of the sum of the currents of stator and rotor"),
        Setting("rotor_current_size", :numbers, SIZES_R; unit = "A", NONNEGATIVE...,
            help = "Rotor currents of the tables, rising from zero: peak values, referred to the stator"),
        Setting("main_flux", :table, MAIN_FLUX; unit = "V*s", NONNEGATIVE...,
            help = "Main flux linkage, peak value of one phase: a row for each magnetising current and a column for each rotor current. Zero in the first row"),
        Setting("rotor_leakage_flux", :table, LEAKAGE_FLUX; unit = "V*s", NONNEGATIVE...,
            help = "Leakage flux linkage of the rotor in the same places, referred to the stator. Zero in the first column"),
        Setting("allowed_mismatch", :number, 0.1; NONNEGATIVE...,
            help = "How well the tables have to fit together: the largest contradiction between both as a part of the inductance"),
        of("turns_ratio"), pole_pairs(2), CONNECTION, LOSS_SETTINGS...]
end
function InductionTableMachine(
        rotor, resistance, rotor_resistance, leakage, m, r, main, rotor_leakage,
        allowed, more::Vararg{Any, 9})
    T = InductionTableMachine
    for (name, v) in (("magnetising_current", m), ("rotor_current_size", r))
        length(v) >= 2 && v[1] == 0 && all(k -> v[k + 1] > v[k], 1:(length(v) - 1)) ||
            refuse(T, "\"$name\" has to rise from zero, with at least two values.")
    end
    for (name, v) in (("main_flux", main), ("rotor_leakage_flux", rotor_leakage))
        size(v) == (length(m), length(r)) || refuse(T,
            "\"$name\" has $(size(v, 1)) rows and $(size(v, 2)) columns, but there are $(length(m)) magnetising currents and $(length(r)) rotor currents.")
    end
    k = findfirst(!=(0), main[1, :])
    k === nothing || refuse(T,
        "without a magnetising current the main flux linkage has to be zero, but it is $(main[1, k]) V*s at a rotor current of $(r[k]) A.")
    k = findfirst(!=(0), rotor_leakage[:, 1])
    k === nothing || refuse(T,
        "without a rotor current its leakage flux linkage has to be zero, but it is $(rotor_leakage[k, 1]) V*s at a magnetising current of $(m[k]) A.")
    # A current of the opposite direction has the opposite flux linkage.
    n = length(m)
    both(v, sign_) = [sign_ * v[n:-1:2, :]; v]
    table = FluxTable(
        T, [-m[n:-1:2]; m], r, both(main, -1), both(rotor_leakage, 1), 1, 1, allowed;
        names = ("magnetising current", "rotor current"), fluxes = ("main", "leakage"))
    return T(
        rotor, resistance, rotor_resistance, leakage, m, r, main, rotor_leakage, allowed,
        more..., table)
end
function about(::Type{<:InductionTableMachine})
    About("Induction machine from tables"; group = "Machines",
        help = "An asynchronous machine with a cage or a wound rotor whose main flux and rotor leakage flux were calculated or measured. Both can saturate and weaken each other, as in machines with closed or skewed slots of the rotor. The tables count the sizes of the currents, so the machine is right at every slip and in every transient. The leakage of the stator is constant. Beyond the tables only a constant inductance is left. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are. The crowding of the current in deep rotor bars is left out.",
        source = "Main flux and rotor leakage flux over the sizes of two currents, and the condition that they belong to one energy: M. Hinkkanen, A.-K. Repo, M. Ranta, J. Luomi, Small-Signal Modeling of Mutual Saturation in Induction Machines, IEEE Transactions on Industry Applications 46 (2010) 965-973. The function through the points and the way back to the currents are derived here. $IRON_SOURCE",
        symbol = "induction")
end

# ---------------------------------------------------------------- physics

"The coenergy less flux linkages times currents, with slopes and second slopes."
function bowl(t::FluxTable, i, flux)
    c = coenergy(t, i[1], i[2], 0.0)
    return c.w - flux[1] * i[1] - flux[2] * i[2], (c.d - flux[1], c.q - flux[2]),
    ((c.dd, c.dq), (c.dq, c.qq))
end
"""
For the sizes of main flux linkage and rotor leakage flux linkage: the energy, both currents, and how
these change with the flux linkages, per 3/2.

Within the table this is the largest value of flux linkage times current less the coenergy. Beyond
the largest flux linkages in the table a constant inductance is added beside it. Both parts curve
upward in every direction, and so does their sum.
"""
function sizes_from_flux(b::InductionTableMachine, main, leakage)
    t = b.table
    low, high = (0.0, 0.0), (t.d[end], t.q[end])
    first_ = coenergy(t, 0.0, 0.0, 0.0)
    start = (
        clamp(main / first_.dd, 0.0, high[1]), clamp(leakage / first_.qq, 0.0, high[2]))
    i = lowest_point(p -> bowl(t, p, (main, leakage)), start, low, high, high)
    value, g, H = bowl(t, i, (main, leakage))
    none = zero(value)
    held = at_border(i, g, low, high)
    one_, two = solve(H, (one(none), none), held), solve(H, (none, one(none)), held)
    L = t.end_inductance
    over = (max(main - t.flux_d[end, 1, 1], none),
        max(leakage - t.flux_q[lastzero(t), end, 1], none))
    beyond = (main > t.flux_d[end, 1, 1], leakage > t.flux_q[lastzero(t), end, 1])
    energy = -value + (over[1]^2 + over[2]^2) / 2L
    return energy, (i[1] + over[1] / L, i[2] + over[2] / L),
    ((one_[1] + beyond[1] / L, one_[2]), (two[1], two[2] + beyond[2] / L))
end
"The row without a magnetising current, where the leakage flux linkage is largest."
lastzero(t::FluxTable) = (length(t.d) + 1) ÷ 2

"Current by flux linkage of the same direction. At zero this is the slope there."
ratio(value, size_, at_zero) = size_ > 0 ? value / size_ : at_zero
"""
The energy of all three fields for a main flux linkage p, with slopes and second slopes. The slopes
are the magnetising current less the currents of stator and rotor.
"""
function energy_at(b::InductionTableMachine, flux, p)
    s = 1 / b.leakage_inductance
    x, y = flux[4] - p[1], flux[5] - p[2]
    main, leakage = hypot(p[1], p[2]), hypot(x, y)
    energy, i, K = sizes_from_flux(b, main, leakage)
    A, B = ratio(i[1], main, K[1][1]), ratio(i[2], leakage, K[2][2])
    u, v = unit(p[1], p[2], main), unit(x, y, leakage)
    e, f = flux[1] - p[1], flux[2] - p[2]
    g = (A * p[1] - B * x - s * e, A * p[2] - B * y - s * f)
    # along its own direction a current changes by K, across it by its ratio
    entry(j, k) = (j == k ? s + A + B : zero(A)) + (K[1][1] - A) * u[j] * u[k] +
                  (K[2][2] - B) * v[j] * v[k] - K[1][2] * (u[j] * v[k] + v[j] * u[k])
    return energy + s * (e^2 + f^2) / 2, g,
    ((entry(1, 1), entry(1, 2)), (entry(1, 2), entry(2, 2)))
end
"""
Currents that belong to the flux linkages: `(alpha, beta, zero)` of the stator, `(alpha, beta)` of the
rotor, and the energy in main field and rotor leakage.

What is looked for is the main flux linkage, a vector. For it the energy of all three fields together is
lowest, and that is where the currents of stator and rotor add up to the magnetising current.
"""
function currents(b::InductionTableMachine, flux)
    s, first_ = 1 / b.leakage_inductance, coenergy(b.table, 0.0, 0.0, 0.0)
    # to begin with, as if nothing were saturated
    a, c = 1 / first_.dd, 1 / first_.qq
    start = ((s * flux[1] + c * flux[4]) / (s + a + c),
        (s * flux[2] + c * flux[5]) / (s + a + c))
    largest = b.table.flux_d[end, 1, 1]
    p = lowest_point(
        q -> energy_at(b, flux, q), start, (-Inf, -Inf), (Inf, Inf), (largest, largest))
    x, y = flux[4] - p[1], flux[5] - p[2]
    leakage = hypot(x, y)
    energy, i, K = sizes_from_flux(b, hypot(p[1], p[2]), leakage)
    B = ratio(i[2], leakage, K[2][2])
    return ((s * (flux[1] - p[1]), s * (flux[2] - p[2]), s * flux[3]),
        (B * x, B * y), 1.5energy)
end
unit(x, y, size_) = size_ > 0 ? (x / size_, y / size_) : (one(x), zero(y))
function leakage_energy(b::InductionTableMachine, stator, rotor)
    b.leakage_inductance * (0.75 * (stator[1]^2 + stator[2]^2) + 1.5stator[3]^2)
end
