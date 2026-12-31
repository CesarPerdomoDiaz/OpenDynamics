# Control Systems toolbox: sources, arithmetic, continuous and discrete dynamics, controllers, plants.

const TS = param(:Ts, 0.1; label = "Sample time", unit = "s",
    min = 1e-9, doc = "Period between samples.")
const OFFSET = param(:offset, 0.0; label = "Sample offset", unit = "s",
    min = 0.0, doc = "Time of the first sample.")
sampled(prm) = (prm[:Ts], prm[:offset])
outonly(q...) = prm -> (Port[], [q...])
function siso(; uin = "", uout = "")
    prm -> ([port(:u; width = 0, unit = uin)], [port(:y; width = 0, unit = uout)])
end
passthrough = prm -> (
    [port(:u; width = 0, unit = "~u")], [port(:y; width = 0, unit = "~u")])
each(f, b, q = :y) = Any[f(i) for i in 1:width(b, q)]
sub(i) = join('₀' + parse(Int, c) for c in string(i))

# ================================================================ Sources
let cat = "Sources"
    unitparam = param(:unit, ""; kind = :string, label = "Unit",
        doc = "Unit of the output. Leave empty for a plain number.")
    srcport = prm -> (Port[], [port(:y; unit = get(prm, :unit, ""))])
    register_block!(BlockDef(; type = "control.step", title = "Step",
        category = cat, shape = "source", symbol = "step",
        doc = "Switches from the initial to the final value at the step time. At exactly the step time the output already has its final value.",
        params = [param(:time, 0.0; label = "Step time", unit = "s"),
            param(:initial, 0.0; label = "Initial value"),
            param(:final, 1.0; label = "Final value"), unitparam],
        ports = srcport, runtime = prm -> [:t0 => [Float64(exacttime(prm[:time]))],
            :initial => [prm[:initial]], :final => [prm[:final]]],
        sources = b -> Any[:(ifelse(t >= $(p(b, :t0)), $(p(b, :final)), $(p(b, :initial))))], breaks = (
            b, a, c) -> [b.prm[:time]],
        out = (b, q) -> Any[s(b)], equations = b -> ["y(t) = initial for t < t₀, final for t ≥ t₀"]))
    register_block!(BlockDef(; type = "control.constant", title = "Constant",
        category = cat, shape = "source", symbol = "value:value",
        doc = "A constant value or vector.", params = [
            param(:value, [1.0]; kind = :vector, label = "Value"), unitparam],
        ports = prm -> (Port[], [port(:y; width = length(prm[:value]), unit = prm[:unit])]),
        out = (b, q) -> each(i -> p(b, :value, i), b), equations = b -> ["y = value"]))
    register_block!(BlockDef(; type = "control.ramp", title = "Ramp",
        category = cat, shape = "source", symbol = "ramp",
        params = [param(:slope, 1.0; label = "Slope", unit = "1/s"),
            param(:time, 0.0; label = "Start time", unit = "s"),
            param(:initial, 0.0; label = "Initial value"), unitparam], ports = srcport,
        doc = "Constant until the start time, then rises with the given slope.",
        runtime = prm -> [:slope => [prm[:slope]], :t0 => [Float64(exacttime(prm[:time]))],
            :initial => [prm[:initial]]],
        sources = b -> Any[:(ifelse(t >= $(p(b, :t0)), 1.0, 0.0))], breaks = (
            b, a, c) -> [b.prm[:time]],
        out = (b, q) -> Any[:($(p(b, :initial)) +
                              $(s(b)) * $(p(b, :slope)) * (t - $(p(b, :t0))))], equations = b -> ["y(t) = initial + slope·max(0, t − t₀)"]))
    register_block!(BlockDef(; type = "control.sine", title = "Sine",
        category = cat, shape = "source", symbol = "sine",
        params = [param(:amplitude, 1.0; label = "Amplitude"),
            param(:frequency, 1.0; label = "Angular frequency", unit = "rad/s", min = 0.0),
            param(:phase, 0.0; label = "Phase", unit = "rad"),
            param(:bias, 0.0; label = "Bias"), unitparam],
        ports = srcport, doc = "y = bias + amplitude·sin(ω t + φ).",
        maxstep = b -> b.prm[:frequency] > 0 ? 2pi / b.prm[:frequency] / 12 : Inf,
        out = (b, q) -> Any[:($(p(b, :bias)) +
                              $(p(b, :amplitude)) *
                              $(sin)($(p(b, :frequency)) * t + $(p(b, :phase))))], equations = b -> ["y(t) = bias + A·sin(ω·t + φ)"]))
    register_block!(BlockDef(; type = "control.pulse", title = "Pulse Train",
        category = cat, shape = "source", symbol = "pulse",
        params = [param(:amplitude, 1.0; label = "Amplitude"),
            param(:period, 1.0; label = "Period", unit = "s", min = 1e-9),
            param(:duty, 0.5; label = "Duty cycle", min = 0.0, max = 1.0),
            param(:delay, 0.0; label = "Delay", unit = "s"), unitparam],
        ports = srcport, doc = "Periodic rectangular pulses.",
        runtime = prm -> [:amplitude => [prm[:amplitude]]],
        tabs = b -> (pr = pulseprofile(b.prm); [pr.t, pr.v, [pr.period]]),
        sources = b -> Any[:(ifelse(t >= $(tab(b, 1))[1] - 1.0e-12,
            $(p(b, :amplitude)) *
            $(zohlookup)($(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t),
            0.0))],
        breaks = (b, a, c) -> profilebreaks(pulseprofile(b.prm), a, c), out = (
            b, q) -> Any[s(b)],
        equations = b -> ["y = A while mod(t − delay, T) < duty·T, else 0"]))
    register_block!(BlockDef(; type = "control.profile", title = "Data Profile",
        category = cat, shape = "source", symbol = "profile",
        params = [
            param(:data,
                Dict("t" => [0.0, 1.0], "v" => [0.0, 1.0]);
                kind = :profile,
                label = "Data",
                doc = "Timestamps in seconds with values, typed in or read from a CSV file next to the model."),
            unitparam],
        ports = prm -> (
            Port[], [port(:y; unit = isempty(prm[:unit]) ? prm[:data].unit : prm[:unit])]), validate = prm -> (
            dataunit(prm); String[]),
        doc = "Plays back recorded or synthetic data. Interval data are held (zero-order hold) unless linear interpolation is chosen.",
        tabs = b -> [
            b.prm[:data].t, b.prm[:data].v .* dataunit(b.prm), [b.prm[:data].period]],
        sources = b -> b.prm[:data].interp === :zoh ?
                       Any[:($(zohlookup)($(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t))] :
                       Any[],
        breaks = (b, a, c) -> profilebreaks(b.prm[:data], a, c),
        out = (b, q) -> b.prm[:data].interp === :zoh ? Any[s(b)] :
                        Any[:($(linlookup)($(tab(b, 1)), $(tab(b, 2)), $(tab(b, 3))[1], t))], equations = b -> ["y(t) = data at time t"]))
    register_block!(BlockDef(; type = "control.noise", title = "Random Noise",
        category = cat, shape = "source", symbol = "noise",
        params = [param(:mean, 0.0; label = "Mean"),
            param(:std, 1.0; label = "Standard deviation", min = 0.0),
            TS,
            OFFSET,
            param(:stream,
                0;
                kind = :int,
                label = "Stream",
                doc = "Different streams give independent sequences for the same run seed."),
            unitparam],
        ports = srcport, clock = sampled,
        doc = "Gaussian samples, held between ticks. The sequence depends only on the run seed, the block path and the stream, so runs are repeatable.",
        kernel = (b, env) -> NoiseKernel(
            Xoshiro(reinterpret(UInt64, sha256("$(env.seed)|$(env.path)|$(b.prm[:stream])")[1:8])[1]),
            b.prm[:mean],
            b.prm[:std]),
        equations = b -> ["y[k] ~ Normal(mean, std²)"]))
    register_block!(BlockDef(;
        type = "control.clock", title = "Time", category = cat, shape = "source",
        symbol = "text:t", ports = outonly(port(:y; unit = "s")),
        doc = "The simulation time.", out = (b, q) -> Any[:t], equations = b -> ["y(t) = t"]))
end
# Data that state their unit are converted to the unit the block is set to.
function dataunit(prm)
    isempty(prm[:unit]) || isempty(prm[:data].unit) ? 1.0 :
    unitfactor(prm[:data].unit, prm[:unit])
end
function pulseprofile(prm)
    prm[:duty] >= 1 ? Profile([prm[:delay]], [1.0]) :
    prm[:duty] <= 0 ? Profile([prm[:delay]], [0.0]) :
    Profile([prm[:delay], prm[:delay] + prm[:duty] * prm[:period]], [1.0, 0.0]; period = prm[:period])
end
mutable struct NoiseKernel
    rng::Xoshiro
    mean::Float64
    std::Float64
end
kernelstep!(k::NoiseKernel, y, u, t) = (y[1] = k.mean + k.std * randn(k.rng); nothing)

# ================================================================ Math and routing
let cat = "Math"
    register_block!(BlockDef(; type = "control.sum", title = "Sum", category = cat,
        shape = "sum", symbol = "signs:signs",
        doc = "Adds or subtracts its inputs. Write one sign per input, for example +- for a feedback comparison. All inputs must share a unit.",
        params = [param(:signs, "+-"; kind = :string, label = "Signs", structural = true)],
        ports = prm -> (
            [port(Symbol("u", i); label = string(c), width = 0, unit = "~u")
             for (i, c) in enumerate(prm[:signs])],
            [port(:y; width = 0, unit = "~u")]),
        validate = prm -> occursin(r"^[+-]{1,16}$", prm[:signs]) ? String[] :
                          ["signs must be 1 to 16 characters, each + or −"],
        out = (b, q) -> each(
            i -> foldl(enumerate(b.prm[:signs]); init = nothing) do acc, (k, c)
                e = u(b, Symbol("u", k), i)
                acc === nothing ? (c == '+' ? e : :(-$e)) :
                c == '+' ? :($acc + $e) : :($acc - $e)
            end,
            b),
        equations = b -> ["y = " *
                          join([(k == 1 && c == '+' ? "" : c == '+' ? " + " : " − ") * "u" *
                                sub(k) for (k, c) in enumerate(b.prm[:signs])])]))
    register_block!(BlockDef(; type = "control.gain",
        title = "Gain",
        category = cat,
        shape = "gain",
        symbol = "value:K",
        doc = "Multiplies its input by K. For a vector input, K may be a scalar or one gain per element.",
        params = [param(:K, [1.0]; kind = :vector, label = "Gain K"),
            param(:unit, ""; kind = :string, label = "Output unit",
                doc = "Unit of the output; the gain carries the ratio.")],
        ports = prm -> ([port(:u; width = length(prm[:K]) == 1 ? 0 : length(prm[:K]))],
            [port(:y; width = length(prm[:K]) == 1 ? 0 : length(prm[:K]), unit = prm[:unit])]),
        out = (b, q) -> each(i -> :($(p(b, :K, i)) * $(u(b, :u, i))), b), equations = b -> ["y(t) = K · u(t)"]))
    register_block!(BlockDef(;
        type = "control.matrix_gain", title = "Matrix Gain", category = cat,
        symbol = "text:K·u", doc = "Multiplies a vector by a matrix.",
        params = [param(:K, [1.0 0.0]; kind = :matrix, label = "Matrix K")],
        ports = prm -> (
            [port(:u; width = size(prm[:K], 2))], [port(:y; width = size(prm[:K], 1))]),
        out = (b, q) -> (n = size(b.prm[:K], 1);
            each(
                i -> addall(Any[:($(p(b, :K, i + (j - 1) * n)) * $(u(b, :u, j)))
                                for j in axes(b.prm[:K], 2)]),
                b)), equations = b -> ["y = K u"]))
    register_block!(BlockDef(; type = "control.product", title = "Product", category = cat,
        symbol = "signs:ops", doc = "Multiplies (*) or divides (/) its inputs in order.",
        params = [param(
            :ops, "**"; kind = :string, label = "Operations", structural = true)],
        ports = prm -> (
            [port(Symbol("u", i); label = c == '*' ? "×" : "÷", width = 0)
             for (i, c) in enumerate(prm[:ops])],
            [port(:y; width = 0)]),
        validate = prm -> occursin(r"^\*[*/]{0,15}$", prm[:ops]) ? String[] :
                          ["operations must start with * and contain only * and /"],
        out = (b, q) -> each(
            i -> foldl(
                (acc, (k, c)) -> (e = u(b, Symbol("u", k), i);
                    acc === nothing ? e : c == '*' ? :($acc * $e) : :($acc / $e)),
                enumerate(b.prm[:ops]);
                init = nothing),
            b),
        equations = b -> ["y = u₁" * join([(c == '*' ? " · " : " ÷ ") * "u" * sub(k + 1)
                                for (k, c) in enumerate(b.prm[:ops][2:end])])]))
    fns = Dict("sin" => sin, "cos" => cos, "tan" => tan, "exp" => exp, "log" => log,
        "sqrt" => sqrt, "abs" => abs, "square" => abs2, "tanh" => tanh, "sign" => sign)
    register_block!(BlockDef(;
        type = "control.math", title = "Math Function", category = cat,
        symbol = "value:fn", doc = "An elementary function applied to each element.",
        params = [param(:fn, "sin"; kind = :enum, options = sort!(collect(keys(fns))),
            label = "Function", structural = true)], ports = siso(),
        guards = b -> b.prm[:fn] in ("abs", "sign") ?
                      [Guard(expr = u(b, :u, i), label = "argument crosses zero")
                       for i in 1:width(b, :u)] : Guard[],
        out = (b, q) -> each(i -> :($(fns[b.prm[:fn]])($(u(b, :u, i)))), b), equations = b -> ["y = $(b.prm[:fn])(u)"]))
    register_block!(BlockDef(; type = "control.expression", title = "Expression",
        category = cat, symbol = "value:expr",
        doc = "Evaluates a formula in the inputs u1, u2, … and time t. Only arithmetic, comparisons and elementary functions are understood; the text is parsed, never run as a program.",
        params = [
            param(:expr, "u1^2 + sin(u2)"; kind = :string,
                label = "Formula", structural = true),
            param(
                :n, 2; kind = :int, min = 1, max = 16, label = "Inputs", structural = true)],
        ports = prm -> ([port(Symbol("u", i)) for i in 1:prm[:n]], [port(:y)]), validate = prm -> (
            safeexpr(prm[:expr], prm[:n]); String[]),
        out = (b, q) -> Any[substitute(safeexpr(b.prm[:expr], b.prm[:n]), b)], equations = b -> ["y = " *
                                                                                                 b.prm[:expr]]))
    register_block!(BlockDef(; type = "control.mux",
        title = "Mux",
        category = cat,
        shape = "bar",
        doc = "Stacks its inputs into one vector.",
        params = [param(
            :n, 2; kind = :int, min = 1, max = 64, label = "Inputs", structural = true)],
        ports = prm -> ([port(Symbol("u", i); width = 0, unit = "") for i in 1:prm[:n]],
            [port(:y; width = 0)]),
        widths = b -> (ws = [get(b.inw, Symbol("u", i), 0) for i in 1:b.prm[:n]];
            Dict(:y => any(==(0), ws) ? 0 : sum(ws))),
        out = (b, q) -> Any[u(b, Symbol("u", i), j) for i in 1:b.prm[:n]
                            for j in 1:b.inw[Symbol("u", i)]], equations = b -> ["y = [u₁; u₂; …]"]))
    register_block!(BlockDef(; type = "control.demux",
        title = "Demux",
        category = cat,
        shape = "bar",
        doc = "Splits a vector into parts of the given sizes.",
        params = [param(:sizes, [1.0, 1.0]; kind = :vector, min = 1.0,
            label = "Sizes", structural = true)],
        ports = prm -> ([port(:u; width = Int(sum(prm[:sizes])))],
            [port(Symbol("y", i); width = Int(w)) for (i, w) in enumerate(prm[:sizes])]), validate = prm -> all(
            isinteger, prm[:sizes]) ? String[] : ["sizes must be whole numbers"],
        out = (b, q) -> (
            k = parse(Int, String(q)[2:end]); o = Int(sum(b.prm[:sizes][1:(k - 1)]));
            Any[u(b, :u, o + i) for i in 1:Int(b.prm[:sizes][k])]), equations = b -> ["[y₁; y₂; …] = u"]))
    register_block!(BlockDef(; type = "control.selector", title = "Selector",
        category = cat, symbol = "text:u[i]",
        doc = "Picks elements of a vector by position, starting at 1.",
        params = [
            param(:index, [1.0]; kind = :vector, min = 1.0,
                label = "Elements", structural = true),
            param(
                :width, 2; kind = :int, min = 1, label = "Input width", structural = true)],
        ports = prm -> (
            [port(:u; width = prm[:width])], [port(:y; width = length(prm[:index]))]), validate = prm -> all(
            i -> isinteger(i) && i <= prm[:width], prm[:index]) ? String[] :
                                                                                                         ["elements must be whole numbers within the input width"],
        out = (b, q) -> Any[u(b, :u, Int(i)) for i in b.prm[:index]], equations = b -> ["y = u[index]"]))
    register_block!(BlockDef(;
        type = "control.convert", title = "Unit Conversion", category = cat,
        symbol = "text:unit", doc = "Converts between units of the same quantity.",
        params = [param(:from, "rpm"; kind = :string, label = "From"),
            param(:to, "rad/s"; kind = :string, label = "To")],
        ports = prm -> ([port(:u; width = 0, unit = prm[:from])],
            [port(:y; width = 0, unit = prm[:to])]), validate = prm -> (
            unitfactor(prm[:from], prm[:to]); String[]),
        runtime = prm -> [:k => [unitfactor(prm[:from], prm[:to])]], out = (b, q) -> each(
            i -> :($(p(b, :k)) * $(u(b, :u, i))), b),
        equations = b -> ["y [$(b.prm[:to])] = $(unitfactor(b.prm[:from], b.prm[:to])) · u [$(b.prm[:from])]"]))
end

const SAFE_CALLS = Dict{Symbol, Any}(
    :+ => +, :- => -, :* => *, :/ => /, :^ => ^, :sin => sin,
    :cos => cos, :tan => tan, :asin => asin, :acos => acos,
    :atan => atan, :sinh => sinh, :cosh => cosh, :tanh => tanh,
    :exp => exp, :log => log, :sqrt => sqrt, :abs => abs, :min => min, :max => max,
    :sign => sign, :floor => floor, :ceil => ceil, :mod => mod,
    :ifelse => ifelse, :< => <, :> => >, :<= => <=, :>= => >=)
"Parse a formula and accept it only if every node is on the allow list."
function safeexpr(txt::AbstractString, n::Int)
    length(txt) <= 2000 || throw(ArgumentError("the formula is too long"))
    ex = try
        Meta.parse(txt)
    catch
        throw(ArgumentError("cannot read the formula \"$txt\""))
    end
    function chk(e)
        e isa Real && return Float64(e)
        if e isa Symbol
            e === :t && return e
            e === :pi && return Float64(pi)
            any(i -> e === Symbol("u", i), 1:n) && return e
            throw(ArgumentError("\"$e\" is not an input; use u1…u$n, t or pi"))
        end
        if e isa Expr && e.head === :call && e.args[1] isa Symbol &&
           haskey(SAFE_CALLS, e.args[1])
            return Expr(:call, SAFE_CALLS[e.args[1]], chk.(e.args[2:end])...)
        end
        throw(ArgumentError("\"$(first(string(e), 60))\" is not allowed in a formula"))
    end
    return chk(ex)
end
function substitute(e, b)
    e isa Symbol && e !== :t ? u(b, e) :
    e isa Expr ? Expr(e.head, e.args[1], [substitute(a, b) for a in e.args[2:end]]...) : e
end

# ================================================================ Nonlinear
let cat = "Nonlinear"
    limitpars = [param(:lower, -1.0; label = "Lower limit"),
        param(:upper, 1.0; label = "Upper limit")]
    ordered = prm -> prm[:lower] < prm[:upper] ? String[] :
                     ["the lower limit must be below the upper limit"]
    register_block!(BlockDef(; type = "control.saturation",
        title = "Saturation",
        category = cat,
        symbol = "saturation",
        doc = "Limits its input to a range. Reaching or leaving a limit is located exactly.",
        params = limitpars,
        ports = passthrough,
        validate = ordered,
        out = (b, q) -> each(i -> :($(sat)($(u(b, :u, i)), $(p(b, :lower)), $(p(b, :upper)))), b),
        guards = b -> [Guard(expr = :($(u(b, :u, i)) - $(p(b, q))), label = "$q limit")
                       for i in 1:width(b, :u) for q in (:upper, :lower)], equations = b -> ["y = min(max(u, lower), upper)"]))
    register_block!(BlockDef(;
        type = "control.deadzone", title = "Dead Zone", category = cat,
        symbol = "deadzone", doc = "Zero inside the band, offset outside it.",
        params = limitpars, ports = passthrough, validate = ordered,
        out = (b, q) -> each(i -> :($(deadzone)($(u(b, :u, i)), $(p(b, :lower)), $(p(b, :upper)))), b),
        guards = b -> [Guard(expr = :($(u(b, :u, i)) - $(p(b, q))), label = "$q edge")
                       for i in 1:width(b, :u) for q in (:upper, :lower)], equations = b -> ["y = 0 inside [lower, upper]; u − limit outside"]))
    register_block!(BlockDef(; type = "control.relay",
        title = "Relay",
        category = cat,
        symbol = "relay",
        doc = "Switches on above one threshold and off below a lower one. The gap prevents endless switching.",
        params = [param(:on, 0.5; label = "Switch-on point"),
            param(:off, -0.5; label = "Switch-off point"),
            param(:yon, 1.0; label = "Output when on"),
            param(:yoff, 0.0; label = "Output when off")], ports = prm -> (
            [port(:u)], [port(:y)]),
        validate = prm -> prm[:on] >= prm[:off] ? String[] :
                          ["the switch-on point must not be below the switch-off point"],
        modes = b -> Any[:(ifelse($(u(b, :u)) >= $(p(b, :on)), 1.0, 0.0))], out = (
            b, q) -> Any[:(ifelse($(md(b)) > 0.5, $(p(b, :yon)), $(p(b, :yoff))))],
        guards = b -> [
            Guard(expr = :($(u(b, :u)) - $(p(b, :on))), dir = 1, kind = :mode,
                actions = [:($(md(b)) = 1.0)], label = "switch on", priority = 20),
            Guard(expr = :($(u(b, :u)) - $(p(b, :off))), dir = -1, kind = :mode,
                actions = [:($(md(b)) = 0.0)], label = "switch off", priority = 20)], equations = b -> ["on when u ≥ on; off when u ≤ off; unchanged in between"]))
end

# ================================================================ Continuous
tfpoly(v) = (k = findfirst(!=(0), v); k === nothing ? Float64[] : v[k:end])
"Controllable canonical realisation of num/den, highest power first."
function tf2ss(num, den)
    a, c = tfpoly(den), tfpoly(num)
    isempty(a) && throw(ArgumentError("the denominator is zero"))
    n = length(a) - 1
    length(c) - 1 <= n ||
        throw(ArgumentError("the transfer function is improper: the numerator has a higher order than the denominator, which would need ideal differentiation"))
    c = [zeros(n + 1 - length(c)); c] ./ a[1]
    a = a ./ a[1]
    D = c[1]
    A = zeros(n, n)
    for i in 1:n
        A[1, i] = -a[i + 1]
        i > 1 && (A[i, i - 1] = 1.0)
    end
    B = [i == 1 ? 1.0 : 0.0 for i in 1:n]
    C = [c[i + 1] - a[i + 1] * D for i in 1:n]
    return A, reshape(B, n, 1), reshape(C, 1, n), fill(D, 1, 1)
end
function ssrow(b, M, xr, ur, i, n)
    A = b.prm[:_ss]
    X, Y = A[M[1]], A[M[2]]
    terms = Any[:($(p(b, M[1], i + (j - 1) * size(X, 1))) * $(xr(j)))
                for j in axes(X, 2) if X[i, j] != 0]
    append!(terms,
        Any[:($(p(b, M[2], i + (j - 1) * size(Y, 1))) * $(ur(j)))
            for j in axes(Y, 2) if Y[i, j] != 0])
    return addall(terms)
end
ssmats(prm) = (; A = prm[:A], B = prm[:B], C = prm[:C], D = prm[:D])
function sscheck(prm)
    n = size(prm[:A], 1)
    errs = String[]
    size(prm[:A], 2) == n || push!(errs, "A must be square")
    size(prm[:B], 1) == n || push!(errs, "B needs $n rows")
    size(prm[:C], 2) == n || push!(errs, "C needs $n columns")
    size(prm[:D]) == (size(prm[:C], 1), size(prm[:B], 2)) ||
        push!(errs, "D must be $(size(prm[:C], 1))×$(size(prm[:B], 2))")
    length(prm[:x0]) in (n, 1) || push!(errs, "the initial state needs $n values")
    return errs
end
initial(b, n) = (v = b.prm[:x0]; length(v) == n ? v : fill(v[1], n))
const BIG_STATE = 16
function csr(A)
    n = size(A, 1)
    rp, cols, vals = [1], Int[], Float64[]
    for i in 1:n
        for j in 1:n
            A[i, j] != 0 && (push!(cols, j); push!(vals, A[i, j]))
        end
        push!(rp, length(cols) + 1)
    end
    return rp, cols, vals
end
let cat = "Continuous"
    register_block!(BlockDef(; type = "control.integrator",
        title = "Integrator",
        category = cat,
        symbol = "frac:1|s",
        doc = "Accumulates its input over time. Optional limits stop the state at a boundary, and an optional reset input restores the initial value.",
        params = [param(:x0, [0.0]; kind = :vector, label = "Initial value"),
            param(:limited, false; kind = :bool, label = "Limit output", structural = true),
            param(:lower, -1e6; label = "Lower limit"),
            param(:upper, 1e6; label = "Upper limit"),
            param(:reset, "none"; kind = :enum,
                options = ["none", "rising", "falling"], label = "Reset",
                doc = "Reset when the reset input crosses zero in this direction.",
                structural = true),
            param(:external, false; kind = :bool,
                label = "Reset value from input", structural = true)],
        ports = prm -> (
            [port(:u; width = 0);
             prm[:reset] == "none" ? Port[] : [port(:r; label = "reset")];
             prm[:external] && prm[:reset] != "none" ?
             [port(:x0; label = "reset value", width = 0)] : Port[]],
            [port(:y; width = 0)]),
        widths = b -> (w = max(get(b.inw, :u, 0), length(b.prm[:x0])); Dict(:y => w)), nx = b -> width(b, :y), x0 = b -> initial(
            b, b.nx),
        validate = prm -> !prm[:limited] || prm[:lower] < prm[:upper] ? String[] :
                          ["the lower limit must be below the upper limit"],
        out = (b, q) -> each(i -> x(b, i), b),
        deriv = b -> each(
            i -> b.prm[:limited] ?
                 :($(limitedrate)($(u(b, :u, i)), $(x(b, i)), $(p(b, :lower)), $(p(b, :upper)))) :
                 u(b, :u, i),
            b),
        guards = function (b)
            g = Guard[]
            if b.prm[:limited]
                for i in 1:b.nx
                    push!(g,
                        Guard(expr = :($(x(b, i)) - $(p(b, :upper))), dir = 1,
                            kind = :reset, actions = [:($(x(b, i)) = $(p(b, :upper)))],
                            label = "upper limit"))
                    push!(g,
                        Guard(expr = :($(x(b, i)) - $(p(b, :lower))), dir = -1,
                            kind = :reset, actions = [:($(x(b, i)) = $(p(b, :lower)))],
                            label = "lower limit"))
                    push!(g, Guard(expr = u(b, :u, i), label = "integrand changes sign"))
                end
            end
            if b.prm[:reset] != "none"
                push!(g,
                    Guard(expr = u(b, :r), dir = b.prm[:reset] == "rising" ? 1 : -1,
                        kind = :reset, label = "reset", priority = 10,
                        actions = [:($(x(b, i)) = $(b.prm[:external] ? u(b, :x0, i) :
                                                    p(b, :x0, i))) for i in 1:b.nx]))
            end
            g
        end, equations = b -> [
            "dx/dt = u" * (b.prm[:limited] ? ", held at the limits" : ""),
            "y = x,  x(0) = x₀"]))
    register_block!(BlockDef(;
        type = "control.first_order", title = "First-Order Plant", category = cat,
        symbol = "frac:K|τs + 1", doc = "A plant with one time constant.",
        params = [param(:K, 1.0; label = "Static gain K"),
            param(:tau, 1.0; label = "Time constant τ", unit = "s", min = 1e-12),
            param(:x0, 0.0; label = "Initial output")], ports = prm -> (
            [port(:u)], [port(:y)]),
        nx = b -> 1, x0 = b -> [b.prm[:x0]], out = (b, q) -> Any[x(b)],
        deriv = b -> Any[:(($(p(b, :K)) * $(u(b, :u)) - $(x(b))) / $(p(b, :tau)))],
        equations = b -> ["τ·dy/dt = −y + K·u", "y(0) = y₀"]))
    register_block!(BlockDef(; type = "control.transfer_function",
        title = "Transfer Function",
        category = cat,
        symbol = "tf",
        doc = "A rational transfer function in s, coefficients from the highest power down. Realised in controllable canonical form, starting at rest.",
        params = [param(:num, [1.0]; kind = :vector, label = "Numerator"),
            param(:den, [1.0, 1.0]; kind = :vector, label = "Denominator")], ports = prm -> (
            [port(:u)], [port(:y)]),
        validate = prm -> (tf2ss(prm[:num], prm[:den]); String[]), runtime = prm -> (
            prm[:_ss] = (; zip((:A, :B, :C, :D), tf2ss(prm[:num], prm[:den]))...);
            [k => vec(prm[:_ss][k]) for k in (:A, :B, :C, :D)]),
        nx = b -> size(b.prm[:_ss].A, 1), out = (b, q) -> Any[ssrow(
            b, (:C, :D), j -> x(b, j), j -> u(b, :u, j), 1, b.nx)],
        deriv = b -> Any[ssrow(b, (:A, :B), j -> x(b, j), j -> u(b, :u, j), i, b.nx)
                         for i in 1:b.nx], equations = b -> ["Y(s)/U(s) = ($(polytext(b.prm[:num], "s"))) / ($(polytext(b.prm[:den], "s")))"]))
    ssparams = [param(:A, [0.0 1.0; -1.0 -1.0]; kind = :matrix, label = "A"),
        param(:B, [0.0; 1.0;;]; kind = :matrix, label = "B"),
        param(:C, [1.0 0.0]; kind = :matrix, label = "C"),
        param(:D, [0.0;;]; kind = :matrix, label = "D"),
        param(:x0, [0.0]; kind = :vector, label = "Initial state")]
    ssports = prm -> ([port(:u; width = size(prm[:B], 2))],
        [port(:y; width = size(prm[:C], 1)),
            port(:x; label = "state", width = size(prm[:A], 1), probe = true)])
    register_block!(BlockDef(; type = "control.state_space",
        title = "State Space",
        category = cat,
        symbol = "text:ẋ=Ax+Bu",
        doc = "A linear system in state-space form with any number of inputs and outputs. Large sparse A matrices are stored sparsely.",
        params = ssparams, ports = ssports, validate = sscheck,
        runtime = prm -> (prm[:_ss] = ssmats(prm);
            [:A => (size(prm[:A], 1) > BIG_STATE ? csr(prm[:A])[3] : vec(prm[:A])),
                :B => vec(prm[:B]), :C => vec(prm[:C]), :D => vec(prm[:D])]),
        idxs = b -> size(b.prm[:A], 1) > BIG_STATE ? (r = csr(b.prm[:A]); [r[1]; r[2]]) :
                    Int[],
        nx = b -> size(b.prm[:A], 1), x0 = b -> initial(b, b.nx),
        out = (b, q) -> q === :x ? Any[x(b, i) for i in 1:b.nx] :
                        each(
            i -> ssrow(
                b, (:C, :D), j -> x(b, j), j -> u(b, :u, j), i, b.nx), b),
        deriv = b -> Any[ssrow(b, (:A, :B), j -> x(b, j), j -> u(b, :u, j), i, b.nx)
                         for i in 1:b.nx],
        derivbulk = function (b)
            b.nx > BIG_STATE || return nothing
            B = b.prm[:B]
            st = Expr[:(dx[$(b.xoff + i)] = $(addall(Any[:($(p(b, :B, i + (j - 1) * b.nx)) *
                                                           $(u(b, :u, j)))
                                                         for j in axes(B, 2)
                                                         if B[i, j] != 0])))
                      for i in 1:b.nx]
            push!(st, :($(csrmul!)(
                dx, x, p, R.idx, $(b.poff[:A][1]), $(b.ioff), $(b.xoff), $(b.nx))))
            st
        end, equations = b -> ["dx/dt = A x + B u", "y = C x + D u"]))
end
function polytext(v, s)
    c = tfpoly(v)
    isempty(c) && return "0"
    n = length(c)
    terms = String[]
    for (i, a) in enumerate(c)
        a == 0 && continue
        k = n - i
        mag = abs(a) == 1 && k > 0 ? "" :
              isinteger(a) ? string(Int(abs(a))) : string(abs(a))
        push!(terms,
            (isempty(terms) ? (a < 0 ? "−" : "") : (a < 0 ? " − " : " + ")) * mag *
            (k == 0 ? "" : k == 1 ? s : s * sup(k)))
    end
    return join(terms)
end
function sup(k)
    join(("⁰¹²³⁴⁵⁶⁷⁸⁹"[nextind("⁰¹²³⁴⁵⁶⁷⁸⁹", 0, parse(Int, c) + 1)] for c in string(k)))
end

# ================================================================ Discrete
let cat = "Discrete"
    register_block!(BlockDef(;
        type = "control.zoh", title = "Sample and Hold", category = cat, symbol = "zoh",
        doc = "Samples its input at every tick and holds it until the next.",
        params = [TS, OFFSET, param(:y0, 0.0; label = "Output before the first sample")],
        ports = passthrough,
        clock = sampled, anyrate = true, y0 = b -> b.prm[:y0], out = (b, q) -> each(i -> u(b, :u, i), b),
        equations = b -> ["y(t) = u(t_k) for t_k ≤ t < t_{k+1}"]))
    register_block!(BlockDef(; type = "control.rate_transition",
        title = "Rate Transition",
        category = cat,
        symbol = "text:⇄",
        params = [TS,
            OFFSET,
            param(:delay,
                false;
                kind = :bool,
                label = "Add one-sample delay",
                doc = "Output the value from the previous receiving sample. Use it when the slow side must not depend on the fast side within the same instant.",
                structural = true),
            param(:y0, 0.0; label = "Initial output")],
        doc = "Carries data from one sample rate to another. At a shared instant the receiver sees the value the sender has just computed, unless the one-sample delay is on.", ports = passthrough, clock = sampled, anyrate = true, y0 = b -> b.prm[:y0],
        nd = b -> b.prm[:delay] ? width(b, :y) : 0, d0 = b -> fill(b.prm[:y0], b.nd),
        out = (b, q) -> each(i -> b.prm[:delay] ? d(b, i) : u(b, :u, i), b),
        update = b -> each(i -> u(b, :u, i), b),
        equations = b -> [b.prm[:delay] ? "y[k] = u[k−1]" : "y[k] = u(t_k)"]))
    register_block!(BlockDef(;
        type = "control.unit_delay", title = "Unit Delay", category = cat,
        symbol = "frac:1|z", doc = "Outputs the input from the previous sample.",
        params = [param(:x0, [0.0]; kind = :vector, label = "Initial output"), TS, OFFSET],
        ports = passthrough,
        clock = sampled, nd = b -> width(b, :y), d0 = b -> initial(b, b.nd), y0 = b -> b.prm[:x0][1],
        out = (b, q) -> each(i -> d(b, i), b), update = b -> each(i -> u(b, :u, i), b),
        equations = b -> ["y[k] = u[k−1],  y[0] = x₀"]))
    register_block!(BlockDef(;
        type = "control.discrete_integrator", title = "Discrete Integrator",
        category = cat, symbol = "frac:Ts|z−1",
        doc = "Accumulates samples with the chosen rule.",
        params = [param(:K, 1.0; label = "Gain"),
            param(:x0, 0.0; label = "Initial value"),
            param(:method, "forward"; kind = :enum,
                options = ["forward", "backward", "trapezoidal"],
                label = "Rule", structural = true),
            TS,
            OFFSET], ports = prm -> ([port(:u)], [port(:y)]),
        clock = sampled, nd = b -> 1, d0 = b -> [b.prm[:x0]], y0 = b -> b.prm[:x0],
        out = (b, q) -> (h = :($(p(b, :K)) * $(p(b, :Ts)));
            m = b.prm[:method];
            Any[m == "forward" ? d(b) :
                m == "backward" ? :($(d(b)) + $h * $(u(b, :u))) :
                :($(d(b)) + 0.5 * $h * $(u(b, :u)))]),
        update = b -> Any[:($(d(b)) + $(p(b, :K)) * $(p(b, :Ts)) * $(u(b, :u)))],
        equations = b -> [Dict("forward" => "y[k+1] = y[k] + K·Ts·u[k]",
            "backward" => "y[k] = y[k−1] + K·Ts·u[k]",
            "trapezoidal" => "y[k] = y[k−1] + K·Ts·(u[k] + u[k−1])/2")[b.prm[:method]]]))
    register_block!(BlockDef(; type = "control.discrete_tf",
        title = "Discrete Transfer Function",
        category = cat,
        symbol = "tfz",
        doc = "A rational transfer function in z, coefficients from the highest power down.",
        params = [param(:num, [0.1]; kind = :vector, label = "Numerator"),
            param(:den, [1.0, -0.9]; kind = :vector, label = "Denominator"), TS, OFFSET], ports = prm -> (
            [port(:u)], [port(:y)]), clock = sampled,
        validate = prm -> (tf2ss(prm[:num], prm[:den]); String[]), runtime = prm -> (
            prm[:_ss] = (; zip((:A, :B, :C, :D), tf2ss(prm[:num], prm[:den]))...);
            [k => vec(prm[:_ss][k]) for k in (:A, :B, :C, :D)]),
        nd = b -> size(b.prm[:_ss].A, 1), out = (b, q) -> Any[ssrow(
            b, (:C, :D), j -> d(b, j), j -> u(b, :u, j), 1, b.nd)],
        update = b -> Any[ssrow(b, (:A, :B), j -> d(b, j), j -> u(b, :u, j), i, b.nd)
                          for i in 1:b.nd],
        equations = b -> ["Y(z)/U(z) = ($(polytext(b.prm[:num], "z"))) / ($(polytext(b.prm[:den], "z")))"]))
    register_block!(BlockDef(;
        type = "control.discrete_state_space", title = "Discrete State Space",
        category = cat, symbol = "text:x⁺=Ax+Bu", doc = "A sampled linear system.",
        params = [param(:A, [0.9;;]; kind = :matrix, label = "A"),
            param(:B, [0.1;;]; kind = :matrix, label = "B"),
            param(:C, [1.0;;]; kind = :matrix, label = "C"),
            param(:D, [0.0;;]; kind = :matrix, label = "D"),
            param(:x0, [0.0]; kind = :vector, label = "Initial state"), TS, OFFSET],
        ports = prm -> (
            [port(:u; width = size(prm[:B], 2))], [port(:y; width = size(prm[:C], 1))]), clock = sampled,
        validate = sscheck,
        runtime = prm -> (
            prm[:_ss] = ssmats(prm); [k => vec(prm[k]) for k in (:A, :B, :C, :D)]),
        nd = b -> size(b.prm[:A], 1), d0 = b -> initial(b, b.nd),
        out = (b, q) -> each(
            i -> ssrow(
                b, (:C, :D), j -> d(b, j), j -> u(b, :u, j), i, b.nd), b),
        update = b -> Any[ssrow(b, (:A, :B), j -> d(b, j), j -> u(b, :u, j), i, b.nd)
                          for i in 1:b.nd], equations = b -> [
            "x[k+1] = A x[k] + B u[k]", "y[k] = C x[k] + D u[k]"]))
end

# ================================================================ Controllers
let cat = "Controllers"
    pidpars = [param(:Kp, 1.0; label = "Proportional gain Kp"),
        param(:Ki, 1.0; label = "Integral gain Ki", unit = "1/s",
            doc = "Integral action is Ki ∫ e dt, so Ki = Kp/Ti."),
        param(:Kd, 0.0; label = "Derivative gain Kd", unit = "s"),
        param(:Tf, 0.01; label = "Derivative filter Tf", unit = "s", min = 0.0,
            doc = "Time constant of the first-order filter on the derivative."), param(
            :b, 1.0; label = "Setpoint weight b",
            doc = "Fraction of the reference seen by the proportional term."),
        param(:c, 0.0; label = "Derivative setpoint weight c",
            doc = "0 differentiates only the measurement, 1 differentiates the error."), param(
            :lower, -1e6; label = "Lower limit"),
        param(:upper, 1e6; label = "Upper limit"),
        param(:antiwindup, "conditional"; kind = :enum,
            options = ["none", "conditional", "back-calculation"],
            label = "Anti-windup", structural = true), param(
            :Tt, 1.0; label = "Tracking time Tt", unit = "s",
            min = 1e-9, doc = "Back-calculation only."),
        param(:I0, 0.0; label = "Initial integral"),
        param(:unit, ""; kind = :string, label = "Output unit")]
    pidports = prm -> (
        [
            port(:r; label = "reference", unit = "~e"), port(:y; label = "measurement", unit = "~e")],
        [port(:u; label = "output", unit = prm[:unit]),
            port(:v; label = "unlimited output", unit = prm[:unit], probe = true),
            port(:I; label = "integral", probe = true)])
    valid = prm -> prm[:lower] < prm[:upper] ? String[] :
                   ["the lower limit must be below the upper limit"]
    err(b) = :($(u(b, :r)) - $(u(b, :y)))
    prop(b) = :($(p(b, :Kp)) * ($(p(b, :b)) * $(u(b, :r)) - $(u(b, :y))))
    dsig(b) = :($(p(b, :c)) * $(u(b, :r)) - $(u(b, :y)))
    register_block!(BlockDef(; type = "control.pid",
        title = "PID Controller",
        category = cat,
        symbol = "text:PID",
        params = pidpars,
        ports = pidports,
        doc = "Continuous PID in parallel form with a filtered derivative, output limits and anti-windup. The output is limited after all three terms are added.",
        validate = prm -> [valid(prm);
                           prm[:Kd] != 0 && prm[:Tf] <= 0 ?
                           ["the derivative needs a positive filter time constant"] :
                           String[]], nx = b -> 2,
        x0 = b -> [b.prm[:I0], 0.0],
        out = function (b, q)
            deriv = :(ifelse($(p(b, :Kd)) == 0.0, 0.0,
                $(p(b, :Kd)) * ($(dsig(b)) - $(x(b, 2))) / $(p(b, :Tf))))
            q === :I ? Any[x(b, 1)] :
            q === :v ? Any[:($(prop(b)) + $(x(b, 1)) + $deriv)] :
            Any[:($(sat)($(y(b, :v)), $(p(b, :lower)), $(p(b, :upper))))]
        end,
        deriv = b -> (aw = b.prm[:antiwindup];
            e = err(b);
            Any[
                aw == "none" ? :($(p(b, :Ki)) * $e) :
                aw == "conditional" ?
                :($(softint)($(y(b, :v)), $(p(b, :lower)), $(p(b, :upper)), $(p(b, :Ki)) *
                                                                            $e)) :
                :($(p(b, :Ki)) * $e + ($(y(b, :u)) - $(y(b, :v))) / $(p(b, :Tt))), :(ifelse(
                    $(p(b, :Kd)) == 0.0, 0.0, ($(dsig(b)) - $(x(b, 2))) / $(p(b, :Tf))))]),
        guards = b -> [[Guard(expr = :($(y(b, :v)) - $(p(b, q))), label = "$q limit")
                        for q in (:upper, :lower)];
                       b.prm[:antiwindup] == "conditional" ?
                       [Guard(expr = err(b), label = "error changes sign")] : Guard[]],
        equations = b -> ["v = Kp·(b·r − y) + I + Kd·s/(Tf·s + 1)·(c·r − y)",
            "u = min(max(v, lower), upper)",
            Dict("none" => "dI/dt = Ki·(r − y)",
                "conditional" => "dI/dt = Ki·(r − y), fading to zero over a band of 0.1 % of the limit range outside the limits while the error pushes further out",
                "back-calculation" => "dI/dt = Ki·(r − y) + (u − v)/Tt")[b.prm[:antiwindup]]]))
    register_block!(BlockDef(; type = "control.discrete_pid",
        title = "Discrete PID",
        category = cat,
        symbol = "text:PID z",
        params = [pidpars;
                  param(:method,
                      "forward";
                      kind = :enum,
                      options = ["forward", "backward"],
                      label = "Integration rule",
                      doc = "forward: the output uses the integral accumulated up to the previous sample. backward: the present error is included.",
                      structural = true); TS; OFFSET],
        ports = pidports, validate = valid,
        clock = sampled,
        nd = b -> 3,
        d0 = b -> [b.prm[:I0], 0.0, NaN],
        doc = "Sampled PID with the same terms as the continuous one. The output is computed first, limited, and only then is the integral updated.",
        y0 = b -> 0.0,
        out = function (b, q)
            inc = :($(p(b, :Ki)) * $(p(b, :Ts)) * $(err(b)))
            dk = discreted(b, dsig(b))
            I = b.prm[:method] == "backward" ? :($(d(b, 1)) + $inc) : d(b, 1)
            q === :I ? Any[d(b, 1)] :
            q === :v ? Any[:($(prop(b)) + $I + $dk)] :
            Any[:($(sat)($(y(b, :v)), $(p(b, :lower)), $(p(b, :upper))))]
        end,
        update = function (b)
            inc = :($(p(b, :Ki)) * $(p(b, :Ts)) * $(err(b)))
            aw = b.prm[:antiwindup]
            Any[
                aw == "none" ? :($(d(b, 1)) + $inc) :
                aw == "conditional" ?
                :($(d(b, 1)) +
                  $(condint)($(y(b, :v)), $(p(b, :lower)), $(p(b, :upper)), $inc)) :
                :($(d(b, 1)) + $inc +
                  $(p(b, :Ts)) / $(p(b, :Tt)) * ($(y(b, :u)) - $(y(b, :v)))), discreted(b, dsig(b)), dsig(b)]
        end,
        equations = b -> [
            "v[k] = Kp·(b·r[k] − y[k]) + I[k]" *
            (b.prm[:method] == "backward" ? " + Ki·Ts·e[k]" : "") * " + D[k]",
            "D[k] = (Tf·D[k−1] + Kd·(δ[k] − δ[k−1]))/(Tf + Ts),  δ = c·r − y",
            "u[k] = min(max(v[k], lower), upper)",
            Dict("none" => "I[k+1] = I[k] + Ki·Ts·e[k]",
                "conditional" => "I[k+1] = I[k] + Ki·Ts·e[k], unless v is beyond a limit and e pushes further out",
                "back-calculation" => "I[k+1] = I[k] + Ki·Ts·e[k] + (Ts/Tt)·(u[k] − v[k])")[b.prm[:antiwindup]]]))
    register_block!(BlockDef(; type = "control.state_feedback", title = "State Feedback",
        category = cat, symbol = "text:−Kx",
        doc = "u = Kr·r − K x. The order of K must match the order of the state vector.",
        params = [param(:K, [1.0 1.0]; kind = :matrix, label = "Gain K"),
            param(:Kr, 1.0; label = "Reference gain Kr"),
            param(:states,
                "x1, x2";
                kind = :string,
                label = "State order",
                doc = "For documentation: the names of the states in the order K expects them.")],
        ports = prm -> (
            [port(:x; label = "state", width = size(prm[:K], 2)),
                port(:r; label = "reference", optional = true)],
            [port(:u; label = "output", width = size(prm[:K], 1))]),
        out = (b, q) -> (n = size(b.prm[:K], 1);
            each(
                i -> :($(p(b, :Kr)) * $(u(b, :r)) -
                       $(addall(Any[:($(p(b, :K, i + (j - 1) * n)) * $(u(b, :x, j)))
                                    for j in axes(b.prm[:K], 2)]))),
                b,
                :u)), equations = b -> ["u = Kr·r − K x", "state order: " * b.prm[:states]]))
    register_block!(BlockDef(; type = "control.observer", title = "Luenberger Observer",
        category = cat, symbol = "text:x̂",
        doc = "Estimates the state of a linear plant from its input and measured output.",
        params = [param(:A, [0.0 1.0; 0.0 0.0]; kind = :matrix, label = "A"),
            param(:B, [0.0; 1.0;;]; kind = :matrix, label = "B"),
            param(:C, [1.0 0.0]; kind = :matrix, label = "C"),
            param(:L, [2.0; 1.0;;]; kind = :matrix, label = "Observer gain L"),
            param(:x0, [0.0]; kind = :vector, label = "Initial estimate")],
        ports = prm -> (
            [port(:u; label = "plant input", width = size(prm[:B], 2)),
                port(:y; label = "measurement", width = size(prm[:C], 1))],
            [port(:xhat; label = "estimate", width = size(prm[:A], 1))]),
        validate = prm -> (n = size(prm[:A], 1);
            String[e
                   for (ok, e) in ((size(prm[:A], 2) == n, "A must be square"),
                           (size(prm[:B], 1) == n, "B needs $n rows"),
                           (size(prm[:C], 2) == n, "C needs $n columns"),
                           (size(prm[:L]) == (n, size(prm[:C], 1)),
                           "L must be $n×$(size(prm[:C], 1))")) if !ok]),
        runtime = prm -> [
            :M => vec(prm[:A] - prm[:L] * prm[:C]), :B => vec(prm[:B]), :L => vec(prm[:L])], nx = b -> size(
            b.prm[:A], 1), x0 = b -> initial(b, b.nx),
        out = (b, q) -> each(i -> x(b, i), b, :xhat),
        deriv = b -> (n = b.nx;
            Any[addall(Any[Any[:($(p(b, :M, i + (j - 1) * n)) * $(x(b, j))) for j in 1:n];
                           Any[:($(p(b, :B, i + (j - 1) * n)) * $(u(b, :u, j)))
                               for j in axes(b.prm[:B], 2)];
                           Any[:($(p(b, :L, i + (j - 1) * n)) * $(u(b, :y, j)))
                               for j in axes(b.prm[:L], 2)]]) for i in 1:n]),
        equations = b -> ["dx̂/dt = A x̂ + B u + L (y − C x̂)"]))
end
# On the first sample there is no earlier value, so the derivative starts at zero.
@inline firstdiff(now, before) = isnan(before) ? 0.0 : now - before
function discreted(b, δ)
    :(($(p(b, :Tf)) * $(d(b, 2)) + $(p(b, :Kd)) * $(firstdiff)($δ, $(d(b, 3)))) /
      ($(p(b, :Tf)) + $(p(b, :Ts))))
end

# ================================================================ Plants
let cat = "Plants"
    register_block!(BlockDef(; type = "control.dc_motor",
        title = "DC Motor",
        category = cat,
        symbol = "motor",
        doc = "Permanent-magnet DC machine. Positive load torque opposes positive rotation; with it negative, the shaft drives the machine and it generates.",
        params = [param(:R, 2.0; label = "Armature resistance", unit = "Ω", min = 1e-9),
            param(:L, 0.1; label = "Armature inductance", unit = "H", min = 1e-12),
            param(:J, 0.01; label = "Inertia", unit = "kg·m²", min = 1e-12),
            param(:b, 0.01; label = "Viscous friction", unit = "N·m·s/rad", min = 0.0),
            param(:k,
                0.1;
                label = "Machine constant ke = kt",
                unit = "V·s/rad",
                doc = "In SI units the back-EMF and torque constants are the same number."), param(
                :i0, 0.0; label = "Initial current", unit = "A"),
            param(:w0, 0.0; label = "Initial speed", unit = "rad/s")],
        ports = prm -> (
            [port(:v; label = "voltage", unit = "V"),
                port(:tau; label = "load torque", unit = "N·m", optional = true)],
            [port(:w; label = "speed", unit = "rad/s"),
                port(:i; label = "current", unit = "A"),
                port(:torque; label = "shaft torque", unit = "N·m", probe = true),
                port(:loss; label = "losses", unit = "W", probe = true),
                port(:p; label = "electrical power", unit = "W", probe = true)]),
        nx = b -> 2, x0 = b -> [b.prm[:i0], b.prm[:w0]],
        out = (b, q) -> Any[q === :i ? x(b, 1) :
                            q === :w ? x(b, 2) :
                            q === :torque ? :($(p(b, :k)) * $(x(b, 1))) :
                            q === :p ? :($(u(b, :v)) * $(x(b, 1))) :
                            :($(p(b, :R)) * $(x(b, 1)) * $(x(b, 1)) +
                              $(p(b, :b)) * $(x(b, 2)) * $(x(b, 2)))],
        deriv = b -> Any[
            :(($(u(b, :v)) - $(p(b, :R)) * $(x(b, 1)) - $(p(b, :k)) * $(x(b, 2))) /
              $(p(b, :L))), :(($(p(b, :k)) * $(x(b, 1)) - $(p(b, :b)) * $(x(b, 2)) -
                               $(u(b, :tau))) / $(p(b, :J)))],
        meters = b -> [Meter("electrical input", :input, y(b, :p)),
            Meter("shaft work", :served, :($(u(b, :tau)) * $(x(b, 2)))),
            Meter("copper and friction loss", :loss, y(b, :loss))],
        stores = b -> Pair{String, Any}[
            "magnetic" => :(0.5 * $(p(b, :L)) * $(x(b, 1)) * $(x(b, 1))), "kinetic" => :(0.5 * $(p(b, :J)) * $(x(
                b, 2)) * $(x(b, 2)))],
        equations = b -> ["L·di/dt = v − R·i − k·ω",
            "J·dω/dt = k·i − b·ω − τ_load", "losses = R·i² + b·ω²"]))
    register_block!(BlockDef(; type = "control.pendulum",
        title = "Inverted Pendulum",
        category = cat,
        symbol = "pendulum",
        doc = "A torque-driven pendulum. The angle is measured from upright, where the equilibrium is unstable.",
        params = [param(:m, 0.2; label = "Mass", unit = "kg", min = 1e-9),
            param(:l, 0.5; label = "Length", unit = "m", min = 1e-9),
            param(:b, 0.01; label = "Friction", unit = "N·m·s/rad", min = 0.0),
            param(:g, 9.81; label = "Gravity", unit = "m/s²"),
            param(:theta0, 0.1; label = "Initial angle", unit = "rad"),
            param(:w0, 0.0; label = "Initial speed", unit = "rad/s")],
        ports = prm -> ([port(:tau; label = "torque", unit = "N·m")],
            [port(:theta; label = "angle", unit = "rad"),
                port(:w; label = "speed", unit = "rad/s"),
                port(:x; label = "state [θ, ω]", width = 2)]), nx = b -> 2, x0 = b -> [
            b.prm[:theta0], b.prm[:w0]],
        out = (b, q) -> q === :x ? Any[x(b, 1), x(b, 2)] :
                        Any[q === :theta ? x(b, 1) : x(b, 2)],
        deriv = b -> Any[
            x(b, 2), :($(p(b, :g)) / $(p(b, :l)) * $(sin)($(x(b, 1))) +
                       ($(u(b, :tau)) - $(p(b, :b)) * $(x(b, 2))) /
                       ($(p(b, :m)) * $(p(b, :l)) * $(p(b, :l))))], equations = b -> [
            "dθ/dt = ω", "dω/dt = (g/l)·sin θ + (τ − b·ω)/(m·l²)"]))
end

# ================================================================ Displays and structure
register_block!(BlockDef(; type = "control.scope",
    title = "Scope",
    category = "Displays",
    shape = "scope",
    symbol = "scope",
    doc = "Plots its inputs in the scope panel. Traces are recorded at the run's output interval.",
    params = [param(
        :n, 1; kind = :int, min = 1, max = 16, label = "Inputs", structural = true)], ports = prm -> (
        [port(Symbol("u", i); width = 0) for i in 1:prm[:n]], Port[])))
register_block!(BlockDef(;
    type = "control.terminator", title = "Terminator", category = "Displays",
    shape = "terminator", doc = "Marks an output as deliberately unused.",
    ports = prm -> ([port(:u; width = 0)], Port[])))
const BOUNDARY = [param(:label, "port"; kind = :string, label = "Label"),
    param(:kind, "signal"; kind = :enum,
        options = ["signal", "power", "electrical", "phases", "shaft",
            "ac", "grid", "rotation", "translation", "heat", "magnetic"],
        label = "Kind", structural = true)]
register_block!(BlockDef(; type = "core.subsystem",
    title = "Subsystem",
    category = "Structure",
    shape = "subsystem",
    role = :subsystem,
    doc = "Groups blocks. Add Input Port and Output Port blocks inside to create terminals."))
register_block!(BlockDef(;
    type = "core.inport", title = "Input Port", category = "Structure",
    shape = "port", symbol = "value:label", role = :inport, params = BOUNDARY,
    doc = "A terminal on the left of the enclosing subsystem.",
    ports = prm -> prm[:kind] == "signal" ? (Port[], [port(:y; width = 0)]) :
                   (Port[], [port(:t; kind = Symbol(prm[:kind]))])))
register_block!(BlockDef(;
    type = "core.outport", title = "Output Port", category = "Structure",
    shape = "port", symbol = "value:label", role = :outport, params = BOUNDARY,
    doc = "A terminal on the right of the enclosing subsystem.",
    ports = prm -> prm[:kind] == "signal" ?
                   ([port(:u; width = 0, optional = true)], Port[]) :
                   ([port(:t; kind = Symbol(prm[:kind]))], Port[])))
register_block!(BlockDef(; type = "core.note", title = "Note", category = "Structure",
    shape = "note", symbol = "value:text", role = :note,
    params = [param(:text, "Note"; kind = :string, label = "Text")],
    doc = "Text on the diagram."))

# ================================================================ Electrical elements
let cat = "Electrical",
    pins = (port(:p; label = "+", kind = :electrical),
        port(:n; label = "−", kind = :electrical))

    probes = [port(:v; label = "voltage", unit = "V", probe = true),
        port(:i; label = "current", unit = "A", probe = true)]
    el(type, title, kind, symbol, doc, params; ins = Port[],
        sensor = nothing, eq = String[]) = register_block!(BlockDef(;
        type, title, category = cat, shape = "element", symbol, role = :element,
        doc = doc * " Voltage is v₊ − v₋ and positive current enters the + pin.", params,
        ports = prm -> ([pins[1]; ins],
            [pins[2];
             sensor === nothing ? probes :
             [port(q.name; label = q.label, unit = q.unit, probe = q.name !== sensor)
              for q in probes]]), traits = Dict{Symbol, Any}(:element => kind),
        validate = prm -> String[], runtime = prm -> Pair{Symbol, Vector{Float64}}[], equations = b -> eq))
    el("electrical.resistor",
        "Resistor", :resistor, "resistor", "Linear resistor.",
        [param(:R, 1000.0; label = "Resistance", unit = "Ω", min = 1e-9)];
        eq = ["v = R·i"])
    el("electrical.capacitor",
        "Capacitor",
        :capacitor,
        "capacitor",
        "Linear capacitor.",
        [param(:C, 1e-3; label = "Capacitance", unit = "F", min = 1e-15),
            param(:x0, 0.0; label = "Initial voltage", unit = "V")];
        eq = ["C·dv/dt = i"])
    el("electrical.inductor",
        "Inductor",
        :inductor,
        "inductor",
        "Linear inductor.",
        [param(:L, 1e-3; label = "Inductance", unit = "H", min = 1e-15),
            param(:x0, 0.0; label = "Initial current", unit = "A")];
        eq = ["L·di/dt = v"])
    el("electrical.voltage_source", "Voltage Source", :vsource, "vsource",
        "Holds the voltage given by its signal input.", ParamSpec[];
        ins = [port(:u; label = "voltage", unit = "V")], eq = ["v = u"])
    el("electrical.current_source", "Current Source", :isource, "isource",
        "Drives the current given by its signal input out of the + pin.",
        ParamSpec[]; ins = [port(:u; label = "current", unit = "A")], eq = ["i = −u"])
    el("electrical.voltmeter", "Voltage Sensor", :voltmeter,
        "voltmeter", "Measures a voltage without drawing current.",
        ParamSpec[]; sensor = :v, eq = ["i = 0"])
    el("electrical.ammeter", "Current Sensor", :ammeter, "ammeter",
        "Measures the current through it without a voltage drop.",
        ParamSpec[]; sensor = :i, eq = ["v = 0"])
    register_block!(BlockDef(; type = "electrical.ground", title = "Ground",
        category = cat, shape = "ground", symbol = "ground", role = :ground,
        doc = "The reference potential. Each separate circuit needs one. It also holds what moves: joined to a shaft or to something that moves in a line, it is a wall that stands still.",
        ports = prm -> ([port(:p; label = "", kind = :any)], Port[]),
        equations = b -> ["v = 0"]))
    register_block!(BlockDef(;
        type = "electrical.phase_splitter", title = "Phase Splitter",
        category = cat, shape = "physical", symbol = "phase_splitter", role = :joint,
        doc = "Leads three phases to single pins and back. Crossing two single wires changes the order of the phases.",
        ports = prm -> ([port(:abc; kind = :phases)],
            [port(q; kind = :electrical) for q in (:a, :b, :c)]),
        equations = b -> ["a, b and c are the three wires"]))
end
