# The modes of blocks that hang together: how fast each swing is, how it dies away, and which states
# take part.

const MODES = "Eigenvalues of the linear model at the operating point. The share of state k in a mode is the product of the right and the left eigenvector at k, the participation factor of I. J. Pérez-Arriaga, G. C. Verghese and F. C. Schweppe, 1982"

trouble(text, hint = "") = throw(Refusal(:value, "Modes: $text", hint, Int[]))

"Several blocks and what they give each other."
struct Together
    names::Vector{String}
    blocks::Vector{SignalBlock}
    ins::Vector{Tuple}
    outs::Vector{Tuple}
    own::Vector{UnitRange{Int}}        # states of each block
    z::Vector{Vector{Float64}}
end
function Together(blocks, wires, inputs)
    names, list = String[first(q) for q in blocks], SignalBlock[last(q) for q in blocks]
    allunique(names) || trouble("two blocks have the same name.")
    outs = Tuple[Tuple(zeros(p.size) for p in outports(b)) for b in list]
    source = Dict{String, Any}()
    for (name, b, y) in zip(names, list, outs), (p, array) in zip(outports(b), y)

        source["$name.$(p.name)"] = array
    end
    from, given = Dict(String(last(w)) => String(first(w)) for w in wires),
    Dict(String(first(q)) => last(q) for q in inputs)
    known = Set("$name.$(p.name)" for (name, b) in zip(names, list) for p in inports(b))
    for q in [collect(keys(from)); collect(keys(given))]
        q in known || trouble("there is no input \"$q\".")
    end
    ins = map(names, list) do name, b
        sample_time(b) === nothing ||
            trouble("$name works in fixed steps, so it has no linear model in continuous time.")
        Tuple(map(inports(b)) do p
            key = "$name.$(p.name)"
            if haskey(from, key)
                haskey(source, from[key]) ||
                    trouble("there is no output \"$(from[key])\".")
                size(source[from[key]]) == p.size ||
                    trouble("$(from[key]) and $key differ in size.")
                return source[from[key]]
            end
            haskey(given, key) ||
                trouble("nothing is connected to $key.", "Give its value with `inputs`.")
            array = zeros(p.size)
            array .= given[key]
            array
        end)
    end
    counts = cumsum([0; [length(initial_continuous(b)) for b in list]])
    return Together(
        names, list, ins, outs, [(counts[k] + 1):counts[k + 1] for k in eachindex(list)],
        [copy(initial_discrete(b)) for b in list])
end
"All outputs for the states `x`. Blocks are asked until nothing changes, which needs as many rounds as values travel through."
function look!(q::Together, x, t)
    for _ in 0:length(q.blocks)
        same = true
        for (b, y, u, own, z) in zip(q.blocks, q.outs, q.ins, q.own, q.z)
            before = deepcopy(y)
            outputs!(y, b, view(x, own), z, u, t)
            same &= isequal(before, y)
        end
        same && return nothing
    end
    trouble("some blocks depend on each other at once.")
end
function rates(q::Together, x, t)
    look!(q, x, t)
    dx = zeros(length(x))
    for (b, u, own, z) in zip(q.blocks, q.ins, q.own, q.z)
        derivatives!(view(dx, own), b, view(x, own), z, u, t)
    end
    return dx
end

"""
    linear_model(blocks, wires; inputs, states, time)

How small changes of the states of several blocks go on. `blocks` are `name => block`, `wires` are
`"name.output" => "name.input"`, and `inputs` gives the value of each input that is left,
`"name.input" => value`. The blocks stand where they start, or at `states`, `name => values`.

The result has the matrix `A` of dx/dt = A x, the names of the states, and `rest`, the fastest
change of any state at this point: only at rest, near zero, do the modes say how the system goes on.
Limits that hold and switches stay as they are.
"""
function linear_model(blocks, wires; inputs = [], states = [], time = 0.0)
    q = Together(blocks, wires, inputs)
    x = reduce(vcat, (initial_continuous(b) for b in q.blocks); init = Float64[])
    given = Dict(String(first(p)) => last(p) for p in states)
    for name in keys(given)
        name in q.names || trouble("there is no block \"$name\".")
    end
    # a block may begin with what its inputs say
    for _ in 0:length(q.blocks)
        before = copy(x)
        look!(q, x, time)
        for (name, b, u, own, z) in zip(q.names, q.blocks, q.ins, q.own, q.z)
            start!(view(x, own), z, b, u, time)
            haskey(given, name) && (x[own] .= given[name])
        end
        isequal(x, before) && break
    end
    names = ["$name.$s" for (name, b) in zip(q.names, q.blocks) for s in state_names(b)]
    n = length(x)
    A = zeros(n, n)
    for k in 1:n
        step = cbrt(eps()) * max(1.0, abs(x[k]))
        ahead, back = copy(x), copy(x)
        ahead[k] += step
        back[k] -= step
        A[:, k] = (rates(q, ahead, time) - rates(q, back, time)) / (ahead[k] - back[k])
    end
    # states that nothing moves and that move nothing: the places of limits and switches
    used = [k for k in 1:n if any(!=(0), view(A, :, k)) || any(!=(0), view(A, k, :))]
    all(isfinite, A) || trouble("a rate is no number at this point.")
    return (; A = A[used, used], states = names[used],
        rest = maximum(abs, rates(q, x, time); init = 0.0))
