# Shafts and three-phase networks.
#
# A wire between shaft terminals is a rigid coupling: the parts turn together. The compiler adds up their
# inertias, through gears if there are any, and gives each group one speed. Every part returns the torque it
# puts on the shaft.
#
# A wire between three-phase terminals is a node. Balanced quantities are space vectors in coordinates that
# rotate with the source, so that they are constant in steady state: v = vd + j·vq with the peak phase voltage
# as its length. Every part returns the current it takes. What sets the voltage of a node is, in this order:
#   a source        the voltage is given;
#   a capacitor     the voltage is a state, C·dv/dt = −Σi − jωC·v;
#   a resistance    v = −Σi / ΣG.
# A node with none of these has no voltage that follows from the equations, and is refused.
#
# Compiler-made ports of a terminal P: P_w (speed) and P_t (torque); P_v (voltage), P_f (speed of the
# coordinates), P_i (current) and, for a capacitor, P_d (dv/dt + jω·v).

function shaftport(name = :shaft; label = "shaft")
    port(name; label, kind = :shaft, doc = "Shaft. Parts joined here turn together.")
end
function acport(name = :ac; label = "~")
    port(name; label, kind = :ac, doc = "Three-phase terminal, balanced")
end
shaftin(name = :shaft) = [port(Symbol(name, :_w); hidden = true, unit = "rad/s")]
shaftout(name = :shaft) = [port(Symbol(name, :_t); hidden = true, unit = "N·m")]
function acin(name = :ac)
    [port(Symbol(name, :_v); hidden = true, width = 2, unit = "V"),
        port(Symbol(name, :_f); hidden = true, unit = "rad/s")]
end
acout(name = :ac) = [port(Symbol(name, :_i); hidden = true, width = 2, unit = "A")]
sourcein(name = :ac) = [port(Symbol(name, :_i); hidden = true, width = 2, unit = "A")]
function sourceout(name = :ac)
    [port(Symbol(name, :_v); hidden = true, width = 2, unit = "V"),
        port(Symbol(name, :_f); hidden = true, unit = "rad/s")]
end

function physicalerror!(flat, code, message, insts; hint = "")
    push!(flat.diags,
        Diagnostic(:error, code, message; block = insts[1].path,
            related = [i.path for i in insts[2:end]], hint))
end
function pinkind(flat, r)
    i = flat.byid[r[1]]
    return only(q.kind for q in (i.ins..., i.outs...) if q.name === r[2])
end
function netsof(flat, netlist, kind)
    [net for net in netlist if any(r -> pinkind(flat, r) === kind, net)]
end
hastrait(i, k) = haskey(i.def.traits, k)
trait(i, k) = i.def.traits[k](i.prm)

# ---------------------------------------------------------------- shafts

# If such a shaft is wired to one of the electrical library, both are the same shaft. The older parts then become one
# body in the circuit of the library (JOINED), which finds their common speed. SHAFT is left with adding up torques.

