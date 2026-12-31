# Drawn grids for studies with phasors. What hangs together by lines and transformers becomes one `GridNetwork` of the
# electrical library. Its load flow is solved each time the model is compiled, so the run always begins at rest: machines
# get the voltage and power that the load flow finds, and their exciters and governors what holds them there.

const GRIDVALUES = (:all_size, :all_real, :all_imaginary, :all_negative, :all_zero)
const FOREVER = 1e9                      # an end that no run reaches

const FAULTKINDS = ["none"; EB.Grids.KINDS]
function gridpin(name = :bus; label = "bus")
    port(name; label, kind = :grid, doc = "Join it to a bus")
end
function faultparams(place = false)
    during = "Seconds from the start of the run"
    list = [
        param(:fault, "none"; kind = :enum, options = FAULTKINDS, label = "Short circuit",
            group = "Short circuit", doc = "Between which conductors. For anything but three phases, each machine and line needs its values for unbalanced faults."),
        param(:fault_from, 1.0; label = "Begins", unit = "s",
            min = 0.0, group = "Short circuit", doc = during),
        param(:fault_to, 1.1; label = "Ends", unit = "s",
            min = 0.0, group = "Short circuit", doc = during),
        param(:fault_R, 0.0; label = "Resistance", unit = "pu",
            min = 0.0, group = "Short circuit"),
        param(:fault_X, 0.0; label = "Reactance", unit = "pu",
            min = 0.0, group = "Short circuit")]
    place && insert!(list, 2,
        param(:place, 0.5; label = "Place", min = 1e-6,
            max = 1 - 1e-6, group = "Short circuit",
            doc = "As a part of the length, from the first end"))
    return list
end
function outparams(what)
    [param(:out, false; kind = :bool, label = what, group = what),
        param(:out_from, 1.0; label = "From", unit = "s", min = 0.0, group = what),
        param(:out_to, 0.0; label = "To", unit = "s", min = 0.0, group = what,
            doc = "0 means until the end of the run")]
end

# A line or transformer shows the power that goes into it at both ends, from the voltages and currents of the network.
branchbase(prm) = [:base => [get(prm, :basepower, 100.0)]]
function branchports(prm)
    return [gridpin(:a; label = "a");
            [port(q; hidden = true, width = 0) for q in BRANCHVALUES]],
    [gridpin(:b; label = "b");
     [port(Symbol(q, side); label = "$word power into $side", unit, probe = true,
          doc = "Positive sequence, from the bus at $side into the line or transformer")
      for side in (:a, :b)
      for (q, word, unit) in ((:P, "active", "MW"), (:Q, "reactive", "Mvar"))]]
end
const BRANCHVALUES = (
    :all_real, :all_imaginary, :all_real_a, :all_imaginary_a, :all_real_b, :all_imaginary_b)
function branchpower(b, q)
    side = last(String(q))
    bus = b.prm[side == 'a' ? :number_a : :number_b]
    v, w = u(b, :all_real, bus), u(b, :all_imaginary, bus)
    i, j = u(b, Symbol(:all_real_, side), b.prm[:number]),
    u(b, Symbol(:all_imaginary_, side), b.prm[:number])
    return Any[startswith(String(q), "P") ? :($(p(b, :base)) * ($v * $i + $w * $j)) :
               :($(p(b, :base)) * ($w * $i - $v * $j))]
end

"Values that a machine shows on the canvas. A meter of the package finds them."
metervalues() = EB.outports(EB.Grids.GridMachineMeter())
"What a machine for grid studies needs beyond the settings of the package."
const MACHINEPARAMS = let study = "In a drawn grid", odd = "Unbalanced faults"
    [
        param(:rating, 100.0; label = "Rating", unit = "MVA", min = 1e-9, group = study,
            doc = "All per unit values of the machine refer to it"),
        param(:balances, false; kind = :bool, label = "Balances the grid", group = study,
            doc = "In the load flow it gives what the others leave, and its start angle counts. One machine does that if there is no stiff grid. All others give their start active power and hold their start voltage."),
        param(
            :lowest_Q, 0.0; label = "Lowest reactive power", unit = "Mvar", group = study,
            doc = "At a limit the machine lets go of its voltage. With 0 for both limits there is none"),
        param(:highest_Q, 0.0; label = "Highest reactive power",
            unit = "Mvar", group = study),
        outparams("Off for a time")...,
        param(:R2, 0.0; label = "Negative sequence resistance",
            unit = "pu", min = 0.0, group = odd),
        param(:X2, 0.0; label = "Negative sequence reactance",
            unit = "pu", min = 0.0, group = odd,
            doc = "With 0, the mean of the subtransient reactances of both axes. A machine without these needs a value"),
        param(:R0, 0.0; label = "Zero sequence resistance",
            unit = "pu", min = 0.0, group = odd),
        param(:X0, 0.0; label = "Zero sequence reactance",
            unit = "pu", min = 0.0, group = odd,
            doc = "With 0, the neutral is not grounded")]
