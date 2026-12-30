# Parts, the circuit made of them, and what is refused before anything is calculated.

"""
A circuit part between nodes `a` and `b`; node 0 is the reference. Voltage is counted from a to
b, and current flows from a to b through the part.
"""
struct Part
    name::String
    kind::Symbol       # :R :C :L, :V and :I sources, :S switch, :D diode, :H thyristor, :T ideal transformer
    a::Int
    b::Int
    val::Float64       # R, C or L; resistance of a closed valve, may be 0; turns ratio
    vf::Float64        # forward voltage of a diode or thyristor
    k::Int             # number of the input of a source, or of the gate of a switch or thyristor
    c::Int             # second winding of a transformer
    d::Int
    x0::Float64        # voltage of a capacitor or current of a coil at the start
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
Ideal transformer: v_ab = ratio · v_cd, without any magnetizing current. Beside a coil, or with
coupled coils, it becomes a real one.
"""
transformer(name, a, b, c, d, ratio) = Part(name, :T, a, b, ratio; c, d)

isvalve(p) = p.kind in (:S, :D, :H)
oneway(p) = p.kind in (:D, :H)

"""
Why a circuit cannot be solved. `code` is `:value`, `:floating`, `:conflict`, `:moving`, `:jump`
or `:undecided`; `parts` are the numbers of the parts concerned, and `hint` proposes a change.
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
        ok = p.kind in (:R, :C, :L) ? 0 < p.val < Inf :
             p.kind === :T ? isfinite(p.val) && p.val != 0 : 0 <= p.val < Inf
        ok || refuse(k, "$(p.name) has the value $(p.val), which such a part cannot have.")
        0 <= p.vf < Inf || refuse(k, "$(p.name) has a forward voltage below zero.")
        isfinite(p.x0) || refuse(k, "$(p.name) has no finite value at the start.")
        p.kind in (:V, :I, :S, :H) && p.k < 1 &&
            refuse(k, "$(p.name) has no number for its input or gate.")
    end
end

# A piece that nothing joins to the reference has no potential. A current source and the two
# sides of a transformer join nothing.
function checkreference(parts, n)
    edges = [(p.a, p.b) for p in parts if p.kind !== :I]
    append!(edges, [(p.c, p.d) for p in parts if p.kind === :T])
    group = groups(n, edges)
    loose = [q for q in 1:n if group[q + 1] != 0]
    isempty(loose) && return
    near = [k
            for (k, p) in enumerate(parts)
            if p.a in loose || p.b in loose ||
                   p.kind === :T && (p.c in loose || p.d in loose)]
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
