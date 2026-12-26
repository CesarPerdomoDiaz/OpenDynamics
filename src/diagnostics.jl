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
Diagnostic(sev, code, msg; block="", port="", hint="", related=String[]) =
    Diagnostic(sev, code, msg, block, port, hint, related)

struct ModelError <: Exception
    diagnostics::Vector{Diagnostic}
end
ModelError(d::Diagnostic) = ModelError([d])

function Base.showerror(io::IO, e::ModelError)
    print(io, "The model cannot run:")
    for d in e.diagnostics
        print(io, "\n  [", d.severity, " ", d.code, "] ", d.message)
        isempty(d.block) || print(io, " (block ", d.block, isempty(d.port) ? "" : ", port " * d.port, ")")
        isempty(d.hint) || print(io, "\n      hint: ", d.hint)
    end
end
Base.show(io::IO, d::Diagnostic) = print(io, "[", d.severity, " ", d.code, "] ", d.message)

haserrors(ds) = any(d -> d.severity === :error, ds)
fail(code, msg; kw...) = throw(ModelError(Diagnostic(:error, code, msg; kw...)))

todict(d::Diagnostic) = Dict{String,Any}("severity" => String(d.severity), "code" => d.code,
    "message" => d.message, "block" => d.block, "port" => d.port, "hint" => d.hint, "related" => d.related)
