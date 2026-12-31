# Resolve a hierarchical document into a flat list of instances and directed connections.
# Persistent paths ("subsystem/block") survive so that diagnostics and probes point at the diagram.

const PortRef = Tuple{String, Symbol}

struct Flat
    insts::Vector{Inst}
    byid::Dict{String, Inst}
    driver::Dict{PortRef, PortRef}          # input => output, both on real blocks
    vector::Dict{PortRef, Vector{PortRef}}  # compiler-made inputs gathering several outputs
    alias::Dict{PortRef, PortRef}           # element probes provided by a circuit instance
    ports::Dict{PortRef, PortRef}           # subsystem outputs, and inputs as seen inside => the output they carry
    diags::Vector{Diagnostic}
    names::Dict{String, String}
end

parentpath(q) = (i = findlast('/', q); i === nothing ? "" : q[1:(i - 1)])
leaf(q) = (i = findlast('/', q); i === nothing ? q : q[(i + 1):end])

function flatten(m::Model)
    diags = Diagnostic[]
    blocks = Dict{String, Tuple{Block, Union{Nothing, BlockDef}}}()
    insts, byid = Inst[], Dict{String, Inst}()
    names = Dict{String, String}()
    function walk(g, prefix, display, depth)
        depth > 32 &&
            fail("nesting", "Subsystems are nested more than 32 levels deep."; block = prefix)
        for id in sort!(collect(keys(g.blocks)))
            b = g.blocks[id]::Block
            path = joinpathid(prefix, id)
            nm = isempty(display) ? b.name : display * "/" * b.name
            names[path] = nm
            dd = blockdef(b.type)
            blocks[path] = (b, dd)
            if dd === nothing
                pkg = first(split(b.type, '.'))
                push!(diags,
                    Diagnostic(:error, "unknown-block",
                        "$nm uses block type \"$(b.type)\", which is not installed.";
                        block = path, hint = "Install and activate the package that provides \"$pkg\" blocks, or replace this block. Its data is kept in the file."))
                continue
            end
            b.version > dd.version && push!(diags,
                Diagnostic(:error, "newer-block",
                    "$nm was saved with $(b.type) version $(b.version); version $(dd.version) is installed."; block = path, hint = "Update $(dd.origin)."))
            if dd.role === :subsystem
                walk(b.graph === nothing ? Graph() : b.graph, path, nm, depth + 1)
            elseif !(dd.role in (:note,))
                prm = resolveparams(dd, b, path, m.basedir, diags)
                inst = Inst(path, nm, dd, prm)
                byid[path] = inst
                dd.role in (:inport, :outport) || push!(insts, inst)
            end
        end
    end
    walk(m.graph, "", "", 0)

    # Port lookup, including subsystem boundary ports named after the inner port block.
    function portof(path, pname::Symbol)
        haskey(blocks, path) || return nothing
        b, dd = blocks[path]
        dd === nothing && return nothing
        if dd.role === :subsystem
            inner = get(byid, path * "/" * String(pname), nothing)
            inner === nothing && return nothing
            inner.def.role === :inport && return (
                inner.prm[:kind] == "signal" ? :signal : Symbol(inner.prm[:kind]), :in)
            inner.def.role === :outport && return (
                inner.prm[:kind] == "signal" ? :signal : Symbol(inner.prm[:kind]), :out)
            return nothing
        end
        inst = byid[path]
        for q in inst.ins
            q.name === pname && return (q.kind, :in)
        end
        for q in inst.outs
            q.name === pname && return (q.kind, :out)
        end
        return nothing
    end

    raw = Dict{PortRef, PortRef}()
    wireof = Dict{PortRef, String}()
    uf = Dict{PortRef, PortRef}()
    function root(a)
        haskey(uf, a) || (uf[a] = a)
        while uf[a] != a
            uf[a] = uf[uf[a]]
            a = uf[a]
        end
        return a
    end
    joinnodes(a, b) = (
        ra = root(a); rb = root(b); ra == rb || (uf[max(ra, rb)] = min(ra, rb)))
    physical(a) = (haskey(blocks, a[1]) && blocks[a[1]][2] !== nothing &&
                   blocks[a[1]][2].role === :subsystem) ? (a[1] * "/" * String(a[2]), :t) :
                  a

    threes = PortRef[]                      # ends of wires with three phases
    function wires(g, prefix)
        for wid in sort!(collect(keys(g.wires)))
            w = g.wires[wid]
            a = (joinpathid(prefix, w.from[1]), Symbol(w.from[2]))
            b = (joinpathid(prefix, w.to[1]), Symbol(w.to[2]))
            bad = false
            for e in (a, b)
                if !haskey(blocks, e[1])
                    push!(diags,
                        Diagnostic(:error, "dangling-wire",
                            "Wire $wid refers to a block that does not exist ($(e[1])).";
                            block = prefix,
                            hint = "Delete the wire or restore the block."))
                    bad = true
                elseif blocks[e[1]][2] === nothing
                    bad = true
                elseif portof(e...) === nothing
                    push!(diags,
                        Diagnostic(:error, "unknown-port",
                            "$(names[e[1]]) has no port \"$(e[2])\".";
                            block = e[1], port = String(e[2]),
                            hint = haskey(byid, e[1]) ?
                                   porthint(String(e[2]), sideports(byid[e[1]])) :
                                   "Reconnect the wire to an existing port."))
                    bad = true
                end
            end
            bad && continue
            (ka, da), (kb, db) = portof(a...), portof(b...)
            if !joinable(ka, kb)
                push!(diags,
                    Diagnostic(:error,
                        "kind-mismatch",
                        "$(names[a[1]]).$(a[2]) is $(article(kindname(ka))) and cannot connect to $(names[b[1]]).$(b[2]), $(article(kindname(kb))).";
                        block = b[1], port = String(b[2]), related = [a[1]], hint = kindhint(ka, kb)))
            elseif ka === :signal
                if da === :in && db === :out
                    a, b = b, a
                elseif da === db
                    push!(diags,
                        Diagnostic(:error, "direction",
                            "Wire $wid joins two $(da === :in ? "inputs" : "outputs").";
                            block = b[1], port = String(b[2]), related = [a[1]]))
                    continue
                end
                if haskey(raw, b)
                    push!(diags,
                        Diagnostic(:error,
                            "two-drivers",
                            "$(names[b[1]]).$(b[2]) is driven by both $(names[raw[b][1]]) and $(names[a[1]]).";
                            block = b[1], port = String(b[2]),
                            related = [raw[b][1], a[1]],
                            hint = "Combine the signals with a Sum or a Mux, or delete one wire."))
                else
                    raw[b] = a
                end
            else
                joinnodes(physical(a), physical(b))
                ka === :phases && append!(threes, (physical(a), physical(b)))
            end
        end
        for id in sort!(collect(keys(g.blocks)))
            b = g.blocks[id]::Block
            b.graph === nothing || wires(b.graph, joinpathid(prefix, id))
        end
    end
    wires(m.graph, "")
    joinphases!(joinnodes, root, threes, byid)

    # Follow a signal back through subsystem boundaries to the block that computes it.
    function resolve(src::PortRef, hops = 0)
        hops > 200 && return nothing
        b, dd = blocks[src[1]]
        if dd.role === :subsystem
            nxt = get(raw, (src[1] * "/" * String(src[2]), :u), nothing)
            return nxt === nothing ? nothing : resolve(nxt, hops + 1)
        elseif dd.role === :inport
            nxt = get(raw, (parentpath(src[1]), Symbol(leaf(src[1]))), nothing)
            return nxt === nothing ? nothing : resolve(nxt, hops + 1)
        end
        return src
    end
    driver = Dict{PortRef, PortRef}()
    for inst in insts, q in inst.ins

        (q.kind === :signal && !q.hidden) || continue
        r = get(raw, (inst.path, q.name), nothing)
        src = r === nothing ? nothing : resolve(r)
        if src !== nothing
            driver[(inst.path, q.name)] = src
        elseif !q.optional
            push!(diags,
                Diagnostic(:error, "missing-input",
                    "$(inst.name): input \"$(q.label)\" is not connected.";
                    block = inst.path, port = String(q.name),
                    hint = "Connect a signal, or a Constant block set to 0 if that is what you mean."))
        end
    end

    # What a subsystem's outputs, and its input blocks seen from inside, carry: names for signals computed elsewhere.
    ports = Dict{PortRef, PortRef}()
    for (path, (b, dd)) in blocks
        dd !== nothing && dd.role in (:inport, :subsystem) || continue
        here = dd.role === :inport ? [(path, :y)] :
               dd.role === :subsystem && b.graph !== nothing ?
               [(path, Symbol(id))
                for id in keys(b.graph.blocks)
                if portof(path, Symbol(id)) === (:signal, :out)] : PortRef[]
        for a in here
            src = dd.role === :inport && byid[path].prm[:kind] != "signal" ? nothing :
                  resolve(a)
            src === nothing || (ports[a] = src)
        end
    end

    # Physical nets
    nets = Dict{PortRef, Vector{PortRef}}()
    for inst in insts, q in (inst.ins..., inst.outs...)

        q.kind === :signal && continue
        push!(get!(nets, root((inst.path, q.name)), PortRef[]), (inst.path, q.name))
    end
    flat = Flat(insts, byid, driver, Dict{PortRef, Vector{PortRef}}(),
        Dict{PortRef, PortRef}(), ports, diags, names)
    netlist = [sort!(nets[k]) for k in sort!(collect(keys(nets)))]
    buildpowernets!(flat, netlist)
    buildshafts!(flat, netlist)
    buildcircuits!(flat, netlist)
    buildthreephase!(flat, netlist)
    buildgrids!(flat, netlist)
    return flat