end

"""
A machine for grid studies on the canvas: it has a pin for a bus. Its signals to and from a network block are there on
request, as are the values of a meter.
"""
function machinedef(::Type{T}) where {T}
    def = librarydef(T)
    fields = Dict(q => getfield(def, q) for q in fieldnames(BlockDef))
    fields[:params] = [def.params; MACHINEPARAMS]
    fields[:shape], fields[:role], fields[:traits] = "physical", :gridmachine,
    Dict{Symbol, Any}(:grid => :machine)
    fields[:ports] = function (prm)
        ins, outs = def.ports(prm)
        stator = again(only(filter(q -> q.name === :stator, ins)); probe = true, optional = true)
        rotor = again(only(filter(q -> q.name === :rotor, outs)); probe = true)
        shown = [port(Symbol(q.name); label = plainwords(q.name),
                     unit = q.unit, probe = true, doc = q.help)
                 for q in metervalues()]
        return [again.(filter(q -> q.name !== :stator, ins); optional = true); stator],
        [gridpin(); filter(q -> q.name !== :rotor, outs); rotor; shown]
    end
    return BlockDef(; fields...)
end
for T in EB.blocks()
    T <: EB.Grids.GridMachine && register_block!(machinedef(T))
end

const GRID = BlockDef(type = "core.drawn_grid", title = "Grid", category = "Internal",
    library = prm -> prm[:block],
    ports = prm -> ([again(q; hidden = true) for q in libraryports(prm[:block])[1]],
        [again(q; hidden = true) for q in libraryports(prm[:block])[2]]),
    runtime = prm -> Pair{Symbol, Vector{Float64}}[],
    nx = b -> length(EB.initial_continuous(b.prm[:block])),
    x0 = b -> EB.initial_continuous(b.prm[:block]),
    nd = b -> length(EB.initial_discrete(b.prm[:block])),
    d0 = b -> EB.initial_discrete(b.prm[:block]))

gridrole(i::Inst) = get(i.def.traits, :grid, :none)

function buildgrids!(flat::Flat, netlist)
    all_ = [i for i in flat.insts if gridrole(i) !== :none]
    isempty(all_) && return
    refuse!(insts, code, text, hint = "") = physicalerror!(flat, code, text, insts; hint)
    settings = filter(i -> gridrole(i) === :settings, all_)
    length(settings) > 1 &&
        return refuse!(settings, "two-settings", "There are two blocks with settings for grids.", "Keep one.")
    nets = netsof(flat, netlist, :grid)
    netof = Dict{PortRef, Int}(r => k for (k, net) in enumerate(nets) for r in net)
    at(i, pin = :bus) = netof[(i.path, pin)]
    wired(i, pin) = length(nets[at(i, pin)]) > 1
    fine = true
    for i in all_
        role = gridrole(i)
        if role in (:line, :transformer, :load, :shunt, :source)
            for q in filter(q -> q.kind === :grid, [i.ins; i.outs])
                wired(i, q.name) && continue
                fine = false
                push!(flat.diags,
                    Diagnostic(:error, "no-bus",
                        "$(i.name) is not connected to a bus at \"$(q.label)\".";
                        block = i.path, port = String(q.name), hint = "Draw a wire from there to a Bus."))
            end
        elseif role === :machine
            usesmeter!(flat, i, wired(i, :bus)) || (fine = false)
        end
    end
    for net in nets
        two = filter(i -> gridrole(i) === :bus, [flat.byid[r[1]] for r in net])
        length(two) > 1 && (fine = false;
            refuse!(two, "two-buses",
                "$(two[1].name) and $(two[2].name) are joined directly.",
                "Two buses need a line or a transformer between them, or they are one bus."))
    end
    branches = filter(i -> gridrole(i) in (:line, :transformer), all_)
    if fine
        # networks: buses that lines and transformers join
        group = collect(eachindex(nets))
        root(k) = (while group[k] != k
                k = group[k]
            end; k)
        for i in branches
            a, b = minmax(root(at(i, :a)), root(at(i, :b)))
            group[b] = a
        end
        for k in unique(root.(eachindex(nets)))
            here = [n for n in eachindex(nets) if root(n) == k]
            members = unique(flat.byid[r[1]] for n in here for r in nets[n])
            all(i -> gridrole(i) === :machine, members) && length(here) == 1 &&
                length(members) == 1 && continue
            onegrid!(flat, members, nets[here], isempty(settings) ? Dict{Symbol, Any}() :
                                                settings[1].prm)
        end
    end
    filter!(i -> !(gridrole(i) in (:load, :shunt, :source, :settings)), flat.insts)
    sort!(flat.insts; by = i -> i.path)
    return
