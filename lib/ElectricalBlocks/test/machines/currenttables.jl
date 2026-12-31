# Machines from tables over three currents, and over the sizes of two.

"A coenergy of third degree in each current. With changed poles, both d and field, it stays the same."
function poles(d, q, f)
    0.9e-3 * d^2 / 2 + 0.6e-3 * q^2 / 2 + 0.15 * f^2 / 2 + 9.6e-3 * d * f -
    4e-8 * d * f * q^2
end
"The same with magnets, for which no direction of d is like the other."
uneven(d, q, f) = poles(d, q, f) + 0.02d - 1e-7 * d^3
slope_d(w, d, q, f) = imag(w(d + 1e-30im, q, f)) / 1e-30
slope_q(w, d, q, f) = imag(w(d, q + 1e-30im, f)) / 1e-30
slope_f(w, d, q, f) = imag(w(d, q, f + 1e-30im)) / 1e-30
"The table of such a machine: the smallest one that is enough, or one with all currents."
function field_table_machine(half; more...)
    w = half ? poles : uneven
    d, q, f = half ? ([-120.0, -50, 0, 50, 120], [0.0, 50, 120], [0.0, 4, 10]) :
              ([-120.0, -50, 0, 60, 120], [-120.0, -50, 0, 60, 120], [-6.0, 0, 4, 10])
    table(slope, part) = reduce(vcat, ([part * slope(w, x, y, z) for x in d, y in q]
    for z in f))
    return SynchronousTableMachine(; current_d = d, current_q = q, current_field = f,
        flux_d = table(slope_d, 1.0), flux_q = table(slope_q, 1.0),
        flux_field = table(slope_f, 1.5), resistance = 0.15, zero_inductance = 0.2e-3, more...)
end
function field_table_run(half, connection)
    b = field_table_machine(half; connection, initial_field_current = 3.0)
    w = half ? poles : uneven
    function whole(i, angle)
        d, q, zero = seen_by_rotor(i[1:3], b.pole_pairs * angle)
        return 1.5 * (w(d, q, i[4]) + b.zero_inductance * zero^2)
    end
    one = fill(1.0, 1, 1)
    other = PhaseMachine(
        CoenergyModel(whole, 4), [fill(b.resistance, 3); b.field_resistance],
        blocks_of(loops_of(connection), one), blocks_of(taps_of(connection), one), 1;
        initial = [0.0, 0.0, 0.0, 3.0])
    part = connection == "delta" ? 0.55 : 1.0
    return side_by_side(b; other, load = 3.0, inertia = 0.02,
        voltage = turning(4, part .* (-1.0, 8.0), part .* (-4.0, 11.0); common = 0.3),
        second = "field_voltage" => t -> t < 0.15 ? 6.0 : 10.0)
end

"A coenergy over the squares of the sizes of magnetising and rotor current. Each weakens the flux of the other."
two_sizes(m2, r2) = 0.1 * m2 / 2 + 6e-3 * r2 / 2 - 0.5e-5 * m2 * r2
function induction_table(; more...)
    m, r = [0.0, 4, 8, 12], [0.0, 15, 30, 45]
    return InductionTableMachine(; magnetising_current = m, rotor_current_size = r,
        main_flux = [0.1x - 1e-5 * x * y^2 for x in m, y in r],
        rotor_leakage_flux = [6e-3y - 1e-5 * x^2 * y for x in m, y in r], more...)
