# Magnetic circuits. The potential is the magnetomotive force and the flow the rate of the flux, so
# their product is a power. A reluctance R then stores energy: its flux is F / R, and the rate of the
# flux is the rate of F divided by R, which is a capacitor with the value 1 / R. A winding is a
# gyrator. Saturation is left out: the network needs nonlinear parts for that.
#
# Fluxes begin at the values of the settings. The rate of the flux adds up to zero at every joint;
# that the fluxes do, too, is up to the values at the start.

const VACUUM = 4e-7pi          # permeability of the vacuum in H/m
const KIRTLEY = "J. L. Kirtley Jr., class notes of 6.061, chapter 6: Magnetic Circuit Analog to Electric Circuits, MIT OpenCourseWare"
const FLUX_TUBES = "documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Magnetic.FluxTubes.Basic"
const POLES = ["south", "north"]
const START_FLUX = Setting("start_flux", :number, 0.0; unit = "V*s",
    help = "Flux at the start. The same for all parts in a row. If a magnet is in the circuit, the flux that it drives there; from 0 the flux would have to build up first, or is refused where nothing holds it back")

"""
The flux in a part, from its magnetomotive force, and the source that stands for a magnet.
"""
struct FluxOfPart <: SignalBlock
    permeance::Float64
    area::Float64
    magnet::Float64
end
function settings(::Type{<:FluxOfPart})
    [
        Setting(
            "permeance", :number, 1e-6; unit = "H", help = "Flux per ampere", POSITIVE...),
        Setting("area", :number, 1e-4; unit = "m²",
            help = "Area that the flux passes, 0 if it is not known", NONNEGATIVE...),
        Setting(
            "magnet", :number, 0.0; unit = "A", help = "Magnetomotive force of a magnet")]
end
function about(::Type{<:FluxOfPart})
    About("Flux of a magnetic part"; group = "Magnetism", help = "Flux and flux density.",
        source = KIRTLEY)
end
function inports(::FluxOfPart)
    [Port("inner_mmf"; unit = "A", help = "Magnetomotive force along the part")]
end
function outports(b::FluxOfPart)
    ports = [Port("flux"; unit = "V*s", help = "Flux through the part")]
    b.area > 0 && push!(ports, Port("flux_density"; unit = "T", help = "Flux per area"))
    b.magnet > 0 &&
        push!(ports, Port("magnet"; unit = "A", help = "Magnetomotive force of the magnet"))
    return ports
end
function outputs!(y, b::FluxOfPart, x, z, u, t)
    y[1][] = b.permeance * u[1][]
    b.area > 0 && (y[2][] = b.permeance * u[1][] / b.area)
    b.magnet > 0 && (y[end][] = b.magnet)
    return nothing
end

"""
A piece of iron, an air gap, or a path of stray flux.
"""
struct Reluctance <: TerminalBlock
    given_by::String
    reluctance::Float64
    length::Float64
    area::Float64
    relative_permeability::Float64
    start_flux::Float64
end
const PATH = [
    Setting("length", :number, 0.01; unit = "m", help = "Length of the way of the flux",
        POSITIVE...),
    Setting("area", :number, 1e-4; unit = "m²", help = "Area that the flux passes",
        POSITIVE...)]
function settings(::Type{<:Reluctance})
    [Setting("given_by", :choice, "geometry"; options = ["value", "geometry"],
         help = "Value: the reluctance itself. Geometry: length / (permeability · area). Settings that are not needed have no effect");
     Setting("reluctance", :number, 1e6; unit = "1/H",
         help = "Magnetomotive force per flux, for \"value\"", POSITIVE...);
     PATH;
     Setting("relative_permeability", :number, 1.0;
         help = "Permeability compared with the vacuum: 1 for an air gap, some thousands for iron",
         POSITIVE...);
     START_FLUX]
end
function about(::Type{<:Reluctance})
    About("Core or air gap"; group = "Magnetism",
        help = "The flux is proportional to the magnetomotive force. For iron, for an air gap and for stray flux. Saturation, hysteresis and the wider field around a gap are left out.",
        source = "$KIRTLEY, sections 3.3 and 3.4: R = length / (permeability · area)",
        symbol = "magnetic_path")
end
"The reluctance in 1/H, however it is given."
function reluctance(b::Reluctance)
    b.given_by == "value" && return b.reluctance
    return b.length / (VACUUM * b.relative_permeability * b.area)
end
terminals(::Reluctance) = ["a", "b"]
kinds(::Reluctance) = [:magnetic, :magnetic]
function parts(b::Reluctance)
    R = reluctance(b)
    return [Circuits.capacitor("", 1, 2, 1 / R; x0 = R * b.start_flux)]
end
function measures(::Reluctance)
    ["inner_mmf" => (1, :mmf, "Magnetomotive force from a to b"),
        "flux_rate" => (1, :flux_rate, "Rate of the flux from a to b")]
