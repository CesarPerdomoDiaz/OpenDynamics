# Which position holds now, and what is needed to go from one to the next.

const JUMP = 1e-6        # a stored value may move this much, of the same sizes, to meet a constraint

quantity(c, j) = c.parts[c.stores[j]].kind === :C ? 1 : 2
function small(c, d, limit, sizes)
    all(j -> abs(d[j]) <= limit * ofstate(c, sizes, j)[quantity(c, j)], eachindex(d))
end

# row i of Z times [x; u; 1], and the size of its terms
function rowvalue(Z, i, x, u)
    n = length(x)
    v = Z[i, end]
    @inbounds for j in 1:n
        v += Z[i, j] * x[j]
    end
    @inbounds for j in eachindex(u)
        v += Z[i, n + j] * u[j]
    end
    return v
end
function rowsize(Z, i, x, u)
    n = length(x)
    v = abs(Z[i, end])
    @inbounds for j in 1:n
        v += abs(Z[i, j] * x[j])
    end
    @inbounds for j in eachindex(u)
        v += abs(Z[i, n + j] * u[j])
    end
    return v
end

# The inputs with the answers of the laws behind them, and what is needed to find those.
struct Feed
    u::Vector{Float64}
    desk::Desk{Float64}
    lost::Base.RefValue{Bool}            # was there no answer?
end
function Feed(c::Network, u)
    all_ = zeros(c.inputs + length(c.laws))
    copyto!(all_, 1, u, 1, c.inputs)
    return Feed(all_, Desk{Float64}(c), Ref(false))
end
"Find the answers of the laws for the states x, where `joint` ties them together."
function feed!(f::Feed, c, joint, x)
    (isempty(c.laws) || answers!(f.u, c, joint, x, f.desk)) && return true
    f.lost[] = true
    f.u[(c.inputs + 1):end] .= 0             # no numbers would spoil whatever is calculated with them
    return false
end

# The position in which every diode is right an instant later, the `i`th of INSTANTS. With one
# step of the implicit Euler method every part acts as a resistance, so this is a linear
# complementarity problem, which has one solution for passive parts. Diodes are exchanged until
# it is found. `may` tells which valves open or close by themselves. If it is `strict`, a voltage
# that would drive a current without limit counts however small it is.
function search(c, x, f, rate, closed, may, i, sizes; strict = false)
    if rate !== nothing
        f = Feed(copy(f.u), f.desk, f.lost)
        f.u[1:(c.inputs)] .+= INSTANTS[i] .* rate
    end
    u = f.u
    for iter in 1:(500 + 20length(c.valves))
        q, wrong = outlook(c, closed, i), Int[]
        feed!(f, c, q.joint, x) || return nothing
        for j in eachindex(c.valves)
            may[j] || continue
            s, own = closed[j] ? 2 : 1, ofvalve(c, sizes, j)
            v = rowvalue(q.infinite, j, x, u)
            # An infinite value stands for a jump. One too small to matter is left to the
            # constraints, or the diode would bring back the same event for ever.
            bad = if abs(v) >
                     (strict ? 1e-15 * rowsize(q.infinite, j, x, u) : 2WRONG * own[3 - s])
                v < 0
            else
                rowvalue(q.soon, j, x, u) <
                -WRONG / 100 * own[s] -
                1e-15 * rowsize(q.noise, 2c.valvepiece[j] - 2 + s, x, u)
            end
            bad && push!(wrong, j)
        end
        isempty(wrong) && return closed
        closed = copy(closed)
        # one at a time, the first one first, always ends for passive parts
        for j in (iter <= 10 ? wrong : wrong[1:1])
            closed[j] = !closed[j]
        end
    end
    return nothing
end

# Move the states along the constraints so that margin j, now v, becomes zero. The least energy
# decides how, and the move must stay within the uncertainty that WRONG means anyway: a value
# that hardly depends on the states is left alone.
function touch!(c, q, j, x, v, sizes)
    row = q.C[2c.valves[j] - (q.closed[j] ? 0 : 1), :]
    d = q.free * row
    s = dot(row, d)
    s > 0 || return
    d .*= (q.closed[j] ? -v : v) / s
    small(c, d, 10WRONG, sizes) && (x .+= d)
    return
