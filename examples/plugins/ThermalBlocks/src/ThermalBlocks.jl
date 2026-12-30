"""
An example of an extension package: two blocks, their equations, help and energy accounting, added to
OpenDynamics Studio without touching its source. See docs/guide/newBlocks.md for a line-by-line tour.
"""
module ThermalBlocks

using OpenDynamics
using OpenDynamics: u, x, y, p, Meter      # expression accessors: input, state, output, parameter

function register()
    register_block!(BlockDef(;
        type = "thermal.room", title = "Room", category = "Thermal", symbol = "text:°C",
        doc = "One lumped temperature, heated by a power and losing heat to the outside.",
        params = [
            param(:C, 5.0e5; label = "Heat capacity", unit = "", min = 1e-6, doc = "J/K"),
            param(:UA, 100.0; label = "Heat loss", unit = "", min = 0.0, doc = "W/K"),
            param(:T0, 15.0; label = "Initial temperature", doc = "°C")],
        ports = prm -> (
            [port(:q; label = "heat", unit = "W"),
                port(:outside; label = "outside temperature", optional = true, default = 5.0)],
            [port(:T; label = "temperature"),
                port(:loss; label = "heat loss", unit = "W", probe = true)]),
        nx = b -> 1, x0 = b -> [b.prm[:T0]], xnom = b -> [10.0],
        out = (b, q) -> Any[q === :T ? x(b) :
                            :($(p(b, :UA)) * ($(x(b)) - $(u(b, :outside))))],
        deriv = b -> Any[:(($(u(b, :q)) - $(y(b, :loss))) / $(p(b, :C)))],
        meters = b -> [
            Meter("heating", :input, u(b, :q)), Meter("heat loss", :loss, y(b, :loss))],
        stores = b -> Pair{String, Any}["thermal" => :($(p(b, :C)) * $(x(b)))],
        equations = b -> ["C·dT/dt = q − UA·(T − T_outside)"]))

    register_block!(BlockDef(; type = "thermal.thermostat", title = "Thermostat",
        category = "Thermal", symbol = "relay",
        doc = "A sampled on–off heater with hysteresis.",
        params = [param(:Ts, 60.0; label = "Sample time", unit = "s", min = 1e-9),
            param(:set, 20.0; label = "Set point", doc = "°C"),
            param(:band, 1.0; label = "Hysteresis", min = 0.0),
            param(:power, 2000.0; label = "Heater power", unit = "W", min = 0.0)],
        ports = prm -> (
            [port(:T; label = "temperature")], [port(:q; label = "heat", unit = "W")]),
        clock = prm -> (prm[:Ts], 0.0), nd = b -> 1,
        out = (b, q) -> Any[:($(p(b, :power)) * $(next(b)))], update = b -> Any[next(b)],
        equations = b -> ["on below set − band/2, off above set + band/2, otherwise unchanged"]))
end
function next(b)
    :(ifelse($(u(b, :T)) < $(p(b, :set)) - $(p(b, :band)) / 2,
        1.0,
        ifelse($(u(b, :T)) > $(p(b, :set)) + $(p(b, :band)) / 2, 0.0, $(OpenDynamics.d(b)))))
end

end