function buildshafts!(flat::Flat, netlist)
    nets = netsof(flat, netlist, :shaft)
    isempty(nets) && return
    netof = Dict{PortRef, Int}(r => k for (k, net) in enumerate(nets) for r in net)
    outside = [any(r -> pinkind(flat, r) in CIRCUIT_KINDS, net) for net in nets]
    gears = [i for i in flat.insts if hastrait(i, :gear)]
    ends = Dict(g.path =>
                    (netof[(g.path, :a)], netof[(g.path, :b)], Float64(trait(g, :gear)))
    for g in gears)
    factor = zeros(length(nets))                       # speed of a net per speed of its group
    for first_ in eachindex(nets)
        factor[first_] == 0 || continue
        factor[first_] = 1.0
        group, queue, locked = [first_], [first_], Inst[]
        while !isempty(queue)
            n = popfirst!(queue)
            for g in gears
                a, b, ratio = ends[g.path]
                n in (a, b) || continue
                other, f = n == a ? (b, factor[n] / ratio) : (a, factor[n] * ratio)
                if factor[other] == 0
                    factor[other] = f
                    push!(group, other)
                    push!(queue, other)
                elseif !isapprox(factor[other], f; rtol = 1e-9)
                    g in locked || push!(locked, g)
                end
            end
        end
        isempty(locked) || (
            physicalerror!(flat,
                "locked-gears",
                "$(join([g.name for g in locked], ", ")): these gears form a ring with ratios that contradict each other, so nothing can turn.",
                locked;
                hint = "Remove one gear, or make the ratios around the ring multiply to 1.");
            continue)
        members = [(; inst = flat.byid[r[1]], port = r[2], net = n) for n in sort!(group)
                   for r in nets[n] if pinkind(flat, r) === :shaft]
        joints = filter(n -> outside[n], sort(group))
        if !isempty(joints)            # speeds are counted from the first joint
            factor[group] ./= factor[joints[1]]
        end
        inertia = sum(
            (trait(q.inst, :inertia) * factor[q.net]^2
            for q in members
            if hastrait(q.inst, :inertia) && !(hastrait(q.inst, :gear) && q.port === :b));
            init = 0.0)
        if !(inertia > 0) && isempty(joints)
            physicalerror!(flat,
                "no-inertia",
                "The shaft of $(join(unique(q.inst.name for q in members), ", ")) has no inertia, so its speed is not determined.",
                unique(q.inst for q in members);
                hint = "Connect an Inertia, a machine or a vehicle to it.")
            continue
        end
        starts = [(q, trait(q.inst, :speed0) / factor[q.net])
                  for q in members
                  if hastrait(q.inst, :speed0) && trait(q.inst, :speed0) != 0]
        w0 = isempty(starts) ? 0.0 : starts[1][2]
        k = findfirst(q -> !isapprox(q[2], w0; rtol = 1e-3), starts)
        if k !== nothing
            a, b = starts[1][1], starts[k][1]
            physicalerror!(flat,
                "speed-conflict",
                "$(a.inst.name) and $(b.inst.name) turn together but start at speeds that do not fit: $(round(w0 * factor[a.net]; sigdigits=5)) rad/s at $(a.inst.name) means $(round(w0 * factor[b.net]; sigdigits=5)) rad/s at $(b.inst.name).",
                [b.inst, a.inst];
                hint = "Give the initial speed at one of them and leave the others at 0.")
            continue
        end
        used = sort!(unique(q.net for q in members))
        name = "shaft#" * members[1].inst.path
        haskey(flat.byid, name) && (name *= "@" * String(members[1].port))      # both ends of one spring
        inst = Inst(
            name, "Shaft (" * members[1].inst.name * ")", SHAFT,
            Dict{Symbol, Any}(
                :J => inertia, :w0 => w0, :torque => [factor[q.net] for q in members],
                :speed => [factor[n] for n in used], :joined => !isempty(joints)))
        push!(flat.insts, inst)
        flat.byid[inst.path] = inst
        flat.names[inst.path] = inst.name
        for (j, q) in enumerate(members)
            flat.driver[(inst.path, Symbol("t#", j))] = (q.inst.path, Symbol(q.port, :_t))
            flat.driver[(q.inst.path, Symbol(q.port, :_w))] = (
                inst.path, Symbol("w#", findfirst(==(q.net), used)))
            q.inst.prm[Symbol(q.port, :_w0)] = w0 * factor[q.net]
        end
        isempty(joints) || joinshaft!(
            flat, inst, members, factor, [nets[n] for n in joints], factor[joints])
    end
    sort!(flat.insts; by = i -> i.path)
end

"Put the parts of `shaft` as one body into the circuit of the library that they are wired to."
function joinshaft!(flat, shaft, members, factor, nets, speeds)
    body = Inst("body#" * shaft.path, shaft.name, JOINED,
        Dict{Symbol, Any}(:J => shaft.prm[:J], :w0 => shaft.prm[:w0], :speeds => speeds,
            :starts => [(q.inst.prm, Symbol(q.port, :_w0), factor[q.net]) for q in members]))
    push!(flat.insts, body)
    flat.byid[body.path] = body
    flat.names[body.path] = body.name
    for (k, net) in enumerate(nets)
        push!(net, (body.path, Symbol("s", k)))
    end
    flat.driver[(body.path, :torque)] = (shaft.path, :torque)
    flat.driver[(shaft.path, :speed)] = (body.path, :speed)
end

const SHAFT = BlockDef(type = "core.shaft", title = "Shaft", category = "Internal",
    ports = prm -> (
        [[port(Symbol("t#", j); hidden = true, unit = "N·m")
          for j in eachindex(prm[:torque])];
         prm[:joined] ? [port(:speed; hidden = true, unit = "rad/s")] : Port[]],
        [[port(Symbol("w#", j); hidden = true, unit = "rad/s")
          for j in eachindex(prm[:speed])];
         prm[:joined] ? [port(:torque; hidden = true, unit = "N·m")] : Port[]]),
    runtime = prm -> [:J => [prm[:J]], :torque => prm[:torque], :speed => prm[:speed]],
    nx = b -> b.prm[:joined] ? 0 : 1, x0 = b -> b.prm[:joined] ? Float64[] : [b.prm[:w0]],
    xnom = b -> b.prm[:joined] ? Float64[] : [max(100.0, abs(b.prm[:w0]))],
    out = (b, q) -> Any[q === :torque ? shafttorque(b) :
                        :($(p(b, :speed, parse(Int, String(q)[3:end]))) *
                          $(shaftspeed(b)))],
    deriv = b -> b.prm[:joined] ? Any[] : Any[:($(shafttorque(b)) / $(p(b, :J)))],
    stores = b -> b.prm[:joined] ? Pair{String, Any}[] :
                  Pair{String, Any}["kinetic" => :(0.5 * $(p(b, :J)) * $(x(b)) * $(x(b)))],
    equations = b -> ["ΣJ·dω/dt = Σ torque"])