end

"The ports of a block with their sides, as `porthint` reads them."
function sideports(i::Inst)
    [(; name = String(q.name), q.label, dir)
     for (list, dir) in ((i.ins, :in), (i.outs, :out)) for q in list if !q.hidden]
end
const KINDNAMES = Dict(:signal => "signal", :power => "power-branch terminal",
    :electrical => "electrical pin", :shaft => "shaft", :ac => "balanced three-phase terminal", :grid => "bus terminal",
    :phases => "pin with three phases", :heat => "terminal for heat", :rotation => "shaft",
    :translation => "terminal that moves in a line", :magnetic => "magnetic terminal", :any => "open end")
"""
Pins of circuits join pins of their own kind, and an open end fits to every single one. The shafts of the older parts and
those of the library are the same thing.
"""
function joinable(a, b)
    turning(k) = k in (:rotation, :shaft)
    (a === b || turning(a) && turning(b)) && return true
    return :any in (a, b) &&
           all(q -> (q in CIRCUIT_KINDS && q !== :phases) || turning(q), (a, b))
end
"""
Wires with three phases join a to a, b to b and c to c. Below the pins with three phases, every block has its single ones,
and other wires may lead to them as well.
"""
function joinphases!(joinnodes, root, threes, byid)
    first_ = Dict{PortRef, PortRef}()            # one pin on a block for each group of joined ones
    for r in unique(threes)
        haskey(byid, r[1]) && byid[r[1]].def.role in (:part, :joint) || continue
        q = get!(first_, root(r), r)
        q == r && continue
        foreach((a, b) -> joinnodes((q[1], a), (r[1], b)), phasesof(q[2]), phasesof(r[2]))
    end
