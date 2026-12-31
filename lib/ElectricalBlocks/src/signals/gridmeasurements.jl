# What is measured in grids: synchronised phasors, and the impedance at a point.

"Amplitude, angle, frequency and its rate of change, as phasor measurement units report them."
struct PhasorMeasurement <: SignalBlock
    frequency::Float64
    samples::Int
    periods::Int
    initial::Float64
end
function settings(::Type{<:PhasorMeasurement})
    [
        Setting("frequency", :number, 50.0; unit = "Hz", smallest = 1.0, largest = 1e4,
            help = "Rated frequency of the grid. Angles are measured against a cosine of exactly this frequency"),
        Setting("samples", :whole, 32; smallest = 8.0, largest = 1000.0,
            help = "Samples in each period. The highest harmonic that does no harm is two less"),
        Setting("periods", :whole, 1; smallest = 1.0, largest = 100.0,
            help = "Periods from one report to the next. Frequency and its rate come from three reports"),
        Setting("initial", :number, 0.0;
            help = "What all outputs show until there are three reports. Until then \"ready\" is 0")]
end
function about(::Type{<:PhasorMeasurement})
    About("Phasor measurement"; group = "Measurements",
        help = "Phasor of the positive sequence of three phases, frequency and its rate of change, in regular reports. All values of a report belong to the same moment: 1 + periods periods of the grid before the report. Every phasor is a weighted mean over two periods, so a sudden change is smeared over this time. Harmonics and unequal phases cancel out exactly at the rated frequency.",
        source = "D. Macii, D. Belega, D. Petri, IpDFT-Tuned Estimation Algorithms for PMUs: Overview and Performance Comparison, Applied Sciences 11 (2021) 2318, equations 27 to 31, here with the angles of three reports around the middle one. Triangular weights of the class for protection: description of the open project xphasor, 2026. Amplitude: divided by the gain of this filter at the measured frequency",
        symbol = "phasor_measurement")
end
function inports(::PhasorMeasurement)
    [Port("phases"; size = (3,), help = "Voltages or currents a, b, c")]
end
function outports(::PhasorMeasurement)
    [
        Port("amplitude"; help = "Peak value of the positive sequence"),
        Port("angle"; unit = "rad",
            help = "Its angle against a cosine of the rated frequency that is largest at the time zero, from -π to π. With another frequency it keeps turning"),
        Port("frequency"; unit = "Hz", help = "Frequency"),
        Port("rate"; unit = "Hz/s", help = "Rate of change of the frequency"), READY_PORT]
end
feedthrough(::PhasorMeasurement) = [false]
sample_time(b::PhasorMeasurement) = 1 // (rationalize(Int, b.frequency) * b.samples)

# States: samples since the start; the phasors of the last three reports; then the last samples as
# a vector seen from axes that turn with the rated frequency, 2N - 1 complex numbers.
const REPORTS_AT = 1
const HISTORY_AT = 7
window(b::PhasorMeasurement) = 2b.samples - 1
initial_discrete(b::PhasorMeasurement) = zeros(HISTORY_AT + 2window(b))
start!(x, z, b::PhasorMeasurement, u, t) = nothing
complex_at(z, k) = complex(z[k], z[k + 1])
report(z, k) = complex_at(z, REPORTS_AT + 2k - 1)            # 1 is the newest
"Gain of the triangular weights for a frequency that is off by `turns` for each sample."
function triangle_gain(N, turns)
    below = N * sinpi(turns)
    return abs(below) < 1e-9 ? one(turns) : (sinpi(N * turns) / below)^2
end
function outputs!(y, b::PhasorMeasurement, x, z, u, t)
    spacing = b.samples * b.periods
    # The window is full after 2N - 1 samples. The first report comes with the next full spacing.
    first_ = cld(window(b), spacing) * spacing
    if z[1] < first_ + 2spacing
        foreach(v -> v[] = b.initial, y)
        y[5][] = 0
        return nothing
    end
    newer, middle, older = report(z, 1), report(z, 2), report(z, 3)
    T = 1 / (b.frequency * b.samples)
    after, before = angle(newer * conj(middle)), angle(middle * conj(older))
    off = (after + before) / (4pi * spacing * T)
    y[1][] = abs(middle) / triangle_gain(b.samples, off * T)
    y[2][] = angle(middle)
    y[3][] = b.frequency + off
    y[4][] = (after - before) / (2pi * (spacing * T)^2)
    y[5][] = 1
    return nothing
