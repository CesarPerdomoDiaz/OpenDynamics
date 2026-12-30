# Control Systems toolbox, continued: switching, tables, limits and delays, and two more plants.

@inline truth(v) = v != 0
@inline function tablelookup(xs::Vector{Float64}, ys::Vector{Float64}, u, linear::Float64)
    n = length(xs)
    k = clamp(searchsortedlast(xs, u), 1, n - 1)
    r = (u - xs[k]) / (xs[k + 1] - xs[k])
    linear == 0.0 && (r = sat(r, 0.0, 1.0))
    return @inbounds ys[k] + r * (ys[k + 1] - ys[k])
end
@inline function tablelookup2(
        xs::Vector{Float64}, ys::Vector{Float64}, z::Vector{Float64}, u, v)
    m, n = length(xs), length(ys)
    i, j = clamp(searchsortedlast(xs, u), 1, m - 1),
    clamp(searchsortedlast(ys, v), 1, n - 1)
    r, q = sat((u - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0),
    sat((v - ys[j]) / (ys[j + 1] - ys[j]), 0.0, 1.0)
    at(a, b) = @inbounds z[a + (b - 1) * m]
    return (1 - r) * (1 - q) * at(i, j) + r * (1 - q) * at(i + 1, j) +
           (1 - r) * q * at(i, j + 1) + r * q * at(i + 1, j + 1)
end
@inline quantize(u, q) = q * round(u / q)
increasing(v) = length(v) >= 2 && all(>(0), diff(v))

let cat = "Logic"
    ops = Dict(">" => >, ">=" => >=, "<" => <, "<=" => <=)
    register_block!(BlockDef(; type = "control.compare",
        title = "Compare",
        category = cat,
        symbol = "value:op",
        doc = "1 while the comparison of input a with input b holds, else 0. An open input b counts as the threshold given here.",
        params = [
            param(:op, ">"; kind = :enum, options = [">", ">=", "<", "<="],
                label = "Comparison", structural = true),
            param(:threshold, 0.0; label = "Threshold", doc = "Used while input b is not connected.")],
        ports = prm -> (
            [port(:a; unit = "~u"), port(:b; unit = "~u", optional = true, default = NaN)],
            [port(:y)]),
        out = (b, q) -> (r = b.src[:b][1] == 0 ? p(b, :threshold) : u(b, :b);
            Any[:(ifelse($(ops[b.prm[:op]])($(u(b, :a)), $r), 1.0, 0.0))]),
        guards = b -> [Guard(
            expr = :($(u(b, :a)) - $(b.src[:b][1] == 0 ? p(b, :threshold) : u(b, :b))),
            label = "comparison changes")], equations = b -> ["y = 1 if a $(b.prm[:op]) b, else 0"]))
    fold(op, es) = op == "not" ? :(ifelse($(truth)($(es[1])), 0.0, 1.0)) :
                   :(ifelse(
        $(foldl((l, r) -> op == "and" ? :($l & $r) : op == "or" ? :($l | $r) : :($l != $r),
            [:($(truth)($e)) for e in es])),
        1.0,
        0.0))
    register_block!(BlockDef(; type = "control.logic",
        title = "Logic",
        category = cat,
        symbol = "value:op",
        doc = "Combines conditions. Any value other than 0 counts as true; the output is 1 or 0.",
        params = [
            param(:op, "and"; kind = :enum, options = ["and", "or", "xor", "not"],
                label = "Operation", structural = true),
            param(
                :n, 2; kind = :int, min = 1, max = 16, label = "Inputs", structural = true)],
        ports = prm -> (
            [port(Symbol("u", i)) for i in 1:(prm[:op] == "not" ? 1 : prm[:n])],
            [port(:y)]), out = (b, q) -> Any[fold(b.prm[:op], [u(b, i.name) for i in b.ins])],
        equations = b -> ["y = " * (b.prm[:op] == "not" ? "not u₁" :
                           join(("u" * sub(i) for i in 1:b.prm[:n]), " $(b.prm[:op]) "))]))
    register_block!(BlockDef(; type = "control.switch",
        title = "Switch",
        category = cat,
        symbol = "switch",
        doc = "Passes input a while the condition is at or above the threshold, else input b. The instant of change is located exactly.",
        params = [param(:threshold, 0.5; label = "Threshold")], ports = prm -> (
            [port(:a; label = "if true", width = 0, unit = "~u"),
                port(:c; label = "condition"),
                port(:b; label = "otherwise", width = 0, unit = "~u")],
            [port(:y; width = 0, unit = "~u")]),
        out = (b, q) -> each(
            i -> :(ifelse($(u(b, :c)) >= $(p(b, :threshold)), $(u(b, :a, i)), $(u(b, :b, i)))),
            b), guards = b -> [Guard(expr = :($(u(b, :c)) - $(p(b, :threshold))), label = "switches over")],
        equations = b -> ["y = a while c ≥ threshold, else b"]))
    register_block!(BlockDef(; type = "control.minmax",
        title = "Minimum or Maximum",
        category = cat,
        symbol = "value:op",
        doc = "The smallest or largest of its inputs.",
        params = [
            param(:op, "min"; kind = :enum, options = ["min", "max"],
                label = "Take the", structural = true),
            param(
                :n, 2; kind = :int, min = 2, max = 8, label = "Inputs", structural = true)],
        ports = prm -> ([port(Symbol("u", i); width = 0, unit = "~u") for i in 1:prm[:n]],
            [port(:y; width = 0, unit = "~u")]), out = (b, q) -> each(
            i -> foldl((l, r) -> b.prm[:op] == "min" ? :(min($l, $r)) : :(max($l, $r)),
                [u(b, k.name, i) for k in b.ins]),
            b),
        guards = b -> [Guard(
                           expr = :($(u(b, b.ins[i].name, e)) - $(u(b, b.ins[j].name, e))),
                           label = "another input takes over") for i in eachindex(b.ins)
                       for j in (i + 1):length(b.ins) for e in 1:width(b, :y)], equations = b -> ["y = $(b.prm[:op])(" *
                                                                                                  join(
                                                                                                      ("u" *
                                                                                                       sub(i)
                                                                                                      for i in 1:b.prm[:n]),
                                                                                                      ", ") *
                                                                                                  ")"]))
end

let cat = "Nonlinear"
    register_block!(BlockDef(; type = "control.lookup",
        title = "Lookup Table",
        category = cat,
        symbol = "lookup",
        doc = "Straight lines between the given points. Passing a point is located exactly.",
        params = [
            param(:x, [0.0, 1.0, 2.0]; kind = :vector,
                label = "Input points", doc = "Increasing."),
            param(:y, [0.0, 1.0, 1.5]; kind = :vector, label = "Output values"),
            param(:outside, "hold"; kind = :enum,
                options = ["hold", "extend"], label = "Beyond the ends",
                doc = "hold keeps the end value, extend continues the last line.")],
        ports = prm -> ([port(:u)], [port(:y)]), validate = prm -> [increasing(prm[:x]) ?
                                                                    String[] :
                                                                    ["the input points must increase"];
                                                                    length(prm[:x]) ==
                                                                    length(prm[:y]) ?
                                                                    String[] :
                                                                    ["$(length(prm[:x])) input points need as many output values"]],
        runtime = prm -> [:x => prm[:x], :e => [prm[:outside] == "extend" ? 1.0 : 0.0]], tabs = b -> [
            b.prm[:x], b.prm[:y]],
        out = (b, q) -> Any[:($(tablelookup)($(tab(b, 1)), $(tab(b, 2)), $(u(b, :u)), $(p(b, :e))))],
        guards = b -> length(b.prm[:x]) <= 40 ?
                      [Guard(expr = :($(u(b, :u)) - $(p(b, :x, i))), label = "passes a table point")
                       for i in eachindex(b.prm[:x])] : Guard[], equations = b -> ["y = table(u), linear between points"]))
    register_block!(BlockDef(; type = "control.lookup2", title = "Lookup Table 2-D",
        category = cat, symbol = "lookup",
        doc = "A table in two inputs, bilinear between points and held at its edges.",
        params = [param(:x, [0.0, 1.0]; kind = :vector, label = "Points of input u"),
            param(:y, [0.0, 1.0]; kind = :vector, label = "Points of input v"),
            param(:z, [0.0 0.0; 0.0 1.0]; kind = :matrix, label = "Values",
                doc = "One row for each point of u, one column for each point of v.")],
        ports = prm -> ([port(:u), port(:v)], [port(:y)]), validate = prm -> [increasing(prm[:x]) &&
                                                                              increasing(prm[:y]) ?
                                                                              String[] :
                                                                              ["the points must increase"];
                                                                              size(prm[:z]) ==
                                                                              (
                                                                                  length(prm[:x]),
                                                                                  length(prm[:y])) ?
                                                                              String[] :
                                                                              ["the values must form a $(length(prm[:x]))×$(length(prm[:y])) matrix"]],
        runtime = prm -> Pair{Symbol, Vector{Float64}}[], tabs = b -> [
            b.prm[:x], b.prm[:y], vec(b.prm[:z])],
        out = (b, q) -> Any[:($(tablelookup2)(
            $(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3)), $(u(b, :u)), $(u(b, :v))))],
        equations = b -> ["y = table(u, v), bilinear"]))
    register_block!(BlockDef(;
        type = "control.quantizer", title = "Quantizer", category = cat, symbol = "zoh",
        doc = "Rounds to the nearest multiple of a step, as an encoder or converter does.",
        params = [param(:q, 0.1; label = "Step", min = 1e-12)], ports = passthrough,
        out = (b, q) -> each(i -> :($(quantize)($(u(b, :u, i)), $(p(b, :q)))), b), guards = b -> [Guard(
                                                                                                      expr = :($(cospi)($(u(
                                                                                                          b,
                                                                                                          :u,
                                                                                                          i)) /
                                                                                                                        $(p(
                                                                                                          b,
                                                                                                          :q)))),
                                                                                                      label = "next level")
                                                                                                  for i in 1:width(
            b, :u)],
        equations = b -> ["y = q·round(u/q)"]))
    rates = [param(:up, 1.0; label = "Fastest rise", unit = "1/s", min = 0.0),
        param(:down, 1.0; label = "Fastest fall", unit = "1/s",
            min = 0.0, doc = "Given as a positive number.")]
    register_block!(BlockDef(; type = "control.rate_limiter",
        title = "Rate Limiter",
        category = cat,
        symbol = "ratelimit",
        doc = "Follows its input no faster than the given rates. Within them it follows with the short time constant Tf, which a continuous model needs.",
        params = [rates;
                  param(:Tf, 1e-3; label = "Following time Tf", unit = "s", min = 1e-9);
                  param(:y0, 0.0; label = "Initial output")], ports = prm -> (
            [port(:u; unit = "~u")], [port(:y; unit = "~u")]),
        nx = b -> 1, x0 = b -> [b.prm[:y0]], out = (b, q) -> Any[x(b)],
        deriv = b -> Any[:($(sat)(($(u(b, :u)) - $(x(b))) / $(p(b, :Tf)), -$(p(b, :down)), $(p(b, :up))))],
        guards = b -> [
            Guard(expr = :($(u(b, :u)) - $(x(b)) - $(p(b, :Tf)) * $(p(b, :up))), label = "rise limit"),
            Guard(expr = :($(u(b, :u)) - $(x(b)) + $(p(b, :Tf)) * $(p(b, :down))), label = "fall limit")], equations = b -> ["dy/dt = (u − y)/Tf, limited to −fall … rise"]))
    register_block!(BlockDef(;
        type = "control.discrete_rate_limiter", title = "Discrete Rate Limiter",
        category = "Discrete", symbol = "ratelimit",
        doc = "Changes by at most rate times sample time in each sample.",
        params = [rates; param(:y0, 0.0; label = "Initial output"); TS; OFFSET],
        ports = prm -> ([port(:u; unit = "~u")], [port(:y; unit = "~u")]), clock = sampled,
        nd = b -> 1,
        d0 = b -> [b.prm[:y0]],
        y0 = b -> b.prm[:y0],
        out = (b, q) -> Any[:($(d(b)) +
                              $(sat)($(u(b, :u)) - $(d(b)), -$(p(b, :down)) * $(p(b, :Ts)),
            $(p(b, :up)) * $(p(b, :Ts))))],
        update = b -> Any[y(b, :y)],
        equations = b -> ["y[k] = y[k−1] + (u[k] − y[k−1]), limited to −fall·Ts … rise·Ts"]))
