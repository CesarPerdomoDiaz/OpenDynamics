# A test that every block has to pass, because simulators rely on it.

"Stands in for an input that a block may not read yet."
struct Forbidden
    port::String
end
function Base.getindex(q::Forbidden, _...)
    error("the input \"$(q.port)\" was read, although `feedthrough` says that no output depends on it at once")
end

arrays(ports, v) = Tuple(fill(Float64(v), p.size) for p in ports)
"Input values without a pattern."
function mixed(ports)
    k = 0
    return Tuple(map!(_ -> 3sin(7.3 * (k += 1)), zeros(p.size), zeros(p.size))
    for p in ports)
end

"""
    check(b; inputs, t = 0.0)

Test what every simulator relies on, and explain the first thing that is wrong in an error.

- Ports, states, settings and texts are complete, and the block can be built again from the
  values of its settings.
- `start!` and `outputs!` read no input without feedthrough.
- Every output and rate is written, with a finite number. Nothing else is changed.
- An event that is reported twice changes nothing the second time.
- What the inputs ask for at the start is done just after it. If they change several times at one
  instant, because other blocks have events too, nothing that is due stays hidden behind a condition
  that held before.
- Small changes of all states, as implicit solvers make them, do no harm, and states that are no
  numbers, as a step leaves them that has to be repeated, do not end the run with an error.
- Between events no memory is allocated.

`inputs` is a list of cases, each with one array for every input. Without it, zeros, ones and
mixed numbers are used.
"""
function check(@nospecialize(b::SignalBlock); inputs = nothing, t = 0.0)
    fail(text) = error("$(nameof(blocktype(b))): $text")
    checktexts(b, fail)
    ins, outs, n = inports(b), outports(b), condition_count(b)
    for (what, ports) in (("inputs", ins), ("outputs", outs))
        allunique(p.name for p in ports) || fail("two $what have the same name")
        for p in ports
            occursin(r"^[A-Za-z]\w*$", p.name) ||
                fail("the name of the port \"$(p.name)\" is not a plain word")
        end
    end
    length(feedthrough(b)) == length(ins) ||
        fail("`feedthrough` has to answer for each of the $(length(ins)) inputs")
    table = dependence(b)
    size(table) == (length(outs), length(ins)) ||
        fail("`dependence` has to answer for each output and each input")
    all(k -> feedthrough(b)[k] || !any(table[:, k]), eachindex(ins)) ||
        fail("`dependence` names an input that `feedthrough` leaves out")
    first_x, first_z = initial_continuous(b), initial_discrete(b)
    first_x isa Vector{Float64} && first_z isa Vector{Float64} ||
        fail("states are vectors of Float64")
    period = sample_time(b)
    if period !== nothing
        period isa Rational{Int} && period > 0 ||
            fail("the period is not a positive fraction")
        isempty(first_x) && n == 0 ||
            fail("a sampled block has discrete states only, and no conditions")
    end
    largest_step(b) > 0 || fail("the longest step is not positive")
    cases = inputs === nothing ? (arrays(ins, 0), arrays(ins, 1), mixed(ins)) : inputs
    for u in cases
        x, z = copy(first_x), copy(first_z)
        guarded = Tuple(reads ? v : Forbidden(p.name)
        for (p, v, reads) in zip(ins, u, feedthrough(b)))
        start!(x, z, b, guarded, t)
        length(x) == length(first_x) && length(z) == length(first_z) ||
            fail("`start!` changed the number of states")
        y, dx, on = arrays(outs, NaN), fill(NaN, length(x)), fill(false, n)
        function calls(x, u)
            before = deepcopy((x, z, u))
            outputs!(y, b, x, z, u === nothing ? guarded : u, t)
            for (p, v) in zip(outs, y)
                all(isfinite, v) ||
                    fail("the output \"$(p.name)\" is $(length(v) == 1 ? v[] : v), for the inputs $(values_of(u, cases))")
            end
            derivatives!(dx, b, x, z, u, t)
            all(isfinite, dx) || fail("a rate is not finite: $dx")
            conditions!(on, b, x, z, u, t)
            isequal(before, (x, z, u)) || fail("it changes its arguments")
        end
        outputs!(y, b, x, z, guarded, t)
        calls(x, u)
        checkdependence(b, table, x, z, u, t, fail)
        # events: until nothing changes, then all of them once more
        settled(limit) = any(1:limit) do _
            before = copy(x)
            conditions!(on, b, x, z, u, t)
            foreach(k -> event!(x, b, k, on[k], z, u, t), 1:n)
            return isequal(x, before)
        end
        settled(10) || fail("its events do not come to rest")
        settled(1) || fail("an event that is reported twice changes the states twice")
        calls(x, u)
        next_edge(b, x, z, u, t) >= t || fail("`next_edge` lies in the past")
        for k in eachindex(x), side in (1, -1)

            varied = copy(x)
            varied[k] += side * sqrt(eps()) * max(1, abs(x[k]))
            calls(varied, u)
        end
        if !isempty(x)
            lost = fill(NaN, length(x))
            try
                outputs!(y, b, lost, z, u, t)
                derivatives!(dx, b, lost, z, u, t)
            catch e
                fail("states that are no numbers end the run with \"$(first(sprint(showerror, e), 200))\"")
            end
        end
        if period !== nothing
            znext = fill(NaN, length(z))
            update!(znext, b, x, z, u, t)
            all(isfinite, znext) || fail("a discrete state is not finite: $znext")
        end
        q = balance(b, x, z, u, t)
        q === nothing || all(isfinite, (q.supplied, q.lost, q.stored)) ||
            fail("its balance is not finite: $q")
        spent(b, y, dx, on, x, z, u, t)
        bytes = spent(b, y, dx, on, x, z, u, t)
        bytes == 0 ||
            fail("it allocates memory between events: $(bytes ÷ 100) bytes for one evaluation")
    end
    n > 0 && checkinstant(b, cases, t, fail)
    return true
