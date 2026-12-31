# Load flow, and a study that begins at rest from its solution.

"""
The solution of a load flow: the voltage of each bus, and what each generator gives, all in per
unit on the base of the network. `held[k]` says whether generator `k` holds its voltage or has
reached a limit of its reactive power.
"""
struct LoadFlow
    buses::Int
    lines::Matrix{Float64}
    shunts::Matrix{Float64}
    loads::Matrix{Float64}
    generators::Matrix{Float64}
    voltage::Vector{ComplexF64}
    generation::Vector{ComplexF64}
    held::Vector{Bool}
    steps::Int
    mismatch::Float64
end
function Base.show(io::IO, f::LoadFlow)
    print(io, "LoadFlow($(f.buses) buses, $(f.steps) steps, mismatch $(f.mismatch))")
end
problem(text, hint = "") = throw(Refusal(:value, "Load flow: $text", hint, Int[]))

"""
    load_flow(; buses, lines, generators, slack, loads, shunts, angle, tolerance, most)

Solve a load flow by Newton's method. All tables are in per unit on the base of the network:

- `lines` and `shunts` as in [`GridNetwork`](@ref);
- `loads`: bus, active and reactive power;
- `generators`: bus, active power, voltage, lowest and highest reactive power. The last two may be
  left out. A generator that would leave them stays at the limit and lets go of the voltage.

The first generator at the bus `slack` takes what is missing, and its voltage has the `angle` in
degrees. A load flow without a solution is refused with the bus that is worst.
"""
function load_flow(; buses, lines, generators, slack = 1, loads = zeros(0, 3),
        shunts = zeros(0, 3), angle = 0.0, tolerance = 1e-12, most = 30)
    n = Int(buses)
    lines, shunts, loads, generators = Matrix{Float64}.((lines, shunts, loads, generators))
    size(generators, 2) == 3 &&
        (generators = [
                       generators fill(-Inf, size(generators, 1)) fill(Inf, size(generators, 1))
                       ])
    for (name, m, k) in (("lines", lines, 7), ("shunts", shunts, 3), ("loads", loads, 3),
        ("generators", generators, 5))
        size(m, 2) == k ||
            problem("the table of the $name needs $k columns, but it has $(size(m, 2)).")
        for v in (name == "lines" ? m[:, 1:2] : m[:, 1])
            isinteger(v) && 1 <= v <= n ||
                problem("the table of the $name names bus $v, but there are $n.")
        end
    end
    branches_right(GridNetwork, lines)
    slack in generators[:, 1] || problem("there is no generator at the slack bus $slack.")
    y, ties = zeros(ComplexF64, n, n), Tuple{Int, Int}[]
    for (from, to, r, x, charging, ratio, shift) in eachrow(lines)
        join!(y, Int(from), Int(to), branch(r, x, charging, ratio, shift))
        push!(ties, (from, to))
    end
    for (bus, g, b) in eachrow(shunts)
        y[Int(bus), Int(bus)] += complex(g, b)
    end
    joined = Set(slack)
    while true
        more = [q[2] for (a, b) in ties
                for q in ((a, b), (b, a))
                if q[1] in joined && !(q[2] in joined)]
        isempty(more) && break
        union!(joined, more)
    end
    alone = setdiff(1:n, joined)
    isempty(alone) ||
        problem("no line joins bus $(first(alone)) to the slack bus $slack.")
    # what is asked of each bus: loads, and generators with their power
    wanted, target = zeros(ComplexF64, n), fill(NaN, n)
    for (bus, p, q) in eachrow(loads)
        wanted[Int(bus)] -= complex(p, q)
    end
    for (bus, p, v, low, high) in eachrow(generators)
        k = Int(bus)
        v > 0 || problem("a generator at bus $k needs a voltage above zero.")
        low <= high ||
            problem("the limits of the reactive power at bus $k are in the wrong order.")
        isnan(target[k]) || target[k] == v ||
            problem("two generators at bus $k ask for different voltages.")
        target[k] = v
        wanted[k] += p
    end
    at(k) = findall(==(k), generators[:, 1])
    v = [isnan(q) ? 1.0 : q for q in target] .* cis(deg2rad(angle))
    holding = [k for k in 1:n if !isnan(target[k])]
    limit = Dict{Int, Float64}()               # reactive power of the buses that have let go
    steps, worst = 0, Inf
    for _ in 1:(2n + 10)
        ask = copy(wanted)
        for (k, q) in limit
            ask[k] += im * q
        end
        v, used, worst = newton(
            y, v, ask, slack, setdiff(holding, keys(limit)), tolerance, most)
        steps += used
        # the generators at a bus share its limits
        changed, q = false, imag.(v .* conj.(y * v)) .- imag.(wanted)
        for k in setdiff(holding, slack)
            low, high = sum(generators[at(k), 4]), sum(generators[at(k), 5])
            if !haskey(limit, k)
                low - 1e-9 <= q[k] <= high + 1e-9 && continue
                limit[k], changed = clamp(q[k], low, high), true
            elseif (limit[k] == high && abs(v[k]) > target[k] + 1e-9) ||
                   (limit[k] == low && low < high && abs(v[k]) < target[k] - 1e-9)
                # the voltage would be on the other side: it can hold it again
                delete!(limit, k)
                v[k] *= target[k] / abs(v[k])
                changed = true
            end
        end
        changed && continue
        given = v .* conj.(y * v) .- wanted       # what the generators add to their active power
        power = zeros(ComplexF64, size(generators, 1))
        for k in holding, (j, g) in enumerate(at(k))

            low, high = generators[g, 4], generators[g, 5]
            total_low, total_high = sum(generators[at(k), 4]), sum(generators[at(k), 5])
            # reactive power in proportion to the range, or in equal parts without limits
            part = isfinite(total_high - total_low) && total_high > total_low ?
                   low +
                   (imag(given[k]) - total_low) * (high - low) / (total_high - total_low) :
                   imag(given[k]) / length(at(k))
            power[g] = complex(
                generators[g, 2] +
                (k == slack && j == 1 ? real(given[k]) : 0.0), part)
        end
        return LoadFlow(n, lines, shunts, loads, generators, v, power,
            [!haskey(limit, Int(b)) for b in generators[:, 1]], steps, worst)
    end
    problem("the limits of the reactive power find no rest.", "Widen the limits of one generator.")