end

"""
    commutate!(x, z, circuit, u, gates; rate)

Find the position that holds from now on, with all gates read at once, write it into the memory
`z` and put the states `x` on its constraints. To be called at the start, when an input jumps,
and when one of the [`margins!`](@ref) falls below zero. Returns whether the position changed.
The states may move in any case, by less than a millionth of the largest voltage or current so
far. A [`Refusal`](@ref) is thrown if there is no position, for example when a switch interrupts
a coil that has no other path.

A call without a reason changes nothing, so a simulator may call once for each valve that asks,
even at the same instant.

`rate` = du/dt is optional. It decides close cases, such as a diode whose voltage is just zero
while its source rises. Without it, the valve that asked for the call turns if the new position
holds at this instant. Whether it still holds an instant later may then need another event.
"""
function commutate!(x, z, c::Network, u, gates; rate = nothing)
    y, m, changed = commutate(c, x, z, u, gates; rate)
    copyto!(x, y)
    copyto!(z, m)
    return changed
end

"The same as [`commutate!`](@ref), but returns new states, new memory and whether the position changed."
function commutate(c::Network, x0, z, u, gates; rate = nothing)
    x, f = Float64[q for q in x0], Feed(c, u)
    old, u = position(c, z), f.u
    # The old position may have no answer to new inputs. Its values are a beginning, no more.
    feed!(f, c, old.joint, x)
    f.lost[] = false
    sizes, fresh = largest(c, x, z, u),
    all(iszero, view(z, (words(length(c.valves)) + 1):length(z)))
    guess, raised = copy(old.closed), false
    y = old.P * x + old.Q * [u; 1]       # what the solver drifted off the constraints ...
    drifted = !fresh && small(c, y - x, JUMP, sizes)         # ... unless an input jumped
    drifted && (x = y; feed!(f, c, old.joint, x))
    exact = copy(x)       # with the values that raised the event at zero, where they were when it happened
    for (j, k) in enumerate(c.valves)
        p = c.parts[k]
        if p.kind === :S
            guess[j] = ison(gates[p.k])
        elseif !fresh
            on = ready(c, j, gates)
            own = ofvalve(c, sizes, j)
            v, s = margin(c, old, j, x, u, on, own)
            v < -WRONG / 2 * own[s] || continue
            raised = true
            guess[j] = !guess[j]         # the search begins with the diode that raised the event
            latched(c, old, j, on) ||
                touch!(
                    c, old, j, exact, margin(c, old, j, exact, u, on, own)[1], sizes)
        end
    end
    if drifted && !raised && guess == old.closed
        x0 = Float64[q for q in x0]
        answered = feed!(f, c, old.joint, x0)
        if answered && !any(wrongly(c, old, x0, u, gates, sizes))
            z = Float64[q for q in z]                    # called without a reason, or to note the scale
            any(p -> grown(p, x0, z, u), c.pieces) && observe!(z, c, x0, u)
            return x0, z, false
        end
        answered && return keep(c, old, x, f, sizes, false)          # the drift was the reason
        f.lost[] = false
    end
    may = map(enumerate(c.valves)) do (j, k)
        p = c.parts[k]
        p.kind === :D || p.kind === :H && (ison(gates[p.k]) || old.closed[j] && guess[j])
    end
    if raised && rate === nothing
        for from in (exact, x)
            q, y = turn(c, old, from, f, guess, may, sizes)
            q === nothing || return keep(c, q, y, f, sizes, true)
        end
    end
    q, y = place(
        c, old, exact, f, gates, rate, guess, may, eachindex(INSTANTS), sizes, fresh)
    if raised && q isa Refusal
        # Moving one diode to zero may have pushed another one beyond it. So begin with the values
        # as they are, and if need be move none on the way either.
        for (from, still) in ((x, false), (x, true), (exact, true))
            p, w = place(
                c, old, from, f, gates, rate, guess, may, eachindex(INSTANTS), sizes,
                fresh; still)
            p isa Position && ((q, y) = (p, w); break)
        end
    end
    if raised && q isa Position && q.closed == old.closed
        # Nothing would change, although a diode has left its range. So ask again with the values
        # as they are, a little beyond zero, and as near to the present as possible. If the
        # answer stays, the circuit comes back by itself.
        p, w = place(c, old, x, f, gates, rate, guess, may, reverse(eachindex(INSTANTS)),
            sizes, fresh)
        p isa Position && p.closed != q.closed && ((q, y) = (p, w))
    end
    q isa Refusal && throw(q)
    return keep(c, q, y, f, sizes, fresh || q.closed != old.closed)
