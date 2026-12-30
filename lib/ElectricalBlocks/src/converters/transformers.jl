# Transformers for one phase. Every winding has a resistance and a leakage inductance in series,
# and all of them share one core: an ideal transformer beside the magnetising inductance.

const CORE_SETTINGS = [
    Setting("magnetising_inductance", :number, 1.0; unit = "H",
        help = "Inductance of the core seen from the first winding, 0 leaves the magnetising current out",
        NONNEGATIVE...),
    Setting("core_resistance", :number, 0.0; unit = "Ω",
        help = "Resistance beside it that stands for the losses in the core, 0 leaves them out",
        NONNEGATIVE...)]
const CORE_VOLTAGE = "Voltage that the flux induces, seen from the first winding"
const CORE_CURRENT = "Magnetising current, seen from the first winding"
const TRANSFORMER_SOURCE = "A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery, chapter 2"

"The first winding from node p to node n and the core. Returns the node behind its impedance."
function core!(q, b, p, n, R, L)
    m = impedance!(q, "leakage1", ammeter!(q, "current1", p), R, L)
    b.magnetising_inductance > 0 &&
        add!(q, Circuits.inductor("core", m, n, b.magnetising_inductance))
    b.core_resistance > 0 &&
        add!(q, Circuits.resistor("core_resistance", m, n, b.core_resistance))
    return m
end

"""
A transformer with two to six windings. The second one may have a terminal in its middle.
"""
struct SinglePhaseTransformer <: TerminalBlock
    voltages::Vector{Float64}
    resistances::Vector{Float64}
    leakages::Vector{Float64}
    centre_tap::Bool
    magnetising_inductance::Float64
    core_resistance::Float64
    function SinglePhaseTransformer(voltages, resistances, leakages, more...)
        T = SinglePhaseTransformer
        2 <= length(voltages) <= 6 ||
            refuse(T, "\"voltages\" has to list 2 to 6 windings, not $(length(voltages)).")
        length(voltages) == length(resistances) == length(leakages) ||
            refuse(T, "\"voltages\", \"resistances\" and \"leakages\" need one number for each winding.")
        return new(voltages, resistances, leakages, more...)
    end
end
function settings(::Type{<:SinglePhaseTransformer})
    [Setting("voltages", :numbers, [200.0, 100.0]; unit = "V",
         help = "Rated voltage of each winding, 2 to 6 of them. They only set the ratios",
         POSITIVE...);
     Setting("resistances", :numbers, [0.1, 0.025]; unit = "Ω",
         help = "Resistance of each winding, may be 0", NONNEGATIVE...);
     Setting("leakages", :numbers, [1e-3, 2.5e-4]; unit = "H",
         help = "Leakage inductance of each winding, may be 0", NONNEGATIVE...);
     Setting("centre_tap", :flag, false;
         help = "Gives the second winding a terminal c2 in its middle. Each half has half of its voltage, resistance and leakage");
     CORE_SETTINGS]
end
function about(::Type{<:SinglePhaseTransformer})
    About("Transformer"; group = "Transformers",
        help = "Two to six windings on one core. Winding k lies between pk and nk, and all p have the same polarity. Currents count into the p terminals. The core does not saturate.",
        source = TRANSFORMER_SOURCE, symbol = "transformer")
end
function terminals(b::SinglePhaseTransformer)
    names = ["$q$k" for k in eachindex(b.voltages) for q in ("p", "n")]
    b.centre_tap && insert!(names, 4, "c2")
    return names
end
"The windings after the first one: number, node p, node n and share of its winding."
function secondaries(b::SinglePhaseTransformer)
    more(k) = 2k - 1 + b.centre_tap
    list = [("$k", more(k), more(k) + 1, k, 1.0) for k in 3:length(b.voltages)]
    b.centre_tap || return [("2", 3, 4, 2, 1.0); list]
    return [("2", 3, 4, 2, 0.5); ("2b", 4, 5, 2, 0.5); list]
end
function assembly(b::SinglePhaseTransformer)
    q = Assembly(b)
    m = core!(q, b, 1, 2, b.resistances[1], b.leakages[1])
    for (name, p, n, k, share) in secondaries(b)
        x = impedance!(q, "leakage$name", ammeter!(q, "current$name", p),
            share * b.resistances[k], share * b.leakages[k])
        add!(q, Circuits.transformer("winding$name", m, 2, x, n,
            b.voltages[1] / (share * b.voltages[k])))
    end
    return q
