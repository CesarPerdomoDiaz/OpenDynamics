# Machines with saturation: from tables, with a smooth curve, with a field winding and one or two
# stars. And iron loss and temperature, the options that all machines have.

# ---------------------------------------------------------------- machines from their coenergy

"Currents d, q and zero of three phases that see the rotor at an electrical angle."
function seen_by_rotor(i, w)
    d = 2 / 3 * sum(i[k] * cos(w - PLACES[k]) for k in 1:3)
    q = -2 / 3 * sum(i[k] * sin(w - PLACES[k]) for k in 1:3)
    return d, q, sum(i[k] for k in 1:3) / 3
end

# A machine whose coenergy is a polynomial in both currents, with waves over the angle. A table
# of third degree holds it exactly, so both forms have to agree to the last digits.
const PLAIN = (
    psi = 0.1, Ld = 0.5e-3, Lq = 1e-3, a = 1e-6, c = 3e-7, e = 2e-3, f = 3e-3, g = 5e-5)
function polynomial(d, q, w)
    k = PLAIN
    return k.psi * d + k.Ld * d^2 / 2 + k.Lq * q^2 / 2 - k.a * d * q^2 - k.c * d^3 +
           k.e * d * cos(6w) + k.f * q * sin(6w) + k.g * q^2 / 2 * cos(12w)
end
polynomial_d(d, q, w) = imag(polynomial(d + 1e-30im, q, w)) / 1e-30
polynomial_q(d, q, w) = imag(polynomial(d, q + 1e-30im, w)) / 1e-30
"The table of that machine, with all currents q or only one half of them."
function ripple_machine(half; more...)
    d, q = [-120.0, -70, -30, 0, 25, 60],
    half ? [0.0, 40, 90, 150] : [-150.0, -80, -30, 0, 60, 150]
    angles = [2pi * (a - 1) / 5 / 6 for a in 1:5]
    table(f) = reduce(vcat, ([f(x, y, w) for x in d, y in q] for w in angles))
    return PermanentMagnetTableMachine(; current_d = d, current_q = q,
        flux_d = table(polynomial_d), flux_q = table(polynomial_q), angles = 5,
        angle_periods = 6, resistance = 0.05, zero_inductance = 0.2e-3, more...)
end
function phases(b::PermanentMagnetTableMachine)
    function whole(i, angle)
        w = b.pole_pairs * angle
        d, q, zero = seen_by_rotor(i, w)
        return 1.5 * (polynomial(d, q, w) + b.zero_inductance * zero^2)
    end
    return PhaseMachine(CoenergyModel(whole, 3), fill(b.resistance, 3),
        loops_of(b.connection), taps_of(b.connection), 0)
end

# A curve of second degree. The smooth curve through its points is the same one, as far as the
# point before the last.
bent(L, most, i) = L * i - L / 2most * i^2
bent_area(L, most, i2) = L / 2 * i2 - L / 6most * i2 * sqrt(i2)       # from the square of the current
function bent_points(L, most, n)
    i = [0.85most * k / n for k in 1:n]
    return (saturation_current = i, saturation_flux = bent.(L, most, i))
end
"The synchronous machine by the currents of all its windings: phases, field, and both dampers."
function phases(b::SynchronousMachine; most = Inf)
    S, L = b.stars, b.magnetising_inductance_d
    mutual, ratio = S == 2 ? b.mutual_leakage_inductance : 0.0,
    b.magnetising_inductance_q / L
    D = b.dampers ? 2 : 0
    function whole(i, angle)
        n = 3S + 1
        own = [seen_by_rotor(i[(3k - 2):(3k)], b.pole_pairs * angle -
                                               (k - 1) * b.star_shift)
               for k in 1:S]
        d, q = sum(v[1] for v in own), sum(v[2] for v in own)
        kd, kq = D > 0 ? (i[n + 1], i[n + 2]) : (0.0, 0.0)
        md, mq = d + b.field_ratio * i[n] + kd, q + kq
        return 1.5 *
               (bent_area(L, most, md^2 + ratio * mq^2) + mutual / 2 * (d^2 + q^2) +
                sum(b.leakage_inductance / 2 * (v[1]^2 + v[2]^2) +
                    b.zero_inductance * v[3]^2
                for v in own) +
                b.damper_leakage_inductance_d / 2 * kd^2 +
                b.damper_leakage_inductance_q / 2 * kq^2) +
               b.field_leakage_inductance / 2 * i[n]^2
    end
    loops, taps = loops_of(b.connection), taps_of(b.connection)
    S == 2 && ((loops, taps) = (blocks_of(loops, loops), blocks_of(taps, taps)))
    one = fill(1.0, 1, 1)
    return PhaseMachine(CoenergyModel(whole, 3S + 1 + D),
        [fill(b.resistance, 3S); b.field_resistance;
         D > 0 ? 1.5 .* [b.damper_resistance_d, b.damper_resistance_q] : Float64[]],
        blocks_of(blocks_of(loops, one), Matrix(1.0I, D, D)),
        [blocks_of(taps, one); zeros(D, 3S + 1)], 1;
        initial = [zeros(3S); b.initial_field_current; zeros(D)])