end
function induction_table_run(connection, rotor)
    n = rotor == "wound" ? 2.0 : 1.0
    b = induction_table(; connection, rotor, turns_ratio = n)
    function whole(i, angle)
        s = seen_by_rotor(i[1:3], 0.0)
        r = seen_by_rotor(i[4:6] ./ n, -b.pole_pairs * angle)
        return 1.5 * (two_sizes((s[1] + r[1])^2 + (s[2] + r[2])^2, r[1]^2 + r[2]^2) +
                b.leakage_inductance * ((s[1]^2 + s[2]^2) / 2 + s[3]^2) + 5e-3 * r[3]^2)
    end
    taps = rotor == "wound" ? blocks_of(taps_of(connection), Matrix(1.0I, 3, 3)) :
           [taps_of(connection); zeros(3, 3)]
    other = PhaseMachine(CoenergyModel(whole, 6),
        [fill(b.resistance, 3); fill(b.rotor_resistance / n^2, 3)],
        blocks_of(loops_of(connection), TWO), taps, rotor == "wound" ? 3 : 0)
    second = rotor == "wound" ?
             "rotor_voltage" => (t -> [4cos(30t) + 1, 3cos(30t - 2), 1.0]) : nothing
    return side_by_side(
        b; other, second, voltage = mains(connection == "delta" ? 70.0 : 120.0),
        load = 2.0, inertia = 0.01)
end

const THREE_CURRENTS = at_start(half = () -> field_table_run(true, "star"),
    full = () -> field_table_run(false, "delta"), cage = () -> induction_table_run("star", "cage"),
    delta = () -> induction_table_run("delta", "cage"),
    wound = () -> induction_table_run("star with neutral", "wound"))

@testset "synchronous machine from tables" begin
    worst = 0.0
    for (half, w) in ((true, poles), (false, uneven)), k in 1:200

        t = field_table_machine(half).table
        i = (119sin(1.3k), 118cos(2.1k), 2 + 7.9sin(0.7k))
        wanted = (slope_d(w, i...), slope_q(w, i...), slope_f(w, i...))
        _, g, _ = PHYSICS.coenergy(t, i)
        back, _ = PHYSICS.from_flux(t, g)
        worst = max(worst, maximum(abs, (g .- wanted) ./ (0.2, 0.1, 2.0)),
            maximum(abs, (back .- i) ./ (120, 120, 10)))
    end
    record("MD53", "three flux linkages and back to the currents at 400 points", worst, 1e-11)
    worst, h = 0.0, 1e-5
    for t in (field_table_machine(true).table, field_table_machine(false).table,
            SynchronousTableMachine().table),
        k in 1:100
        # most of these lie far beyond the table
        f = (0.3sin(1.3k), 0.2cos(2.1k), 4sin(0.7k))
        i, _ = PHYSICS.from_flux(t, f)
        change(n) = (PHYSICS.from_flux(t, ntuple(j -> f[j] + (j == n) * h, 3))[2] -
                     PHYSICS.from_flux(t, ntuple(j -> f[j] - (j == n) * h, 3))[2]) / 2h
        worst = max(worst, maximum(n -> abs(change(n) - i[n]) / maximum(abs, i), 1:3))
    end
    record("MD53", "currents against the change of the energy, also beyond the table", worst, 1e-5)
    for (name, what) in ((:half, "smallest table"), (:full, "all currents, with magnets"))
        worst, energy = fetch(THREE_CURRENTS[name])
        record("MD54", "synchronous machine from tables, $what, against phases", worst, 1e-6)
        record("MD54", "  its energy balance", energy, 1e-9)
    end
    T = SynchronousTableMachine
    d, q, f = copy(PHYSICS.FIELD_FLUX_D), copy(PHYSICS.FIELD_FLUX_Q),
    copy(PHYSICS.FIELD_FLUX_F)
    @test_throws "J from nothing" T(flux_field = f ./ 1.5)
    d[9, 2] -= 0.1
    @test_throws "at field = 5.0 A, the flux linkage d does not rise" T(flux_d = d)
    d[9, 2] += 0.1
    d[5, 1] += 0.01
    @test_throws "without a field current the flux linkage d at d = -120.0 A and q = 0.0 A" T(flux_d = d)
    q[7, 1] = 0.01
    @test_throws "V*s at d = -60.0 A and a field current of 5.0 A" T(flux_q = q)
    @test_throws "15 rows and 3 columns" T(flux_q = q[1:5, :])
    @test_throws "same in both directions" T(current_d = [-100.0, -60, 0, 60, 120])
    @test_throws "outside the table" T(initial_field_current = 11.0)
