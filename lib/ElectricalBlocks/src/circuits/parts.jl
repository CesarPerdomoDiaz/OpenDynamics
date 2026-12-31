# Parts, the circuit made of them, and what is refused before anything is calculated.

"""
What a part does that no single number says. `f(q, s)` gives a value and its slope over q, for the
signals `s`. For a part of kind `:N`, q is its voltage and the value its current, or the other way
round if `over` is `:current`. For a source of kind `:FV` or `:FI`, q is the tuple of the
quantities that it `reads`, `(part, :v)` or `(part, :i)`, and the slopes are a tuple as well.
"""
struct Law
    f::Any
    over::Symbol
    signals::Vector{Int}             # numbers of inputs
    reads::Vector{Tuple{Int, Symbol}}
end

"""
A circuit part between nodes `a` and `b`; node 0 is the reference. Voltage is counted from a to
b, and current flows from a to b through the part.
"""
struct Part
    name::String
    # :R :C :L, :V and :I sources, :S switch, :D diode, :H thyristor, :T ideal transformer,
    # :G gyrator, controlled sources :VV :VI :IV :II, first what controls, then what is set,
    # :N a part with a law, :FV and :FI voltage and current sources that are a function
    kind::Symbol
    a::Int
    b::Int
    val::Float64       # R, C or L; resistance of a closed valve, may be 0; turns ratio; gain;
    # usual resistance of a law
    vf::Float64        # forward voltage of a diode or thyristor
    k::Int             # number of the input of a source, or of the gate of a switch or thyristor
    c::Int             # second side of a transformer or gyrator, or what controls a source
    d::Int
    x0::Float64        # voltage of a capacitor or current of a coil at the start
    law::Union{Nothing, Law}
end
function Part(name, kind, a, b, val, vf, k, c, d, x0)
    Part(name, kind, a, b, val, vf, k, c, d, x0, nothing)
end
function Part(name, kind, a, b, val; vf = 0.0, k = 0, c = 0, d = 0, x0 = 0.0)
    return Part(name, kind, a, b, val, vf, k, c, d, x0)
end
resistor(name, a, b, R) = Part(name, :R, a, b, R)
"`x0` is the voltage at the start."
capacitor(name, a, b, C; x0 = 0.0) = Part(name, :C, a, b, C; x0)
"`x0` is the current at the start."
inductor(name, a, b, L; x0 = 0.0) = Part(name, :L, a, b, L; x0)
"Voltage source: the voltage from a to b is input number `input`."
source(name, a, b; input) = Part(name, :V, a, b, 0.0; k = input)
"Current source: input number `input` flows from a to b through the source."
currentsource(name, a, b; input) = Part(name, :I, a, b, 0.0; k = input)
switch(name, a, b; gate, r = 0.0) = Part(name, :S, a, b, r; k = gate)
diode(name, a, b; r = 0.0, vf = 0.0) = Part(name, :D, a, b, r; vf)
"""
Conducts like a diode from the moment its gate is on, and goes on without the gate until its
current ends.
"""
function thyristor(name, a, b; gate, r = 0.0, vf = 0.0)
    return Part(name, :H, a, b, r; vf, k = gate)
end
"""
Ideal transformer: v_ab = ratio · v_cd, without any magnetising current. Beside a coil, or with
coupled coils, it becomes a real one.
"""
transformer(name, a, b, c, d, ratio) = Part(name, :T, a, b, ratio; c, d)

"""
Gyrator: v_ab = g · i_cd and v_cd = −g · i_ab, without losses. A capacitor behind it acts as a coil.
"""
gyrator(name, a, b, c, d, g) = Part(name, :G, a, b, g; c, d)
"v_ab = gain · v_cd. Nothing flows from c to d."
voltage_to_voltage(name, a, b, c, d, gain) = Part(name, :VV, a, b, gain; c, d)
"The current from a to b through the source is gain · v_cd. Nothing flows from c to d."
voltage_to_current(name, a, b, c, d, gain) = Part(name, :VI, a, b, gain; c, d)
"v_ab = gain · current from c to d, which are joined like by a wire."
current_to_voltage(name, a, b, c, d, gain) = Part(name, :IV, a, b, gain; c, d)
"The current from a to b through the source is gain · current from c to d, joined like by a wire."
current_to_current(name, a, b, c, d, gain) = Part(name, :II, a, b, gain; c, d)

"""
A part whose current is a function of its voltage, or its voltage one of its current (`over` is
`:voltage` or `:current`). The function may never fall. It gives the value and its slope:

    law("lamp", 1, 0, (v, s) -> (v / s[1], 1 / s[1]); usual = 10.0, signals = [2])

`signals` are numbers of inputs, whose values the function gets as `s`. `usual` is a resistance of the
right size, such as a typical voltage by a typical current. It decides only how fast the answer
is found.
"""
function law(name, a, b, f = nothing; usual = 1.0, over = :voltage, signals = Int[])
    return Part(name, :N, a, b, usual, 0.0, 0, 0, 0, 0.0,
        Law(f, over, collect(Int, signals), Tuple{Int, Symbol}[]))
end
"""
A voltage source that is a function of voltages and currents of other parts, and of signals:
`f((q1, q2), s)` gives the voltage from a to b and its slopes over q1 and q2. `reads` lists one or two
of them, as `(part, :v)` or `(part, :i)`.
"""
function voltage_function(name, a, b, f = nothing; reads, signals = Int[])
    return Part(name, :FV, a, b, 0.0, 0.0, 0, 0, 0, 0.0,
        Law(f, :voltage, collect(Int, signals), collect(Tuple{Int, Symbol}, reads)))
