# Writes the reference fixtures:  julia --project=. test/fixtures/build.jl
#   valid/<name>.od.json   a tested model         valid/<name>.jl   its exported Julia script
#   valid/<name>.csv       every signal, recorded with this release; test/test_fixtures.jl compares later releases with it
#   invalid/<code>.od.json a model that must be refused with that diagnostic code
# The traces only guard against changes. Correctness is tested against exact solutions in test/.
using OpenDynamics, JSON
include("../models.jl")
const VALID, INVALID = joinpath(@__DIR__, "valid"), joinpath(@__DIR__, "invalid")
for (name, m) in ("C01-first-loop" => RefModels.first_loop(), "C02-gain-4" => RefModels.first_loop(4), "C03-sampled-integrator" => RefModels.sampled_integrator(), "C04-two-clocks" => RefModels.two_clocks(),
        "C05-motor" => RefModels.motor_open(), "C06-saturating-pi" => RefModels.saturating_pi(), "P01-rc-circuit" => RefModels.rc_circuit(), "M09-hybrid-storage" => loadmodel(joinpath(@__DIR__, "..", "..", "examples", "labs", "lab2-solution.od.json")))
    m.experiment["outputInterval"] = max(m.experiment["outputInterval"], 0.02 * m.experiment["tStop"])
    file = joinpath(VALID, name)
    savemodel(file * ".od.json", m); rm(file * ".od.json.bak"; force=true)
    write(file * ".jl", OpenDynamics.exportjulia(m))
    OpenDynamics.writecsv(file * ".csv", simulate(m))
end
function bad(code, change)
    m = RefModels.first_loop(); change(m)
    codes = [q.code for q in check(m) if q.severity === :error]
    code in codes || error("$code expected, got $codes")
    file = joinpath(INVALID, code * ".od.json"); savemodel(file, m); rm(file * ".bak"; force=true)
end
bad("algebraic-loop", m -> (removeblock!(m, "plant"); connect!(m, "gain.y" => "err.u2"); connect!(m, "gain.y" => "scope.u1")))
bad("missing-input", m -> filter!(q -> q.second.to != ("err", "u2"), m.graph.wires))
bad("unknown-block", m -> (m.graph.blocks["gain"].type = "nowhere.gain"))
bad("two-drivers", m -> (w = first(q for q in values(m.graph.wires) if q.to == ("gain", "u")); m.graph.wires["extra"] = OpenDynamics.Wire("extra", ("ref", "y"), w.to, Dict{String,Any}())))
bad("unit-mismatch", m -> (setparam!(m, "ref.unit", "V"); add_block!(m, "a", "control.constant"; value=1, unit="A"); add_block!(m, "s", "control.sum"; signs="++"); connect!(m, "ref.y" => "s.u1"); connect!(m, "a.y" => "s.u2")))
write(joinpath(INVALID, "malformed-file.od.json"), read(joinpath(VALID, "C01-first-loop.od.json"), String)[1:400])
write(joinpath(INVALID, "newer-format.od.json"), replace(read(joinpath(VALID, "C01-first-loop.od.json"), String), "\"formatVersion\": 2" => "\"formatVersion\": 99"))