end

"Padé approximation of a delay of one second, order n, in controllable form."
function pade(n)
    c = [Float64(factorial(big(2n - k)) *
                 factorial(big(n)) //
                 (factorial(big(2n)) * factorial(big(k)) * factorial(big(n - k))))
         for k in 0:n]
    return tf2ss([(-1)^k * c[k + 1] for k in n:-1:0], [c[k + 1] for k in n:-1:0])
end
let cat = "Continuous"
    register_block!(BlockDef(; type = "control.delay",
        title = "Transport Delay",
        category = cat,
        symbol = "delay",
        doc = "Delays a smooth signal. A continuous model cannot hold a history, so this is a Padé approximation: right in phase up to about n/Td rad/s, with ripple after a jump. For a sampled signal use Discrete Delay, which is exact.",
        params = [param(:Td, 0.1; label = "Delay", unit = "s", min = 1e-9),
            param(:n, 4; kind = :int, min = 1, max = 10,
                label = "Order n", structural = true)], ports = prm -> (
            [port(:u; unit = "~u")], [port(:y; unit = "~u")]),
        runtime = prm -> (prm[:_ss] = (; zip((:A, :B, :C, :D), pade(prm[:n]))...);
            s = prm[:_ss];
            [:A => vec(s.A) ./ prm[:Td], :B => vec(s.B) ./ prm[:Td],
                :C => vec(s.C), :D => vec(s.D)]),
        nx = b -> b.prm[:n], out = (b, q) -> Any[ssrow(
            b, (:C, :D), j -> x(b, j), j -> u(b, :u, j), 1, b.nx)],
        deriv = b -> Any[ssrow(b, (:A, :B), j -> x(b, j), j -> u(b, :u, j), i, b.nx)
                         for i in 1:b.nx],
        equations = b -> ["y(t) ≈ u(t − Td), Padé approximation of order $(b.prm[:n])"]))
    register_block!(BlockDef(; type = "control.derivative",
        title = "Derivative",
        category = cat,
        symbol = "frac:s|Tf·s + 1",
        doc = "The slope of its input, smoothed by a first-order filter. An exact derivative of a jump would be infinite.",
        params = [param(:Tf, 0.01; label = "Filter time Tf", unit = "s", min = 1e-9),
            param(:x0, 0.0; label = "Initial input")],
        ports = siso(), nx = b -> width(b, :u), x0 = b -> fill(b.prm[:x0], b.nx),
        out = (b, q) -> each(i -> :(($(u(b, :u, i)) - $(x(b, i))) / $(p(b, :Tf))), b),
        deriv = b -> Any[:(($(u(b, :u, i)) - $(x(b, i))) / $(p(b, :Tf))) for i in 1:b.nx],
        equations = b -> ["Tf·dx/dt = u − x", "y = (u − x)/Tf"]))
    register_block!(BlockDef(; type = "control.discrete_delay",
        title = "Discrete Delay",
        category = "Discrete",
        symbol = "text:z⁻ⁿ",
        doc = "Outputs the input from n samples ago. Exact.",
        params = [
            param(:n, 3; kind = :int, min = 1, max = 2000,
                label = "Samples n", structural = true),
            param(:x0, 0.0; label = "Initial output"),
            TS,
            OFFSET],
        ports = prm -> ([port(:u; unit = "~u")], [port(:y; unit = "~u")]),
        clock = sampled, nd = b -> b.prm[:n], d0 = b -> fill(b.prm[:x0], b.nd),
        y0 = b -> b.prm[:x0], out = (b, q) -> Any[d(b, b.nd)],
        update = b -> Any[i == 1 ? u(b, :u) : d(b, i - 1) for i in 1:b.nd],
        equations = b -> ["y[k] = u[k−$(b.prm[:n])]"]))
