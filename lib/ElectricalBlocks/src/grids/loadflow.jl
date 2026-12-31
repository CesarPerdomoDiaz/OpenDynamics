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
    y, ties = Entries(), Tuple{Int, Int}[]
    for (from, to, r, x, charging, ratio, shift) in eachrow(lines)
        join!(y, Int(from), Int(to), branch(r, x, charging, ratio, shift))
        push!(ties, (from, to))
    end
    for (bus, g, b) in eachrow(shunts)
        y[Int(bus), Int(bus)] += complex(g, b)
    end
    island = islands(n, sort!([ties; reverse.(ties)]), fill(false, n))
    alone = findall(!=(island[slack]), island)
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
    others = setdiff(holding, slack)
    range = Dict(k => (sum(generators[at(k), 4]), sum(generators[at(k), 5]))
    for k in others)
    limit = Dict{Int, Float64}()               # reactive power of the buses that have let go
    steps, worst, y = 0, Inf, Admittances(y, n)
    for _ in 1:(2n + 10)
        ask = copy(wanted)
        for (k, q) in limit
            ask[k] += im * q
        end
        v, used, worst = newton(
            y, v, ask, slack, setdiff(holding, keys(limit)), tolerance, most)
        steps += used
        # the generators at a bus share its limits
        changed, q = false, imag.(v .* conj.(currents_into(y, v))) .- imag.(wanted)
        far, back = 1e-9, 0
        for k in others
            low, high = range[k]
            if !haskey(limit, k)
                low - 1e-9 <= q[k] <= high + 1e-9 && continue
                limit[k], changed = clamp(q[k], low, high), true
            elseif low < high
                # is the voltage on the other side, so that it could be held again?
                over = (limit[k] == high ? 1 : -1) * (abs(v[k]) - target[k])
                over > far && ((far, back) = (over, k))
            end
        end
        changed && continue
        # Limits come first. When all are kept, the bus that is farthest off holds its voltage again,
        # and only this one, because it moves all others.
        if back > 0
            delete!(limit, back)
            v[back] *= target[back] / abs(v[back])
            continue
        end
        given = v .* conj.(currents_into(y, v)) .- wanted       # what the generators add to their active power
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
"The admittances of a network, bus by bus, and the order in which its buses are eliminated."
struct Admittances
    order::Elimination
    entries::Vector{Tuple{Int, Int, ComplexF64}}
end
function Admittances(y::Entries, n)
    foreach(k -> y[k, k] += 0, 1:n)
    list = sort!([(k..., v) for (k, v) in y.values]; by = q -> q[1:2])
    return Admittances(Elimination(n, keys(y.values)), list)
end
function currents_into(y::Admittances, v)
    i = zero(v)
    foreach(((a, b, q),) -> i[a] += q * v[b], y.entries)
    return i
end
"""
Newton's method for the voltages. The unknowns of a bus are its angle and the size of its voltage,
relative to what it is. The slack bus keeps both, and a bus that holds its voltage keeps the second.
"""
function newton(y, start, wanted, slack, holding, tolerance, most)
    n, v = length(start), copy(start)
    held = falses(n)
    held[holding] .= true
    worst, before, bus = Inf, Inf, 0
    factors, spare = fill((0.0, 0.0, 0.0, 0.0), length(y.order)), zeros(ComplexF64, n)
    for step in 0:most
        i = currents_into(y, v)
        gap = wanted .- v .* conj.(i)
        gap[slack] = 0
        for k in holding
            gap[k] = real(gap[k])
        end
        worst, bus = findmax(q -> max(abs(real(q)), abs(imag(q))), gap)
        # done, or as good as rounding allows
        worst <= tolerance && return v, step, worst
        before / 2 < worst <= 1e3 * tolerance && return v, step, worst
        before = worst
        isfinite(worst) && step < most || break
        # how the power of a bus moves with the angles and, relative to them, with the voltages
        fill!(factors, (0.0, 0.0, 0.0, 0.0))
        for (a, b, q) in y.entries
            moved = v[a] * conj(q * v[b])
            by_angle, by_size = -im * moved, moved
            a == b && ((by_angle, by_size) = (
                by_angle + im * v[a] * conj(i[a]), by_size + v[a] * conj(i[a])))
            place = between(y.order, a, b)
            own = a == b ? 1.0 : 0.0
            factors[place] = a == slack ? (own, 0.0, 0.0, own) :
                             held[a] ? (real(by_angle), real(by_size), 0.0, own) :
                             (real(by_angle), real(by_size), imag(by_angle), imag(by_size))
        end
        move = substitute!(gap, spare, eliminate!(factors, y.order), y.order)
        all(isfinite, move) || break
        # not more than a fifth of the voltage at once
        part = min(1.0, 0.2 / max(maximum(abs ∘ imag, move), 0.2))
        v = v .* (1 .+ part * imag.(move)) .* cis.(part * real.(move))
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
