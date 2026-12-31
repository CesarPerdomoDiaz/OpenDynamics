# A network from S-parameters against the circuit that has them, and fits that give energy.

const RHO = 50.0
"""
Two resistors with coils that meet at a capacitor, and a resistor across each port. Its S-parameters
in the form x' = A x + B a, b = C x + D a, worked out by hand: the states are both currents of the
coils and the voltage of the capacitor.
"""
function filter_by_hand(;
        r = (10.0, 20.0), L = (1e-3, 2e-3), Cm = 1e-6, Rm = 1e3, g = 1 / 500)
    k = 1 / (1 + RHO * g)                 # v = k (2 √Z a − Z i)
    A = [-(r[1] + k * RHO)/L[1] 0 -1/L[1]; 0 -(r[2] + k * RHO)/L[2] -1/L[2];
         1/Cm 1/Cm -1/(Rm * Cm)]
    B = 2k * sqrt(RHO) * [1/L[1] 0; 0 1/L[2]; 0 0]
    # b = (v − Z (i + g v)) / (2 √Z)
    out = (1 - RHO * g) / 2sqrt(RHO)
    C = [-(out * k * RHO + sqrt(RHO) / 2) 0 0; 0 -(out * k * RHO + sqrt(RHO) / 2) 0]
    D = 2out * k * sqrt(RHO) * [1.0 0; 0 1]
    return A, B, C, D
end
"The poles and residues of x' = A x + B a, b = C x + D a, in the order of the settings."
function fit(A, B, C, D)
    e = eigen(complex(A))
    left = inv(e.vectors)
    ks = [k for k in eachindex(e.values) if imag(e.values[k]) >= -1e-9 * abs(e.values[k])]
    residues = [vec(transpose((C * e.vectors[:, k]) *
                              transpose(transpose(B) * left[k, :])))
                for k in ks]
    single = [abs(imag(e.values[k])) <= 1e-9 * abs(e.values[k]) for k in ks]
    im_(z, one_) = one_ ? 0.0 : imag(z)
    return (; ports = size(D, 1), poles_real = [real(e.values[k]) for k in ks],
        poles_imaginary = [im_(e.values[k], q) for (k, q) in zip(ks, single)],
        residues_real = reduce(vcat, (permutedims(real(R)) for R in residues)),
        residues_imaginary = reduce(vcat,
            (permutedims(im_.(R, q)) for (R, q) in zip(residues, single))), direct = D)
end

@testset "network from S-parameters" begin
    worst = energy = 0.0
    halves = ["r1" => Resistor(30.0), "r2" => Resistor(30.0), "cap" => Capacitor(25e-6)]
    filter_ = ["r1" => Resistor(10.0), "l1" => Inductor(1e-3), "r2" => Resistor(20.0),
        "l2" => Inductor(2e-3), "cap" => Capacitor(1e-6), "leak" => Resistor(1e3),
        "g1" => Resistor(500.0), "g2" => Resistor(500.0)]
    cases = (
        (ScatteringNetwork(), halves,
            ["A r1.p", "B r2.p", "r1.n r2.n cap.p"], "cap.n", 5e-3),
        (ScatteringNetwork(; fit(filter_by_hand()...)...), filter_,
            ["A r1.p g1.p", "B r2.p g2.p", "r1.n l1.a",
                "r2.n l2.a", "l1.b l2.b cap.p leak.p"],
            "cap.n leak.n g1.n g2.n", 1e-3))
    for (b, own, joints, ground, stop) in cases
        # Both side by side at equal sources: a step behind 75 Ω and a sine behind 20 Ω
        around(k) = ["u$k" => VoltageSource(), "w$k" => VoltageSource(),
            "ru$k" => Resistor(75.0), "rw$k" => Resistor(20.0)]
        put(q) = replace(q, "A " => "ru2.n ", "B " => "rw2.n ")
        c = circuit([around(1); "s" => b; around(2); own],
            [["u$k.p ru$k.p" for k in 1:2]; ["w$k.p rw$k.p" for k in 1:2];
             "ru1.n s.p1"; "rw1.n s.p2"; put.(joints)],
            "u1.n w1.n u2.n w2.n s.n1 s.n2 $ground")
        s = simulate(
            ["c" => CircuitBlock(c;
                outputs = ("s.current", "s.voltage", "ru1.current",
                    "ru2.current", "rw1.current", "rw2.current"))], [], stop;
            maxstep = stop / 200,
            inputs = [["c.u$(k)_voltage" => t -> 10.0 for k in 1:2];
                      ["c.w$(k)_voltage" => t -> 5sin(2pi * 3e3 * t) for k in 1:2]])
        for q in ("ru", "rw")
            worst = max(worst,
                maximum(abs, s["c.$(q)1_current"][3:end] - s["c.$(q)2_current"][3:end]) /
                maximum(abs, s["c.$(q)2_current"]))
        end
        @test s["c.s_current"][1, end] ≈ last(s, "c.ru1_current")
        energy = max(energy, s.energy["c"])
    end
    record("EL24", "networks from S-parameters against their circuits", worst, 1e-7)
    record("EL24", "  energy balance", energy, 1e-9)
