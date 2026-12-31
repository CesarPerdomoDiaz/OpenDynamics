# A load whose powers are signals.

"""
Currents of the branches of a load that takes the powers S (or, with `kind`, what belongs to its voltage)
behind Zs, in complex amplitudes. Repeated until the voltages stay.
"""
function demanded(connection, kind, E, Zs, S, V0, low)
    V = fill(V0, 3)
    for _ in 1:2000
        rms = max.(V, low)
        factor = kind == "constant power" ? 1 ./ rms .^ 2 :
                 kind == "constant current" ? 1 ./ (V0 .* rms) : fill(1 / V0^2, 3)
        Z = 1 ./ (factor .* conj.(S))
        i, branch = branch_currents(connection, E, fill(Zs, 3), Z)
        next = abs.(Z .* branch) / sqrt(2)
        maximum(abs, next - V) < 1e-13 * V0 && return i, branch, next
        V = next
    end
    error("the voltages do not settle")
end

@testset "load that follows signals, in steady state" begin
    f, Vn, low, R, L = 50.0, 400.0, 200.0, 0.4, 1.5e-3
    w = 2pi * f
    S = [4e3 + 2e3im, 2e3 - 1e3im, 5e3 + 0im]
    full = phases(Vn * sqrt(2 / 3), 0.05Vn, 0.03Vn)                       # not quite balanced
    cases = [("star", "constant power", 1.0), ("star", "constant impedance", 1.0),
        ("star with neutral", "constant power", 1.0), (
            "star with neutral", "constant current", 1.0),
        ("star with neutral", "constant power", 0.35), ("delta", "constant power", 1.0),
        ("delta", "constant current", 0.35), ("delta", "constant impedance", 1.0)]
    found = together(cases) do connection, kind, size_
        E = size_ * full
        stop = connection == "star" ? 0.6 : 0.12       # a free common point settles slowly
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(R, L),
                "load" => ThreePhaseVariableLoad(;
                    connection, kind, powers = "one by one", voltage = Vn,
                    lowest_voltage = low, frequency = f)],
            ["grid.abc load.abc"], "grid.n" *
                                   (connection == "star with neutral" ? " load.n" : ""))
        s = simulate(
            ["c" => CircuitBlock(c; outputs = (
                "load.current", "load.rms_voltage", "load.branch_current"))], [], stop;
            inputs = [
                "c.grid_voltage" => waves(E, w), "c.load_active_power" => t -> real.(S),
                "c.load_reactive_power" => t -> imag.(S)])
        k = connection == "delta" ? 1.0 : 1 / sqrt(3)
        i, branch, V = demanded(connection, kind, E, R + im * w * L, S, k * Vn, k * low)
        size_ < 1 && @assert all(V .< k * low)
        now(A) = real.(A * cis(w * stop))
        return max(maximum(abs, last(s, "c.load_current") - now(i)) / maximum(abs, i),
            maximum(abs, last(s, "c.load_branch_current") - now(branch)) /
            maximum(abs, branch),
            off(last(s, "c.load_rms_voltage"), V)),
        s.energy["c"]
    end
    record("TP30", "power, current, impedance, low voltage: against phasors", maximum(first, found), 1e-7)
    record("TP30", "  energy balance", maximum(last, found), 1e-9)
end

@testset "load that follows signals, after a step" begin
    # With constant impedance and a neutral each phase is linear for itself: coil of the grid, capacitor,
    # and the two states of the filter.
    f, V0, R, L, C, Rf, gain = 50.0, 400 / sqrt(3), 0.4, 1.5e-3, 2e-6, 25.0, 1.4
    w, X = 2pi * f, 1 / (2pi * f * C)
    G, B = Rf / (Rf^2 + X^2), X / (Rf^2 + X^2)
    amplitudes, t1, stop = [300.0 + 0im, 250cis(-2), 280cis(2.1)], 0.013, 0.031
    before_, after_ = (3e3, 1.5e3), (9e3, -3e3)                            # all branches together
    function matrix(P, Q)
        a, b = P / 3 / V0^2 - G, Q / 3 / V0^2 + B
        # the node: v = vc + Rf (i - a x1 - b x2)
        v = [Rf, 1.0, -Rf * a, -Rf * b]
        return [(-[R, 0, 0, 0] - v)' / L; [1.0, 0, -a, -b]' / C;
                w * (gain * (v - [0, 0, 1.0, 0]) - [0, 0, 0, 1.0])'; [0, 0, w, 0]']
    end
    wanted = map(amplitudes) do A
        x = zeros(4)
        for (powers, from, to) in ((before_, 0.0, t1), (after_, t1, stop))
            M = matrix(powers...)
            drive = [real(A) / L -imag(A) / L; zeros(3, 2)]
            full = [M drive; zeros(1, 4) 0 -w; zeros(1, 4) w 0]
            x = (exp(full * (to - from)) * [x; cos(w * from); sin(w * from)])[1:4]
        end
        return x[1]
    end
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(R, L),
            "load" => ThreePhaseVariableLoad(
                connection = "star with neutral", kind = "constant impedance",
                filter_gain = gain, filter_capacitance = C, filter_resistance = Rf)],
        ["grid.abc load.abc"], "grid.n load.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "load.current")], [], stop; stops = [t1],
        inputs = ["c.grid_voltage" => waves(amplitudes, w),
            "c.load_active_power" => t -> (t < t1 ? before_ : after_)[1],
            "c.load_reactive_power" => t -> (t < t1 ? before_ : after_)[2]])
    record("TP31", "step of the demand against matrix exponentials",
        off(last(s, "c.load_current"), wanted), 1e-7)
    record("TP31", "  energy balance", s.energy["c"], 1e-9)
end
