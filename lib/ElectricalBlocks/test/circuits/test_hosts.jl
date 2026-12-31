# What a simulator relies on that uses the circuits: plain functions of vectors, a position that
# can be read and written, no side effects, several threads, and the table of dependences.

"""
A simulator that knows only states, derivatives and events, with the memory of the circuit as
states that do not change between events. Classical Runge-Kutta steps; the first valve that
should change is found by halving the step.
"""
function minisimulator(c, u, gates, instants, tend, h)
    nx, nz = nstates(c), nmemory(c)
    s, t = [initialstates(c); initialmemory(c)], 0.0
    slope(s) = [derivatives!(zeros(nx), c, s[1:nx], s[(nx + 1):end], u); zeros(nz)]
    function step(s, h)
        a = slope(s)
        b = slope(s + h / 2 * a)
        d = slope(s + h / 2 * b)
        return s + h / 6 * (a + 2b + 2d + slope(s + h * d))
    end
    function due(s, g)
        x, z = s[1:nx], s[(nx + 1):end]
        return any(j -> conducts(c, j, x, z, u, g) != isclosed(c, j, z), 1:nvalves(c))
    end
    event(s, g) = (q = commutate(c, s[1:nx], s[(nx + 1):end], u, g); [q[1]; q[2]])
    for stop in [filter(q -> 0 < q < tend, instants); tend]
        g = gates((t + stop) / 2)
        s = event(s, g)
        while t < stop
            d = min(h, stop - t)
            next = step(s, d)
            if due(next, g)
                lo, hi = 0.0, d
                while hi - lo > 1e-15
                    m = (lo + hi) / 2
                    due(step(s, m), g) ? (hi = m) : (lo = m)
                end
                d, next = hi, event(step(s, hi), g)
            end
            s = next
            t = stop - t <= d ? stop : t + d
        end
    end
    return s[1:nx]
end

"A number with a derivative, the least that automatic differentiation needs."
struct Dual <: Real
    v::Float64
    d::Float64
end
Dual(v::Real) = Dual(v, 0.0)
Base.convert(::Type{Dual}, v::Real) = Dual(v)
Base.convert(::Type{Dual}, v::Dual) = v
Base.promote_rule(::Type{Dual}, ::Type{<:Real}) = Dual
Base.:+(a::Dual, b::Dual) = Dual(a.v + b.v, a.d + b.d)
Base.:*(a::Dual, b::Dual) = Dual(a.v * b.v, a.v * b.d + a.d * b.v)
Base.zero(::Type{Dual}) = Dual(0.0)
Base.round(a::Dual) = round(a.v)          # its value never moves, so it has no derivative

function work(n, y, g, dx, c, x, z, u, gates)
    for _ in 1:n
        derivatives!(dx, c, x, z, u)
        branches!(y, c, x, z, u)
        margins!(g, c, x, z, u, gates)
    end
end

@testset "plain functions of vectors" begin
    c, s, gate, ts, tend, x = buck(; N = 20)
    @test (nstates(c), ninputs(c), ngates(c), nvalves(c), nmemory(c)) == (2, 1, 1, 2, 3)
    record("E13", "buck converter in a simulator with states and events only",
        maximum(abs, minisimulator(c, [48.0], gate, ts, tend, 2e-7) - x) / maximum(x), 1e-9)

    # a run may start with a gate already on, and its first position comes from the start values
    for (gate, on) in ((true, 1), (false, 2)), one_ in (true, 1.0)

        x, z = [5.0, 20.0], initialmemory(c)
        @test commutate!(x, z, c, [48.0], [gate * one_]) && z[1] == on && x == [5.0, 20.0]
    end
    # the position can be read, kept and written, by hand as well
    x, u, dx = [5.0, 20.0], [48.0], zeros(2)
    slope(z) = derivatives!(dx, c, x, z, u)[1] * 100e-6
    @test slope([1, 0, 0]) ≈ 48 - 20 - 5 * 0.01 && slope([2, 0, 0]) ≈ -20.7 - 5 * 0.02
    # the arguments stay as they are
    z = [1.0, 48.0, 12.0]
    y, m, changed = commutate(c, x, z, u, [false])
    @test changed && m[1] == 2 && x == [5, 20] && z == [1, 48, 12] && y == x
    @test conducts(c, 1, x, z, u, [false]) == false && conducts(c, 1, x, z, u, [true])
    @test margins!(zeros(2), c, x, z, u, [false])[1] < 0 <
          margins!(zeros(2), c, x, z, u, [true])[1]
    # other kinds of number
    big_ = derivatives!(zeros(BigFloat, 2), c, big.(x), z, big.(u))
    @test eltype(big_) == BigFloat && big_ ≈ derivatives!(dx, c, x, z, u)
    dual = derivatives!(Vector{Dual}(undef, 2), c, [Dual(5.0, 1.0), Dual(20.0)], z, u)
    @test [q.d for q in dual] == Position(c, [true, false]).A[:, 1]
    # A host may differentiate over all of its states, and the memory is among them.
    dual = derivatives!(Vector{Dual}(undef, 2), c, Dual.(x), [Dual(q, 1.0) for q in z], u)
    @test [q.v for q in dual] == derivatives!(dx, c, x, z, u) && all(q -> q.d == 0, dual)
    # nothing is allocated between events
    y, g = zeros(12), zeros(2)
    work(1, y, g, dx, c, x, z, u, (true,))
    @test (@allocated work(1000, y, g, dx, c, x, z, u, (true,))) < 1000