end
function behaviour(b::Reluctance)
    FluxOfPart(1 / reluctance(b), b.given_by == "value" ? 0.0 : b.area, 0.0)
end

"""
A magnet with a straight line between flux density and field.
"""
struct PermanentMagnet <: TerminalBlock
    remanence::Float64
    length::Float64
    area::Float64
    relative_permeability::Float64
    start_flux::Float64
end
function settings(::Type{<:PermanentMagnet})
    [Setting("remanence", :number, 1.2; unit = "T",
         help = "Flux density of the magnet while its poles are joined by iron", POSITIVE...);
     PATH;
     Setting("relative_permeability", :number, 1.05;
         help = "Slope of its line compared with the vacuum, a little above 1 for strong magnets",
         POSITIVE...);
     START_FLUX]
end
function about(::Type{<:PermanentMagnet})
    About("Permanent magnet"; group = "Magnetism",
        help = "Drives flux out of its north pole. It is a source of magnetomotive force with its own reluctance in a row. It cannot lose its magnetism.",
        source = "B = remanence + µ0·µr·H along the magnet, so F = remanence·length/(µ0·µr) behind R = length/(µ0·µr·area). Reluctance: $KIRTLEY, section 3.3",
        symbol = "permanent_magnet")
end
"Its magnetomotive force without flux, and its reluctance."
function magnet_line(b::PermanentMagnet)
    k = b.length / (VACUUM * b.relative_permeability)
    return b.remanence * k, k / b.area
end
terminals(::PermanentMagnet) = POLES
kinds(::PermanentMagnet) = [:magnetic, :magnetic]
function parts(b::PermanentMagnet)
    _, R = magnet_line(b)
    return [Circuits.capacitor("body", 1, 3, 1 / R; x0 = R * b.start_flux),
        Circuits.source("magnet", 2, 3; input = 3)]
end
steady(::PermanentMagnet) = [3]
function measures(::PermanentMagnet)
    ["inner_mmf" => (1, :mmf, "Magnetomotive force that its own reluctance takes"),
        "flux_rate" => (1, :flux_rate, "Rate of the flux out of the north pole")]
end
function behaviour(b::PermanentMagnet)
    F, R = magnet_line(b)
    return FluxOfPart(1 / R, b.area, F)
end

"""
Turns of wire around a core: the change between electricity and magnetism.
"""
struct Winding <: TerminalBlock
    turns::Float64
    resistance::Float64
end
function settings(::Type{<:Winding})
    [Setting("turns", :number, 100.0; help = "Number of turns", POSITIVE...),
        Setting("resistance", :number, 0.0; unit = "Ω", help = "Resistance of the wire",
            NONNEGATIVE...)]
end
function about(::Type{<:Winding})
    About("Winding on a core"; group = "Magnetism",
        help = "Changes current into magnetomotive force and the rate of the flux into voltage. A current into p drives flux out of the north end. Several windings on one core make a transformer.",
        source = "F = turns·i and v = turns·dΦ/dt: $KIRTLEY, sections 3.2 and 4",
        symbol = "winding")
end
terminals(::Winding) = ["p", "n", "south", "north"]
kinds(::Winding) = [:electric, :electric, :magnetic, :magnetic]
function parts(b::Winding)
    q = Assembly(b)
    from = 1
    if b.resistance > 0
        from = node!(q)
        add!(q, Circuits.resistor("resistance", 1, from, b.resistance))
    end
    add!(q, Circuits.gyrator("turns", from, 2, 3, 4, b.turns))
    return q.list
end
function measures(b::Winding)
    k = b.resistance > 0 ? 2 : 1
    return ["current" => (k, :i, "Current from p to n"),
        "induced_voltage" =>
            (k, :v, "Voltage of the turns, without that of the resistance")]
end

"""
Currents that a changing flux drives in the core itself.
"""
struct EddyCurrents <: TerminalBlock
    given_by::String
    conductance::Float64
    resistivity::Float64
    path_length::Float64
    path_area::Float64
end
function settings(::Type{<:EddyCurrents})
    [
        Setting("given_by", :choice, "value"; options = ["value", "geometry"],
            help = "Value: the conductance itself. Geometry: area / (resistivity · length) of the path of the current"),
        Setting("conductance", :number, 100.0; unit = "S",
            help = "Conductance of the core as one shorted turn, for \"value\"", POSITIVE...),
        Setting(
            "resistivity", :number, 1e-7; unit = "Ω·m", help = "Resistivity of the core",
            POSITIVE...),
        Setting("path_length", :number, 0.05; unit = "m",
            help = "Average length of the way of the current around the flux", POSITIVE...),
        Setting("path_area", :number, 1e-4; unit = "m²",
            help = "Area that this current passes", POSITIVE...)]