end
"An induction machine whose main flux follows the curve above."
function bent_induction(b, most)
    p, L = b.pole_pairs, b.magnetising_inductance
    function whole(i, angle)
        s, r = seen_by_rotor(i[1:3], 0.0), seen_by_rotor(i[4:6], -p * angle)
        leakage(l, v) = l / 2 * (v[1]^2 + v[2]^2)
        return 1.5 * (bent_area(L, most, (s[1] + r[1])^2 + (s[2] + r[2])^2) +
                leakage(b.leakage_inductance, s) + b.leakage_inductance * s[3]^2 +
                leakage(b.rotor_leakage_inductance, r) +
                b.rotor_leakage_inductance * r[3]^2)
    end
    return PhaseMachine(CoenergyModel(whole, 6),
        [fill(b.resistance, 3); fill(b.rotor_resistance, 3)],
        blocks_of(loops_of(b.connection), TWO), [taps_of(b.connection); zeros(3, 3)], 0)
end

"Torque of a machine at currents d and q, which are held by the right flux linkages."
function table_torque(b, d, q, angle)
    c = PHYSICS.coenergy(b.table, d, q, b.pole_pairs * angle)
    y = (zeros(3), fill(0.0))
    outputs!(y, b, [c.d, c.q, 0.0], Float64[], (zeros(3), fill(angle), fill(0.0)), 0.0)
    return y[2][]
end
"The torque of the free table at its points, with a part that no flux linkage shows."
function torque_table(free)
    p, angles = free.pole_pairs, [2pi * (a - 1) / 5 / 6 for a in 1:5]
    return reduce(vcat,
        ([table_torque(free, x, y, w / p) + 0.4sin(6w)
          for x in free.current_d, y in free.current_q] for w in angles))
end

# ---------------------------------------------------------------- the runs

function table_run(half, connection; torque = zeros(0, 0))
    # voltages so low that the currents stay within the table
    part = connection == "delta" ? 0.55 : 1.0
    b = ripple_machine(half; connection, resistance = 0.15, torque)
    side_by_side(b; load = 4.0, inertia = 0.02,
        voltage = turning(4, part .* (0.0, 12.0), part .* (-5.0, 15.0); common = 0.3))
end
"A table of straight lines and the machine with constant inductances."
function plain_table(connection)
    b = PermanentMagnetMachine(; connection)
    d, q = [-3000.0, -500, 0, 3000], [0.0, 800, 3000]
    table = PermanentMagnetTableMachine(; connection, b.resistance, b.zero_inductance,
        b.pole_pairs, current_d = d, current_q = q,
        flux_d = [b.magnet_flux + b.inductance_d * x for x in d, y in q],
        flux_q = [b.inductance_q * y for x in d, y in q])
    return side_by_side(table; other = b, load = 20.0, inertia = 0.05,
        voltage = turning(4, (0.0, 40.0), (-20.0, 50.0)))
end
"A synchronous machine near its speed, at voltages that turn with the rotor."
function field_run(; most = Inf, stars = 1, more...)
    curve = most == Inf ? (;) : bent_points(0.08, most, 8)
    b = SynchronousMachine(;
        stars, initial_field_current = 3.0, resistance = 1.0, curve..., more...)
    first_ = turning(2, (-10.0, 30.0), (-20.0, 40.0))
    second = turning(2, (-8.0, 32.0), (-22.0, 38.0); common = 1.0)
    voltage(t, angle) = stars == 1 ? first_(t, angle) :
                        (first_(t, angle)..., second(t, angle - b.star_shift / 2)...)
    return side_by_side(
        b; other = phases(b; most), terminals = 3stars, voltage, load = 15.0,
        inertia = 0.1, second = "field_voltage" => t -> t < 0.15 ? 6.0 : 14.0)
end
function smooth_run(connection)
    L, most = 0.2, 12.5
    b = InductionMachine(; connection, magnetising_inductance = L,
        saturation_shape = "smooth", bent_points(L, most, 7)...)
    volts = connection == "delta" ? 100.0 : 170.0
    return side_by_side(b; other = bent_induction(b, most), voltage = mains(volts),
        load = 3.0, inertia = 0.02)
