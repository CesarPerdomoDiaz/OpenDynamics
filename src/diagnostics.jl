# Block-level diagnostics. Every rejected model explains itself through these.

"""
    Diagnostic(severity, code, message; block, port, hint)

A finding about a model. `severity` is `:error`, `:warning` or `:info`; `block` is the path of
persistent block IDs (joined with `/`) so the editor can highlight the offender.
"""
struct Diagnostic
    severity::Symbol
    code::String
    message::String
    block::String
    port::String
    hint::String
    related::Vector{String}
end
function Diagnostic(sev, code, msg; block = "", port = "", hint = "", related = String[])
    Diagnostic(sev, code, msg, block, port, hint, related)
end

struct ModelError <: Exception
    diagnostics::Vector{Diagnostic}
end
ModelError(d::Diagnostic) = ModelError([d])

function Base.showerror(io::IO, e::ModelError)
    for (i, d) in enumerate(e.diagnostics)
        print(io, i > 1 ? "\n" : "", "[", d.severity, " ", d.code, "] ", d.message)
        isempty(d.block) ||
            print(io, " (block ", d.block, isempty(d.port) ? "" : ", port " * d.port, ")")
        isempty(d.hint) || print(io, "\n    hint: ", d.hint)
    end
end
Base.show(io::IO, d::Diagnostic) = print(io, "[", d.severity, " ", d.code, "] ", d.message)

"The names closest to a misspelt one, as a hint. Empty when nothing is close."
function didyoumean(word, options; n = 3)
    w = lowercase(String(word))
    score(o) = (q = lowercase(String(o)); d = editdistance(w, q);
        occursin(w, q) || occursin(q, w) ? min(d, 1) : d)
    ranked = sort!([(score(o), String(o)) for o in options])
    near = [o for (s, o) in ranked if s <= max(2, length(w) ÷ 3)]
    return isempty(near) ? "" : "Did you mean $(join(first(near, n), ", "))?"
end
function editdistance(a, b)
    x, y = collect(a), collect(b)
    row = collect(0:length(y))
    for i in eachindex(x)
        diag, row[1] = row[1], i
        for j in eachindex(y)
            diag, row[j + 1] = row[j + 1],
            min(row[j + 1] + 1, row[j] + 1, diag + (x[i] != y[j]))
        end
    end
    return row[end]
end

haserrors(ds) = any(d -> d.severity === :error, ds)
fail(code, msg; kw...) = throw(ModelError(Diagnostic(:error, code, msg; kw...)))

function todict(d::Diagnostic)
    Dict{String, Any}("severity" => String(d.severity), "code" => d.code,
        "message" => d.message, "block" => d.block, "port" => d.port, "hint" => d.hint, "related" =>
            d.related)
end
