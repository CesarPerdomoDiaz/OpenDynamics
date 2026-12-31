# Piezo actuators. All of them are linear, so parts of the network describe them completely:
#
#     force  = coupling · voltage - stiffness · stroke
#     charge = coupling · stroke + clamped capacitance · voltage
#
# The coupling is a gyrator, because the force is a flow and the voltage a potential. Beside its
# mechanical side stands a spring, beside its electric side a capacitor. A data sheet gives the
# capacitance while the actuator is free to move. The clamped one is smaller by stiffness · (stroke
# per volt)².

const PIEZO_LAW = "Linear piezoelectric equations S = s·T + d·E and D = d·T + ε·E, printed under \"Piezoelectricity\" in Wikipedia"
const PIEZO_SYSTEMS = "Piezo Systems, Inc., Introduction to Piezo Transducers, catalog 8 (2011)"
const PIEZO_VACUUM = 8.8541878128e-12       # permittivity of the vacuum in F/m
const PIEZO_COMMON = [
    Setting("lead_resistance", :number, 1.0; unit = "Ω", NONNEGATIVE...,
        help = "Resistance of the wires. Without it, only a source that changes in steps may be joined directly"),
    Setting("damping", :number, 0.0; unit = "N·s/m", NONNEGATIVE...,
        help = "Friction inside, per speed")]

"The parts between p, n, a and b: the coupling is force per volt."
function piezo(b, stiffness, coupling, clamped)
    q = Assembly(b)
    from = ammeter!(q, "input", 1)
    if b.lead_resistance > 0
        m = node!(q)
        add!(q, Circuits.resistor("leads", from, m, b.lead_resistance))
        from = m
    end
    rod = ammeter!(q, "load", 3)
    add!(q, Circuits.capacitor("clamped", from, 2, clamped))
    add!(q, Circuits.gyrator("coupling", from, 2, rod, 4, 1 / coupling))
    add!(q, Circuits.inductor("spring", rod, 4, 1 / stiffness))
    b.damping > 0 && add!(q, Circuits.resistor("damper", rod, 4, 1 / b.damping))
    return q.list
end
function piezo_measures(b, effort)
    k = b.lead_resistance > 0 ? 3 : 2
    return ["current" => (1, :i, "Current into p"),
        "inner_voltage" => (k + 1, :v, "Voltage of the ceramic, without that of the leads"),
        (effort === :torque ? "torque" : "force") => (k, effort,
            "Pushes a and b apart if positive: the flow from a to b")]
end
"Stiffness, coupling and clamped capacitance from what a data sheet says."
function piezo_values(T, stroke, force, voltage, capacitance)
    stiffness, coupling = force / stroke, force / voltage
    clamped = capacitance - coupling * stroke / voltage
    clamped > 0 || refuse(T,
        "the capacitance is too small for the work that the actuator could do, $(round(force * stroke / 2; sigdigits = 3)) J.",
        "It has to be above force · stroke / voltage².")
    return stiffness, coupling, clamped
end
function piezo_sheet(stroke, force, voltage, capacitance)
    [
        Setting("free_stroke", :number, stroke; unit = "m", POSITIVE...,
            help = "Stroke at the rated voltage without a load"),
        Setting("blocking_force", :number, force; unit = "N", POSITIVE...,
            help = "Force at the rated voltage if nothing can move"),
        Setting("rated_voltage", :number, voltage; unit = "V", POSITIVE...,
            help = "Voltage for these two values"),
        Setting("capacitance", :number, capacitance; unit = "F", POSITIVE...,
            help = "Capacitance while it is free to move")]
end
const PIEZO_MATERIAL = [
    Setting("strain_per_field", :number, 5e-10; unit = "m/V", POSITIVE...,
        help = "Piezoelectric coefficient of the material: d33 for a stack, the size of d31 for a bender"),
    Setting("elastic_modulus", :number, 5e10; unit = "Pa", POSITIVE...,
        help = "Stress per strain while the electrodes are joined"),
    Setting("relative_permittivity", :number, 2000.0; POSITIVE...,
        help = "Permittivity compared with the vacuum, without a load")]