end

@testset "induction machine from tables" begin
    # No direction is better than another: turned flux linkages give the same currents, turned.
    b, worst = InductionTableMachine(), 0.0
    turn(v, a) = unpark(v[1], v[2], a)
    for k in 1:200
        a, size_ = 0.61k, 1.5abs(sin(0.9k))
        s, r = size_ .* (cos(1.3k), sin(2.1k)), size_ .* (sin(0.7k), cos(1.9k))
        one, two, energy = PHYSICS.currents(b, (s..., 0.01, r...))
        one_, two_, energy_ = PHYSICS.currents(b, (turn(s, a)..., 0.01, turn(r, a)...))
        most = maximum(abs, (one..., two...))
        worst = max(worst, maximum(abs, turn(one, a) .- one_[1:2]) / most,
            maximum(abs, turn(two, a) .- two_) / most, abs(energy_ / energy - 1))
    end
    record("MD55", "currents of flux linkages that are turned together", worst, 1e-9)
    worst, h = 0.0, 1e-5
    for m in (b, induction_table()), k in 1:100

        x = [1.2sin(1.3k), 1.1cos(2.1k), 0.02, 1.3sin(1.3k + 0.2), 1.0cos(2.1k + 0.3)]
        function all_energy(n, h)
            y = [x[j] + (j == n) * h for j in 1:5]
            found = PHYSICS.currents(m, y)
            return (found[3] + PHYSICS.leakage_energy(m, found[1], found[2])) /
                   (n == 3 ? 3 : 1.5)
        end
        one, two, _ = PHYSICS.currents(m, x)
        wanted, most = (one..., two...), maximum(abs, (one..., two...))
        worst = max(worst,
            maximum(
                n -> abs((all_energy(n, h) - all_energy(n, -h)) / 2h - wanted[n]) /
                     most, 1:5))
    end
    record("MD55", "currents against the change of the energy, also beyond the table", worst, 1e-5)
    for (names, what) in (((:cage, :delta), "cage"), ((:wound,), "slip rings"))
        runs = [fetch(THREE_CURRENTS[name]) for name in names]
        record("MD56", "induction machine from tables, $what, against phases", maximum(first, runs), 1e-6)
        record("MD56", "  its energy balance", maximum(last, runs), 1e-9)
    end
    # a table without saturation against the machine with constant inductances, with iron loss
    m, r = [0.0, 5, 10, 20], [0.0, 30, 60]
    plain = (; IRON..., temperature_input = true, rotor = "wound", turns_ratio = 2.0)
    straight = InductionTableMachine(;
        plain..., magnetising_current = m, rotor_current_size = r,
        main_flux = [0.15x for x in m, y in r], rotor_leakage_flux = [5e-3y
                                                                      for x in m, y in r])
    x, u = [0.7, 0.4, 0.01, 0.6, 0.5], ([100.0, -80, 30], 0.7, 120.0, [5.0, 3, -4], 350.0)
    (da, ya), (dc, yc) = moment(straight, x, u...),
    moment(InductionMachine(; plain...), x, u...)
    record("MD56", "table of straight lines against constant inductances",
        max(apart(da, dc), maximum(apart(p, q) for (p, q) in zip(ya, yc))), 1e-9)
    T = InductionTableMachine
    main, leakage = copy(PHYSICS.MAIN_FLUX), copy(PHYSICS.LEAKAGE_FLUX)
    @test_throws "J from nothing" T(rotor_leakage_flux = 1.5leakage)
    main[4, 1] = main[2, 1]
    @test_throws "between magnetising current = 6.0 and 12.0 A" T(main_flux = main)
    main[1, 2] = 0.01
    @test_throws "0.01 V*s at a rotor current of 10.0 A" T(main_flux = main)
    leakage[2, 1] = 0.01
    @test_throws "0.01 V*s at a magnetising current of 3.0 A" T(rotor_leakage_flux = leakage)
    @test_throws "rise from zero" T(rotor_current_size = [1.0, 10, 25, 60])
end
