# Blocks that have something to do when their inputs say so.
#
# Several blocks can have events at the same instant, and each may change what the next one reads.
# A single condition "something is due" would hold, be handled, and hold again at once. For a
# simulator it has then never changed, so it does not call again, and the block stays frozen. So
# there are two conditions that take turns: the last state changes its sign with every event.

"A block whose last state is 1 or -1 and changes its sign with every event it has handled."
abstract type DueBlock <: SignalBlock end

"Has the block something to do now? Not after it has been done with the same inputs."
function is_due end
"Do all that is due."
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