end
"""
A simulator calls `event!` only for a condition that differs from what it saw when it last looked.
Between two looks at the same instant other blocks may have changed the inputs. So the inputs go
from one case to a second and a third one here, and afterwards nothing may be due any more.
"""
function checkinstant(@nospecialize(b), @nospecialize(cases), start, @nospecialize(fail))
    n = condition_count(b)
    on, seen = fill(false, n), fill(false, n)
    function look!(x, z, u, t)
        before = copy(x)
        conditions!(on, b, x, z, u, t)
        foreach(k -> on[k] == seen[k] || event!(x, b, k, on[k], z, u, t), 1:n)
        seen .= on
        return isequal(x, before)
    end
    rest!(x, z, u, t) = any(_ -> look!(x, z, u, t), 1:10) ||
                        fail("its events do not come to rest")
    function idle(x, z, u, t)
        before = copy(x)
        conditions!(on, b, x, z, u, t)
        foreach(k -> event!(x, b, k, on[k], z, u, t), 1:n)
        return isequal(x, before)
    end
    # What a block looks like at the time t if its inputs have been `u` since the start. That is
    # just after the start, or the instant of an edge of its own.
    function begun(u, second)
        x, z = initial_continuous(b), initial_discrete(b)
        start!(x, z, b, u, start)
        conditions!(seen, b, x, z, u, start)
        t = start + 1e-3
        edge = second ? next_edge(b, x, z, u, t) : t
        t = edge < start + 1 ? max(edge, t) : t
        rest!(x, z, u, t)
        return x, z, t
    end
    for one in cases, second in (false, true)

        x, z, t = begun(one, second)
        idle(x, z, one, t) ||
            fail("what its inputs ask for at the start is never done, because a simulator takes a condition that holds at the start as handled. Let it begin to hold just after the start: `t > z[1]`, with the start in `z[1]`")
    end
    for one in cases, two in cases, three in cases, second in (false, true)
        (one === two || two === three) && continue
        x, z, t = begun(one, second)
        look!(x, z, two, t)
        rest!(x, z, three, t)
        idle(x, z, three, t) ||
            fail("if its inputs change twice at the same instant, something stays due and no condition shows it, so a simulator never calls `event!` for it. Give it a condition for each direction, or make it a `DueBlock`")
    end