end
function update!(znext, b::PhasorMeasurement, x, z, u, t)
    N, W = b.samples, window(b)
    copyto!(znext, z)
    n = round(z[1])
    alpha, beta, _ = clarke(u[1][1], u[1][2], u[1][3])
    # The place in the period counts from the time zero, not from the start of the run.
    turn = rem(round(t * b.frequency * N), N) / N
    v = complex(alpha, beta) * cispi(-2turn)
    place = HISTORY_AT + 2Int(mod(n, W))
    znext[place + 1], znext[place + 2] = reim(v)
    znext[1] = n + 1
    spacing = N * b.periods
    if n + 1 >= W && mod(n + 1, spacing) == 0
        total = zero(v)
        for back in 0:(W - 1)
            k = HISTORY_AT + 2Int(mod(n - back, W))
            total += (N - abs(back - (N - 1))) * complex_at(znext, k + 1)
        end
        for k in 7:-1:4                       # the older reports move on
            znext[k] = znext[k - 2]
        end
        znext[2], znext[3] = reim(total / N^2)
    end
    return nothing
end

"""
The impedance of a grid at a point, from small currents or voltages that are added there.
"""
struct ImpedanceScan <: SignalBlock
    frequencies::Vector{Float64}
    amplitude::Float64
    axes::String
    window::Float64
    settling::Float64
    begins::Float64
    grid_frequency::Float64
    phase::Float64
    function ImpedanceScan(
            frequencies, amplitude, axes, window, settling, begins, grid, phase)
        isempty(frequencies) && refuse(ImpedanceScan, "\"frequencies\" is empty.")
        length(frequencies) <= 200 ||
            refuse(ImpedanceScan, "it can scan at most 200 frequencies.")
        for f in [frequencies; grid]
            abs(f * window - round(f * window)) < 1e-9 * max(1, f * window) ||
                refuse(ImpedanceScan,
                    "$f Hz does not fit into the window of $window s a whole number of times.",
                    "All frequencies have to be multiples of 1/window, so that nothing else disturbs them.")
        end
        return new(frequencies, amplitude, axes, window, settling, begins, grid, phase)
    end
end
function settings(::Type{<:ImpedanceScan})
    [
        Setting(
            "frequencies", :numbers, [10.0, 30.0, 100.0, 300.0]; unit = "Hz", POSITIVE...,
            help = "Frequencies of the disturbance, as they are seen in turning axes. In the phases, f appears as f plus and minus the frequency of the grid"),
        Setting("amplitude", :number, 1.0; POSITIVE...,
            help = "Peak value of the disturbance, in the unit of what it drives. Small enough that a controlled plant answers in proportion, large enough to be measured"),
        Setting("axes", :choice, "d and q"; options = ["d and q", "sequences"],
            help = "How the answer is given. d and q: in axes that turn with the grid. Sequences: for the vector that turns forward and its mirror image; then a grid of equal phases has nothing beside the diagonal"),
        Setting("window", :number, 0.1; unit = "s", POSITIVE...,
            help = "Time over which each answer is measured. All frequencies have to fit into it a whole number of times"),
        Setting("settling", :number, 0.1; unit = "s", NONNEGATIVE...,
            help = "Time before each measurement in which the disturbance is already on, so that the grid settles"),
        Setting("begins", :number, 0.0; unit = "s", NONNEGATIVE...,
            help = "Time after the start of the run at which the scan begins"),
        Setting("grid_frequency", :number, 50.0; unit = "Hz", POSITIVE...,
            help = "Frequency with which the axes turn"),
        Setting("phase", :number, 0.0; unit = "rad",
            help = "Angle of the d axis at the time zero, for example that of the voltage")]
end
function about(::Type{<:ImpedanceScan})
    About("Impedance scan"; group = "Measurements",
        help = "Adds a small sine to the axis d, then to the axis q, for one frequency after the other, and finds the impedance from the voltages and currents that answer. The disturbance is meant for a three-phase current source beside the plant or a voltage source in series. The scan takes 2 * (settling + window) for each frequency.",
        source = "M. Saad and others, A dq-Domain Impedance Measurement Methodology for Three-Phase Converters in Distributed Energy Systems, Energies 11 (2018) 2732, equations 2 to 12, with constant axes instead of a phase-locked loop",
        symbol = "impedance_scan")
end
function inports(::ImpedanceScan)
    [
        Port("voltage"; size = (3,), unit = "V", help = "Voltages at the point, against the star point"),
        Port("current"; size = (3,), unit = "A", help = "Currents into what is measured")]
end
function outports(b::ImpedanceScan)
    n = length(b.frequencies)
    order = b.axes == "sequences" ?
            "forward by forward, backward by forward, forward by backward, backward by backward" :
            "dd, qd, dq, qq, where qd is the voltage q for the current d"
    return [Port("disturbance"; size = (3,), help = "What is added to the phases a, b, c"),
        Port("resistance"; size = (4, n), unit = "Ω",
            help = "Real parts, one column for each frequency: $order"),
        Port("reactance"; size = (4, n), unit = "Ω", help = "Imaginary parts in the same order"),
        Port("finished"; help = "How many frequencies are done. The columns of the others are 0")]
