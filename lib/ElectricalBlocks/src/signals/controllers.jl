# Controllers beyond the usual ones. All of them work in steps, as digital controllers do.

const LOWER = Setting("lower_limit", :number, -1e6; help = "Smallest output")
const UPPER_ = Setting("upper_limit", :number, 1e6; help = "Largest output")
function checklimits(T, lower, upper)
    lower < upper || refuse(T, "\"upper_limit\" has to be above \"lower_limit\".")
end
const WANTED = Port("reference"; help = "What the measured value should be")
const MEASURED_ = Port("measured"; help = "The measured value")
const ACTION = Port("output"; help = "What the plant gets, within the limits")

const PLACES = 8          # samples that the next controller remembers
"A digital controller given by three polynomials."
struct RSTController <: SampledBlock
    r::Vector{Float64}
    s::Vector{Float64}
    t::Vector{Float64}
    recovery::Vector{Float64}
    lower_limit::Float64
    upper_limit::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
    function RSTController(r, s, t, recovery, lower, upper, sampling_frequency, delay)
        checklimits(RSTController, lower, upper)
        for (name, list) in (("r", r), ("s", s), ("t", t), ("recovery", recovery))
            1 <= length(list) <= PLACES + 1 ||
                refuse(RSTController, "\"$name\" needs one to $(PLACES + 1) coefficients.")
        end
        r[1] != 0 && recovery[1] != 0 ||
            refuse(RSTController,
                "the first coefficient of \"r\" and of \"recovery\" cannot be zero, because it belongs to the present output.")
        return new(r, s, t, recovery, lower, upper, sampling_frequency, delay)
    end
end
function settings(::Type{<:RSTController})
    order = "First the present sample, then one sample back, and so on"
    return [
        Setting("r", :numbers, [1.0, -1.0]; help = "Coefficients of the output. $order"),
        Setting("s", :numbers, [1.2, -1.0]; help = "Coefficients of the measured value"),
        Setting("t", :numbers, [0.2]; help = "Coefficients of the reference"),
        Setting("recovery", :numbers, [1.0];
            help = "Polynomial that takes the place of \"r\" while the output is at a limit. It has to be stable. The value 1 alone forgets the past at once"),
        LOWER, UPPER_, sampling(1e3), DELAY]
end
function about(::Type{<:RSTController})
    About("RST controller"; group = "Controllers",
        help = "R output = T reference - S measured, with polynomials in the delay of one sample. Every linear controller for one output has this form. At a limit it does not wind up. The defaults are a controller with a proportional and an integral part.",
        source = "B. Wittenmark, K. J. Åström, K.-E. Årzén, Computer Control: An Overview, IFAC Professional Brief: polynomial design, and equation 66 for the limits",
        symbol = "rst_controller")
end
inports(::RSTController) = [WANTED, MEASURED_]
outports(::RSTController) = [ACTION]
memory(::RSTController) = zeros(PLACES)
coefficient(list, k) = k <= length(list) ? list[k] : 0.0
function sample(b::RSTController, z, u)
    w, y = u[1][], u[2][]
    r(k) = coefficient(b.r, k) / b.r[1]
    s(k) = coefficient(b.s, k) / b.r[1]
    q(k) = coefficient(b.t, k) / b.r[1]
    a(k) = coefficient(b.recovery, k) / b.recovery[1]
    raw = q(1) * w - s(1) * y + z[1]
    out = clamp(raw, b.lower_limit, b.upper_limit)
    # each state is what the present sample contributes to later ones
    next = ntuple(Val(PLACES)) do k
        (k < PLACES ? z[k + 1] : zero(z[k])) + q(k + 1) * w - s(k + 1) * y +
        (a(k + 1) - r(k + 1)) * out - a(k + 1) * raw
    end
    return next, (out,)
end

"A controller for a plant that answers late, with a model of the plant inside."
struct SmithPredictor <: SampledBlock
    proportional_gain::Float64
    integral_gain::Float64
    model_gain::Float64
    model_time_constant::Float64
    delay_samples::Int
    lower_limit::Float64
    upper_limit::Float64
    sampling_frequency::Float64
    function SmithPredictor(
            kp, ki, gain, time_constant, delay, lower, upper, sampling_frequency)
        checklimits(SmithPredictor, lower, upper)
        kp == 0 && ki != 0 &&
            refuse(SmithPredictor,
                "an integral part alone is not provided: \"proportional_gain\" cannot be zero.")
        return new(kp, ki, gain, time_constant, delay, lower, upper, sampling_frequency)
    end