end

"The meter behind a machine. Without a pin at a bus, the machine is wired with signals, as in other simulators."
function usesmeter!(flat, i, onbus)
    if !onbus
        missing_ = [q
                    for q in i.ins
                    if q.kind === :signal && !haskey(flat.driver, (i.path, q.name))]
        for q in missing_
            push!(flat.diags,
                Diagnostic(:error, "missing-input", "$(i.name) is not connected to a bus.";
                    block = i.path, port = "bus", hint = "Draw a wire from its pin to a Bus."))
            break
        end
        isempty(missing_) || return false
    elseif haskey(flat.driver, (i.path, :stator))
        physicalerror!(flat, "two-networks",
            "$(i.name) is connected to a bus, and a signal is wired to its input \"stator\" as well.", [i];
            hint = "Delete the signal wire. The bus is enough.")
        return false
    end
    meter = Inst(
        "meter#" * i.path, i.name * " · meter", blockdef("library.grid_machine_meter"),
        defaultparams(blockdef("library.grid_machine_meter")))
    push!(flat.insts, meter)
    flat.byid[meter.path], flat.names[meter.path] = meter, meter.name
    flat.driver[(meter.path, :rotor)] = (i.path, :rotor)
    onbus || (flat.driver[(meter.path, :stator)] = flat.driver[(i.path, :stator)])
    for q in metervalues()
        flat.alias[(i.path, Symbol(q.name))] = (meter.path, Symbol(q.name))
    end
    i.ins, i.outs = libraryports(i.def.library(i.prm))         # as the package counts them
    return true
end