end
"An output may not change with an input on which it does not depend, whatever stands there."
function checkdependence(
        @nospecialize(b), table, x, z, @nospecialize(u), t, @nospecialize(fail))
    reads = feedthrough(b)
    for i in eachindex(reads), k in axes(table, 1)

        reads[i] && !table[k, i] || continue
        other = deepcopy(u)
        other[i] .= 3 .* other[i] .+ 7
        one, two = arrays(outports(b), NaN), arrays(outports(b), NaN)
        outputs!(one, b, x, z, u, t)
        outputs!(two, b, x, z, other, t)
        size_ = maximum(q -> maximum(abs, q; init = 0.0), (one..., two...); init = 1.0)
        all(abs.(one[k] .- two[k]) .<= 1e-9 * size_) ||
            fail("the output \"$(outports(b)[k].name)\" changes with the input \"$(inports(b)[i].name)\", although `dependence` says that it does not")
    end
end

"""
The law of a part: defined for all voltages or currents, never falling, with the right slope, and
the same for other kinds of number.
"""
function checklaw(@nospecialize(b), k, p, own, given, @nospecialize(fail))
    all(j -> 1 <= j <= given, p.law.signals) ||
        fail("part $k asks for a signal that does not exist, and there are $given")
    all(q -> q[1] in eachindex(own) && q[2] in (:v, :i), p.law.reads) ||
        fail("part $k reads a part that does not exist")
    places = [-1e30, -1e9, -1e4, -230.0, -12.0, -1.3, -0.4,
        -1e-3, -1e-9, 0.0, 1e-9, 1e-3, 0.4, 0.7,
        1.3, 12.0, 230.0, 1e4, 1e9, 1e30]
    n = max(1, length(p.law.reads))
    for signal in (0.0, 0.3, 1.0, 40.0)
        s = fill(signal, length(p.law.signals))
        isempty(s) && signal > 0 && continue
        for j in 1:n
            at(q) = p.kind === :N ? q : ntuple(m -> m == j ? q : one(q) / 3, n)
            slope(d) = p.kind === :N ? d : d[j]
            before = -Inf
            for q in places
                value, d = law(b, k, at(q), s)
                (isnan(value) || isnan(slope(d))) &&
                    fail("the law of part $k gives no number at $q")
                p.kind === :N && (slope(d) >= 0 && value >= before ||
                 fail("the law of part $k falls near $q, so more than one answer would be possible"))
                before = value
                isfinite(value) && isfinite(slope(d)) && abs(q) < 1e6 || continue
                # The slope against a difference, with more digits. That also shows whether the law
                # takes other numbers than the usual ones. (1e-24: where the slope is zero, as that of
                # v^3 at 0, the difference still sees the square of its own step.)
                h = big(max(abs(q), 1e-6)) * 1e-12
                low, high = law(b, k, at(big(q) - h), s)[1], law(b, k, at(big(q) + h), s)[1]
                off = abs(Float64((high - low) / 2h) - slope(d))
                off <=
                1e-6 * (abs(slope(d)) + abs(value) / max(abs(q), 1e-6) * 1e-3) + 1e-24 ||
                    fail("the slope of the law of part $k is $(slope(d)) at $q, but the values rise with $(Float64((high - low) / 2h))")
            end
        end
    end
end
"The signal block inside a block with terminals: it is tested alone, then what it is joined to."
function checkbehaviour(@nospecialize(b), @nospecialize(fail))
    names = [first.(measures(b)); told(b)]
    allunique(names) ||
        fail("two measured values or outputs of its behaviour have the same name")
    w = behaviour(b)
    w === nothing && return
    all(p -> !(p.name in names), inports(b)) ||
        fail("an input has the name of something that it measures")
    w isa SignalBlock && sample_time(w) === nothing ||
        fail("its behaviour has to be a continuous signal block")
    check(w)
    for p in inports(w)
        k = findfirst(q -> first(q) == p.name, measures(b))
        n = k === nothing ? prod(p.size) : length(last(measures(b)[k])[1])
        n == prod(p.size) ||
            fail("its behaviour reads \"$(p.name)\" with $(prod(p.size)) values, but $n are measured")
        k = findfirst(q -> q.name == p.name, inports(b))
        k === nothing || inports(b)[k].size == p.size ||
            fail("the input \"$(p.name)\" has another size for its behaviour")
    end
end