function given_by(options)
    Setting("given_by", :choice, "data sheet"; options,
        help = "Data sheet: free stroke, blocking force and capacitance. Material: size and constants of the ceramic. Settings that are not needed have no effect")
end

"""
Many thin layers of piezo ceramic on top of each other.
"""
struct PiezoStack <: TerminalBlock
    given_by::String
    free_stroke::Float64
    blocking_force::Float64
    rated_voltage::Float64
    capacitance::Float64
    layers::Int
    layer_thickness::Float64
    area::Float64
    strain_per_field::Float64
    elastic_modulus::Float64
    relative_permittivity::Float64
    lead_resistance::Float64
    damping::Float64
    function PiezoStack(first_, more...)
        b = new(first_, more...)
        piezo_values(b)
        return b
    end
end
function settings(::Type{<:PiezoStack})
    [given_by(["data sheet", "material"]); piezo_sheet(2e-5, 1000.0, 100.0, 5e-6);
     Setting("layers", :whole, 200; smallest = 1.0, help = "Number of layers");
     Setting("layer_thickness", :number, 1e-4; unit = "m", help = "Thickness of a layer",
         POSITIVE...);
     Setting("area", :number, 2.5e-5; unit = "m²", help = "Area of a layer", POSITIVE...);
     PIEZO_MATERIAL; PIEZO_COMMON]
end
function about(::Type{<:PiezoStack})
    About("Piezo stack"; group = "Actuators",
        help = "Gets longer with the voltage and pushes a and b apart. Pressed together, it gives charge. Its mass is left out; put one at the rod. Hysteresis and creep are left out, too.",
        source = "$PIEZO_LAW, for layers in a row for the force and side by side for the voltage. Free stroke and blocking force: $PIEZO_SYSTEMS, figures 7 and 8",
        symbol = "piezo_stack")
end
function piezo_values(b::PiezoStack)
    b.given_by == "data sheet" && return piezo_values(PiezoStack, b.free_stroke,
        b.blocking_force, b.rated_voltage, b.capacitance)
    stroke = b.layers * b.strain_per_field            # for one volt
    stiffness = b.elastic_modulus * b.area / (b.layers * b.layer_thickness)
    C = b.layers * PIEZO_VACUUM * b.relative_permittivity * b.area / b.layer_thickness
    return piezo_values(PiezoStack, stroke, stiffness * stroke, 1.0, C)
end
const PIEZO_ENDS = ["p", "n", "a", "b"]
terminals(::PiezoStack) = PIEZO_ENDS
kinds(::PiezoStack) = [:electric, :electric, :translation, :translation]
parts(b::PiezoStack) = piezo(b, piezo_values(b)...)
measures(b::PiezoStack) = piezo_measures(b, :force)

"""
Two strips of piezo ceramic, one of which gets longer while the other gets shorter.
"""
struct PiezoBender <: TerminalBlock
    given_by::String
    free_stroke::Float64
    blocking_force::Float64
    rated_voltage::Float64
    capacitance::Float64
    connection::String
    length::Float64
    width::Float64
    thickness::Float64
    strain_per_field::Float64
    elastic_modulus::Float64
    relative_permittivity::Float64
    lead_resistance::Float64
    damping::Float64
    function PiezoBender(first_, more...)
        b = new(first_, more...)
        piezo_values(b)
        return b
    end
