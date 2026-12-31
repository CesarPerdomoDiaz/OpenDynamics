# Blocks with terminals that are more than their parts: a battery, a fuse, a relay. What they do
# beyond the parts is a signal block inside, their behaviour. It is not published, because
# everything it says can be measured at the block.
import ..ElectricalBlocks: setting_values

"""
A block with terminals around a behaviour, the field `inside`. A setting is a field of the block
itself or of the behaviour.
"""
abstract type Enclosed <: TerminalBlock end
behaviour(b::Enclosed) = b.inside
function setting_values(b::T) where {T <: Enclosed}
    find(name) = getfield(hasfield(T, name) ? b : b.inside, name)
    return Pair{String, Any}[s.name => find(Symbol(s.name)) for s in settings(b)]
end
function make(::Type{T}, given...) where {T <: Enclosed}
    values = Dict{Symbol, Any}(Symbol(s.name) => v for (s, v) in zip(settings(T), given))
    inner = fieldtype(T, :inside)
    values[:inside] = inner((values[f] for f in fieldnames(inner))...)
    return T((values[f] for f in fieldnames(T))...)
end
"The settings of a block that belong to its behaviour."
function settings_inside(outer, inner)
    filter(s -> hasfield(inner, Symbol(s.name)), settings(outer))
end

"""
The parts of a cell between p and n: the source, which the first output of the behaviour drives,
its resistance, and if wanted a diode that lets the current pass in one direction only.
"""
function cell_parts(resistance; way = :both)
    q = Assembly(Circuits.Part[], 2, [])
    voltmeter!(q, "voltage", 1, 2)                # part 1, as the lists of measured values say
    ends = way === :both ? 1 : node!(q)           # where the resistance ends
    top = resistance > 0 ? node!(q) : ends
    add!(q, Circuits.source("cell", top, 2; input = 1))           # part 2
    resistance > 0 && add!(q, Circuits.resistor("resistance", top, ends, resistance))
    way === :out && add!(q, Circuits.diode("guard", ends, 1))
    way === :in && add!(q, Circuits.diode("guard", 1, ends))
    return q.list
end
const CELL_MEASURES = ["voltage" => (1, :v, "Voltage from p to n"),
    "current" => (2,
        :i,
        "Current into p: positive while it takes power, negative while it gives power")]