end

const MAGNETICS = at_start(whole = () -> table_run(false, "star"),
    half = () -> table_run(true, "delta"),
    own = () -> table_run(false, "star"; torque = torque_table(ripple_machine(false))), plain = () -> plain_table("star with neutral"),
    smooth_star = () -> smooth_run("star"), smooth_delta = () -> smooth_run("delta"),
    one = () -> field_run(), one_delta = () -> field_run(connection = "delta"),
    one_bent = () -> field_run(most = 45.0),
    without = () -> field_run(most = 45.0, dampers = false),
    two = () -> field_run(stars = 2, mutual_leakage_inductance = 1e-3),
    two_bent = () -> field_run(stars = 2, most = 45.0, connection = "star with neutral",
        mutual_leakage_inductance = 1e-3))

@testset "curve through points" begin
    x, y = [3.0, 5.0, 8.0, 15.0], [0.6, 0.85, 1.0, 1.1]
    value(s) = PHYSICS.along_curve(x, y, s)
    record("MD44", "smooth curve: distance from its points",
        maximum(abs(value(a)[1] - b) for (a, b) in zip(x, y)), 1e-15)
    places = range(1e-3, 20.0; length = 700)
    h = 1e-5
    slopes = [abs((value(s + h)[1] - value(s - h)[1]) / 2h - value(s)[2]) for s in places]
    areas = [abs((value(s + h)[3] - value(s - h)[3]) / 2h - value(s)[1]) for s in places]
    record("MD44", "  its slope and its area against differences", max(maximum(slopes), maximum(areas)), 1e-6)
    @test all(s -> value(s)[2] > 0, places)
end

@testset "machine from tables" begin
    b = PermanentMagnetTableMachine()
    # The function from which the default table was made, between the points of the table.
    root(d, q) = sqrt(1 + ((d + 100) / 120)^2 + (q / 110)^2)
    right(d, q) = (
        0.15e-3d + 19 * (d + 100) / 120^2 / root(d, q), 0.15e-3q + 19q / 110^2 / root(d, q))
    function distance(t)
        maximum(maximum(abs, (c.d, c.q) .- right(d, q))
        for d in -197.0:11:50 for q in -200.0:13:200
        for c in (PHYSICS.coenergy(t, d, q, 0.0),)) / 0.3
    end
    d, q = collect(-200.0:10:50), collect(0.0:10:200)
    fine = PermanentMagnetTableMachine(current_d = d, current_q = q,
        flux_d = [right(x, y)[1] for x in d, y in q], flux_q = [right(x, y)[2]
                                                                for x in d, y in q])
    record("MD45", "flux between the points of the default table, every 40 A", distance(b.table), 1e-2)
    record("MD45", "  with points every 10 A", distance(fine.table), 1e-4)
    # currents to flux linkages and back, at many angles
    r, worst = ripple_machine(false), 0.0
    for k in 1:500
        d, q, w = -30 + 89sin(1.3k), 149cos(2.1k), 0.7k
        c = PHYSICS.coenergy(r.table, d, q, w)
        worst = max(worst, abs(c.d - polynomial_d(d, q, w)) / 0.1, abs(c.q -
                                                                       polynomial_q(d, q, w)) /
                                                                   0.1)
        back = PHYSICS.from_flux(r.table, c.d, c.q, w)
        worst = max(worst, abs(back.d - d) / 100, abs(back.q - q) / 100)
    end
    record("MD45", "flux and back to the currents at 500 points", worst, 1e-11)
    # currents and torque are the slopes of the energy, also far beyond the table
    worst, h = 0.0, 1e-5
    for m in (r, ripple_machine(true), b), k in 1:150

        f, w = (0.3sin(1.3k), 0.4cos(2.1k)), 0.7k
        point = PHYSICS.from_flux(m.table, f..., w)
        energy(a, b, c) = PHYSICS.from_flux(m.table, f[1] + a, f[2] + b, w + c).energy
        worst = max(worst, abs((energy(h, 0, 0) - energy(-h, 0, 0)) / 2h - point.d) / 200,
            abs((energy(0, h, 0) - energy(0, -h, 0)) / 2h - point.q) / 200,
            abs((energy(0, 0, h) - energy(0, 0, -h)) / 2h + point.pull) / 20)
    end
    record("MD45", "currents and torque against the change of the energy", worst, 1e-6)
    for (name, what) in ((:whole, "with ripple, all currents q"), (
        :half, "with ripple, half a table"))
        worst, energy = fetch(MAGNETICS[name])
        record("MD46", "machine from tables, $what, against phases", worst, 1e-6)
        record("MD46", "  its energy balance", energy, 1e-9)
    end
    record("MD46", "table of straight lines against constant inductances", fetch(MAGNETICS.plain)[1], 1e-6)
