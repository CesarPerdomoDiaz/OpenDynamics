# What a simulator asks a block. The names, the order of the arguments and their meaning are
# described in docs/design/005-library-interface.md.
#
# `x` are the continuous states, `z` the discrete ones, `t` is the time. `u` and `y` hold one
# array for each port, and the array of a single number has no dimension: `u[1][]`.

"""
A block with inputs and outputs, an immutable structure that holds its settings. It defines only
those of the functions below that it needs.
"""
abstract type SignalBlock end

"One input or output: its name, the size of its array, its unit and a few words of help."
struct Port
    name::String
    size::Tuple{Vararg{Int}}
    unit::String
    help::String
end
Port(name; size = (), unit = "", help = "") = Port(name, size, unit, help)

"The inputs, a list of [`Port`](@ref)."
inports(::SignalBlock) = Port[]
"The outputs, a list of [`Port`](@ref)."
outports(::SignalBlock) = Port[]
"""
For each input: does an output depend on it at once? Where the answer is no, `outputs!` and
`start!` never read the input, because a simulator may have nothing there yet.
"""
feedthrough(b::SignalBlock) = fill(true, length(inports(b)))
"The period of a sampled block as an exact fraction of a second, or `nothing` if continuous."
sample_time(::SignalBlock) = nothing
"Continuous states before `start!`."
initial_continuous(::SignalBlock) = Float64[]
"Discrete states before `start!`. Those of a continuous block change in `start!` only."
initial_discrete(::SignalBlock) = Float64[]
"Set states that depend on the first inputs or on the time of the start."
start!(x, z, ::SignalBlock, u, t) = nothing
"The outputs."
outputs!(y, ::SignalBlock, x, z, u, t) = nothing
"The rates of the continuous states. A state that only events change has the rate zero."
derivatives!(dx, ::SignalBlock, x, z, u, t) = (fill!(dx, 0); nothing)
"The next discrete state of a sampled block."
update!(znext, ::SignalBlock, x, z, u, t) = (copyto!(znext, z); nothing)
"How many conditions a solver has to watch."
condition_count(::SignalBlock) = 0
"""
Which conditions hold. When one of them changes within a step, the solver finds the moment and
calls [`event!`](@ref). What holds at the start counts as handled, so something that is due
there needs a condition that begins to hold just after it: `t > z[1]`, with the start in `z[1]`.
"""
conditions!(on, ::SignalBlock, x, z, u, t) = nothing
"""
Change the continuous states because condition `k` has become `on`. If several change at once,
each may be reported, in any order; a call for which nothing is left to do changes nothing.
"""
event!(x, ::SignalBlock, k, on, z, u, t) = nothing
"The longest step in seconds that a solver may take."
largest_step(::SignalBlock) = Inf
"The time of the next change, where a block knows it. A solver may stop there at once."
next_edge(::SignalBlock, x, z, u, t) = Inf
"""
What becomes of the energy: the power `supplied` through all ports and the power `lost` as heat,
in watt, and the energy `stored`, in joule: `(; supplied, lost, stored)`. `nothing` if the block
handles no power. The change of what is stored is what is supplied less what is lost.
"""
balance(::SignalBlock, x, z, u, t) = nothing

# ---------------------------------------------------------------- blocks with terminals

"""
A block with terminals, such as a resistor or a bridge of six valves. It is described by the
circuit parts between its terminals.
"""
abstract type TerminalBlock end

"The names of the terminals."
terminals(::TerminalBlock) = String[]
"The signals it needs: values of sources and gates, a list of [`Port`](@ref)."
inports(::TerminalBlock) = Port[]
"""
The circuit parts of the block, made with the functions of [`Circuits`](@ref). Node k is terminal
k, and higher numbers are nodes inside. Numbers of inputs and gates count along `inports`,
element by element. A single part has no name; several need one each.
"""
parts(::TerminalBlock) = Part[]
"Mutual inductances between two of its parts, by their numbers: `(1, 2) => M`."
couplings(::TerminalBlock) = Pair{Tuple{Int, Int}, Float64}[]
"The numbers of the inputs that change only in steps."
steady(::TerminalBlock) = Int[]
"""
What can be measured: `name => (part, quantity)`, with the number of a part and `:v` or `:i`.
Current counts from the first to the second node of the part, through it. Several parts give one
output with several values: `"voltage" => ([1, 2, 3], :v)`. A third entry is a text for the
user, such as `"Current out of the terminal out"`. It is needed where the nodes of the part are
not the terminals of the block.
"""
measures(::TerminalBlock) = ["voltage" => (1, :v), "current" => (1, :i)]

"""
What the block does beyond its parts: `nothing`, or a continuous [`SignalBlock`](@ref) with states
and events of its own, such as the charge of a battery or the heat in a fuse.

An input of the behaviour with the name of something that the block measures reads that value.
Any other is an input of the block from outside, whether [`inports`](@ref) lists it or not.
`parts` counts the inputs from outside first, then the outputs of the behaviour, element by
element, so a source or a gate can be driven by either. The outputs of the behaviour can also be
measured like the rest. `start!` of a behaviour may use the time, but no input.
"""
behaviour(::TerminalBlock) = nothing

"All inputs of the block from outside: its own, then those that only its behaviour asks for."
function outside(b::TerminalBlock)
    own, w = inports(b), behaviour(b)
    w === nothing && return own
    known = [[p.name for p in own]; first.(measures(b))]
    return [own; filter(p -> !(p.name in known), inports(w))]
end

const Block = Union{SignalBlock, TerminalBlock}
