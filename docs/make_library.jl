# Writes lib/ElectricalBlocks/BLOCKS.md from the catalogue of the package.
#   julia --project=lib/ElectricalBlocks docs/make_library.jl
using ElectricalBlocks
const EB = ElectricalBlocks
const LIBRARIES = ["ElectricalBlocks" => "Circuits", "Signals" => "Signals and control",
    "Machines" => "Machines and drives", "Grids" => "Power stations and grids",
    "Converters" => "Power electronics", "ThreePhase" => "Three-phase networks and converters",
    "Heat" => "Heat, magnetism and motion", "Electronics" => "Electronics"]

cell(text) = replace(string(text), "|" => "\\|", "\n" => " ")
anchor(title) = replace(lowercase(title), r"[^a-z0-9 -]" => "", " " => "-")
shape(p) = p.size == () ? "" : " (" * join(p.size, " × ") * ")"
function value(s)
    s.kind === :text && return "text"
    v = s.default
    v isa AbstractVector && return isempty(v) ? "none" : join(v, ", ")
    return v isa Matrix ? "table" : v == "" ? "none" : string(v)
end
function ports(io, what, list)
    isempty(list) && return
    println(io, "**", what, ":** ",
        join(
            ("`$(p.name)`$(shape(p))" * (isempty(p.unit) ? "" : " in $(p.unit)")
            for p in list), ", "), "\n")
end
function describe(io, T)
    a, b = EB.about(T), T()
    println(io, "#### ", a.title, "\n\n`", nameof(T), "`. ", a.help, "\n")
    b isa EB.TerminalBlock &&
        println(io, "**Terminals:** ", join(EB.terminals(b), ", "), "\n")
    ports(io, "Inputs", EB.inports(b))
    b isa EB.SignalBlock && ports(io, "Outputs", EB.outports(b))
    b isa EB.TerminalBlock && !isempty(EB.measures(b)) &&
        println(io, "**Measured:** ",
            join(
                ("`$name`" * (length(q) > 2 ? " ($(q[3]))" : "")
                for (name, q) in EB.measures(b)), ", "), "\n")
    list = EB.settings(T)
    if !isempty(list)
        println(io, "| Setting | Default | Unit | |\n|---|---|---|---|")
        for s in list
            more = isempty(s.options) ? "" : " One of: " * join(s.options, ", ") * "."
            help = endswith(s.help, ".") || isempty(more) ? s.help : s.help * "."
            println(io, "| `", s.name, "` | ", cell(value(s)), " | ",
                cell(s.unit), " | ", cell(help * more), " |")
        end
        println(io)
    end
    println(io, "*Source:* ", a.source, "\n")
end

io, all = IOBuffer(), blocks()
println(io,
    "# Blocks of ElectricalBlocks\n\nWritten by `docs/make_library.jl` from the package itself. ",
    length(all), " blocks so far. Inputs and outputs are shown for the default settings; some settings add more. ",
    "How to use one: `BridgeModulator(frequency = 20e3)` makes it, and the [interface](../../docs/design/005-library-interface.md) says what a simulator does with it.\n")
present = [(m, title, filter(T -> String(EB.library(T)) == m, all))
           for (m, title) in LIBRARIES]
filter!(q -> !isempty(q[3]), present)
println(io, "| Library | Blocks |\n|---|---|")
for (_, title, types) in present
    println(io, "| [", title, "](#", anchor(title), ") | ",
        join(("[$(EB.about(T).title)](#$(anchor(EB.about(T).title)))" for T in types), ", "), " |")
end
for (_, title, types) in present
    println(io, "\n## ", title, "\n")
    for group in unique(EB.about(T).group for T in types)
        println(io, "### ", group, "\n")
        foreach(T -> EB.about(T).group == group && describe(io, T), types)
    end
end
write(joinpath(@__DIR__, "..", "lib", "ElectricalBlocks", "BLOCKS.md"), rstrip(String(take!(io))) *
                                                                        "\n")
println(length(all), " blocks in ", length(present), " libraries")