"One network: its tables, its load flow, and the start of all that belongs to it."
function onegrid!(flat, members, nets, study)
    base = get(study, :base, 100.0)
    of(roles...) = sort!([i for i in members if gridrole(i) in roles]; by = i -> i.path)
    number = Dict(r => k for (k, net) in enumerate(nets) for r in net)
    busblock = [findfirst(r -> gridrole(flat.byid[r[1]]) === :bus, net) for net in nets]
    # a place without a bus is called after what meets there
    names = [k === nothing ? "the bus at $(flat.byid[net[1][1]].name)" :
             flat.byid[net[k][1]].name
             for (k, net) in zip(busblock, nets)]
    owner(k) = flat.byid[nets[k][something(busblock[k], 1)][1]]
    at(i, pin = :bus) = number[(i.path, pin)]
    lines, loads = of(:line, :transformer), of(:load)
    shunts, stiff, machines = of(:shunt), of(:source), of(:machine)
    generators = [stiff; machines]
    report(e::EB.Refusal) = gridrefusal!(flat, e, names, lines, loads, machines, owner)
    if isempty(generators)
        return physicalerror!(flat, "no-source",
            "Nothing feeds the grid with $(join(names, ", ")).", [members[1]];
            hint = "Connect a machine or a Stiff Grid to one of its buses.")
    end
    chosen = filter(i -> i.prm[:balances], machines)
    slack = !isempty(stiff) ? stiff[1] :
            length(chosen) == 1 ? chosen[1] :
            length(machines) == 1 ? machines[1] : nothing
    if slack === nothing
        text = isempty(chosen) ? "No machine is chosen to balance the grid" :
               "More than one machine balances the grid"
        return physicalerror!(flat,
            "no-balance",
            "$text: $(join([i.name for i in (isempty(chosen) ? machines : chosen)], ", ")).",
            isempty(chosen) ? machines : chosen;
            hint = "Tick \"Balances the grid\" at one machine, or connect a Stiff Grid. In the load flow, it gives what the others leave.")
    end
    if !isempty(stiff) && !isempty(chosen)
        push!(flat.diags,
            Diagnostic(:warning, "stiff-balances",
                "$(stiff[1].name) balances the grid, not $(chosen[1].name)."; block = chosen[1].path,
                hint = "A stiff grid takes whatever the others leave. Untick \"Balances the grid\"."))
    end
    # the machine or stiff grid that balances comes first
    generators = [slack; filter(!=(slack), generators)]
    machines = filter(i -> gridrole(i) === :machine, generators)
    rating(i) = i.prm[:rating] / base
    rows(f, list, n) = isempty(list) ? zeros(0, n) :
                       reduce(vcat, [permutedims(Float64[f(i)...]) for i in list])
    function gives(i)
        gridrole(i) === :source && return (at(i), i.prm[:P] / base, i.prm[:V], -Inf, Inf)
        low, high = i.prm[:lowest_Q] / base, i.prm[:highest_Q] / base
        return (at(i), i === slack ? 0.0 : i.prm[:start_active_power] * rating(i),
            i.prm[:start_voltage],
            (low == high == 0 ? (-Inf, Inf) : (low, high))...)
    end
    flow = try
        EB.Grids.load_flow(; buses = length(nets), slack = at(slack),
            angle = slack.prm[gridrole(slack) === :source ? :angle : :start_angle],
            lines = rows(
                i -> (at(i, :a), at(i, :b), i.prm[:R], i.prm[:X], get(i.prm, :B, 0.0),
                    get(i.prm, :ratio, 1.0), get(i.prm, :shift, 0.0)),
                lines,
                7),
            loads = rows(i -> (at(i), i.prm[:P] / base, i.prm[:Q] / base), loads, 3),
            shunts = rows(i -> (at(i), i.prm[:P] / base, i.prm[:Q] / base), shunts, 3),
            generators = rows(gives, generators, 5))
    catch e
        e isa EB.Refusal || rethrow()
        return report(e)
    end
    for (k, i) in enumerate(generators)
        gridrole(i) === :machine || continue
        startfrom!(flat, i, EB.Grids.terminal(flow, k; rating = rating(i)),
            "The load flow asks $(i.name) for this start.") || return
    end
    blocks = [gridrole(i) === :machine ? i.def.library(i.prm) : nothing for i in generators]
    span(p, from, to) = (p[from], p[to] == 0 ? FOREVER : p[to])
    out(list) = rows(k -> (k, span(list[k].prm, :out_from, :out_to)...),
        [k for k in eachindex(list) if list[k].prm[:out]], 3)
    # numbers of the machines without the stiff grids, as the network counts them
    faulty(list) = filter(i -> i.prm[:fault] != "none", list)
    onbuses = faulty([flat.byid[net[k][1]]
                      for (k, net) in zip(busblock, nets) if k !== nothing])
    alonglines = faulty(filter(i -> gridrole(i) === :line, lines))
    kinds = [i.prm[:fault] for i in [onbuses; alonglines]]
    odd = any(!=(EB.Grids.KINDS[1]), kinds)
    # only subtransient reactances of both axes say something about the negative sequence
    unknown = filter(i -> odd && i.prm[:X2] == 0 && !haskey(i.prm, :subtransient_reactance), machines)
    if !isempty(unknown)
        return physicalerror!(flat, "no-negative-sequence",
            "A fault of one or two phases needs the negative sequence reactance of $(join([i.name for i in unknown], ", ")).",
            unknown; hint = "Set it at the machine, under \"Unbalanced faults\".")
    end
    function zero_(i)
        gridrole(i) === :line && return (i.prm[:R0], i.prm[:X0], i.prm[:B0])
        i.prm[:connection] == "none" && return (0.0, 0.0, 0.0)
        return i.prm[:R0] == i.prm[:X0] == 0 ? (i.prm[:R], i.prm[:X], 0.0) :
               (i.prm[:R0], i.prm[:X0], 0.0)
    end
    function sequences(i)
        _, xd, xq = EB.Grids.impedance(i.def.library(i.prm))
        return (i.prm[:R2], i.prm[:X2] == 0 ? (xd + xq) / 2 : i.prm[:X2],
            i.prm[:R0], i.prm[:X0])
    end
    network = try
        EB.GridNetwork(flow, blocks;
            ratings = [gridrole(i) === :machine ? rating(i) : 1.0 for i in generators],
            constant_current = Float64[i.prm[:current] for i in loads],
            constant_power = Float64[i.prm[:power] for i in loads],
            line_currents = true, lowest_voltage = get(study, :lowest, 0.7),
            grounded_loads = get(study, :grounded, false),
            bus_faults = rows(
                i -> (at(i), span(i.prm, :fault_from, :fault_to)...,
                    i.prm[:fault_R], i.prm[:fault_X]),
                onbuses,
                5),
            bus_fault_kinds = String[i.prm[:fault] for i in onbuses],
            line_faults = rows(
                i -> (findfirst(==(i), lines), i.prm[:place],
                    span(i.prm, :fault_from, :fault_to)...,
                    i.prm[:fault_R], i.prm[:fault_X]),
                alonglines,
                6),
            line_fault_kinds = String[i.prm[:fault] for i in alonglines],
            open_lines = out(lines), lost_loads = out(loads), lost_machines = out(machines),
            connections = String[gridrole(i) === :line ? "line" : i.prm[:connection]
                                 for i in lines],
            zero_lines = any(endswith("ground"), kinds) ? rows(zero_, lines, 3) :
                         zeros(0, 3),
            sequence_machines = odd ? rows(sequences, machines, 4) : zeros(0, 4))
    catch e
        e isa EB.Refusal || rethrow()
        return report(e)
    end
    first_ = owner(1)
    inst = Inst("grid#" * first_.path, "Grid ($(first_.name))", GRID,
        Dict{Symbol, Any}(:block => network, :flow => flow, :base => base,
            :buses => [k === nothing ? "" : net[k][1] for (k, net) in zip(busblock, nets)],
            :branches => [i.path for i in lines], :generators =>
                [i.path for i in generators],
            :balances => slack.path, :loads => [i.path for i in loads]))
    push!(flat.insts, inst)
    flat.byid[inst.path], flat.names[inst.path] = inst, inst.name
    for (k, i) in enumerate(machines)
        stator = (inst.path, Symbol("stator_", k))
        flat.driver[(inst.path, Symbol("machine_", k))] = (i.path, :rotor)
        flat.driver[(i.path, :stator)] = flat.driver[("meter#" * i.path, :stator)] = stator
        atrest!(flat, i)
    end
    for (k, i) in enumerate(lines)
        merge!(i.prm,
            Dict{Symbol, Any}(:number => k, :number_a => at(i, :a), :number_b => at(i, :b), :basepower =>
                base))
        # there are as many voltages as buses, and as many currents as lines
        i.ins = [q.kind === :grid ? q :
                 again(q; width = q.name in (:all_real, :all_imaginary) ? length(nets) :
                                  length(lines))
                 for q in i.ins]
        for (to, from) in zip(BRANCHVALUES,
            (:real_voltage, :imaginary_voltage, :real_from_current,
                :imaginary_from_current, :real_to_current, :imaginary_to_current))
            flat.driver[(i.path, to)] = (inst.path, from)
        end
    end
    for (k, j) in enumerate(busblock)
        j === nothing && continue
        i = flat.byid[nets[k][j][1]]
        i.prm[:number] = k
        for (to, from) in zip(GRIDVALUES,
            (:voltage, :real_voltage, :imaginary_voltage, :negative_voltage, :zero_voltage))
            flat.driver[(i.path, to)] = (inst.path, from)
        end
    end
    return