end
# The valves that are wrong for the states as they are.
function wrongly(c, q, x, u, gates, sizes)
    return Iterators.map(eachindex(c.valves)) do j
        c.parts[c.valves[j]].kind === :S && return false
        own = ofvalve(c, sizes, j)
        v, s = margin(c, q, j, x, u, ready(c, j, gates), own)
        return v < -WRONG / 2 * own[s]
    end
end
function keep(c, q, y, f, sizes, changed)
    feed!(f, c, q.joint, y) || throw(unanswered(c, f))
    z = initialmemory(c)
    closed = packed(q.closed)
    z[eachindex(closed)] = closed
    for (p, own) in zip(c.pieces, sizes)
        p.slot > 0 && (z[p.slot:(p.slot + 1)] .= own)
    end
    return y, observe!(z, c, y, f.u), changed
end

# Which valves are wrong at this instant in position q, after moving to zero the states y of
# those that are wrong by less than anyone can tell?
function wrongnow!(c, q, y, f, on, sizes)
    wrong, u = fill(false, length(c.valves)), f.u
    for pass in 1:20                     # moving one to zero may move another a little
        feed!(f, c, q.joint, y) || return fill(true, length(c.valves))
        for (j, k) in enumerate(c.valves)
            c.parts[k].kind === :S && continue
            own = ofvalve(c, sizes, j)
            v, s = margin(c, q, j, y, u, on[j], own)
            wrong[j] = v < -WRONG / 2 * own[s]
            wrong[j] && !latched(c, q, j, on[j]) && touch!(c, q, j, y, v, sizes)
        end
        any(wrong) || break
    end
    return wrong
end

# Another position than the old one that holds at this instant, beginning with `closed`. Nothing
# is asked about the next instant. A thyristor that conducted before may go off and on again on the
# way there, even without a gate pulse, because no time passes.
function turn(c, old, x, f, closed, may, sizes)
    u = f.u
    for _ in 1:(10 + length(closed))
        closed == old.closed && break
        q = position(c, closed)
        isempty(q.conflict) && isempty(q.moving) || break
        y = q.P * x + q.Q * [u; 1]
        small(c, y - x, 20WRONG, sizes) || break
        wrong = wrongnow!(c, q, y, f, may, sizes)
        any(wrong) || return q, y
        closed = closed .⊻ wrong
    end
    return nothing, x
end