end

let cat = "Plants"
    register_block!(BlockDef(; type = "control.cart_pole",
        title = "Cart and Pole",
        category = cat,
        symbol = "cartpole",
        doc = "A pole with a point mass at its tip, hinged on a cart that a force pushes. The angle is measured from upright, where the equilibrium is unstable.",
        params = [param(:M, 1.0; label = "Cart mass", unit = "kg", min = 1e-9),
            param(:m, 0.1; label = "Pole mass", unit = "kg", min = 1e-9),
            param(:l, 0.5; label = "Pole length", unit = "m", min = 1e-9),
            param(:b, 0.0; label = "Cart friction", unit = "N·s/m", min = 0.0),
            param(:g, 9.81; label = "Gravity", unit = "m/s²"),
            param(:x0, 0.0; label = "Initial position", unit = "m"), param(
                :v0, 0.0; label = "Initial speed", unit = "m/s"),
            param(:theta0, 0.1; label = "Initial angle", unit = "rad"),
            param(:w0, 0.0; label = "Initial angular speed", unit = "rad/s")],
        ports = prm -> ([port(:F; label = "force", unit = "N")],
            [port(:x; label = "position", unit = "m"),
                port(:theta; label = "angle", unit = "rad"),
                port(:state; label = "state [x, v, θ, ω]", width = 4),
                port(:v; label = "speed", unit = "m/s", probe = true),
                port(:w; label = "angular speed", unit = "rad/s", probe = true),
                port(:a; label = "acceleration", unit = "m/s²", probe = true)]),
        nx = b -> 4, x0 = b -> [b.prm[:x0], b.prm[:v0], b.prm[:theta0], b.prm[:w0]],
        out = function (b, q)
            S, Co = :($(sin)($(x(b, 3)))), :($(cos)($(x(b, 3))))
            q === :state ? Any[x(b, i) for i in 1:4] :
            Any[q === :x ? x(b, 1) :
                q === :v ? x(b, 2) :
                q === :theta ? x(b, 3) :
                q === :w ? x(b, 4) :
                :(($(u(b, :F)) - $(p(b, :b)) * $(x(b, 2)) +
                   $(p(b, :m)) * $S *
                   ($(p(b, :l)) * $(x(b, 4)) * $(x(b, 4)) - $(p(b, :g)) * $Co)) /
                  ($(p(b, :M)) + $(p(b, :m)) * $S * $S))]
        end,
        deriv = b -> Any[x(b, 2),
            y(b, :a),
            x(b, 4),
            :(($(p(b, :g)) * $(sin)($(x(b, 3))) - $(y(b, :a)) * $(cos)($(x(b, 3)))) /
              $(p(b, :l)))],
        meters = b -> [Meter("work of the force", :input, :($(u(b, :F)) * $(x(b, 2)))),
            Meter("friction", :loss, :($(p(b, :b)) * $(x(b, 2)) * $(x(b, 2))))],
        stores = b -> Pair{String, Any}["mechanical" => :(0.5 * ($(p(b, :M)) + $(p(b, :m))) * $(x(b, 2)) * $(x(
            b, 2)) + $(p(b, :m)) * $(p(b, :l)) * $(x(b, 2)) * $(x(b, 4)) * $(cos)($(x(b, 3))) + 0.5 * $(p(
            b, :m)) * $(p(b, :l)) * $(p(b, :l)) * $(x(b, 4)) * $(x(b, 4)) + $(p(b, :m)) * $(p(b, :g)) * $(p(
            b, :l)) * $(cos)($(x(b, 3))))],
        equations = b -> ["(M + m·sin²θ)·a = F − b·v + m·sinθ·(l·ω² − g·cosθ)",
            "l·dω/dt = g·sinθ − a·cosθ"]))
    register_block!(BlockDef(; type = "control.pmsm",
        title = "PM Synchronous Machine",
        category = cat,
        symbol = "motor",
        doc = "A permanent-magnet synchronous machine in rotor coordinates with sinusoidal flux. Voltages and currents are peak phase values (amplitude-invariant transformation). Positive load torque opposes positive rotation.",
        params = [param(:R, 0.5; label = "Phase resistance", unit = "Ω", min = 1e-9),
            param(:Ld, 4e-3; label = "Inductance Ld", unit = "H", min = 1e-12),
            param(:Lq, 6e-3; label = "Inductance Lq", unit = "H", min = 1e-12),
            param(:psi, 0.12; label = "Magnet flux linkage", unit = "V·s/rad", min = 0.0),
            param(:pp, 4.0; label = "Pole pairs", min = 1.0),
            param(:J, 2e-3; label = "Inertia", unit = "kg·m²", min = 1e-12), param(
                :b, 5e-4; label = "Viscous friction", unit = "N·m·s/rad", min = 0.0),
            param(:w0, 0.0; label = "Initial speed", unit = "rad/s")],
        ports = prm -> (
            [port(:vd; label = "voltage d", unit = "V"),
                port(:vq; label = "voltage q", unit = "V"),
                port(:tau; label = "load torque", unit = "N·m", optional = true)],
            [port(:w; label = "speed", unit = "rad/s"),
                port(:id; label = "current d", unit = "A"),
                port(:iq; label = "current q", unit = "A"),
                port(:torque; label = "torque", unit = "N·m", probe = true),
                port(:p; label = "electrical power", unit = "W", probe = true),
                port(:loss; label = "losses", unit = "W", probe = true)]),
        nx = b -> 3, x0 = b -> [0.0, 0.0, b.prm[:w0]],
        out = function (b, q)
            i, j, w = x(b, 1), x(b, 2), x(b, 3)
            Any[q === :w ? w :
                q === :id ? i :
                q === :iq ? j :
                q === :torque ?
                :(1.5 * $(p(b, :pp)) *
                  ($(p(b, :psi)) * $j + ($(p(b, :Ld)) - $(p(b, :Lq))) * $i * $j)) :
                q === :p ? :(1.5 * ($(u(b, :vd)) * $i + $(u(b, :vq)) * $j)) :
                :(1.5 * $(p(b, :R)) * ($i * $i + $j * $j) + $(p(b, :b)) * $w * $w)]
        end,
        deriv = function (b)
            i, j, w = x(b, 1), x(b, 2), x(b, 3)
            Any[
                :(($(u(b, :vd)) - $(p(b, :R)) * $i +
                   $(p(b, :pp)) * $w * $(p(b, :Lq)) * $j) / $(p(b, :Ld))), :(($(u(b, :vq)) -
                                                                              $(p(b, :R)) *
                                                                              $j -
                                                                              $(p(b, :pp)) *
                                                                              $w *
                                                                              ($(p(b, :Ld)) *
                                                                               $i +
                                                                               $(p(b, :psi)))) /
                                                                             $(p(b, :Lq))), :(($(y(
                    b, :torque)) - $(p(b, :b)) * $w -
                                                                                               $(u(b, :tau))) /
                                                                                              $(p(b, :J)))]
        end,
        meters = b -> [Meter("electrical input", :input, y(b, :p)),
            Meter("shaft work", :served, :($(u(b, :tau)) * $(x(b, 3)))),
            Meter("copper and friction loss", :loss, y(b, :loss))],
        stores = b -> Pair{String, Any}[
            "magnetic" => :(0.75 * ($(p(b, :Ld)) * $(x(b, 1)) * $(x(b, 1)) + $(p(b, :Lq)) * $(x(b, 2)) * $(x(
                b, 2)))), "kinetic" => :(0.5 * $(p(b, :J)) * $(x(b, 3)) * $(x(b, 3)))],
        equations = b -> [
            "Ld·did/dt = vd − R·id + p·ω·Lq·iq", "Lq·diq/dt = vq − R·iq − p·ω·(Ld·id + ψ)",
            "T = 1.5·p·(ψ·iq + (Ld − Lq)·id·iq)", "J·dω/dt = T − b·ω − τ_load"]))
end
