# Writes everything that lists the blocks. Run it after changing a block, then build the editor (`npm run build` in `editor`):
#   julia --project=. docs/make_blocks.jl
#
#   docs/blocks.md               the block reference
#   docs/agents.md               the guide for agents and scripts, from src/guide.jl
#   editor/public/catalog.json   what the editor shows while the engine is still starting
using OpenDynamics

const GROUPS = ["Sources", "Math", "Logic", "Nonlinear", "Continuous", "Discrete",
    "Controllers", "Plants", "Displays", "Structure", "Electrical", "Three-Phase",
    "Machines", "Drives", "Rotation", "Grids with phasors",
    "Vehicle", "Microgrid", "Power devices", "Storage"]
anchor(s) = replace(lowercase(s), " " => "-")
cell(s) = replace(string(s), "|" => "\\|", "\n" => " ")
function default(q)
    v = q["default"]
    v isa AbstractDict && return "data"
    v isa AbstractVector && return "[" * join(default.(Dict.("default" .=> v)), ", ") * "]"
    v isa AbstractFloat && isinteger(v) && abs(v) < 1e6 && return string(Int(v))
    return v isa AbstractFloat ? string(round(v; sigdigits = 6)) :
           isempty(string(v)) ? "–" : string(v)
end
function ports(list)
    join(("`$(q["name"])`" * (isempty(q["unit"]) ? "" : " [$(q["unit"])]") for q in list), ", ")
end

"The block reference as text. A test compares it with the file."
function blockreference()
    library, blocks = splitlibrary(filter(b -> b["origin"] == "OpenDynamics", OpenDynamics.catalog()))
    groups = unique(b["category"] for b in blocks)
    sort(groups) == sort(GROUPS) ||
        error("docs/make_blocks.jl lists other groups than the program: $(symdiff(groups, GROUPS))")
    io = IOBuffer()
    println(io,
        "<!-- Written by docs/make_blocks.jl. Change the help of the block instead. -->\n# Block reference\n\nThe $(length(blocks) + length(library)) built-in blocks. Those of the [electrical library](#electrical-library) are at the end, the $(length(blocks)) others come first with their terminals and settings. Numbers accept units, such as `20 ms`. In the editor, the same help appears when a block is selected; `opendynamics blocks <word>` searches it from a terminal.\n")
    println(io, "| Group | Blocks |\n|---|---|")
    for g in GROUPS
        println(io, "| [$g](#$(anchor(g))) | ",
            join((b["title"] for b in blocks if b["category"] == g), ", "), " |")
    end
    println(io, "| [Electrical library](#electrical-library) | ",
        join(unique(b["category"] for b in library), ", "), " |")
    for g in GROUPS
        println(io, "\n## $g")
        for b in sort(filter(b -> b["category"] == g, blocks); by = b -> b["title"])
            println(io, "\n### $(b["title"])\n\n`$(b["type"])`",
                isempty(b["doc"]) ? "" : " · " * cell(b["doc"]))
            sides = [(n, ports(b[k]))
                     for (n, k) in (("Inputs", "inputs"), ("Outputs", "outputs"))
                     if !isempty(b[k])]
            isempty(sides) ||
                println(io, "\n", join(("$n: $s" for (n, s) in sides), "  \n"))
            isempty(b["params"]) && continue
            println(io, "\n| Setting | Name | Default | Unit | Meaning |\n|---|---|---|---|---|")
            for q in b["params"]
                meaning = join(
                    filter(!isempty,
                        [
                            isempty(q["options"]) ? "" :
                            "one of: " * join(q["options"], ", ") * ".",
                            q["doc"]]),
                    " ")
                println(io,
                    "| ",
                    join(
                        cell.((
                            q["label"], "`$(q["name"])`", default(q), q["unit"], meaning)), " | "),
                    " |")
            end
        end
    end
    println(io,
        "\n## Electrical library\n\nBlocks of the package ElectricalBlocks, which other simulators can use too. Its own [list](../lib/ElectricalBlocks/BLOCKS.md) has their settings, their ports and the sources of their equations, all under the same names. Here, an output that is called like an input of its block has the ending `_out`.")
    for g in unique(b["category"] for b in library)
        println(io, "\n### $g\n\n| Block | Type | |\n|---|---|---|")
        for b in library
            b["category"] == g || continue
            link = "[$(b["title"])](../lib/ElectricalBlocks/BLOCKS.md#$(anchor(replace(b["title"], r"[^A-Za-z0-9 -]" => ""))))"
            println(io, "| ", link, " | `", b["type"], "` | ", cell(b["doc"]), " |")
        end
    end
    return String(take!(io))
end
"Blocks of the electrical library in the order of its package, and all others."
function splitlibrary(blocks)
    order = [OpenDynamics.librarytype(T) for T in OpenDynamics.EB.blocks()]
    library = filter(b -> b["type"] in order, blocks)
    return sort!(library; by = b -> findfirst(==(b["type"]), order)),
    filter(b -> !(b["type"] in order), blocks)
end

if abspath(PROGRAM_FILE) == @__FILE__
    write(joinpath(@__DIR__, "blocks.md"), blockreference())
    write(joinpath(@__DIR__, "agents.md"), OpenDynamics.guidedocument())
    write(joinpath(@__DIR__, "..", "editor", "public", "catalog.json"), OpenDynamics.catalogtext())
    println("docs/blocks.md, docs/agents.md and editor/public/catalog.json are up to date")
end