end

@testset "fits that give energy" begin
    # The filter with larger residues. The frequency that is named has to be the worst of all.
    A, B, C, D = filter_by_hand()
    size_at(C, w) = opnorm(D + C * ((im * w * one(A) - A) \ B))
    grid = 2pi * 10 .^ range(0, 7; length = 20001)
    @test maximum(w -> size_at(C, w), grid) < 1
    worst = 0.0
    for more in (1.5, 3.0)
        sizes = [size_at(more * C, w) for w in grid]
        top, k = findmax(sizes)
        @test top > 1
        w, found = EB.Electronics.gain_of_waves(A, B, more * C, D)
        # the worst may also be at 0 Hz, below the first frequency of the grid
        @test isapprox(w, grid[k]; rtol = 0.01) || k == 1 && w <= grid[1]
        worst = max(worst, abs(found / top - 1))
        text = try
            ScatteringNetwork(; fit(A, B, more * C, D)...)
        catch e
            sprint(showerror, e)
        end
        named = parse(Float64, match(r"gives energy: at (\S+) Hz", text)[1])
        @test isapprox(2pi * named, w; rtol = 0.01) || max(2pi * named, w) <= grid[1]
    end
    record(
        "EL25", "largest wave out of a fit that gives energy, against 20001 frequencies",
        worst, 1e-6)
    # A narrow peak between two frequencies of any coarse look: one pole near 1 MHz
    f, half = 1.234567e6, 50.0
    one_(top) = (; ports = 1, poles_real = [-half], poles_imaginary = [2pi * f],
        residues_real = fill(top * half, 1, 1), residues_imaginary = zeros(1, 1),
        direct = zeros(1, 1))
    @test check(ScatteringNetwork(; one_(0.9999)...))
    @test_throws "at 1.235e6 Hz" ScatteringNetwork(; one_(1.0001)...)
    @test_throws "very high frequencies" ScatteringNetwork(direct = [1.2 0.0; 0.0 0.0])
    @test_throws "below 0" ScatteringNetwork(poles_real = [10.0])
    @test_throws "columns" ScatteringNetwork(ports = 1)
    @test_throws "short circuit" ScatteringNetwork(direct = [-1.0 0.0; 0.0 -1.0],
        residues_real = zeros(1, 4))
end

@testset "photodiode with its capacitance between small resistors" begin
    # Everything happens within picoseconds: the light takes the junction beyond its forward voltage.
    b = Photodiode(capacitance = 1e-11, current_per_light = 0.5, shunt_resistance = 1e8,
        series_resistance = 10.0, junction_resistance = 1.0, forward_voltage = 0.5)
    c = circuit(["d" => b, "a" => Resistor(11.0), "k" => Resistor(12.0)],
        ["d.anode a.p", "d.cathode k.p"], "a.n k.n")
    s = simulate(["c" => CircuitBlock(c; outputs = "d.voltage")], [], 1e-9;
        inputs = ["c.d_light" => t -> 1.0])
    # at rest: photocurrent = i of the load + i of the junction + leak
    load = 11.0 + 12.0 + 10.0
    x = (0.5 + 0.5 / 1.0) / (1 / load + 1 / 1.0 + 1e-8)
    record("EL26", "photodiode in fast surroundings, at rest",
        abs(last(s, "c.d_voltage") / (x * 23 / load) - 1), 1e-8)
end
