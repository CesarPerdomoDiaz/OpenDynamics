# Blocks that have something to do when their inputs say so.
#
# Several blocks can have events at the same instant, and each may change what another one reads.
# A single condition "something is due" would hold, be handled, and hold again at once. For a
# simulator it has then never changed, so it does not call again, and the block stays frozen. So
# there are two conditions that take turns: the last state changes its sign with every event.

"""
A block with one kind of event, whatever caused it. Its last state is 1 or -1 and changes its sign
with every event that was handled. It says [`is_due`](@ref) and [`handle!`](@ref) instead of
`condition_count`, `conditions!` and `event!`.
"""
abstract type DueBlock <: SignalBlock end

"`is_due(b, x, z, u, t)`: has the block something to do now? Not after `handle!` with the same inputs."
function is_due end
"`handle!(x, b, z, u, t)`: do all that is due."
function handle! end

condition_count(::DueBlock) = 2
function conditions!(on, b::DueBlock, x, z, u, t)
    due, side = is_due(b, x, z, u, t), x[end] > 0
    on[1], on[2] = due && side, due && !side
    return nothing
end
function event!(x, b::DueBlock, k, on, z, u, t)
    is_due(b, x, z, u, t) || return nothing
    x[end] = x[end] > 0 ? -1 : 1
    return handle!(x, b, z, u, t)
end