end

@testset "more valves than fit into one number" begin
    # 120 switches in a row, each beside a resistor of 1 Ω: the current tells how many are open.
    n = 120
    ps = [source("V1", 1, 0; input = 1), resistor("R0", n + 1, 0, 1.0)]
    for k in 1:n
        push!(ps, switch("S$k", k, k + 1; gate = k), resistor("R$k", k, k + 1, 1.0))
    end
    c = Network(ps)
    x, z = initialstates(c), initialmemory(c)
    @test nmemory(c) == 10
    for seed in 1:5
        gates = rand(Xoshiro(seed), Bool, n)
        commutate!(x, z, c, [100.0], gates)
        @test [isclosed(c, j, z) for j in 1:n] == gates
        @test branch(c, 2, x, z, [100.0])[2] ≈ 100 / (1 + n - count(gates))
    end
    @test length(Circuits.kept(c.positions)) == 6
end

@testset "a stiff solver may vary the memory a little" begin
    # Slopes from differences vary every state by about 1.5e-8 of its value, or 6e-6 if both
    # sides are used. That must not look like another position.
    n = 48
    c = Network([source("V1", 1, 0; input = 1);
                 [switch("S$k", 1, 0; gate = k, r = 1.0) for k in 1:n]])
    z, x = initialmemory(c), Float64[]
    commutate!(x, z, c, [1.0], trues(n))
    seen = length(Circuits.kept(c.positions))
    for j in eachindex(z), part in (1.5e-8, -1.5e-8, 6.1e-6, -6.1e-6)

        near = copy(z)
        near[j] *= 1 + part
        @test all(k -> isclosed(c, k, near), 1:n) && branch(c, 1, x, near, [1.0])[2] ≈ -n
    end
    @test length(Circuits.kept(c.positions)) == seen
end

@testset "a call without a reason changes nothing" begin
    # Hosts call once for each valve that asked, so often twice at the same instant.
    again = calls = 0
    for seed in 1:150
        q = try
            randomcase(seed; thyristors = isodd(seed))
        catch e
            e isa Refusal ? continue : rethrow()
        end
        c, last = q.circuit, Ref{Any}(nothing)
        function watch(x, z, u, t, gate)
            last[] == z[1] && return
            y, m, changed = commutate(c, x, z, u, gate)
            v, w, once_more = commutate(c, y, m, u, gate)
            all(>=(0), margins!(zeros(nvalves(c)), c, y, m, u, gate)) || return
            calls += 1
            again += once_more || v != y || w != m
            last[] = z[1]
        end
        try
            run(q; rates = false, watch, tend = 0.004)
        catch e
            e isa Refusal || rethrow()
        end
    end
    record("E18", "second calls that change something, of $calls", again, 0)
end

@testset "an event that only drift has caused does not come back" begin
    # Two capacitors in parallel, whose voltages a solver lets drift apart by a hair. For one of
    # them the diode seems to conduct, for their mean it does not.
    c = Network([
        source("V1", 1, 0; input = 1), diode("D1", 1, 2), resistor("R1", 2, 0, 1e3),
        capacitor("C1", 2, 0, 1e-6; x0 = 10.0), switch("S1", 2, 3; gate = 1),
        capacitor("C2", 3, 0, 1e-6; x0 = 10.0)])
    x, z = initialstates(c), initialmemory(c)
    commutate!(x, z, c, [5.0], [true])
    asked = 0
    for d in (4e-8, -4e-8)
        drifted = [10 + d, 10 - d]
        margins!(zeros(2), c, drifted, z, [10.0], [true])[1] < 0 || continue
        asked += 1
        y, m, changed = commutate(c, drifted, z, [10.0], [true])
        @test !changed && y ≈ [10, 10] &&
              all(>=(0), margins!(zeros(2), c, y, m, [10.0], [true]))
    end
    @test asked == 1
end

@testset "one circuit in several threads" begin
    for seed in (1047, 1473, 1676, 3454)
        q = STUBBORN[seed]
        x = run(q).x
        q = Case(Network(q.circuit.parts), q.sources, q.phase, q.duty)      # with an empty store
        tasks = [Threads.@spawn run(q).x for _ in 1:12]
        @test all(t -> fetch(t) == x, tasks)
        positions = [p.closed for p in Circuits.kept(q.circuit.positions)]
        @test allunique(positions) && length(positions) > 2
    end