end

"Give a block of the library other start values. Returns whether it accepts them."
function startfrom!(flat, i, values, hint)
    # what does not fit to the start values in the file does not matter
    filter!(d -> !(d.block == i.path && d.code == "bad-parameter"), flat.diags)
    old = copy(i.prm)
    for (k, v) in pairs(values)
        haskey(i.prm, k) && (i.prm[k] = v)
    end
    delete!(i.prm, BUILT)
    wrong = i.def.validate(i.prm)
    isempty(wrong) && return true
    merge!(i.prm, old)                   # one report is enough
    physicalerror!(flat, "no-start", "$(i.name): $(wrong[1])", [i]; hint)
    return false
end

"""
Hold a machine in the operating point of the load flow. Exciters, governors and whatever else of the library leads to its
field or its shaft get the start values of this machine. Without an exciter or a turbine, the value itself is held.
"""
function atrest!(flat, i)
    point = EB.Grids.operating_point(i.def.library(i.prm))
    for (input, value) in ((:field_voltage, point.start_field_voltage), (
        :mechanical, point.start_power))
        haskey(flat.driver, (i.path, input)) && continue
        def = blockdef("control.constant")
        prm = defaultparams(def)
        prm[:value] = value isa Real && prm[:value] isa AbstractVector ? [value] : value
        hold = Inst("hold#$(i.path)#$input", "$(i.name) · $(plainwords(input))", def, prm)
        push!(flat.insts, hold)
        flat.byid[hold.path], flat.names[hold.path] = hold, hold.name
        flat.driver[(i.path, input)] = (hold.path, :y)
    end
    feeds = Dict{String, Vector{String}}()
    for ((to, _), (from, _)) in flat.driver
        push!(get!(feeds, to, String[]), from)
    end
    queue = [flat.driver[(i.path, q)][1] for q in (:field_voltage, :mechanical)]
    seen = Set([i.path; queue])
    while !isempty(queue)
        j = flat.byid[popfirst!(queue)]
        # another machine, or this one: what it measures needs no start value
        gridrole(j) === :none || continue
        if islibrary(j.def) && any(k -> haskey(j.prm, k), keys(point))
            startfrom!(flat, j, point, "It has to hold $(i.name) in the operating point of the load flow.") ||
                return
        end
        for q in get(feeds, j.path, String[])
            q in seen || (push!(seen, q); push!(queue, q))
        end
    end
    return