end
kindname(k) = get(KINDNAMES, k, String(k))
article(word) = (first(word) in "aeiou" ? "an " : "a ") * word
function kindhint(a, b)
    :phases in (a, b) && (:electrical in (a, b) || :any in (a, b)) ?
    "Select the block with three phases and show its single ones, or put a Phase Splitter between them." :
    :phases in (a, b) && :ac in (a, b) ?
    "Blocks of the electrical library and the older machine blocks describe three phases in different ways and cannot be joined." :
    :signal in (a, b) ?
    "Use a sensor or source block to move between signals and physical terminals." :
    :shaft in (a, b) || :rotation in (a, b) ?
    "A machine converts between shaft and electrical terminals." :
    :grid in (a, b) ?
    "A grid with phasors knows only sizes and angles of voltages. It joins buses, lines, transformers, loads and machines for grids, and no circuits." :
    :ac in (a, b) ?
    "An Inverter or a Grid Converter joins a DC bus and a three-phase network." :
    "An aggregate power branch is not an electrical pin; the two describe different levels of detail."
end

# ---------------------------------------------------------------- DC buses

# Every device on a bus gets the bus voltage and returns its injected power. If a supervisor (EMS) is
# attached, it also receives each device's measurements and returns one command per device.
function buildpowernets!(flat::Flat, netlist)
    for net in netlist
        members = [flat.byid[r[1]]
                   for r in net
                   if any(q -> q.name === r[2] && q.kind === :power, flat.byid[r[1]].ins)]
        isempty(members) && continue
        buses = filter(i -> i.def.role === :bus, members)
        ems = filter(i -> i.def.role === :ems, members)
        devices = filter(i -> i.def.role === :device, members)
        if isempty(buses)
            for i in members
                push!(flat.diags,
                    Diagnostic(:error, "no-bus", "$(i.name) is not connected to a DC bus.";
                        block = i.path, port = "bus",
                        hint = "Draw a wire from its power terminal to a DC Bus block."))
            end
            continue
        elseif length(buses) > 1
            push!(flat.diags,
                Diagnostic(:error, "two-buses",
                    "$(buses[1].name) and $(buses[2].name) are joined directly.";
                    block = buses[2].path, related = [buses[1].path],
                    hint = "Two buses need a converter between them; direct joining is not supported."))
            continue
        end
        if length(ems) > 1
            push!(flat.diags,
                Diagnostic(:error, "two-supervisors",
                    "$(ems[1].name) and $(ems[2].name) both supervise $(buses[1].name).";
                    block = ems[2].path, related = [ems[1].path]))
            continue
        end
        sort!(devices; by = i -> i.path)
        bus = buses[1]
        bus.prm[:devices] = [i.path for i in devices]
        flat.vector[(bus.path, :p)] = [(i.path, :p) for i in devices]
        for i in devices
            flat.driver[(i.path, :vbus)] = (bus.path, :v)
            i.prm[:supervised] = false
        end
        isempty(ems) && continue
        supervise!(flat, ems[1], bus, devices)
    end
    sort!(flat.insts; by = i -> i.path)