end
feedthrough(::ImpedanceScan) = [false, false]

# States: the number of the step, -1 before the scan begins; eight averages of the present window: voltage d and q, current
# d and q, each with cosine and sine; the same of the first of both disturbances; then the results.
# Each measurement has two steps: settling and window. The discrete state is the time of the start.
const NOW, FIRST_ONE, RESULTS = 1, 9, 17
initial_continuous(b::ImpedanceScan) = zeros(RESULTS + 8length(b.frequencies))
initial_discrete(::ImpedanceScan) = [0.0]
function start!(x, z, b::ImpedanceScan, u, t)
    x[1], z[1] = b.begins > 0 ? -1 : 0, t
    return nothing
end
steps(b::ImpedanceScan) = 4length(b.frequencies)
"When step k ends."
function step_ends(b::ImpedanceScan, z, k)
    both, odd = fldmod(k + 1, 2)
    return z[1] + b.begins + both * (b.settling + b.window) + odd * b.settling
end
"The frequency of step k and the axis that is disturbed, 1 or 2."
plan(b::ImpedanceScan, k) = (b.frequencies[k ÷ 4 + 1], k ÷ 2 % 2 + 1)
axis_angle(b::ImpedanceScan, t) = 2pi * rem(b.grid_frequency * t, 1) + b.phase
function outputs!(y, b::ImpedanceScan, x, z, u, t)
    k = tally(x[1])
    if 0 <= k < steps(b)
        f, axis = plan(b, k)
        v = b.amplitude * cospi(2rem(f * t, 1))
        y[1] .= unclarke(unpark(axis == 1 ? v : zero(v), axis == 2 ? v : zero(v), axis_angle(b, t))...)
    else
        fill!(y[1], 0)
    end
    for i in eachindex(y[2])
        y[2][i] = x[RESULTS + 2i - 1]
        y[3][i] = x[RESULTS + 2i]
    end
    y[4][] = k ÷ 4
    return nothing
end
function derivatives!(dx, b::ImpedanceScan, x, z, u, t)
    fill!(dx, 0)
    k = tally(x[1])
    0 <= k < steps(b) && isodd(k) || return nothing
    f, _ = plan(b, k)
    s, c = sincospi(2rem(f * t, 1))
    w = axis_angle(b, t)
    for (j, q) in enumerate(u)
        alpha, beta, _ = clarke(q[1], q[2], q[3])
        for (i, v) in enumerate(park(alpha, beta, w))
            place = NOW + 4(j - 1) + 2(i - 1)
            dx[place + 1] = 2 / b.window * v * c
            dx[place + 2] = -2 / b.window * v * s
        end
    end
    return nothing
end
condition_count(::ImpedanceScan) = 1
function scan_edge(b::ImpedanceScan, x, z)
    (k = tally(x[1]); k < steps(b) ? step_ends(b, z, k) : Inf)
end
conditions!(on, b::ImpedanceScan, x, z, u, t) = (on[1] = t >= scan_edge(b, x, z); nothing)
next_edge(b::ImpedanceScan, x, z, u, t) = scan_edge(b, x, z)
function event!(x, b::ImpedanceScan, k, on, z, u, t)
    while t >= scan_edge(b, x, z)
        k = tally(x[1])
        if k > 0 && isodd(k)
            _, axis = plan(b, k)
            axis == 1 ? copyto!(x, FIRST_ONE + 1, x, NOW + 1, 8) :
            solve_impedance!(x, b, k ÷ 4)
        end
        foreach(i -> x[NOW + i] = 0, 1:8)
        x[1] = k + 1
    end
    return nothing
end
"The impedance from both disturbances: Z = [V1 V2] / [I1 I2]."
function solve_impedance!(x, b, column)
    at(first_, i) = complex(x[first_ + 2i - 1], x[first_ + 2i])
    v11, v21, i11, i21 = ntuple(i -> at(FIRST_ONE, i), 4)
    v12, v22, i12, i22 = ntuple(i -> at(NOW, i), 4)
    if b.axes == "sequences"
        turned_(d, q) = (d + im * q, d - im * q)
        (v11, v21), (v12, v22) = turned_(v11, v21), turned_(v12, v22)
        (i11, i21), (i12, i22) = turned_(i11, i21), turned_(i12, i22)
    end
    det = i11 * i22 - i12 * i21
    det == 0 && return nothing                 # no current: there is nothing to divide by
    Z = ((v11 * i22 - v12 * i21) / det, (v21 * i22 - v22 * i21) / det,
        (v12 * i11 - v11 * i12) / det, (v22 * i11 - v21 * i12) / det)
    for i in 1:4
        x[RESULTS + 8column + 2i - 1], x[RESULTS + 8column + 2i] = reim(Z[i])
    end
    return nothing
end
