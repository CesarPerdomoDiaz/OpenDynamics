# Pulses for bridges.
#
# Every bridge here is made of pairs of valves that take turns: one conducts while the other
# blocks. A leg with two levels is one pair, a leg with three levels is two. Each pair compares
# its duty cycle, from 0 to 1, with a triangle, so that its pulse lies in the middle of the
# period. A period has two halves: in the first the pulse can begin, in the second it can end.
#
# With sampled references the next edge is known, as in pulses.jl. With natural sampling the
# crossing has to be found by the solver. The end of each half is an event there too. So two
# crossings in neighbouring halves cannot hide each other, however long the steps are.

"Pulses for pairs of valves that take turns. Natural sampling and dead time are the same for all."
abstract type PairModulator <: SignalBlock end

# What a type has to say: how many pairs it has, how much later the period of pair q begins, as
# a part of one, and the duty cycle of its upper valve for these references.
function pairs_of end
function delay_of end
function duty_of end

const SAMPLING = Setting(
    "sampling", :choice, "once"; options = ["once", "twice", "natural"],
    help = "How often in a period the references are read. Natural: they are compared with the triangle at every moment")
const CARRIER = [
    Setting("frequency", :number, 10e3; unit = "Hz",
        help = "Periods of the triangle per second",
        POSITIVE...),
    Setting("phase", :number, 0.0; help = "Delay of all periods, as a part of one",
        FRACTION...)]
const DEAD_TIME = Setting("dead_time", :number, 0.0; unit = "s",
    help = "After one valve of a pair goes off, the other waits this long", NONNEGATIVE...)
const LONGEST = Setting("largest_step", :number, 0.0; unit = "s",
    help = "Longest step of the solver, 0 for no limit. Only for natural sampling with references that can be steeper than the triangle: they may cross it twice in one half period, which a long step does not see",
    NONNEGATIVE...)

function checkpairs(T, frequency, dead_time)
    dead_time < 0.5 / frequency ||
        refuse(T, "the dead time of $dead_time s is not shorter than half a period, $(0.5 / frequency) s.")
end

# Five states for each pair: the number of the present half period, the duty cycle, the command
# (1: the upper valve should conduct), the time from which the valve that takes over may
# conduct, and whether it still waits for that. The discrete state is the time of the start.
const HALF, DUTY, UPPER, READY, WAITS = 1:5
at(q, what) = 5(q - 1) + what
flag(x, q, what) = x[at(q, what)] > 0.5
half(x, q) = round(x[at(q, HALF)])
initial_continuous(b::PairModulator) = repeat([-1.0, 0.0, 0.0, 0.0, 1.0], pairs_of(b))
initial_discrete(::PairModulator) = [0.0]
feedthrough(::PairModulator) = [false]
function largest_step(b::PairModulator)
    b.sampling == "natural" && b.largest_step > 0 ? b.largest_step : Inf
end

"When half period n of pair q begins. The even ones are the first halves."
beginning(b::PairModulator, q, n) = (n / 2 + b.phase + delay_of(b, q)) / b.frequency
"A pulse or a gap below 10⁻¹² of a period is a rounding error, not a pulse."
clean(d) = d < 1e-12 ? zero(d) : d > 1 - 1e-12 ? one(d) : d
"When the command changes within the half period n."
function edge(b, q, n, d)
    first_half = iseven(Int(n))
    d == 0 && return beginning(b, q, first_half ? n + 1 : n)
    d == 1 && return beginning(b, q, first_half ? n : n + 1)
    return beginning(b, q, n) + (first_half ? 1 - d : d) / 2b.frequency
end
"The next change of the command that is known in advance, or the end of the half period."
function nextcommand(b, x, q)
    n = half(x, q)
    ahead = b.sampling != "natural" && flag(x, q, UPPER) == isodd(Int(n))
    return ahead ? edge(b, q, n, x[at(q, DUTY)]) : beginning(b, q, n + 1)
end
function nextchange(b, x, q)
    e = nextcommand(b, x, q)
    return flag(x, q, WAITS) ? min(e, x[at(q, READY)]) : e
end
"Natural sampling: is the duty cycle above the triangle now?"
function above(b, q, u, t)
    d = clean(duty_of(b, q, u))
    d == 0 && return false
    d == 1 && return true
    position = t * b.frequency - b.phase - delay_of(b, q)
    return abs(position - floor(position) - 0.5) < d / 2
end

function start!(x, z, b::PairModulator, u, t)
    for q in 1:pairs_of(b)
        # the present period is due at once, from its beginning
        x[at(q, HALF)] = 2floor(t * b.frequency - b.phase - delay_of(b, q)) - 1
        x[at(q, READY)] = t
    end
    z[1] = t
    return nothing