end

# The supervisor samples every device and holds one set-point each; a continuous regulator beside it
# adds the bus-voltage correction and sends the commands.
function supervise!(flat::Flat, e, bus, devices)
    roles = Dict{String, String}(String(k) => string(v)
    for (k, v) in asdict(e.prm[:assignments]))
    id(i) = (pre = parentpath(e.path);
        isempty(pre) ? i.path :
        startswith(i.path, pre * "/") ? i.path[(length(pre) + 2):end] : i.path)
    ids = Set(id(i) for i in devices)
    for dev in sort!(collect(keys(roles)))
        dev in ids || push!(flat.diags,
            Diagnostic(:error,
                "dangling-assignment",
                "$(e.name) assigns a role to \"$dev\", which is no longer on $(bus.name).";
                block = e.path,
                port = "assignments",
                hint = "Remove the assignment in the Energy Management inspector or reconnect the device."))
        roles[dev] in ("auto", "slow", "fast", "manual") || push!(flat.diags,
            Diagnostic(:error, "bad-assignment",
                "$(e.name): \"$(roles[dev])\" is not a storage role.";
                block = e.path, port = "assignments",
                hint = "Use auto, slow, fast or manual."))
    end
    for i in devices
        manual = get(roles, id(i), "") == "manual"
        i.prm[:supervised] = !manual
        manual || !haskey(flat.driver, (i.path, :u)) ||
            !any(q -> q.name === :u && q.optional, i.ins) ||
            push!(flat.diags,
                Diagnostic(:warning, "ignored-command",
                    "$(i.name) has a command wired in, but $(e.name) is in control of it."; block = i.path,
                    port = "u",
                    related = [e.path],
                    hint = "Set its role to manual in the Energy Management block to use the wire."))
    end
    n = length(devices)
    e.prm[:devices] = [i.path for i in devices]
    e.prm[:businfo] = bus.prm
    e.prm[:managed] = [managed((i.path, i.name, i.def, i.prm), roles, id(i))
                       for i in devices]
    if e.prm[:policy] == "predictive" && e.prm[:forecast] == "perfect"
        for i in devices
            i.def.traits[:kind] in (:load, :generator) &&
                (get(i.prm, :source, "profile") != "profile" ||
                 get(i.prm, :behaviour, "power") != "power") &&
                push!(flat.diags,
                    Diagnostic(:error, "no-forecast",
                        "$(e.name) is set to use a perfect forecast, but $(i.name) does not follow a stored profile."; block = e.path, port = "forecast", related = [i.path],
                        hint = "Choose the periodic or persistence forecast."))
        end
    end
    e.ins, e.outs = e.def.ports(e.prm)
    meas = PortRef[(bus.path, :v)]
    for i in devices, q in MEASUREMENTS

        push!(meas, (i.path, q))
    end
    flat.vector[(e.path, :meas)] = meas
    n == 0 && return
    Vref = e.prm[:Vref] > 0 ? e.prm[:Vref] : bus.prm[:Vnom]
    reg = Inst("regulator#" * e.path, e.name * " · bus regulator", REGULATOR,
        Dict{Symbol, Any}(:n => n, :Vref => Vref, :Kp => e.prm[:Kp], :Ki => e.prm[:Ki]))
    push!(flat.insts, reg)
    flat.byid[reg.path] = reg
    flat.names[reg.path] = reg.name
    flat.driver[(reg.path, :v)] = (bus.path, :v)
    for q in (:base, :share, :lo, :hi)
        flat.driver[(reg.path, q)] = (e.path, q)
    end
    for (k, i) in enumerate(devices)
        i.prm[:supervised] &&
            (flat.vector[(i.path, :cmd)] = [(reg.path, Symbol("cmd#", k))])
    end