# The position for the states x, and x on its constraints; or a refusal. With `still`, the search
# goes on from the states as they are, without those that `wrongnow!` has moved to zero.
function place(c, old, x, f, gates, rate, guess, may, instants, sizes, fresh; still = false)
    u = f.u
    on = [ready(c, j, gates) for j in eachindex(guess)]
    refusal, second = nothing, nothing
    for i in instants
        from, start = x, guess
        for again in 1:3
            closed = search(c, from, f, rate, start, may, i, sizes)
            if closed === nothing
                refusal = something(refusal, f.lost[] ? unanswered(c, f) :
                                             undecided(c, guess))
                break
            end
            q = position(c, closed)
            if !isempty(q.conflict)
                # Two sources whose voltages have just become equal, each behind a diode: which one
                # goes on is decided by a difference that counts as nothing elsewhere.
                q, closed = untie(c, q, from, f, rate, start, may, i, sizes)
            end
            isempty(q.conflict) || (refusal = conflict(c, q); break)
            isempty(q.moving) || (refusal = moving(c, q); break)
            y = q.P * from + q.Q * [u; 1]
            small(c, y - x, JUMP, sizes) ||
                (refusal = jump(c, old, q, x, y, sizes, fresh); break)
            asis = copy(y)
            wrong = wrongnow!(c, q, y, f, on, sizes)
            if f.lost[]
                refusal = something(refusal, unanswered(c, f))
                f.lost[] = false
                break
            end
            if !any(wrong)
                small(c, y - x, 20WRONG, sizes) && return q, y
                # It moves the states noticeably: perhaps the look ahead skipped something fast.
                second === nothing && (second = (q, y))
                break
            end
            refusal = something(refusal, undecided(c, wrong))
            if still
                feed!(f, c, q.joint, asis)
                y, wrong = asis, collect(wrongly(c, q, asis, u, gates, sizes))
            end
            # a thyristor whose current has ended stays open
            may = [may[j] && !(wrong[j] && latched(c, q, j, on[j])) for j in eachindex(may)]
            from, start = y, closed .⊻ wrong     # what the constraints moved, however little, may have decided it
        end
    end
    return second === nothing ? (refusal, x) : second
end

# A position without the loop of sources that q has: first by the smallest difference between them,
# and if there is none by opening one diode of the loop. Any will do then, for they are equal.
function untie(c, q, x, f, rate, start, may, i, sizes)
    closed = search(c, x, f, rate, start, may, i, sizes; strict = true)
    other = closed === nothing ? q : position(c, closed)
    isempty(other.conflict) && return other, closed
    closed = copy(q.closed)
    for _ in eachindex(closed)
        j = findfirst(j -> may[j] && closed[j] && c.valves[j] in other.conflict, eachindex(closed))
        j === nothing && return q, q.closed
        closed[j] = false
        other = position(c, closed)
        isempty(other.conflict) && return other, closed
    end
    return q, q.closed
end

# ---------------------------------------------------------------- refusals

function unanswered(c, f)
    f.lost[] = false
    for rule in c.rules, k in eachindex(rule.f)

        part, i = c.laws[rule.number[k]], first(rule.asks[k])
        rule.wave || continue
        _, slope = rule.f[k](f.desk.start[i], Heard(f.u, rule.signals[k]))
        slope < 0 || continue
        q, unit = rule.current[k] ? ("voltage", "A") : ("current", "V")
        return Refusal(:law,
            "The $q of $(c.parts[part].name) falls at $(round(f.desk.start[i]; sigdigits = 4)) $unit, where it has to rise. More than one answer would be possible then.",
            "Give the part a state that decides, such as the temperature of a lamp or the conductance of an arc.",
            [part])
    end
    # the law that is farthest from its answer
    miss(k) = maximum(
        i -> abs(f.desk.e[i]) /
             (abs(f.desk.y[i]) + abs(f.desk.c[i]) + floatmin()), k)
    all_ = [(rule.number[k], rule.asks[k]) for rule in c.rules for k in eachindex(rule.f)]
    worst = argmax(q -> (m = miss(q[2]); isnan(m) ? Inf : m), all_)
    part = c.laws[worst[1]]
    name = c.parts[part].name
    c.parts[part].kind === :N || return Refusal(:law,
        "No voltages and currents were found that fulfil the law of $name together with the rest of the circuit.",
        "A source that is a function can act back on itself so that there is no answer. Reduce its gain, or put a capacitor into the loop.",
        [part])
    # Does it conduct so well that a voltage finds no limit, or so badly that a current does not?
    # The waves tell: a part that blocks sends back what arrives, one that conducts its opposite.
    blocks = f.desk.m[worst[1]] * f.desk.y[first(worst[2])] > 0
    return Refusal(:law,
        blocks ?
        "$name does not let the current pass that a coil or a current source drives through it, so its voltage would have no limit." :
        "$name conducts so well that the voltage across it would drive a current without limit.",
        blocks ? "Give the current another path, for example a resistor beside $name." :
        "Put a small resistor in series with $name.", [part])
