# Writes docs/schema/experiment.schema.json from the tables the program itself uses:  julia --project=. docs/make_schema.jl
using OpenDynamics
const OD = OpenDynamics
num = Dict{String, Any}("type" => "number");
str = Dict{String, Any}("type" => "string")
fields = Dict{String, Any}(
    "signal" => merge(str, Dict("description" => "block.port, or a formula of signals")),
    "quantity" => str,
    "match" => str,
    "at" =>
        Dict{String, Any}("description" => "\"steady\", \"initial\" or a time in seconds"),
    "data" => Dict{String, Any}("type" => "object",
        "required" => ["t", "v"],
        "properties" => Dict("t" => Dict("type" => "array", "items" => num),
            "v" => Dict("type" => "array", "items" => num))), "id" => str, "title" => str, "unit" =>
        str,
    "where" => Dict{String, Any}("type" => "object",
        "description" => "names used in a formula, each standing for a signal"), (k => num
    for k in ("limit", "lower", "upper", "target", "tolerance", "from", "to"))...)
function one(q)
    Dict{String, Any}(
        "title" => String(q.kind), "description" => q.doc, "type" => "object",
        "additionalProperties" => false, "required" => ["kind"; q.needs],
        "properties" =>
            merge(Dict{String, Any}("kind" => Dict("const" => String(q.kind))),
                Dict{String, Any}(k => fields[k]
                for k in unique([q.needs; q.optional; setdiff(OD.CHECKCOMMON, ["kind"])]))))
end
function obj(doc; kw...)
    merge(Dict{String, Any}("type" => "object", "description" => doc),
        Dict{String, Any}(String(k) => v for (k, v) in kw))
end
props = Dict{String, Any}("format" => Dict("const" => OD.EXPERIMENT_FORMAT),
    "formatVersion" => Dict("const" => 1), "name" => str, "description" => str,
    "model" => str, "run" => obj("Run settings for every scenario"),
    "tunable" => obj("Parameters that may be changed, with their permitted range";
        additionalProperties = Dict("type" => "array", "items" => num, "minItems" => 2, "maxItems" =>
            2)), "protected" =>
        obj("Fingerprints of blocks that must stay unchanged, written by `opendynamics lock`"),
    "scenarios" => Dict("type" => "array",
        "items" => obj("One set of conditions";
            additionalProperties = false,
            properties = Dict(
                "id" => str, "title" => str, "set" => obj("Parameter values"),
                "run" => obj("Run settings")))),
    "vary" =>
        obj("Parameters that differ from the model, by a fraction or between bounds";
            additionalProperties = obj(
                "Range"; properties = Dict("relative" => num, "min" => num, "max" => num))),
    "samples" => Dict("type" => "integer", "minimum" => 0), "corners" =>
        Dict("type" => "boolean"),
    "seed" => Dict("type" => "integer"),
    "objective" =>
        obj("The check to make best"; properties = Dict("minimize" => str, "maximize" =>
            str)),
    "checks" => Dict("type" => "array", "items" =>
        Dict("oneOf" => [one(q) for q in OD.CHECKKINDS])))
sort(collect(keys(props))) == sort(OD.EXPERIMENTKEYS) ||
    error("The schema and the program disagree about the fields of an experiment.")
write(joinpath(@__DIR__, "schema", "experiment.schema.json"),
    OD.canonical(Dict{String, Any}(
        "\$schema" => "https://json-schema.org/draft/2020-12/schema",
        "title" => "OpenDynamics experiment, format 1",
        "description" => "What a model must do. Stored in a model under \"checks\" or in a file ending in .od-exp.json. Written by docs/make_schema.jl.", "type" => "object", "additionalProperties" =>
            false, "properties" => props)))
