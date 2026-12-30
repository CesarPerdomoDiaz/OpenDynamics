# Switch, breaker and fault in three phases.

const POLES = Setting("poles", :choice, "together"; options = ["together", "one by one"],
    help = "One gate for all three poles, or one for each")
const CONTACT = Setting("resistance", :number, 0.0; unit = "Ω",
    help = "Resistance of a closed pole, may be 0", NONNEGATIVE...)

"A block with three poles from side 1 to side 2 and the setting \"poles\"."
abstract type ThreePoles <: TerminalBlock end
terminals(::ThreePoles) = SIDES
function inports(b::ThreePoles)
    b.poles == "together" && return [Port("gate"; help = "Closed above one half")]
    return [gates(3, "One for each pole, a, b, c. Closed above one half")]
end
gate_of(b::ThreePoles, k) = b.poles == "together" ? 1 : k

"""
Three switches that open and close at once.
"""
struct ThreePhaseSwitch <: ThreePoles
    poles::String
    resistance::Float64
end
settings(::Type{<:ThreePhaseSwitch}) = [POLES, CONTACT]
function about(::Type{<:ThreePhaseSwitch})
    About("Three-phase switch"; group = "Switches",
        help = "Joins side 1 and side 2 while its gate is on. It opens at once, so the current of a coil needs another path then. To open at the zero of the current, take the three-phase breaker.",
        source = "Kirchhoff's laws: a closed contact is a resistance, an open one carries no current",
        symbol = "three_phase_switch")
end
function parts(b::ThreePhaseSwitch)
    [Circuits.switch(
         "contact_$(PHASES[k])", k, k + 3; gate = gate_of(b, k), r = b.resistance)
     for k in 1:3]
end
function measures(::ThreePhaseSwitch)
    ["voltage" => ([1, 2, 3], :v, ACROSS), "current" => ([1, 2, 3], :i, THROUGH)]
end

"""
Three poles that open when their currents pass zero.
"""
struct ThreePhaseBreaker <: ThreePoles
    poles::String
    resistance::Float64
end
settings(::Type{<:ThreePhaseBreaker}) = [POLES, CONTACT]
function about(::Type{<:ThreePhaseBreaker})
    About("Three-phase breaker"; group = "Switches",
        help = "Closed while its gate is on. When the gate goes off, each pole opens at the next zero of its own current, as the arc in a breaker ends there. The voltage of the arc is left out, so it cannot interrupt a direct current.",
        source = "A. Greenwood, Electrical Transients in Power Systems: interruption of the current at its zero",
        symbol = "three_phase_breaker")
end
function parts(b::ThreePhaseBreaker)
    q = Assembly(b)
    for (k, m) in enumerate(ammeters!(q, "current", 1:3))
        until_zero!(q, m, k + 3, b.resistance; gate = gate_of(b, k),
            name = "contact_$(PHASES[k])_")
    end
    return q.list
end
function measures(b::ThreePhaseBreaker)
    ["voltage" => (three(parts(b), "contact", "_forward"), :v, ACROSS),
        "current" => ([1, 2, 3], :i, THROUGH)]
end

"""
A fault between phases, or from phases to earth, while its gate is on.
"""
struct ThreePhaseFault <: TerminalBlock
    phases::String
    earth::Bool
    resistance::Float64
    earth_resistance::Float64
    clears::String
    function ThreePhaseFault(phases, earth, more...)
        length(phases) > 1 || earth ||
            refuse(ThreePhaseFault, "a fault of one phase needs \"earth\".")
        return new(phases, earth, more...)
    end
end
function settings(::Type{<:ThreePhaseFault})
    [
        Setting(
            "phases", :choice, "abc"; options = ["a", "b", "c", "ab", "bc", "ca", "abc"],
            help = "The phases that take part"),
        Setting("earth", :flag, true;
            help = "The fault reaches earth, and the block has a terminal n for it"),
        Setting("resistance", :number, 0.01; unit = "Ω",
            help = "Resistance of the fault in each phase. It may be 0 where no capacitor is shorted",
            NONNEGATIVE...),
        Setting("earth_resistance", :number, 0.0; unit = "Ω",
            help = "Resistance from the common point of the fault to n, may be 0", NONNEGATIVE...),
        Setting("clears", :choice, "at zero"; options = ["at zero", "at once"],
            help = "When the fault ends after its gate has gone off: in each phase when its current passes zero, as an arc does, or at once. At once needs another path for the current of any coil")]
end
function about(::Type{<:ThreePhaseFault})
    About("Three-phase fault"; group = "Switches",
        help = "Joins the chosen phases with each other while its gate is on, and with n if the fault reaches earth. All seven choices of phases are possible; one phase alone needs earth.",
        source = "$GRAINGER: unsymmetrical faults through impedances", symbol = "three_phase_fault")
end
terminals(b::ThreePhaseFault) = b.earth ? ["a", "b", "c", "n"] : ["a", "b", "c"]
function inports(::ThreePhaseFault)
    [Port("gate"; help = "The fault begins when it rises above one half")]
end
function parts(b::ThreePhaseFault)
    q = Assembly(b)
    m = ammeters!(q, "current", 1:3)
    chosen = [k for k in 1:3 if occursin(PHASES[k], b.phases)]
    function contact!(k, to)
        b.clears == "at zero" ?
        until_zero!(q, m[k], to, b.resistance; name = "contact_$(PHASES[k])_") :
        add!(q, Circuits.switch(
            "contact_$(PHASES[k])", m[k], to; gate = 1, r = b.resistance))
    end
    if b.earth
        common = ammeter_to!(q, "earth_current", 4)
        if b.earth_resistance > 0
            x = node!(q)
            add!(q, Circuits.resistor("earth_resistance", x, common, b.earth_resistance))
            common = x
        end
        foreach(k -> contact!(k, common), chosen)
    elseif length(chosen) == 2
        # one current, so one contact
        i, j = chosen
        contact!(i, impedance!(q, "other", m[j], b.resistance, 0.0))
    else
        common = node!(q)
        foreach(k -> contact!(k, common), chosen)
    end
    return q.list
end
function measures(b::ThreePhaseFault)
    list = Pair{String, Tuple}["current" => ([1, 2, 3], :i, INTO)]
    b.earth &&
        push!(list, "earth_current" => (4, :i, "Current of the fault to earth, out of n"))
    return list
end