end
const MEASUREMENTS = (:m_p, :m_dis, :m_ch, :m_e)   # power now, max injection, max absorption, stored energy

# ---------------------------------------------------------------- electrical circuits

# Linear elements connected at pins form an island. Capacitor voltages and inductor currents are the
# states; modified nodal analysis turns the island into dx/dt = A x + B u, y = C x + D u.
function buildcircuits!(flat::Flat, netlist)
    single(kind) = kind in CIRCUIT_KINDS && kind !== :phases
    enets = [net for net in netlist if any(r -> single(pinkind(flat, r)), net)]
    joints = [i for i in flat.insts if i.def.role === :joint]
    filter!(i -> i.def.role !== :joint, flat.insts)
    isempty(enets) && return
    nodeof = Dict{PortRef, Int}()
    for (k, net) in enumerate(enets), r in net

        nodeof[r] = k
    end
    elems = [i for i in flat.insts if i.def.role in (:element, :ground, :part)]
    # connected components over nodes
    comp = collect(1:length(enets))
    find(a) = (while comp[a] != a
            a = comp[a]
        end; a)
    pins(i) = [nodeof[(i.path, q.name)]
               for q in (i.ins..., i.outs...) if single(q.kind)]
    for i in elems
        ps = pins(i)
        for k in ps[2:end]
            a, b = find(ps[1]), find(k)
            a == b || (comp[max(a, b)] = min(a, b))
        end
    end
    filter!(i -> !(i.def.role in (:element, :ground, :part)), flat.insts)
    for c in sort!(unique(find.(1:length(enets))))
        members = sort!([i for i in elems if find(pins(i)[1]) == c]; by = i -> i.path)
        parts = filter(i -> i.def.role !== :ground, members)
        grounds = filter(i -> i.def.role === :ground, members)
        isempty(parts) && continue
        if any(i -> i.def.role === :part, parts)
            drawcircuit!(flat, parts, grounds, enets, nodeof)
            continue
        end
        if isempty(grounds)
            push!(flat.diags,
                Diagnostic(:error,
                    "no-reference",
                    "The circuit containing $(join([i.name for i in parts], ", ")) has no reference potential.";
                    block = parts[1].path, related = [i.path for i in parts],
                    hint = "Connect a Ground block to one node of this circuit."))
            continue
        end
        ok = true
        for i in parts
            for q in (i.ins..., i.outs...)
                if q.kind === :electrical &&
                   count(r -> !any(j -> j.path == r[1], joints), enets[nodeof[(
                    i.path, q.name)]]) == 1
                    push!(flat.diags,
                        Diagnostic(:error, "open-pin",
                            "$(i.name): pin \"$(q.label)\" is not connected.";
                            block = i.path, port = String(q.name)))
                    ok = false
                end
            end
        end
        ok || continue
        gnd = Set(nodeof[(g.path, :p)] for g in grounds)
        nodes = [n for n in 1:length(enets) if find(n) == c && !(n in gnd)]
        num = Dict(n => k for (k, n) in enumerate(nodes))
        terminals = [(get(num, nodeof[(i.path, :p)], 0), get(num, nodeof[(i.path, :n)], 0))
                     for i in parts]
        inst = Inst("circuit#" * parts[1].path,
            "Circuit (" * parts[1].name * ")",
            CIRCUIT,
            Dict{Symbol, Any}(:parts => parts, :terminals => terminals, :nnodes =>
                length(nodes)))
        push!(flat.insts, inst)
        flat.byid[inst.path] = inst
        for (k, i) in enumerate(parts)
            for q in i.outs
                q.kind === :signal &&
                    (flat.alias[(i.path, q.name)] = (inst.path, Symbol(q.name, "#", k)))
            end
            if i.def.traits[:element] in (:vsource, :isource)
                haskey(flat.driver, (i.path, :u)) &&
                    (flat.driver[(inst.path, Symbol("u#", k))] = flat.driver[(i.path, :u)])
            end
        end
        msg = checkcircuit(inst)
        msg === nothing || push!(flat.diags,
            Diagnostic(:error, "singular-circuit", msg; block = parts[1].path,
                related = [i.path for i in parts],
                hint = "Look for ideal voltage sources or capacitors in a closed loop, or inductors and current sources feeding the same node. Add a small series or parallel resistance." *
                       (any(i -> i.def.traits[:element] === :voltmeter, parts) ?
                        " A voltage sensor carries no current: connect it across an element, never in line with one." :
                        "")))
    end
    sort!(flat.insts; by = i -> i.path)