end
function about(::Type{<:EddyCurrents})
    About("Eddy currents"; group = "Magnetism",
        help = "Slows down a changing flux and turns its power into heat, like a shorted turn around the core. In a row with the core.",
        source = "F = conductance·dΦ/dt, conductance = area/(resistivity·length): $FLUX_TUBES, EddyCurrent",
        symbol = "eddy_currents")
end
function conductance(b::EddyCurrents)
    b.given_by == "value" ? b.conductance : b.path_area / (b.resistivity * b.path_length)
end
terminals(::EddyCurrents) = ["a", "b"]
kinds(::EddyCurrents) = [:magnetic, :magnetic]
parts(b::EddyCurrents) = [Circuits.resistor("", 1, 2, conductance(b))]
function measures(::EddyCurrents)
    ["mmf" => (1, :mmf, "Magnetomotive force from a to b, the same as the eddy current"),
        "flux_rate" => (1, :flux_rate, "Rate of the flux from a to b")]
end

"""
The point of a magnetic circuit from which magnetomotive forces are counted.
"""
struct MagneticGround <: TerminalBlock end
function about(::Type{<:MagneticGround})
    About("Magnetic ground"; group = "Magnetism",
        help = "The point from which magnetomotive forces are counted. Every magnetic circuit needs one, anywhere. No flux goes through it.",
        source = "Definition: magnetomotive force = 0", symbol = "magnetic_ground")
end
terminals(::MagneticGround) = ["a"]
kinds(::MagneticGround) = [:magnetic]
parts(::MagneticGround) = [Circuits.transformer("", 1, 0, 0, 0, 1.0)]
function measures(::MagneticGround)
    ["flux_rate" => (1, :flux_rate, "Rate of the flux into the ground")]
end

"""
A magnetomotive force that is given by a signal.
"""
struct MmfSource <: TerminalBlock
    steady::Bool
end
settings(::Type{<:MmfSource}) = [STEADY]
function about(::Type{<:MmfSource})
    About("Source of magnetomotive force"; group = "Magnetism",
        help = "The input is the magnetomotive force that drives flux out of the north end: a winding whose current is known.",
        source = "Definition: magnetomotive force = input", symbol = "mmf_source")
end
terminals(::MmfSource) = POLES
kinds(::MmfSource) = [:magnetic, :magnetic]
function inports(::MmfSource)
    [Port("mmf"; unit = "A", help = "Magnetomotive force, turns times current")]
end
parts(::MmfSource) = [Circuits.source("", 2, 1; input = 1)]
steady(b::MmfSource) = b.steady ? [1] : Int[]
function measures(::MmfSource)
    ["back_flux_rate" => (1, :flux_rate, "Rate of the flux into the north end")]
end

"""
A flux that is given by a signal, by its rate.
"""
struct FluxSource <: TerminalBlock
    start_flux::Float64
end
settings(::Type{<:FluxSource}) = [START_FLUX]
function about(::Type{<:FluxSource})
    About("Source of flux"; group = "Magnetism",
        help = "The input is the rate of the flux out of the north end: a single turn whose voltage is known. With the input 0 the flux keeps its value.",
        source = "Definition: rate of the flux = input", symbol = "flux_source")
end
terminals(::FluxSource) = POLES
kinds(::FluxSource) = [:magnetic, :magnetic]
function inports(::FluxSource)
    [Port("flux_rate"; unit = "V", help = "Rate of the flux out of the north end")]
end
parts(::FluxSource) = [Circuits.currentsource("", 1, 2; input = 1)]
function measures(::FluxSource)
    ["back_mmf" => (1, :mmf, "Magnetomotive force from south to north")]
end
behaviour(b::FluxSource) = PassedBy("flux", b.start_flux)

"""
A meter for magnetomotive force and flux.
"""
struct MagneticMeter <: TerminalBlock
    start_flux::Float64
end
settings(::Type{<:MagneticMeter}) = [START_FLUX]
function about(::Type{<:MagneticMeter})
    About("Magnetic meter"; group = "Magnetism",
        help = "Measures the flux from a to b, its rate, and the magnetomotive force against the magnetic ground. The flux is summed up from its rate, so it needs the right value at the start.",
        source = "Definition: flux = ∫ rate dt", symbol = "magnetic_meter")
end
terminals(::MagneticMeter) = ["a", "b"]
kinds(::MagneticMeter) = [:magnetic, :magnetic]
parts(b::MagneticMeter) = meter(b)
behaviour(b::MagneticMeter) = PassedBy("flux", b.start_flux)
function measures(::MagneticMeter)
    ["mmf" => (1, :mmf, "Magnetomotive force against the magnetic ground"),
        "flux_rate" => (2, :flux_rate, "Rate of the flux from a to b")]
end