end

@testset "which outputs depend at once on which inputs" begin
    row(c, name) = 2findfirst(p -> p.name == name, c.parts) .- (1, 0)
    c = buck()[1]
    t = immediate(c)
    @test t[row(c, "V1")[1], 1] && t[row(c, "L1")[1], 1] && t[row(c, "S1")[1], 1]
    @test !any(t[[row(c, "R1")...; row(c, "C1")...; row(c, "L1")[2]], 1])
    # Beside an open coil, a node voltage depends on a source it does not depend on otherwise.
    c = Network([source("V1", 1, 0; input = 1), inductor("L1", 1, 2, 1e-3),
        switch("S1", 2, 0; gate = 1), diode("D1", 2, 3), capacitor("C1", 3, 0, 1e-3),
        resistor("R1", 3, 0, 1.0)])
    @test immediate(c)[row(c, "S1")[1], 1] && !immediate(c)[row(c, "D1")[2], 1]
    # Against all positions, one by one: nothing is missing and nothing is needless.
    missed = needless = circuits = 0
    function compare(make)
        c = try
            make()
        catch e
            e isa Refusal || rethrow()
            return
        end
        n = nvalves(c)
        n > 8 && return
        circuits += 1
        table, g, all_ = immediate(c), Circuits.generic(c),
        falses(2length(c.parts), c.inputs)
        for m in 0:(2 ^ n - 1)
            closed = Bool[isodd(m >> (j - 1)) for j in 1:n]
            # nothing, if controlled sources leave this position without a solution
            q = Circuits.possibly(g, closed)
            q !== nothing && isempty(q.conflict) && isempty(q.moving) || continue
            all_ .|= abs.(q.D[:, 1:(c.inputs)]) .> 1e-9
            # the same with the real values, whatever they are
            q = Circuits.possibly(c, closed)
            q === nothing && continue
            missed += count(abs.(q.D[:, 1:(c.inputs)]) .>
                            1e-9 * max(1, maximum(abs, q.D)) .&& .!table)
        end
        missed += count(all_ .& .!table)
        needless += count(table .& .!all_)
        # A large circuit gets less effort for each valve. Then more may count as true.
        missed += count(all_ .& .!immediate(c; effort = 1))
    end
    for seed in 1:60
        compare(() -> randomcase(seed).circuit)
        compare(() -> randomcase(seed; thyristors = true).circuit)
        compare(() -> randomcase(seed; twosided = true).circuit)
    end
    for seed in 1:300
        compare(() -> Network(anyparts(seed; kinds = ACTIVE)))
    end
    println("      $circuits circuits, every position of each")
    record("E14", "dependences missing in the tables of random circuits", missed, 0)
    record("E14", "  needless ones", needless, 0)
end

"""
A three-level converter with 12 switches, 12 diodes beside them and 6 to the middle of the
supply, each phase with a coil, a resistor and a voltage of the grid.
"""
function threelevel(; r = 0.0, capacitors = false)
    ps = capacitors ?
         [source("V", 19, 0; input = 1), resistor("Rdc", 19, 1, 0.1),
        capacitor("Cp", 1, 2, 1e-3), capacitor("Cn", 2, 0, 1e-3)] :
         [
        source("V", 1, 2; input = 1), source("Vn", 2, 0; input = 2), resistor("R19", 19, 0, 1.0)]
    k = 0
    for j in 0:2
        a, out, b = 3 .+ 5j .+ (0, 1, 2)
        for (p, q) in ((1, a), (a, out), (out, b), (b, 0))
            k += 1
            push!(ps, switch("S$k", p, q; gate = k, r), diode("D$k", q, p; r))
        end
        push!(ps, diode("DC$(2j + 1)", 2, a; r), diode("DC$(2j + 2)", b, 2; r),
            inductor("L$j", out, 6 + 5j, 1e-3), resistor("R$j", 6 + 5j, 7 + 5j, 1.0),
            source("G$j", 7 + 5j, 18; input = 3 + j))
    end
    return Network([ps; resistor("Rstar", 18, 2, 1e6)])
end

@testset "a converter with more positions than anyone can look at" begin
    for r in (0.0, 0.01), capacitors in (false, true)

        c = threelevel(; r, capacitors)
        at(name, i) = 2findfirst(p -> p.name == name, c.parts) - (i == :v)
        rows = [at("L0", :i), at("R1", :v), at("G2", :i), at("Rstar", :v), at("L0", :v)]
        table = immediate(c; rows)                     # if anything stayed in doubt, it would be true
        @test nvalves(c) == 30 && !any(table[rows[1:4], :])
        # The voltage of a coil follows from the leg and the grid of its own phase only.
        @test table[at("L0", :v), :] == [!capacitors, !capacitors, true, false, false]
        # With less effort more stays in doubt, but nothing is missed.
        coarse = immediate(c; rows, effort = 1)
        @test !any(table[rows, :] .& .!coarse[rows, :])
    end
end
