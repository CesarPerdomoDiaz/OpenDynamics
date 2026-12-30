# Circuits as text. A file holds names and numbers only, never code, so opening one is harmless:
#
#     circuit 1
#     supply = VoltageSource steady=false
#     valve = IdealSwitch resistance=0.01
#     coil = Inductor inductance=0.0001 start_current=0.0
#     join supply.p valve.a
#     ground supply.n
#
# The number in the first line is the version of the format. Text after # is a remark.

"The text of a circuit, with every setting, so that later defaults do not change it."
function circuittext(c::Circuit)
    io = IOBuffer()
    println(io, "circuit 1")
    for (name, b) in zip(c.names, c.blocks)
        print(io, name, " = ", nameof(typeof(b)))
        for (setting, v) in settingvalues(b)
            v isa Union{Bool, Float64} ||
                fault("$name.$setting cannot be written to a file.")
            print(io, " ", setting, "=", v)
        end
        println(io)
    end
    # joints and terminals in the order of the blocks, so that equal circuits give equal texts
    place = Dict(t => k
    for (k, t) in enumerate("$name.$t" for (name, b) in zip(c.names, c.blocks)
    for t in terminals(b)))
    nets = [sort(net; by = t -> place[t]) for net in c.nets]
    for net in sort!(nets; by = net -> place[net[1]])
        println(io, "join ", join(net, " "))
    end
    isempty(c.ground) ||
        println(io, "ground ", join(sort(c.ground; by = t -> place[t]), " "))
    return String(take!(io))
end

"""
    readcircuit(text; types)

The circuit of a text. `types` are the blocks that it may name; a package that has its own adds
them to `ElectricalBlocks.TERMINALBLOCKS`.
"""
function readcircuit(text::AbstractString; types = TERMINALBLOCKS)
    c, begun = Circuit(), false
    for (number, line) in enumerate(eachline(IOBuffer(text)))
        words = split(first(split(line, '#'; limit = 2)))
        isempty(words) && continue
        try
            if !begun
                words[1] == "circuit" && length(words) == 2 ||
                    fault("this is not a circuit file. It should begin with \"circuit 1\".")
                words[2] == "1" ||
                    fault("version $(words[2]) of the format is not known here.",
                        "Use a newer version of ElectricalBlocks.")
                begun = true
            elseif length(words) >= 3 && words[2] == "="
                i = findfirst(T -> String(nameof(T)) == words[3], types)
                i === nothing && fault("there is no block of the type \"$(words[3])\".",
                    "Load the package that provides it.")
                add!(c, words[1], build(types[i], readsetting.(words[4:end])))
            elseif words[1] == "join"
                join!(c, words[2:end]...)
            elseif words[1] == "ground"
                ground!(c, words[2:end]...)
            else
                fault("\"$(strip(line))\" is not understood.",
                    "A line is \"name = Type setting=value\", \"join a.p b.n\" or \"ground a.n\".")
            end
        catch e
            e isa Refusal || rethrow()
            throw(Refusal(e.code, "Line $number: $(e.reason)", e.hint, e.parts))
        end
    end
    begun || fault("This is not a circuit file. It should begin with \"circuit 1\".")
    return c
end
function readsetting(word)
    pair = split(word, '='; limit = 2)
    length(pair) == 2 || fault("\"$word\" should have the form setting=value.")
    pair[2] in ("true", "false") && return pair[1] => pair[2] == "true"
    v = tryparse(Float64, pair[2])
    v === nothing && fault("\"$(pair[2])\" is neither a number nor true or false.")
    return pair[1] => v
end

"    savecircuit(path, circuit)\n\nWrite a circuit to a text file."
savecircuit(path::AbstractString, c::Circuit) = (write(path, circuittext(c)); nothing)
"    loadcircuit(path; types)\n\nRead a circuit from a text file."
loadcircuit(path::AbstractString; kw...) = readcircuit(read(path, String); kw...)