end
function settings(::Type{<:SmithPredictor})
    [
        Setting("proportional_gain", :number, 2.0; help = "Output for each unit of the error"),
        Setting("integral_gain", :number, 20.0; unit = "1/s",
            help = "How fast the output grows for each unit of the error"),
        Setting("model_gain", :number, 1.0; help = "Measured value for each unit of the output, at rest"),
        Setting("model_time_constant", :number, 0.1; unit = "s", POSITIVE...,
            help = "Time constant of the plant, without its delay"),
        Setting("delay_samples", :whole, 10; smallest = 0.0, largest = 10_000.0,
            help = "Delay of the plant in samples. Only whole samples are possible, because a block has a fixed number of states. Choose the sampling frequency to match"),
        LOWER, UPPER_, sampling(1e3)]
end
function about(::Type{<:SmithPredictor})
    About("Smith predictor"; group = "Controllers",
        help = "A controller with a proportional and an integral part for a plant that answers only after a delay. It sees what the plant would show without the delay, from a model of the first order, so it can be as fast as without it. The plant has to be stable by itself. The delay is a whole number of samples; one that varies continuously is not possible.",
        source = "J. E. Normey-Rico, T. L. M. Santos, R. C. C. Flesch, B. C. Torrico, Control of dead-time process: From the Smith predictor to general multi-input multi-output dead-time compensators, Frontiers in Control Engineering 3 (2022), section 3.1",
        symbol = "smith_predictor")
end
inports(::SmithPredictor) = [WANTED, MEASURED_]
function outports(::SmithPredictor)
    [ACTION,
        Port("predicted"; help = "What the plant would show without its delay")]
end
# The integral, the model without delay, the place of the oldest value, and the last values of the
# model, one for each sample of the delay.
memory(b::SmithPredictor) = zeros(3 + b.delay_samples)
function act(b::SmithPredictor, z, u)
    place = 4 + Int(round(z[3]))
    delayed = b.delay_samples == 0 ? z[2] : z[place]
    predicted = u[2][] + z[2] - delayed
    raw = b.proportional_gain * (u[1][] - predicted) + z[1]
    return raw, clamp(raw, b.lower_limit, b.upper_limit), predicted
end
function outputs!(y, b::SmithPredictor, x, z, u, t)
    _, out, predicted = act(b, z, u)
    y[1][], y[2][] = out, predicted
    return nothing
end
function update!(znext, b::SmithPredictor, x, z, u, t)
    raw, out, predicted = act(b, z, u)
    copyto!(znext, z)
    # At a limit the integral gets the error that would have asked for exactly this output.
    error_ = u[1][] - predicted
    b.proportional_gain == 0 || (error_ += (out - raw) / b.proportional_gain)
    znext[1] = z[1] + b.integral_gain * period(b) * error_
    znext[2] = z[2] -
               expm1(-period(b) / b.model_time_constant) * (b.model_gain * out - z[2])
    if b.delay_samples > 0
        znext[4 + Int(round(z[3]))] = z[2]
        znext[3] = mod(round(z[3]) + 1, b.delay_samples)
    end
    return nothing
end

"A controller that adjusts itself until the plant behaves like a model."
struct AdaptiveController <: SampledBlock
    model_time_constant::Float64
    adaptation::Float64
    offset_adaptation::Float64
    dead_zone::Float64
    reference_gain::Float64
    feedback_gain::Float64
    lower_limit::Float64
    upper_limit::Float64
    sampling_frequency::Float64
    function AdaptiveController(
            model, adaptation, offset, dead_zone, gain, feedback, lower, upper, f)
        checklimits(AdaptiveController, lower, upper)
        return new(model, adaptation, offset, dead_zone, gain, feedback, lower, upper, f)
    end
end
function settings(::Type{<:AdaptiveController})
    [
        Setting("model_time_constant", :number, 0.1; unit = "s", POSITIVE...,
            help = "The plant should follow the reference like a filter of the first order with this time constant"),
        Setting("adaptation", :number, 10.0; NONNEGATIVE...,
            help = "How fast both gains are adjusted. The effect grows with the square of the signals, so scale these to about 1. Too fast for the sampling makes the gains swing"),
        Setting("offset_adaptation", :number, 0.0; NONNEGATIVE...,
            help = "How fast an offset is adjusted that cancels a constant disturbance, 0 for none"),
        Setting("dead_zone", :number, 0.0; NONNEGATIVE...,
            help = "Errors up to this size change nothing, so that noise does not make the gains drift"),
        Setting("reference_gain", :number, 0.0; help = "Gain of the reference at the start"),
        Setting("feedback_gain", :number, 0.0; help = "Gain of the measured value at the start"),
        LOWER, UPPER_, sampling(1e3)]
end
function about(::Type{<:AdaptiveController})
    About("Adaptive controller with reference model"; group = "Controllers",
        help = "output = gain * reference - feedback * measured + offset. The gains change until the plant follows the reference like the model. For plants that behave like the first order and whose output rises with the input. Nothing is adjusted while the output is at a limit.",
        source = "Adaptation law from a Lyapunov function: D. Giaouris, Robust and Adaptive Control Systems, course EEE8115, Newcastle University, chapter 5, equations 15 to 18, here for a plant of the first order with unknown gain. Dead zone: I. D. Landau, R. Lozano, M. M'Saad, A. Karimi, Adaptive Control, section 10.4",
        symbol = "adaptive_controller")
