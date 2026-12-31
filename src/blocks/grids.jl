# Grids for studies with phasors. These blocks exist only on the canvas: the compiler collects them into one network of the
# electrical library (src/grids.jl). Impedances are in per unit on the base power of the study, powers in MW and Mvar.

let cat = "Grids with phasors", bare = prm -> Pair{Symbol, Vector{Float64}}[]
    register_block!(BlockDef(; type = "grid.bus", title = "Bus", category = cat,
        shape = "bus", role = :bus, traits = Dict{Symbol, Any}(:grid => :bus),
        doc = "A place in a grid with one voltage. Join lines, transformers, machines and loads to it. The load flow shows its voltage.",
        params = faultparams(), runtime = bare,
        ports = prm -> (
            [gridpin();
             [port(q; hidden = true, width = 0, unit = "pu") for q in GRIDVALUES]],
            [port(:v; label = "voltage", unit = "pu", probe = true, doc = "Its size"),
                port(:angle; label = "angle", unit = "deg", probe = true,
                    doc = "Against axes that turn with the rated frequency"),
                port(:v2; label = "negative sequence", unit = "pu", probe = true,
                    doc = "Voltage of the negative sequence, during faults of one or two phases"),
                port(:v0; label = "zero sequence", unit = "pu", probe = true)]),
        out = function (b, q)
            value(name) = u(b, name, b.prm[:number])
            q === :angle &&
                return Any[:($(rad2deg)($(atan)($(value(:all_imaginary)), $(value(:all_real)))))]
            return Any[value(q === :v ? :all_size : q === :v2 ? :all_negative : :all_zero)]
        end))
    register_block!(BlockDef(;
        type = "grid.line", title = "Line", category = cat, shape = "element",
        symbol = "gridline", role = :grid, traits = Dict{Symbol, Any}(:grid => :line),
        doc = "A line or cable between two buses, with half of its charging at each end. A short circuit can lie along it, and it can be open for a time.",
        params = [param(:R, 0.01; label = "Resistance", unit = "pu"),
            param(:X, 0.1; label = "Reactance", unit = "pu"),
            param(:B, 0.0; label = "Charging", unit = "pu",
                doc = "Susceptance of the whole line"),
            faultparams(true)..., outparams("Open for a time")...,
            param(:R0, 0.0; label = "Resistance", unit = "pu",
                min = 0.0, group = "Zero sequence"),
            param(:X0, 0.0; label = "Reactance", unit = "pu",
                min = 0.0, group = "Zero sequence",
                doc = "Needed for faults to ground, often two to four times that of the line"),
            param(:B0, 0.0; label = "Charging", unit = "pu",
                min = 0.0, group = "Zero sequence")],
        runtime = branchbase, ports = branchports, out = branchpower))
    register_block!(BlockDef(;
        type = "grid.transformer", title = "Grid Transformer", category = cat,
        shape = "element", symbol = "gridtransformer", role = :grid,
        traits = Dict{Symbol, Any}(:grid => :transformer),
        doc = "A transformer between two buses, with a tap and a phase shift on side a.",
        params = [param(:R, 0.0; label = "Resistance", unit = "pu"),
            param(:X, 0.1; label = "Reactance", unit = "pu"),
            param(:ratio, 1.0; label = "Tap ratio at a", min = 1e-6,
                doc = "Voltage of a per voltage of b without load, both in per unit"),
            param(:shift, 0.0; label = "Phase shift", unit = "deg",
                doc = "Of side a ahead of side b"),
            outparams("Open for a time")...,
            param(
                :connection, "YNd"; kind = :enum, options = ["YNyn", "YNd", "dYN", "none"],
                label = "Windings", group = "Zero sequence",
                doc = "Which stars are grounded, side a first. Only faults to ground need it."),
            param(:R0, 0.0; label = "Resistance", unit = "pu",
                min = 0.0, group = "Zero sequence"),
            param(:X0, 0.0; label = "Reactance", unit = "pu",
                min = 0.0, group = "Zero sequence",
                doc = "With 0 for both, those of the transformer count")],
        runtime = branchbase, ports = branchports, out = branchpower))
    register_block!(BlockDef(;
        type = "grid.load", title = "Grid Load", category = cat, shape = "terminal",
        symbol = "gridload", role = :grid, traits = Dict{Symbol, Any}(:grid => :load),
        doc = "What a town or a plant takes. The load flow uses its power as it stands. In the run, the part without a constant current or power is an impedance.",
        params = [param(:P, 50.0; label = "Active power", unit = "MW"),
            param(:Q, 15.0; label = "Reactive power", unit = "Mvar"),
            param(
                :current, 0.0; label = "Share with constant current", min = 0.0, max = 1.0),
            param(:power, 0.0; label = "Share with constant power", min = 0.0, max = 1.0),
            outparams("Off for a time")...],
        runtime = bare, ports = prm -> ([gridpin()], Port[])))
    register_block!(BlockDef(;
        type = "grid.shunt", title = "Shunt", category = cat, shape = "terminal",
        symbol = "gridshunt", role = :grid, traits = Dict{Symbol, Any}(:grid => :shunt),
        doc = "A capacitor bank or a reactor at a bus. Its power grows with the square of the voltage.",
        params = [
            param(:Q, 20.0; label = "Reactive power", unit = "Mvar",
                doc = "Given at rated voltage. Above 0 a capacitor, below 0 a reactor"),
            param(:P, 0.0; label = "Losses", unit = "MW", doc = "At rated voltage")],
        runtime = bare, ports = prm -> ([gridpin()], Port[])))
    register_block!(BlockDef(;
        type = "grid.source", title = "Stiff Grid", category = cat, shape = "terminal",
        symbol = "gridsource", role = :grid, traits = Dict{Symbol, Any}(:grid => :source),
        doc = "The rest of a large grid: a voltage that nothing changes. It gives or takes whatever the others leave.",
        params = [param(:V, 1.0; label = "Voltage", unit = "pu", min = 1e-3),
            param(:angle, 0.0; label = "Angle", unit = "deg",
                doc = "Counts only for the first stiff grid of a network. The load flow finds the others"),
            param(:P, 0.0; label = "Active power", unit = "MW",
                doc = "What a second stiff grid gives. The first one balances the network")],
        runtime = bare, ports = prm -> ([gridpin()], Port[])))
    register_block!(BlockDef(;
        type = "grid.settings", title = "Grid Settings", category = cat, shape = "rect",
        symbol = "text:pu", role = :grid, traits = Dict{Symbol, Any}(:grid => :settings),
        doc = "What holds for all grids with phasors in the model. Without this block, the base is 100 MVA.",
        params = [param(:base, 100.0; label = "Base power", unit = "MVA", min = 1e-9),
            param(:lowest, 0.7; label = "Loads act as impedances below",
                unit = "pu", min = 0.1),
            param(:grounded, false; kind = :bool,
                label = "Neutrals of loads and shunts are grounded",
                doc = "Then they carry current in faults to ground")],
        runtime = bare, ports = prm -> (Port[], Port[])))
end