end

function circuitstates(parts)
    [k for (k, i) in enumerate(parts) if i.def.traits[:element] in (:capacitor, :inductor)]
end
function circuitinputs(parts)
    [k for (k, i) in enumerate(parts) if i.def.traits[:element] in (:vsource, :isource)]
end

# Unknowns: node potentials, then currents through elements that fix a voltage.
function circuitmatrices(prm)
    parts, term, nn = prm[:parts], prm[:terminals], prm[:nnodes]
    sts, ins = circuitstates(parts), circuitinputs(parts)
    fixed = [k
             for (k, i) in enumerate(parts)
             if i.def.traits[:element] in (:capacitor, :vsource, :ammeter)]
    N = nn + length(fixed)
    M = zeros(N, N)
    Rx = zeros(N, length(sts))
    Ru = zeros(N, length(ins))
    sx = Dict(k => j for (j, k) in enumerate(sts))
    su = Dict(k => j for (j, k) in enumerate(ins))
    cur = Dict(k => nn + j for (j, k) in enumerate(fixed))
    for (k, i) in enumerate(parts)
        a, b = term[k]
        el = i.def.traits[:element]
        if el === :resistor
            g = 1 / i.prm[:R]
            a > 0 && (M[a, a] += g)
            b > 0 && (M[b, b] += g)
            a > 0 && b > 0 && (M[a, b] -= g; M[b, a] -= g)
        elseif el in (:capacitor, :vsource, :ammeter)
            q = cur[k]
            a > 0 && (M[a, q] += 1; M[q, a] += 1)
            b > 0 && (M[b, q] -= 1; M[q, b] -= 1)
            el === :capacitor && (Rx[q, sx[k]] = 1)
            el === :vsource && (Ru[q, su[k]] = 1)
        elseif el === :inductor      # current flows p → n through the element
            a > 0 && (Rx[a, sx[k]] -= 1)
            b > 0 && (Rx[b, sx[k]] += 1)
        elseif el === :isource       # drives current out of p into the external circuit
            a > 0 && (Ru[a, su[k]] += 1)
            b > 0 && (Ru[b, su[k]] -= 1)
        end
    end
    F = lu(M; check = false)
    (issuccess(F) && rcond1(M, F) > 1e-14) || return nothing
    Zx, Zu = F \ Rx, F \ Ru
    dv(Z, k) = ((a, b) = term[k];
        (a > 0 ? Z[a, :] : zeros(size(Z, 2))) .- (b > 0 ? Z[b, :] : zeros(size(Z, 2))))
    unit(n, j) = (e = zeros(n); e[j] = 1.0; e)
    nx, nu = length(sts), length(ins)
    A, B = zeros(nx, nx), zeros(nx, nu)
    C, D = zeros(2length(parts), nx), zeros(2length(parts), nu)
    for (k, i) in enumerate(parts)
        el = i.def.traits[:element]
        C[2k - 1, :], D[2k - 1, :] = dv(Zx, k), dv(Zu, k)
        if el === :resistor
            C[2k, :], D[2k, :] = C[2k - 1, :] ./ i.prm[:R], D[2k - 1, :] ./ i.prm[:R]
        elseif el === :inductor
            C[2k, :] = unit(nx, sx[k])
        elseif el === :isource
            D[2k, :] = -unit(nu, su[k])
        elseif el === :voltmeter
        else
            C[2k, :], D[2k, :] = Zx[cur[k], :], Zu[cur[k], :]
        end
        if el === :capacitor
            A[sx[k], :], B[sx[k], :] = C[2k, :] ./ i.prm[:C], D[2k, :] ./ i.prm[:C]
        elseif el === :inductor
            A[sx[k], :], B[sx[k], :] = C[2k - 1, :] ./ i.prm[:L], D[2k - 1, :] ./ i.prm[:L]
        end
    end
    clean!(Z) = (Z[abs.(Z) .< 1e-13 .* max(1.0, maximum(abs, Z; init = 0.0))] .= 0.0; Z)
    return (; A = clean!(A), B = clean!(B), C = clean!(C), D = clean!(D))