"""
    check(b::TerminalBlock)

The same for a block with terminals. Its description is tested first, then the block itself in a
circuit in which a resistor leads from each terminal to the reference.
"""
function check(@nospecialize(b::TerminalBlock); inputs = nothing)
    fail(text) = error("$(nameof(blocktype(b))): $text")
    checktexts(b, fail)
    blocktype(b) in CATALOGUE || fail("a circuit that contains it can only be read again " *
         "after `publish!($(nameof(blocktype(b))))`")
    ends, own = terminals(b), parts(b)
    allunique(ends) || fail("two terminals have the same name")
    length(kinds(b)) == length(ends) && issubset(kinds(b), KINDS) ||
        fail("`kinds` has to say for each terminal which of $(join(KINDS, ", ")) it is")
    for q in [ends; [p.name for p in outside(b)]; first.(measures(b)); told(b)]
        occursin(r"^[A-Za-z]\w*$", q) || fail("the name \"$q\" is not a plain word")
    end
    checkbehaviour(b, fail)
    given = sum(p -> prod(p.size), outside(b); init = 0)
    w = behaviour(b)
    w === nothing || (given += sum(p -> prod(p.size), outports(w); init = 0))
    nodes = length(ends)
    for (k, p) in enumerate(own)
        length(own) == 1 || !isempty(p.name) || fail("part $k needs a name")
        for q in (p.a, p.b, (Circuits.twosided(p) ? (p.c, p.d) : ())...)
            q >= 0 ||
                fail("part $k uses node $q, but nodes count from 1, and 0 is the reference")
            nodes = max(nodes, q)
        end
        p.kind in (:V, :I, :S, :H) && !(1 <= p.k <= given) &&
            fail("part $k asks for input $(p.k), and there are $given")
        p.law === nothing || checklaw(b, k, p, own, given, fail)
    end
    allunique(p.name for p in own) || fail("two parts have the same name")
    all(k -> 1 <= k <= given, steady(b)) ||
        fail("`steady` names an input that does not exist")
    all(q -> all(in(eachindex(own)), q[1]), couplings(b)) ||
        fail("`couplings` names a part that does not exist")
    for (name, (which, quantity)) in measures(b)
        !isempty(which) && all(in(eachindex(own)), which) ||
            fail("\"$name\" measures a part that does not exist")
        haskey(QUANTITIES, quantity) ||
            fail("\"$name\" measures \":$quantity\". There are $(join(sort!(collect(keys(QUANTITIES))), ", "))")
    end
    c = place!(Circuit(), "block", b)
    for (k, q) in enumerate(ends)
        place!(c, "r$k", Leak(10.0 + k))
        join!(c, "block.$q", "r$k.p")
        ground!(c, "r$k.n")
    end
    return check(CircuitBlock(c); inputs)
end
"A resistor that fits to every kind of terminal, for the check only."
struct Leak <: TerminalBlock
    resistance::Float64
end
about(::Type{Leak}) = About("Leak"; group = "Check", help = "A resistor.", source = "None")
settings(::Type{Leak}) = [Setting("resistance", :number, 1.0; help = "In ohm")]
terminals(::Leak) = ["p", "n"]
kinds(::Leak) = [:any, :any]
parts(b::Leak) = [Circuits.resistor("", 1, 2, b.resistance)]
values_of(u, _) = map(v -> length(v) == 1 ? v[] : v, u)

function spent(b::B, y::Y, dx, on, x, z, u::U, t) where {B, Y, U}
    return @allocated for _ in 1:100
        outputs!(y, b, x, z, u, t)
        derivatives!(dx, b, x, z, u, t)
        conditions!(on, b, x, z, u, t)
    end
end

"Settings and texts of a block."
function checktexts(@nospecialize(b::Block), @nospecialize(fail))
    T = blocktype(b)
    list, a = settings(T), about(T)
    allunique(s.name for s in list) || fail("two settings have the same name")
    for s in list
        accepts(s, s.default) || fail("the default of \"$(s.name)\" is not $(limits(s))")
        isempty(s.help) && fail("the setting \"$(s.name)\" has no help")
        occursin(r"^[a-z]\w*$", s.name) ||
            fail("the name of the setting \"$(s.name)\" is not a plain word in small letters")
    end
    for (what, text) in (("title", a.title), ("group", a.group), ("help", a.help), (
        "source", a.source))
        isempty(text) && fail("it has no $what")
    end
    endswith(a.help, ".") || fail("its help does not end with a full stop")
    build(T, ())
    isequal(setting_values(build(T, setting_values(b))), setting_values(b)) ||
        fail("it cannot be built again from the values of its settings")
end