end

@testset "tables that no machine can have" begin
    free = ripple_machine(false)
    list = torque_table(free)
    own = ripple_machine(false; torque = list)
    record("MD47", "torque of its own table at the points of the table",
        maximum(abs(table_torque(own, free.current_d[k], free.current_q[j],
                    2pi * (a - 1) / 5 / 6 / free.pole_pairs) - list[6a - 6 + k, j])
        for a in 1:5, k in 1:6, j in 1:6), 1e-11)
    worst, energy = fetch(MAGNETICS.own)
    record("MD47", "  a run with it: energy balance", energy, 1e-9)
    @test worst > 1e-3                    # the added torque is felt
    @test_throws "make energy from nothing" ripple_machine(false; torque = 1.5list)
    T = PermanentMagnetTableMachine
    fd, fq = copy(PHYSICS.TABLE_FLUX_D), copy(PHYSICS.TABLE_FLUX_Q)
    fd[3, 2] = fd[1, 2] - 0.1
    @test_throws "between d = -150.0 and -100.0 A, q = 40.0 and 80.0 A" T(flux_d = fd)
    fd[3, 2] = PHYSICS.TABLE_FLUX_D[3, 2] - 0.02
    @test_throws r"d = -1[05]0.0 and .* J from nothing" T(flux_d = fd)
    @test_throws "J from nothing" T(flux_q = 1.6fq)
    @test_throws "does not rise with its own current" T(flux_q = -fq)
    @test_throws "has 6 rows and 6 columns, but" T(angles = 3)
    @test_throws "include zero" T(current_d = PHYSICS.TABLE_D .+ 7)
    @test_throws "have to rise" T(current_q = reverse(PHYSICS.TABLE_Q))
    @test_throws "odd" T(angles = 2)
end

@testset "saturation without corners, and field windings" begin
    for (names, what) in ((
        (:smooth_star, :smooth_delta), "induction machine, smooth curve"),
        ((:one, :one_delta), "synchronous machine with field and dampers"),
        ((:one_bent, :without), "  saturated, with and without dampers"),
        ((:two,), "  with two stars"), ((:two_bent,), "  with two stars, saturated"))
        runs = [fetch(MAGNETICS[name]) for name in names]
        record("MD48", "$what, against phases", maximum(first, runs), 1e-6)
        record("MD48", "    energy balance", maximum(last, runs), 1e-9)
    end
end

"Rates and outputs of a machine at one moment."
function moment(b, x, u...)
    dx, y = zeros(length(x)), Tuple(zeros(p.size) for p in outports(b))
    inputs = Tuple(v isa Number ? fill(Float64(v)) : collect(Float64, v) for v in u)
    derivatives!(dx, b, x, Float64[], inputs, 0.0)
    outputs!(y, b, x, Float64[], inputs, 0.0)
    return dx, y