end
rcond1(M, F) = (n = opnorm(M, 1); n == 0 ? 0.0 : 1 / (n * opnorm(inv(F), 1)))
function checkcircuit(inst)
    circuitmatrices(inst.prm) === nothing ?
    "The circuit containing $(join([i.name for i in inst.prm[:parts]], ", ")) has no unique solution." :
    nothing
end

# Structure must not depend on numeric cancellation, so feedthrough uses a generic instance of the
# same topology: an entry is present when it is nonzero for arbitrary element values.
function circuitpattern(prm)
    parts = [Inst(i.path, i.name, i.def, copy(i.prm)) for i in prm[:parts]]
    for (k, i) in enumerate(parts), q in (:R, :L, :C)

        haskey(i.prm, q) && (i.prm[q] = 1.0 + 0.37 * sqrt(k + 1) + 0.11 * k)
    end
    return circuitmatrices(Dict{Symbol, Any}(
        :parts => parts, :terminals => prm[:terminals], :nnodes => prm[:nnodes]))
end

# asked for once per output and state, computed once
patternof(b) = get!(() -> circuitpattern(b.prm), b.prm, :_pattern)

const CIRCUIT = BlockDef(type = "core.circuit", title = "Circuit", category = "Internal",
    ports = prm -> (
        [port(Symbol("u#", k); hidden = true, optional = true)
         for k in circuitinputs(prm[:parts])],
        [port(Symbol(q, "#", k); probe = true, unit = q === :v ? "V" : "A")
         for k in eachindex(prm[:parts]) for q in (:v, :i)]),
    nx = b -> length(circuitstates(b.prm[:parts])),
    x0 = b -> Float64[b.prm[:parts][k].prm[:x0] for k in circuitstates(b.prm[:parts])],
    runtime = prm -> (m = something(circuitmatrices(prm), circuitpattern(prm));
        [:A => vec(m.A), :B => vec(m.B), :C => vec(m.C), :D => vec(m.D)]),
    out = function (b, q)
        name, k = split(String(q), '#')
        row = 2parse(Int, k) - (name == "v")
        pat = patternof(b)
        ins = circuitinputs(b.prm[:parts])
        n = size(pat.C, 1)
        terms = Any[:($(p(b, :C, row + (j - 1) * n)) * $(x(b, j)))
                    for j in axes(pat.C, 2) if pat.C[row, j] != 0]
        append!(terms,
            Any[:($(p(b, :D, row + (j - 1) * n)) * $(u(b, Symbol("u#", ins[j]))))
                for j in axes(pat.D, 2) if pat.D[row, j] != 0])
        [addall(terms)]
    end,
    deriv = function (b)
        pat = patternof(b)
        ins = circuitinputs(b.prm[:parts])
        nx = size(pat.A, 1)
        map(1:nx) do i
            terms = Any[:($(p(b, :A, i + (j - 1) * nx)) * $(x(b, j)))
                        for j in 1:nx if pat.A[i, j] != 0]
            append!(terms,
                Any[:($(p(b, :B, i + (j - 1) * nx)) * $(u(b, Symbol("u#", ins[j]))))
                    for j in axes(pat.B, 2) if pat.B[i, j] != 0])
            addall(terms)
        end
    end)