end
condition_count(::PairModulator) = 1
function conditions!(on, b::PairModulator, x, z, u, t)
    on[1] = false
    t > z[1] || return nothing
    for q in 1:pairs_of(b)
        if t >= nextchange(b, x, q) ||
           b.sampling == "natural" && above(b, q, u, t) != flag(x, q, UPPER)
            on[1] = true
            return nothing
        end
    end
    return nothing
end
function next_edge(b::PairModulator, x, z, u, t)
    e = Inf
    for q in 1:pairs_of(b)
        e = min(e, nextchange(b, x, q))
    end
    return max(e, nextfloat(z[1]))
end
function event!(x, b::PairModulator, k, on, z, u, t)
    t > z[1] || return nothing
    for q in 1:pairs_of(b)
        before, changed = flag(x, q, UPPER), t
        while (due = nextcommand(b, x, q)) <= t
            n, was = half(x, q), flag(x, q, UPPER)
            if b.sampling == "natural"
                x[at(q, HALF)] = n + 1
                continue
            elseif was == isodd(Int(n)) && due < beginning(b, q, n + 1)
                x[at(q, UPPER)] = iseven(Int(n))
            else
                x[at(q, HALF)] = n += 1
                x[at(q, UPPER)] = isodd(Int(n))
                (iseven(Int(n)) || b.sampling == "twice") &&
                    (x[at(q, DUTY)] = clean(duty_of(b, q, u)))
            end
            flag(x, q, UPPER) == was || (changed = due)
        end
        b.sampling == "natural" && (x[at(q, UPPER)] = above(b, q, u, t))
        # Only what remains after all that is due at this instant is a change.
        if flag(x, q, UPPER) != before
            x[at(q, READY)] = changed + b.dead_time
            x[at(q, WAITS)] = 1
        end
        flag(x, q, WAITS) && t >= x[at(q, READY)] && (x[at(q, WAITS)] = 0)
    end
    return nothing
end
upper(x, q) = flag(x, q, UPPER) && !flag(x, q, WAITS)
lower(x, q) = !flag(x, q, UPPER) && !flag(x, q, WAITS)

# ---------------------------------------------------------------- the common mode

const BRIDGES = ["two levels", "three levels", "Vienna rectifier"]
const COMMON_MODES = [
    "none", "harmonic", "space vector", "discontinuous", "discontinuous low",
    "discontinuous high"]
const BRIDGE = [
    Setting(
        "phases", :whole, 3; help = "Legs of the bridge", smallest = 1.0, largest = 6.0),
    Setting("bridge", :choice, "two levels"; options = BRIDGES,
        help = "Two levels: two valves in a leg. Three levels: four. Vienna rectifier: one switch in each phase, to the middle of the supply"),
    Setting("common_mode", :choice, "none"; options = COMMON_MODES,
        help = "What is added to all phases, so that more of the supply can be used. Harmonic: the third for three phases, the fifth for five. Space vector: the zero states are shared equally. Discontinuous: one leg rests at the nearer rail, or always at the low or the high one"),
    Setting("stars", :whole, 1; smallest = 1.0, largest = 3.0,
        help = "Groups of phases with a neutral point of their own, one after the other. Each has its own common mode")]
function checkbridge(T, phases, bridge, common_mode, stars)
    phases % stars == 0 ||
        refuse(T, "$phases phases cannot be shared equally by $stars stars.")
    n = phases ÷ stars
    common_mode == "none" && return
    n > 1 || refuse(T, "a common mode needs at least two phases in each star.")
    common_mode == "harmonic" && iseven(n) &&
        refuse(T,
            "a harmonic is common to all phases only if their number is odd, but a star has $n.",
            "\"space vector\" works for every number of phases.")
    bridge == "Vienna rectifier" && startswith(common_mode, "discontinuous") &&
        refuse(T,
            "with this common mode a phase can ask for a voltage against the direction of its current, which the Vienna rectifier cannot give.",
            "\"harmonic\" and \"space vector\" keep the sign.")
end