shaftspeed(b) = b.prm[:joined] ? u(b, :speed) : x(b)
function shafttorque(b)
    addall(Any[:($(p(b, :torque, j)) * $(u(b, Symbol("t#", j))))
               for j in eachindex(b.prm[:torque])])
end

# ---------------------------------------------------------------- three-phase networks

function buildthreephase!(flat::Flat, netlist)
    nets = netsof(flat, netlist, :ac)
    isempty(nets) && return
    netof = Dict{PortRef, Int}(r => k for (k, net) in enumerate(nets) for r in net)
    branches = [i for i in flat.insts if hastrait(i, :branch)]
    part(r) = flat.byid[r[1]]
    seen = falses(length(nets))
    for first_ in eachindex(nets)
        seen[first_] && continue
        seen[first_] = true
        island, queue = [first_], [first_]
        while !isempty(queue)
            n = popfirst!(queue)
            for g in branches
                a, b = netof[(g.path, :a)], netof[(g.path, :b)]
                for m in (n == a ? (b,) : n == b ? (a,) : ())
                    seen[m] || (seen[m] = true; push!(island, m); push!(queue, m))
                end
            end
        end
        members = unique(part(r) for n in island for r in nets[n])
        sources = sort!([i for i in members if hastrait(i, :source)]; by = i -> i.path)
        if isempty(sources)
            physicalerror!(flat,
                "no-source",
                "The three-phase network of $(join([i.name for i in members], ", ")) has no voltage source.",
                members;
                hint = "Connect a Three-Phase Grid or an Inverter to it.")
            continue
        end
        own = filter(i -> trait(i, :source) === nothing, sources)
        if length(sources) > 1 && !isempty(own)
            physicalerror!(flat,
                "two-frames",
                "$(own[1].name) works in the coordinates of its own controller and cannot share a network with $(join([i.name for i in sources if i !== own[1]], ", ")).",
                [own[1]; filter(!=(own[1]), sources)];
                hint = "Give the inverter its own machine or load. For a converter that feeds a grid, use a Grid Converter.")
            continue
        end
        f = trait(sources[1], :source)
        other = findfirst(i -> trait(i, :source) != f, sources)
        if other !== nothing
            physicalerror!(flat,
                "two-frequencies",
                "$(sources[1].name) and $(sources[other].name) are joined but have different frequencies.",
                [sources[other], sources[1]];
                hint = "Set both to the same frequency.")
            continue
        end
        frame = (sources[1].path, Symbol(sourceterminal(sources[1]), :_f))
        # Where the voltage starts: that of the nearest source, through the transformers in between.
        start = Dict{Int, ComplexF64}()
        queue = Int[]
        for i in sources
            n = netof[(i.path, sourceterminal(i))]
            haskey(start, n) ||
                (start[n] = hastrait(i, :voltage0) ? trait(i, :voltage0) : 0.0im;
                    push!(queue, n))
        end
        while !isempty(queue)
            n = popfirst!(queue)
            for g in branches
                a, b, ratio = netof[(g.path, :a)], netof[(g.path, :b)], trait(g, :branch)
                n == a && !haskey(start, b) &&
                    (start[b] = start[a] / ratio; push!(queue, b))
                n == b && !haskey(start, a) &&
                    (start[a] = start[b] * ratio; push!(queue, a))
            end
        end
        for n in sort!(island)
            threephasenode!(flat, nets[n], frame, start[n], f)
        end
    end
    sort!(flat.insts; by = i -> i.path)
end
sourceterminal(i) = first(q.name for q in (i.ins..., i.outs...) if q.kind === :ac)