end
parts(b::SinglePhaseTransformer) = assembly(b).list
function measures(b::SinglePhaseTransformer)
    list = Pair{String, Tuple{Int, Symbol, String}}[]
    for name in ["1"; first.(secondaries(b))]
        where_ = name == "2b" ? "c2, into the second half of its winding" : "p$name"
        push!(list, "current$name" => (at(b, "current$name"), :i, "Current into $where_"))
    end
    push!(list, "core_voltage" => (at(b, "winding2"), :v, CORE_VOLTAGE))
    b.magnetising_inductance > 0 &&
        push!(list, "magnetising_current" => (at(b, "core"), :i, CORE_CURRENT))
    return list
end

"""
A transformer whose second winding has several taps, one of which is in use.
"""
struct TapChangingTransformer <: TerminalBlock
    voltage1::Float64
    voltage2::Float64
    taps::Vector{Float64}
    resistance::Float64
    leakage::Float64
    switch_resistance::Float64
    magnetising_inductance::Float64
    core_resistance::Float64
    function TapChangingTransformer(v1, v2, taps, more...)
        1 <= length(taps) <= 33 && all(>(0), taps) && issorted(taps) && allunique(taps) ||
            refuse(TapChangingTransformer,
                "\"taps\" has to list 1 to 33 numbers above 0, each one larger than the one before.")
        return new(v1, v2, taps, more...)
    end
end
function settings(::Type{<:TapChangingTransformer})
    [Setting("voltage1", :number, 200.0; unit = "V",
         help = "Rated voltage of the first winding", POSITIVE...);
     Setting("voltage2", :number, 100.0; unit = "V",
         help = "Voltage of the second winding at a tap with the value 1", POSITIVE...);
     Setting("taps", :numbers, [0.9, 1.0, 1.1];
         help = "Turns in use at each tap, as a part of the rated turns, in rising order",
         POSITIVE...);
     Setting("resistance", :number, 0.05; unit = "Ω",
         help = "Resistance of both windings together, seen from the second one, may be 0",
         NONNEGATIVE...);
     Setting("leakage", :number, 5e-4; unit = "H",
         help = "Leakage inductance of both windings together, seen from the second one, may be 0",
         NONNEGATIVE...);
     Setting("switch_resistance", :number, 0.0; unit = "Ω",
         help = "Resistance of the contact at a tap. Above 0, two taps may be closed at once",
         NONNEGATIVE...);
     CORE_SETTINGS]
end
function about(::Type{<:TapChangingTransformer})
    About("Transformer with taps"; group = "Transformers",
        help = "The gates choose the tap of the second winding that is in use, and so its voltage. One gate is on at a time, and the current passes from one tap to the next without a gap if both gates change at once. Then the current of the first winding jumps, so a coil in front of it needs a core resistance as another path. For taps on the side of the supply, turn the block round.",
        source = TRANSFORMER_SOURCE, symbol = "tap_transformer")
end
terminals(::TapChangingTransformer) = ["p1", "n1", "p2", "n2"]
function inports(b::TapChangingTransformer)
    [gates(length(b.taps), "One for each tap, the lowest first. On above one half")]
end
function assembly(b::TapChangingTransformer)
    q = Assembly(b)
    m = core!(q, b, 1, 2, 0.0, 0.0)
    x = impedance!(q, "leakage2", ammeter!(q, "current2", 3), b.resistance, b.leakage)
    below, turns = 4, 0.0
    for (k, tap) in enumerate(b.taps)
        here = node!(q)
        add!(q, Circuits.transformer("winding$k", m, 2, here, below,
            b.voltage1 / (b.voltage2 * (tap - turns))))
        add!(q, Circuits.switch("tap$k", x, here; gate = k, r = b.switch_resistance))
        below, turns = here, tap
    end
    return q
end
parts(b::TapChangingTransformer) = assembly(b).list
function measures(b::TapChangingTransformer)
    list = ["current1" => (at(b, "current1"), :i, "Current into p1"),
        "current2" => (at(b, "current2"), :i, "Current into p2"),
        "core_voltage" => (at(b, "winding1"), :v, CORE_VOLTAGE)]
    b.magnetising_inductance > 0 &&
        push!(list, "magnetising_current" => (at(b, "core"), :i, CORE_CURRENT))
    return list
end