end
"The same for the current from a to b through the source."
function current_function(name, a, b, f = nothing; reads, signals = Int[])
    return Part(name, :FI, a, b, 0.0, 0.0, 0, 0, 0, 0.0,
        Law(f, :voltage, collect(Int, signals), collect(Tuple{Int, Symbol}, reads)))
end
haslaw(p) = p.kind in (:N, :FV, :FI)
"How many quantities the law of a part reads."
asks(p) = p.kind === :N ? 1 : length(p.law.reads)

isvalve(p) = p.kind in (:S, :D, :H)
"Is it a source that follows a voltage or a current of the circuit? Only these can give more power than they take."
controlled(p) = p.kind in (:VV, :VI, :IV, :II)
"Does the part have a second side, between the nodes c and d?"
twosided(p) = p.kind in (:T, :G) || controlled(p)
oneway(p) = p.kind in (:D, :H)

"""
Why a circuit cannot be solved. `code` is `:value`, `:floating`, `:conflict`, `:moving`, `:jump`,
`:circle`, `:law` or `:undecided`; `parts` are the numbers of the parts concerned, and `hint` proposes a change.
"""
struct Refusal <: Exception
    code::Symbol
    reason::String
    hint::String
    parts::Vector{Int}
end
function Base.showerror(io::IO, e::Refusal)
    print(io, e.reason, isempty(e.hint) ? "" : " " * e.hint)
end

"Names of parts for a message."
function listed(parts::Vector{Part}, ks)
    n = [parts[k].name for k in ks]
    length(n) < 2 && return join(n)
    length(n) > 8 && return join(n[1:7], ", ") * " and $(length(n) - 7) others"
    return join(n[1:(end - 1)], ", ") * " and " * n[end]
end

"Smallest number of the group that each node belongs to when the `edges` join nodes 0 to n."
function groups(n, edges)
    of = collect(0:n)
    function find(q)
        while of[q + 1] != q
            q = of[q + 1]
        end
        return q
    end
    for (a, b) in edges
        i, j = find(a), find(b)
        of[max(i, j) + 1] = min(i, j)
    end
    return find.(0:n)
end

function checkvalues(parts)
    refuse(k, text) = throw(Refusal(:value, text, "", [k]))
    isempty(parts) &&
        throw(Refusal(:value, "A circuit needs at least one part.", "", Int[]))
    for (k, p) in enumerate(parts)
        findfirst(q -> q.name == p.name, parts) == k ||
            refuse(k, "Two parts are called $(p.name).")
        min(p.a, p.b, p.c, p.d) >= 0 ||
            refuse(k, "$(p.name) has a node with a negative number.")
        ok = p.kind in (:R, :C, :L, :N) ? 0 < p.val < Inf :
             twosided(p) ? isfinite(p.val) && p.val != 0 : 0 <= p.val < Inf
        ok || refuse(k, "$(p.name) has the value $(p.val), which such a part cannot have.")
        0 <= p.vf < Inf || refuse(k, "$(p.name) has a forward voltage below zero.")
        isfinite(p.x0) || refuse(k, "$(p.name) has no finite value at the start.")
        if haslaw(p)
            q = p.law
            q !== nothing && q.f !== nothing && q.over in (:voltage, :current) ||
                refuse(k, "$(p.name) has no function for its law.")
            all(>=(1), q.signals) ||
                refuse(k, "$(p.name) has no number for one of its signals.")
            p.kind === :N ||
                1 <= length(q.reads) <= 2 &&
                all(r -> r[1] in eachindex(parts) && r[2] in (:v, :i), q.reads) ||
                refuse(k, "$(p.name) has to read one or two quantities of other parts.")
        end
        p.kind in (:V, :I, :S, :H) && p.k < 1 &&
            refuse(k, "$(p.name) has no number for its input or gate.")
    end
end

# A piece that nothing joins to the reference has no potential. A current source, a voltage that is
# only read, and the two sides of a transformer join nothing.
function checkreference(parts, n)
    edges = [(p.a, p.b) for p in parts if !(p.kind in (:I, :VI, :II, :FI))]
    append!(edges, [(p.c, p.d) for p in parts if p.kind in (:T, :G, :IV, :II)])
    group = groups(n, edges)
    loose = [q for q in 1:n if group[q + 1] != 0]
    isempty(loose) && return
    near = [k
            for (k, p) in enumerate(parts)
            if p.a in loose || p.b in loose ||
                   twosided(p) && (p.c in loose || p.d in loose)]
    isempty(near) &&
        throw(Refusal(:floating, "Node $(loose[1]) has no parts.", "", Int[]))
    many = length(near) == 1 ? "its potential is" : "their potentials are"
    throw(Refusal(:floating,
        "Nothing joins $(listed(parts, near)) to the reference, so $many undetermined.",
        "Connect a ground there, or a resistor to the rest of the circuit.", near))
end

# E x' = (capacitor currents, coil voltages)
function storage(parts, stores, coupled)
    E = Matrix(Diagonal(Float64[parts[k].val for k in stores]))
    for ((one, two), M) in coupled
        i = findfirst(k -> parts[k].name == one, stores)
        j = findfirst(k -> parts[k].name == two, stores)
        ok = i !== nothing && j !== nothing && i != j &&
             parts[stores[i]].kind === parts[stores[j]].kind === :L
        ok || throw(Refusal(:value,
            "Only two different coils can be coupled, not $one and $two.", "", Int[]))
        E[i, j] = E[j, i] = M
    end
    (isempty(stores) || isposdef(E)) && return E
    ks = [k
          for (j, k) in enumerate(stores)
          if any(i -> i != j && E[i, j] != 0, eachindex(stores))]
    throw(Refusal(:value,
        "$(listed(parts, ks)) are coupled too closely: a mutual inductance has to stay below the root of L1·L2.",
        "Use an ideal transformer with a coil for perfect coupling.", ks))
end