end
inports(::AdaptiveController) = [WANTED, MEASURED_]
function outports(::AdaptiveController)
    [ACTION, Port("model"; help = "What the measured value should be now"),
        Port("gains"; size = (3,), help = "Gain of the reference, of the measured value, and the offset")]
end
memory(b::AdaptiveController) = [0.0, b.reference_gain, b.feedback_gain, 0.0]
function sample(b::AdaptiveController, z, u)
    r, y, (model, gain, feedback, offset) = u[1][], u[2][], (z[1], z[2], z[3], z[4])
    raw = gain * r - feedback * y + offset
    out = clamp(raw, b.lower_limit, b.upper_limit)
    e = y - model
    step = abs(e) <= b.dead_zone || out != raw ? zero(e) : period(b) * e
    next = (model - expm1(-period(b) / b.model_time_constant) * (r - model),
        gain - b.adaptation * step * r, feedback + b.adaptation * step * y,
        offset - b.offset_adaptation * step)
    return next, (out, model, gain, feedback, offset)
end

"A controller that forces the error onto a line on which it dies away by itself."
struct SlidingModeController <: SampledBlock
    plant_gain::Float64
    slope::Float64
    switching_gain::Float64
    linear_gain::Float64
    boundary_layer::Float64
    rate_input::Bool
    lower_limit::Float64
    upper_limit::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
    function SlidingModeController(
            gain, slope, k, linear, layer, rate_input, lower, upper, f, delay)
        checklimits(SlidingModeController, lower, upper)
        gain != 0 || refuse(SlidingModeController, "\"plant_gain\" cannot be zero.")
        return new(gain, slope, k, linear, layer, rate_input, lower, upper, f, delay)
    end
end
function settings(::Type{<:SlidingModeController})
    [
        Setting("plant_gain", :number, 1.0;
            help = "Acceleration of the measured value for each unit of the output, as well as it is known"),
        Setting("slope", :number, 50.0; unit = "1/s", POSITIVE...,
            help = "On the line the error dies away with the time constant 1/slope"),
        Setting("switching_gain", :number, 10.0; NONNEGATIVE...,
            help = "Size of the part that switches, as an acceleration. It has to be larger than everything unknown that acts on the plant"),
        Setting("linear_gain", :number, 0.0; NONNEGATIVE...,
            help = "Adds a part in proportion to the distance from the line, which is then reached faster from far away"),
        Setting("boundary_layer", :number, 0.0; NONNEGATIVE...,
            help = "Within this distance from the line the output changes in proportion instead of switching. 0: it switches at every sample, which is exact but rough. Less than half of switching_gain / sampling_frequency makes it swing"),
        Setting("rate_input", :flag, true;
            help = "The rate of the error is an input. Otherwise it is the difference between two samples"),
        LOWER, UPPER_, sampling(10e3), DELAY]
end
function about(::Type{<:SlidingModeController})
    About("Sliding mode controller"; group = "Controllers",
        help = "output = (known + slope * rate + switching_gain * sign(s)) / plant_gain, with s = rate + slope * error, where rate is that of the error. For plants whose acceleration follows the output, such as a position. It does not need to know the disturbances, only how large they can be.",
        source = "D. Giaouris, Robust and Adaptive Control Systems, course EEE8115, Newcastle University, chapter 5, equations 7 to 12. The boundary layer is the same law with a steep line in place of the jump",
        symbol = "sliding_mode_controller")
end
function inports(b::SlidingModeController)
    ports = [Port("error"; help = "Reference less measured value"),
        Port("known";
            help = "Wanted acceleration less what is known to accelerate the plant by itself. 0 if nothing is known")]
    return b.rate_input ? [ports; Port("rate"; help = "Rate of the error")] : ports
end
function outports(::SlidingModeController)
    [ACTION, Port("distance"; help = "The value s, which is zero on the line")]
end
memory(::SlidingModeController) = [0.0, 0.0]      # the last error, and whether there is one
function sample(b::SlidingModeController, z, u)
    e = u[1][]
    rate = b.rate_input ? u[end][] : z[2] > 0.5 ? (e - z[1]) / period(b) : zero(e)
    s = rate + b.slope * e
    part = b.boundary_layer > 0 ? clamp(s / b.boundary_layer, -1.0, 1.0) : sign(s)
    raw = (u[2][] + b.slope * rate + b.switching_gain * part + b.linear_gain * s) /
          b.plant_gain
    return (e, 1.0), (clamp(raw, b.lower_limit, b.upper_limit), s)
end