end
function undecided(c, js)
    ks = [c.valves[j] for j in eachindex(js) if js[j]]
    return Refusal(:undecided,
        "No position of the valves was found in which every diode is right" *
        (isempty(ks) ? "." : ", among them $(listed(c.parts, ks))."),
        "Give a diode or a switch there a small resistance.", ks)
end
function moving(c, q; always = false)
    ks = q.moving
    names, sources = listed(c.parts, ks),
    [k for k in ks if c.parts[k].kind in (:V, :I, :FV, :FI)]
    stored = any(k -> c.parts[k].kind === :C, ks) ? "voltage" : "current"
    how = stored == "voltage" ? "in series with it, for example a small resistor" :
          "beside it, for example a large resistor"
    return Refusal(:moving,
        "$(always ? "" : "In this position ")$(listed(c.parts, sources)) $(length(sources) == 1 ? "fixes" : "fix") the $stored of " *
        "$(listed(c.parts, setdiff(ks, sources))), which may change in time.",
        "Put something $how. If the source changes only in steps, declare it as steady.", ks)
end
function conflict(c, q; always = false)
    ks = q.conflict
    loop = [k for k in ks if !(c.parts[k].kind in (:I, :VI, :II, :FI))]
    sources = [k for k in loop if c.parts[k].kind in (:V, :VV, :IV, :FV)]
    if !isempty(sources) || any(k -> oneway(c.parts[k]), loop)
        length(loop) == 1 && return Refusal(:conflict,
            "Both ends of $(listed(c.parts, loop)) are joined, so its voltage would drive a current without limit.",
            "Remove the wire between them, or put a resistor in series.", ks)
        always && length(sources) > 1 &&
            return Refusal(:conflict,
                "$(listed(c.parts, sources)) set the same voltage" *
                (length(loop) > length(sources) ?
                 ", through $(listed(c.parts, setdiff(loop, sources)))" : "") *
                ", and nothing decides between them.",
                "Keep one of them, or put a small resistor in series with each.", ks)
        return Refusal(:conflict,
            "$(listed(c.parts, loop)) form a loop without any resistance, and their voltages do not add up to zero.",
            always ? "Add a small resistance." :
            "Open a switch, or add a small resistance.", ks)
    end
    return Refusal(:conflict, "The current of $(listed(c.parts, ks)) has no path.",
        "Give it one, for example a resistor in parallel.", ks)
end
function jump(c, old, q, x, y, sizes, fresh)
    js = [j
          for j in eachindex(x)
          if abs(y[j] - x[j]) > JUMP * ofstate(c, sizes, j)[quantity(c, j)]]
    ks = c.stores[js]
    valves = [k for (i, k) in enumerate(c.valves) if !fresh && q.closed[i] != old.closed[i]]
    volts = c.parts[ks[1]].kind === :C
    show(v, s) = string(round(v; sigdigits = 4), " ", s)
    unit = volts ? "V" : "A"
    text = "The $(volts ? "voltage" : "current") of $(c.parts[ks[1]].name) would have to jump from $(show(x[js[1]], unit)) to $(show(y[js[1]], unit))"
    isempty(valves) ||
        (text *= " when $(listed(c.parts, valves)) $(length(valves) == 1 ? "changes" : "change")")
    lost = (dot(x, c.E, x) - dot(y, c.E, y)) / 2
    lost > 0 && (text *= ". $(show(lost, "J")) would have nowhere to go")
    return Refusal(:jump, text * ".",
        volts ? "Add a small resistance in series." :
        "Give the current another path, for example a diode or a resistor.", [ks; valves])
end