end
const IRON = (iron_resistance = 250.0, iron_frequency = 60.0, hysteresis_share = 0.4)
"The iron conductance at an electrical speed, written again."
iron_part(w) = (0.6 + 0.4 * (2pi * 60) / w) / 250
@testset "iron loss against equivalent circuits" begin
    # The steady state is calculated by hand with complex numbers. There the rates have to be zero,
    # or a quarter turn ahead of the states of an induction machine.
    worst, power = 0.0, 0.0
    angle, T0, warm = 0.3, 293.15, 353.15
    more = 1 + 0.0039 * (warm - T0)
    for speed in (40.0, 150.0), k in 1:3

        b = k == 1 ? PermanentMagnetMachine(; IRON..., temperature_input = true) :
            SynchronousMachine(; stars = k - 1, mutual_leakage_inductance = 1e-3, IRON...,
            temperature_input = true)
        p, S = b.pole_pairs, k == 3 ? 2 : 1
        w, own, field = p * speed, complex(-6.0, 17.0), 3.0
        flux = k == 1 ?
               complex(b.inductance_d * real(own) + b.magnet_flux, b.inductance_q *
                                                                   imag(own)) :
               (b.leakage_inductance + (S - 1) * 2 * 1e-3) * own +
               complex(
            b.magnetising_inductance_d * (S * real(own) + b.field_ratio * field),
            b.magnetising_inductance_q * S * imag(own))
        I = own + im * w * flux * iron_part(w) / S
        V = b.resistance * more * I + im * w * flux
        star(v, k) = unclarke(unpark(real(v), imag(v), p * angle - (k - 1) * pi / 6)...)
        volts = reduce(vcat, (collect(star(V, k)) for k in 1:S))
        x = repeat([real(flux), imag(flux), 0.0], S)
        if k > 1
            main = complex(
                b.magnetising_inductance_d * (S * real(own) + b.field_ratio * field),
                b.magnetising_inductance_q * S * imag(own))
            append!(x,
                [b.field_leakage_inductance * field + 1.5b.field_ratio * real(main),
                    real(main), imag(main)])
        end
        dx, y = k == 1 ? moment(b, x, volts, angle, speed, warm) :
                moment(b, x, volts, angle, speed, b.field_resistance * field, warm)
        amps = reduce(vcat, (collect(star(I, k)) for k in 1:S))
        torque = 1.5p * S * imag(conj(flux) * own)
        iron = 1.5abs2(w * flux) * iron_part(w)
        copper = 1.5b.resistance * more * abs2(I) * S +
                 (k > 1 ? b.field_resistance * field^2 : 0.0)
        worst = max(worst, maximum(abs, dx) / abs(V), maximum(abs, y[1] - amps) / abs(I),
            abs(y[2][] / torque - 1))
        k > 1 && (worst = max(worst, abs(y[3][] / field - 1)))
        power = max(power, abs(y[end][] / iron - 1), abs(y[end - 1][] / copper - 1),
            abs((sum(volts .* y[1]) - torque * speed) /
                (iron + copper - (k > 1 ? b.field_resistance * field^2 : 0.0)) - 1))
    end
    record("MD49", "currents and torque of synchronous machines with iron loss", worst, 1e-11)
    record("MD49", "  copper loss, iron loss and their sum", power, 1e-11)
    worst = power = 0.0
    for f in (25.0, 80.0), slip in (0.02, 0.4, -0.05)

        b, w, V = InductionMachine(; IRON..., temperature_input = true), 2pi * f, 5 * f
        R, Rr = b.resistance * more, b.rotor_resistance
        # the resistance of the iron lies beside that of the rotor
        node = 1 / (slip / Rr + iron_part(w))
        branch, Zm = node + im * w * b.rotor_leakage_inductance,
        im * w * b.magnetising_inductance
        I = V / (R + im * w * b.leakage_inductance + Zm * branch / (Zm + branch))
        E = V - (R + im * w * b.leakage_inductance) * I
        rotor = -E / branch
        turned = -node * rotor
        x = [real((V - R * I) / (im * w)), imag((V - R * I) / (im * w)), 0.0,
            real(turned / (im * w)), imag(turned / (im * w))]
        speed = (1 - slip) * w / b.pole_pairs
        dx, y = moment(b, x, unclarke(V, 0.0), 0.0, speed, warm)
        torque = 1.5b.pole_pairs / w * abs2(turned) * slip / Rr
        iron = 1.5abs2(turned) * iron_part(w)
        copper = 1.5R * abs2(I) + 1.5abs2(turned) * slip^2 / Rr
        rates = [complex(dx[1], dx[2]) - (V - R * I), complex(dx[4], dx[5]) - turned]
        worst = max(worst, maximum(abs, rates) / V,
            maximum(abs, y[1] .- unclarke(real(I), imag(I))) / abs(I), abs(y[2][] / torque -
                                                                           1))
        power = max(power, abs(y[end][] / iron - 1), abs(y[end - 1][] / copper - 1),
            abs((1.5V * real(I) - torque * speed) / (iron + copper) - 1))
    end
    record("MD49", "currents and torque of an induction machine with iron loss", worst, 1e-7)
    record("MD49", "  copper loss, iron loss and their sum", power, 1e-7)
end
@testset "temperature of the copper" begin
    # a warm machine and one with as much more resistance
    worst = 0.0
    for (T, extra) in ((PermanentMagnetMachine, ()), (PermanentMagnetTableMachine, ()),
        (SynchronousReluctanceMachine, ()), (HybridExcitationMachine, (3.0,)),
        (InductionMachine, ()), (SynchronousMachine, (3.0,)))
        cold = T()
        warm = T(temperature_input = true)
        same = T(resistance = cold.resistance * (1 + 0.0039 * 100))
        x = [0.02k for k in 1:length(initial_continuous(cold))]
        u = ([30.0, -10.0, -20.0], 0.4, 70.0, extra...)
        a, _ = moment(warm, x, u..., 393.15)
        c, _ = moment(same, x, u...)
        worst = max(worst, apart(a, c))
    end
    record("MD50", "6 warm machines against machines with more resistance", worst, 1e-13)
end