end
"""
Newton's method for the voltages. The unknowns are the angles of all buses but the slack bus, and
the voltages of the buses that hold none.
"""
function newton(y, start, wanted, slack, holding, tolerance, most)
    n, v = length(start), copy(start)
    angles, sizes = setdiff(1:n, slack), setdiff(1:n, [slack; holding])
    worst, before, bus = Inf, Inf, 0
    for step in 0:most
        i = y * v
        gap = wanted .- v .* conj.(i)
        f = [real.(gap[angles]); imag.(gap[sizes])]
        worst, k = isempty(f) ? (0.0, 1) : findmax(abs, f)
        bus = isempty(f) ? slack : [angles; sizes][k]
        # done, or as good as rounding allows
        worst <= tolerance && return v, step, worst
        before / 2 < worst <= 1e3 * tolerance && return v, step, worst
        before = worst
        isfinite(worst) && step < most || break
        # derivatives of the power for the angles and, relative to them, for the voltages
        a = diagm(v) * conj.(y * diagm(v))
        d = diagm(v .* conj.(i))
        by_angle, by_size = im * (d - a), d + a
        jacobian = [real.(by_angle[angles, angles]) real.(by_size[angles, sizes]);
                    imag.(by_angle[sizes, angles]) imag.(by_size[sizes, sizes])]
        factors = lu(jacobian; check = false)
        issuccess(factors) || break
        move = factors \ f
        turn, grow = zeros(n), zeros(n)
        turn[angles], grow[sizes] = move[eachindex(angles)], move[(length(angles) + 1):end]
        # not more than a fifth of the voltage at once
        part = min(1.0, 0.2 / max(maximum(abs, grow; init = 0.0), 0.2))
        v = v .* (1 .+ part * grow) .* cis.(part * turn)
    end
    problem(
        "it finds no solution. At bus $bus, $(round(worst; sigdigits = 3)) of the power is missing.",
        "The loads may ask for more than the lines can carry, or a line has a wrong reactance.")
end

"""
    terminal(flow, generator; rating)

What a machine has to give at the start, as its settings: `RoundRotorMachine(; terminal(flow, 2)...)`.
`rating` is that of the machine as a multiple of the base of the network.
"""
function terminal(f::LoadFlow, generator; rating = 1.0)
    v, s = f.voltage[Int(f.generators[generator, 1])], f.generation[generator] / rating
    return (; start_voltage = abs(v), start_angle = rad2deg(angle(v)),
        start_active_power = real(s), start_reactive_power = imag(s))
end

"""
    GridNetwork(flow, machines; ratings, constant_current, constant_power, settings...)

The network of a load flow with its `machines`, one for each generator. `nothing` stands for a
stiff bus. `constant_current` and `constant_power` are the shares of all loads, or lists with one
share for each. Faults and outages are given as settings.
"""
function GridNetwork(f::LoadFlow, machines; ratings = ones(length(machines)),
        constant_current = 0.0, constant_power = 0.0, given...)
    length(machines) == length(ratings) == size(f.generators, 1) ||
        refuse(GridNetwork,
            "it needs one machine and one rating for each of the $(size(f.generators, 1)) generators.")
    bus, there = f.generators[:, 1], findall(!isnothing, machines)
    rows(list, n) = isempty(list) ? zeros(0, n) :
                    reduce(vcat, [permutedims(Float64[q...]) for q in list])
    loads = f.loads
    iron_ = [(k, machines[g])
             for (k, g) in enumerate(there) if saturated_stator(machines[g]) !== nothing]
    return GridNetwork(; saturation_curves = String[m.saturation for (_, m) in iron_],
        saturated_machines = rows(
            [(k, m.leakage_reactance, m.factor_10, m.factor_12,
                 m.current_saturation, m.stator.share) for (k, m) in iron_],
            6), buses = f.buses, lines = f.lines, shunts = f.shunts,
        machines = rows([(bus[k], ratings[k], impedance(machines[k])...) for k in there], 5),
        stiff = rows(
            [(b, abs(f.voltage[b]), rad2deg(angle(f.voltage[b])))
             for b in unique(Int.(bus[findall(isnothing, machines)]))],
            3),
        loads = [
                 loads abs.(f.voltage[Int.(loads[:, 1])]) constant_current .*
                                                          ones(size(loads, 1)) constant_power .*
                                                                               ones(size(loads, 1))
                 ],
        given...)
end