end

"A refusal of the package with the names on the canvas in place of its numbers, reported at the blocks it is about."
function gridrefusal!(flat, e, names, lines, loads, machines, owner)
    lists = Dict(
        "bus" => (names, owner), "line" => ([i.name for i in lines], k -> lines[k]),
        "load" => ([i.name for i in loads], k -> loads[k]),
        "machine" => ([i.name for i in machines], k -> machines[k]))
    about = Inst[]
    function called(words)
        word, k = split(words)
        list, find = lists[word]
        n = parse(Int, k)
        n in eachindex(list) || return words
        push!(about, find(n))
        return startswith(list[n], "the ") ? list[n] : "$word \"$(list[n])\""
    end
    text, hint = (replace(q, r"\b(bus|line|load|machine) \d+\b" => called) for q in (e.reason, e.hint))
    physicalerror!(flat, "load-flow", text,
        unique([about; isempty(about) ? [owner(1)] : Inst[]]); hint)
end

"""
    loadflow(model)

The load flow of every drawn grid, by the paths of the blocks: size and angle in degrees of the voltage at each bus, what
flows into each end of a line or transformer, and what each machine and stiff grid gives, in MW and Mvar. Returns
`nothing` if the model has no drawn grid.
"""
function loadflow(m::Model)
    any(b -> startswith(b.type, "grid."), allblocks(m.graph)) || return nothing
    flat = flatten(m)
    found = Dict{String, Any}(
        "buses" => Dict{String, Any}(), "branches" => Dict{String, Any}(),
        "generators" => Dict{String, Any}(), "balances" => String[], "grids" => Any[])
    for i in flat.insts
        i.def === GRID || continue
        f, base = i.prm[:flow], i.prm[:base]
        power(s) = Dict{String, Any}("P" => base * real(s), "Q" => base * imag(s))
        for (path, v) in zip(i.prm[:buses], f.voltage)
            isempty(path) ||
                (found["buses"][path] = Dict("v" => abs(v), "angle" => rad2deg(angle(v))))
        end
        for (path, (from, to, r, x, charging, ratio, shift)) in zip(i.prm[:branches], eachrow(f.lines))
            a, b = f.voltage[Int(from)], f.voltage[Int(to)]
            y = EB.Grids.branch(r, x, charging, ratio, shift)
            found["branches"][path] = Dict("a" => power(a * conj(y[1] * a + y[2] * b)),
                "b" => power(b * conj(y[3] * a + y[4] * b)))
        end
        for (path, s, held) in zip(i.prm[:generators], f.generation, f.held)
            found["generators"][path] = merge(power(s), Dict("held" => held))
        end
        push!(found["balances"], i.prm[:balances])
        push!(found["grids"], Dict("steps" => f.steps, "mismatch" => f.mismatch, "name" =>
            i.name))
    end
    return found
end
function allblocks(g::Graph)
    Iterators.flatten((b.graph === nothing ? (b,) :
                       Iterators.flatten(((b,), allblocks(b.graph)))
    for b in values(g.blocks)))
end