end
"What the states of a block are called."
state_names(b::SignalBlock) = ["state_$k" for k in eachindex(initial_continuous(b))]
const TRANSIENT = ["angle", "speed", "q_transient", "d_transient"]
state_names(::ClassicalMachine) = TRANSIENT[1:2]
state_names(::TransientMachine) = TRANSIENT
function state_names(::Union{RoundRotorMachine, SaturableMachine})
    [TRANSIENT; "d_damper"; "q_damper"]
end
state_names(::SalientPoleMachine) = [TRANSIENT[1:3]; "d_damper"; "q_damper"]
function state_names(b::RoundRotorMachines)
    ["$(s)_$k" for k in 1:(b.count) for s in state_names(b.machines[1])]
end

"""
One mode of a system. `value` is its eigenvalue in 1/s, `frequency` in Hz is zero if it does not
swing, and `damping` is the part of the critical damping: 0 goes on for ever, below 0 it grows, and
from 1 on nothing swings. `shares` says which states take part, the largest first; together they are 1.
"""
struct Mode
    value::ComplexF64
    frequency::Float64
    damping::Float64
    shares::Vector{Pair{String, Float64}}
end
function Base.show(io::IO, m::Mode)
    print(io, "Mode(", round(m.frequency; sigdigits = 4), " Hz, damping ",
        round(m.damping; sigdigits = 3), ", ",
        join(("$k $(round(v; digits = 2))" for (k, v) in first(m.shares, 3)), ", "), ")")
end
"""
What is slower than this, in 1/s, counts as zero. Without a stiff bus all rotors can drift together,
and nothing pulls them back. Rounding makes of that a very slow swing or decay.
"""
const STILL = 1e-4
"""
    modes(blocks, wires; inputs, states, time)

The modes of several blocks at an operating point, the slowest swing first, as [`Mode`](@ref)s. The
arguments are those of [`linear_model`](@ref). Of two modes that belong together only one is listed.

Which machines swing against each other is seen from the shares of their speeds:

    modes(["n" => net, "a" => one, "b" => two], wires; inputs)
    swings(ans)[1]                     # Mode(1.2 Hz, damping 0.04, a.speed 0.3, a.angle 0.3, ...)
"""
function modes(blocks, wires; given...)
    m = linear_model(blocks, wires; given...)
    isempty(m.states) && return Mode[]
    values, right = eigen(m.A)
    left = inv(complex(right))
    list = Mode[]
    for (k, v) in enumerate(values)
        imag(v) < 0 && continue
        abs(v) < STILL && (v = 0.0im)
        parts_ = abs.(right[:, k] .* left[k, :])
        shares = [name => s for (name, s) in zip(m.states, parts_ ./ sum(parts_))]
        push!(list,
            Mode(v, imag(v) / 2pi, v == 0 ? 0.0 : -real(v) / abs(v), sort!(shares; by = last, rev = true)))
    end
    return sort!(list; by = q -> (q.frequency, -real(q.value)))
end
"The modes in which rotors swing: more than half of them is angle and speed of machines."
function swings(list)
    rotor(name) = occursin(r"\.(angle|speed)(_\d+)?$", name)
    return filter(
        m -> m.frequency > 0 &&
             sum(last(q) for q in m.shares if rotor(first(q)); init = 0.0) > 0.5,
        list)
end
"The shares of a mode summed for each block, the largest first."
function shares_of_blocks(m::Mode)
    found = Dict{String, Float64}()
    for (name, s) in m.shares
        block = first(split(name, '.'))
        found[block] = get(found, block, 0.0) + s
    end
    return sort!(collect(found); by = last, rev = true)
end