"What is added to the phases `r` of the references `v`, which reach from -1 to 1."
function common_of(kind, bridge, v, r)
    kind == "none" && return 0.0
    if kind == "harmonic"
        # The amplitude sin(π/2n)/n makes the peak as low as possible: 1/6 for three phases.
        n = length(r)
        w = zero(ComplexF64)
        for (k, i) in enumerate(r)
            w += 2 / n * v[i] * complex(cospi(2(k - 1) / n), sinpi(2(k - 1) / n))
        end
        size = abs(w)
        return size == 0 ? 0.0 : -sinpi(1 / 2n) / n * size * real((w / size)^n)
    end
    low, high = extrema_of(v, r)
    kind == "discontinuous low" && return -1 - low
    kind == "discontinuous high" && return 1 - high
    kind == "discontinuous" && return high >= -low ? 1 - high : -1 - low
    middle = -(low + high) / 2
    bridge == "three levels" || return middle
    # Between its two levels each phase has a share of time at the upper one. The largest and
    # the smallest share have to be equally far from one and from zero.
    low, high = Inf, -Inf
    for i in r
        s = v[i] + middle + 1
        s -= clamp(floor(s), 0, 1)
        low, high = min(low, s), max(high, s)
    end
    return middle + (1 - low - high) / 2
end
function extrema_of(v, r)
    low, high = Inf, -Inf
    for i in r
        low, high = min(low, v[i]), max(high, v[i])
    end
    return low, high
end
"The reference of phase i with the common mode of its star."
function wave_of(b, v, i)
    n = b.phases ÷ b.stars
    first_ = (i - 1) ÷ n * n + 1
    return v[i] + common_of(b.common_mode, b.bridge, v, first_:(first_ + n - 1))
end

# ---------------------------------------------------------------- blocks

"""
The gates of a bridge with two or three levels or of a Vienna rectifier, with one to six phases.
"""
struct BridgeModulator <: PairModulator
    phases::Int
    bridge::String
    common_mode::String
    stars::Int
    frequency::Float64
    phase::Float64
    sampling::String
    dead_time::Float64
    largest_step::Float64
    function BridgeModulator(
            phases, bridge, common_mode, stars, frequency, phase, sampling,
            dead_time, largest_step)
        checkbridge(BridgeModulator, phases, bridge, common_mode, stars)
        checkpairs(BridgeModulator, frequency, dead_time)
        bridge == "Vienna rectifier" && dead_time > 0 &&
            refuse(BridgeModulator, "a Vienna rectifier has no pairs of valves and needs no dead time.")
        return new(
            phases, bridge, common_mode, stars, frequency, phase, sampling, dead_time,
            largest_step)
    end
end
settings(::Type{<:BridgeModulator}) = [BRIDGE; CARRIER; SAMPLING; DEAD_TIME; LONGEST]
function about(::Type{<:BridgeModulator})
    About("Bridge modulator"; group = "Pulses",
        help = "Turns one reference for each phase, from -1 to 1, into the gates of a bridge. Beyond that range a leg stays at its rail. A leg with three levels has its four valves in the order from top to bottom, and the triangles of its two pairs are in phase.",
        source = "D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapters 3, 5, 6 and 11; A. M. Hava, R. J. Kerkman, T. A. Lipo, IEEE Transactions on Power Electronics 14 (1999) 1; space vectors with three levels: B. P. McGrath, D. G. Holmes, T. Lipo, the same journal 18 (2003) 6",
        symbol = "pulses")
end
legpairs(b) = b.bridge == "two levels" ? 1 : 2
gates_of(b) = b.phases * (b.bridge == "two levels" ? 2 : b.bridge == "three levels" ? 4 : 1)
function inports(b::BridgeModulator)
    [Port("reference"; size = (b.phases,),
        help = "Wanted voltage of each phase, 1 for half the supply")]
end
function outports(b::BridgeModulator)
    [Port("gates"; size = (gates_of(b),),
        help = "Phase by phase, from the upper to the lower valve")]
end
pairs_of(b::BridgeModulator) = b.phases * legpairs(b)
delay_of(::BridgeModulator, q) = 0.0
function duty_of(b::BridgeModulator, q, u)
    p = legpairs(b)
    leg, k = fldmod1(q, p)
    return pairduty(p, k, wave_of(b, u[1], leg))
end
"Duty cycle of pair k of a leg with p pairs, the uppermost first."
pairduty(p, k, wave) = clamp(p * (wave + 1) / 2 - (p - k), 0.0, 1.0)
function outputs!(y, b::BridgeModulator, x, z, u, t)
    g = y[1]
    for i in 1:(b.phases)
        if b.bridge == "two levels"
            g[2i - 1], g[2i] = upper(x, i), lower(x, i)
        elseif b.bridge == "three levels"
            g[4i - 3], g[4i - 2] = upper(x, 2i - 1), upper(x, 2i)
            g[4i - 1], g[4i] = lower(x, 2i - 1), lower(x, 2i)
        else
            g[i] = lower(x, 2i - 1) && upper(x, 2i)       # the middle level
        end
    end
    return nothing
end