function threephasenode!(flat, net, frame, v0, f)
    parts = [(; inst = flat.byid[r[1]], port = r[2]) for r in net]
    sources = filter(q -> hastrait(q.inst, :source), parts)
    if length(sources) > 1
        return physicalerror!(flat,
            "two-sources",
            "$(sources[1].inst.name) and $(sources[2].inst.name) both set the voltage of one node.",
            [q.inst for q in sources];
            hint = "Put a Three-Phase Line or a Transformer between them.")
    end
    draws = filter(q -> !hastrait(q.inst, :source), parts)
    conductance(q) = hastrait(q.inst, :conductance) ?
                     something(trait(q.inst, :conductance), 0.0) : 0.0
    caps, res = filter(q -> hastrait(q.inst, :capacitance), draws),
    filter(q -> conductance(q) > 0, draws)
    mode = !isempty(sources) ? :source :
           !isempty(caps) ? :capacitor : !isempty(res) ? :resistance : :none
    if mode === :none
        return physicalerror!(flat,
            "floating-node",
            "Nothing sets the voltage where $(join(unique(q.inst.name for q in parts), ", ")) meet: each of them has a current that cannot change at once.",
            unique(q.inst for q in parts);
            hint = "Connect a Capacitor Bank or a resistive Three-Phase Load there, or join it to the source without a line in between.")
    elseif mode === :source && !isempty(caps) && f === nothing
        return physicalerror!(flat,
            "capacitor-on-inverter",
            "$(caps[1].inst.name) is connected directly to $(sources[1].inst.name), whose voltage changes at once.",
            [caps[1].inst, sources[1].inst];
            hint = "Put a Three-Phase Line between them; a real inverter needs an inductor there as well.")
    end
    counted = mode === :source ? draws :
              mode === :capacitor ? filter(q -> !(q in caps), draws) :
              filter(q -> !(q in res), draws)
    inst = Inst("node#" * parts[1].inst.path * "#" * String(parts[1].port),
        "Node at " * parts[1].inst.name, ACNODE,
        Dict{Symbol, Any}(:mode => mode, :n => length(counted),
            :C => sum((trait(q.inst, :capacitance) for q in caps); init = 0.0),
            :G => sum(conductance, res; init = 0.0), :v0 => v0))
    push!(flat.insts, inst)
    flat.byid[inst.path] = inst
    flat.names[inst.path] = inst.name
    flat.driver[(inst.path, :f)] = frame
    for (j, q) in enumerate(counted)
        flat.driver[(inst.path, Symbol("i#", j))] = (q.inst.path, Symbol(q.port, :_i))
    end
    volt = isempty(sources) ? (inst.path, :v) :
           (sources[1].inst.path, Symbol(sources[1].port, :_v))
    isempty(sources) ||
        (flat.driver[(sources[1].inst.path, Symbol(sources[1].port, :_i))] = (
            inst.path, :i))
    for q in draws
        flat.driver[(q.inst.path, Symbol(q.port, :_v))] = volt
        flat.driver[(q.inst.path, Symbol(q.port, :_f))] = frame
        q.inst.prm[Symbol(q.port, :_v0)] = v0
        q.inst.prm[Symbol(q.port, :_f0)] = something(f, 0.0)
    end
    for q in caps
        q.inst.prm[:held] = mode === :source
        mode === :source ||
            (flat.driver[(q.inst.path, Symbol(q.port, :_d))] = (inst.path, :d))
    end
    return
end

const ACNODE = BlockDef(
    type = "core.node", title = "Three-phase node", category = "Internal",
    ports = prm -> (
        [port(:f; hidden = true, unit = "rad/s");
         [port(Symbol("i#", j); hidden = true, width = 2, unit = "A") for j in 1:prm[:n]]],
        [port(:i; hidden = true, width = 2, unit = "A");
         prm[:mode] === :source ? Port[] : [port(:v; hidden = true, width = 2, unit = "V")];
         prm[:mode] === :capacitor ? [port(:d; hidden = true, width = 2)] : Port[]]),
    runtime = prm -> [:C => [prm[:C]], :G => [prm[:G]]],
    nx = b -> b.prm[:mode] === :capacitor ? 2 : 0, x0 = b -> b.prm[:mode] === :capacitor ?
                                                             [
        real(b.prm[:v0]), imag(b.prm[:v0])] : Float64[],
    xnom = b -> fill(max(1.0, abs(b.prm[:v0])), b.prm[:mode] === :capacitor ? 2 : 0),
    out = function (b, q)
        q === :i && return Any[addall(Any[u(b, Symbol("i#", j), k) for j in 1:b.prm[:n]])
                   for k in 1:2]
        q === :d && return Any[:(-$(y(b, :i, k)) / $(p(b, :C))) for k in 1:2]
        return b.prm[:mode] === :capacitor ? Any[x(b, 1), x(b, 2)] :
               Any[:(-$(y(b, :i, k)) / $(p(b, :G))) for k in 1:2]
    end,
    deriv = b -> b.prm[:mode] === :capacitor ?
                 Any[:($(y(b, :d, 1)) + $(u(b, :f)) * $(x(b, 2))), :($(y(b, :d, 2)) -
                                                                     $(u(b, :f)) *
                                                                     $(x(b, 1)))] : Any[],
    stores = b -> b.prm[:mode] === :capacitor ?
                  Pair{String, Any}["capacitors" => :(0.75 * $(p(b, :C)) * ($(x(b, 1)) * $(x(b, 1)) + $(x(
        b, 2)) * $(x(b, 2))))] : Pair{String, Any}[],
    equations = b -> ["C·dv/dt = −Σi − jωC·v"])