end
function settings(::Type{<:PiezoBender})
    [given_by(["data sheet", "material"]); piezo_sheet(5e-4, 0.5, 60.0, 1e-7);
     Setting("connection", :choice, "parallel"; options = ["parallel", "series"],
         help = "Parallel: each strip gets the whole voltage. Series: half of it");
     Setting("length", :number, 0.03; unit = "m", help = "Free length", POSITIVE...);
     Setting("width", :number, 0.01; unit = "m", help = "Width", POSITIVE...);
     Setting(
         "thickness", :number, 5e-4; unit = "m", help = "Thickness of both strips together",
         POSITIVE...);
     map(PIEZO_MATERIAL, (2e-10, 6e10, 2000.0)) do s, v
         Setting(s.name, s.kind, v, s.unit, s.help, s.smallest, s.largest, s.options)
     end;
     PIEZO_COMMON]
end
function about(::Type{<:PiezoBender})
    About("Piezo bender"; group = "Actuators",
        help = "Held at one end, it bends with the voltage and moves its tip far, but with little force. The tip moves against the holder: b against a. Its mass, hysteresis and creep are left out. From the material, the capacitance is that of the plates, without the small part that bending adds or takes.",
        source = "Tip of a bender: $PIEZO_SYSTEMS, X = 3·L²·V·d31/T² in parallel and half of it in series. Stiffness of a beam held at one end, E·W·T³/(4·L³). The rest follows from $PIEZO_LAW",
        symbol = "piezo_bender")
end
function piezo_values(b::PiezoBender)
    b.given_by == "data sheet" && return piezo_values(PiezoBender, b.free_stroke,
        b.blocking_force, b.rated_voltage, b.capacitance)
    L, W, T = b.length, b.width, b.thickness
    side = b.connection == "parallel" ? 1.0 : 0.5
    stroke = 3side * L^2 * b.strain_per_field / T^2           # for one volt
    stiffness = b.elastic_modulus * W * T^3 / (4L^3)
    C = 4side^2 * PIEZO_VACUUM * b.relative_permittivity * W * L / T
    return piezo_values(PiezoBender, stroke, stiffness * stroke, 1.0, C)
end
terminals(::PiezoBender) = PIEZO_ENDS
kinds(::PiezoBender) = [:electric, :electric, :translation, :translation]
parts(b::PiezoBender) = piezo(b, piezo_values(b)...)
measures(b::PiezoBender) = piezo_measures(b, :force)

"""
A piezo actuator that turns something by a small angle.
"""
struct PiezoRotor <: TerminalBlock
    free_angle::Float64
    blocking_torque::Float64
    rated_voltage::Float64
    capacitance::Float64
    lead_resistance::Float64
    damping::Float64
    function PiezoRotor(first_, more...)
        b = new(first_, more...)
        piezo_values(b)
        return b
    end
end
function settings(::Type{<:PiezoRotor})
    sheet = piezo_sheet(2e-3, 0.5, 100.0, 1e-6)
    return [
        Setting("free_angle", :number, 2e-3; unit = "rad", POSITIVE...,
            help = "Angle at the rated voltage without a load"),
        Setting("blocking_torque", :number, 0.5; unit = "N·m", POSITIVE...,
            help = "Torque at the rated voltage if nothing can turn"),
        sheet[3], sheet[4], PIEZO_COMMON[1],
        Setting("damping", :number, 0.0; unit = "N·m·s/rad", NONNEGATIVE...,
            help = "Friction inside, per speed")]
end
function about(::Type{<:PiezoRotor})
    About("Piezo actuator that turns"; group = "Actuators",
        help = "Turns b against a by a small angle in proportion to the voltage, such as a tilting table. A motor that walks round in many small steps is something else.",
        source = "The same equations as for a stack, with torque and angle. $PIEZO_LAW",
        symbol = "piezo_rotor")
end
function piezo_values(b::PiezoRotor)
    piezo_values(
        PiezoRotor, b.free_angle, b.blocking_torque, b.rated_voltage, b.capacitance)
end
terminals(::PiezoRotor) = PIEZO_ENDS
kinds(::PiezoRotor) = [:electric, :electric, :rotation, :rotation]
parts(b::PiezoRotor) = piezo(b, piezo_values(b)...)
measures(b::PiezoRotor) = piezo_measures(b, :torque)