"The gates of modules in series, whose triangles are shifted in time against each other."
struct ModuleModulator <: PairModulator
    phases::Int
    modules::Int
    module_type::String
    frequency::Float64
    phase::Float64
    sampling::String
    dead_time::Float64
    largest_step::Float64
    function ModuleModulator(phases, modules, module_type, frequency, phase, sampling,
            dead_time, largest_step)
        checkpairs(ModuleModulator, frequency, dead_time)
        return new(phases, modules, module_type, frequency, phase, sampling, dead_time,
            largest_step)
    end
end
function settings(::Type{<:ModuleModulator})
    [
        Setting("phases", :whole, 3; smallest = 1.0, largest = 6.0,
            help = "Chains of modules, each with a reference of its own. A converter with an upper and a lower arm in each phase has two for each phase"),
        Setting("modules", :whole, 4; smallest = 1.0, largest = 100.0,
            help = "Modules in each chain"),
        Setting(
            "module_type", :choice, "full bridge"; options = ["full bridge", "half bridge"],
            help = "Full bridge: four valves, a voltage of both signs. Half bridge: two valves, the voltage or nothing"),
        CARRIER..., SAMPLING, DEAD_TIME, LONGEST]
end
function about(::Type{<:ModuleModulator})
    About("Modulator for modules in series"; group = "Pulses",
        help = "Turns the reference of each chain, from -1 to 1, into the gates of all its modules. Their triangles are shifted evenly, so that the ripple of N full bridges begins at 2N times the frequency.",
        source = "D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapter 11",
        symbol = "pulses")
end
full(b) = b.module_type == "full bridge"
modulepairs(b) = full(b) ? 2 : 1
function inports(b::ModuleModulator)
    [Port("reference"; size = (b.phases,),
        help = "Wanted voltage of each chain. Full bridge: 1 for all modules on. Half bridge: -1 for all off, 1 for all on")]
end
function outports(b::ModuleModulator)
    [Port("gates"; size = (2pairs_of(b),),
        help = "Chain by chain, module by module, leg by leg, the upper valve before the lower one")]
end
pairs_of(b::ModuleModulator) = b.phases * b.modules * modulepairs(b)
function delay_of(b::ModuleModulator, q)
    p = modulepairs(b)
    return ((q - 1) ÷ p % b.modules) / (p * b.modules)
end
function duty_of(b::ModuleModulator, q, u)
    p = modulepairs(b)
    m = u[1][(q - 1) ÷ (p * b.modules) + 1]
    # the second leg of a full bridge gets the opposite reference
    return clamp((1 + (p == 2 && iseven(q) ? -m : m)) / 2, 0.0, 1.0)
end
function outputs!(y, b::ModuleModulator, x, z, u, t)
    for q in 1:pairs_of(b)
        y[1][2q - 1], y[1][2q] = upper(x, q), lower(x, q)
    end
    return nothing
end

"""
What a modulator compares with its triangle, and how long each gate is on. It has no pulses, so
it also serves converters that are described by averages.
"""
struct ModulationWave <: SignalBlock
    phases::Int
    bridge::String
    common_mode::String
    stars::Int
    function ModulationWave(phases, bridge, common_mode, stars)
        checkbridge(ModulationWave, phases, bridge, common_mode, stars)
        return new(phases, bridge, common_mode, stars)
    end
end
settings(::Type{<:ModulationWave}) = BRIDGE
function about(::Type{<:ModulationWave})
    About("Modulation wave"; group = "Pulses",
        help = "Adds the common mode to the references of a bridge and gives the share of a period in which each gate is on, without dead time. The pulse of an upper valve lies in the middle of the period, so it begins at (1 - duty)/2 and ends at (1 + duty)/2.",
        source = about(BridgeModulator).source, symbol = "pulses")
end
function inports(b::ModulationWave)
    [Port("reference"; size = (b.phases,),
        help = "Wanted voltage of each phase, 1 for half the supply")]
end
function outports(b::ModulationWave)
    [
        Port("wave"; size = (b.phases,),
            help = "The references with the common mode. Beyond -1 and 1 the bridge cannot follow"),
        Port("duty"; size = (gates_of(b),),
            help = "Part of a period in which each gate is on, in the order of the bridge modulator")]
end
function outputs!(y, b::ModulationWave, x, z, u, t)
    p, d = legpairs(b), y[2]
    for i in 1:(b.phases)
        w = y[1][i] = wave_of(b, u[1], i)
        if b.bridge == "Vienna rectifier"
            d[i] = pairduty(p, 2, w) - pairduty(p, 1, w)
        else
            for k in 1:p
                d[2p * (i - 1) + k] = pairduty(p, k, w)
                d[2p * (i - 1) + p + k] = 1 - pairduty(p, k, w)
            end
        end
    end
    return nothing
end
