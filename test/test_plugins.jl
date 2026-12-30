# G03: an external package, installed deliberately, extends the editor without touching its source.
using OpenDynamics, Test
const PL = OpenDynamics

@testset "extension packages" begin
    mktempdir() do dir
        withenv("OPENDYNAMICS_PLUGINS" => joinpath(dir, "plugins.json")) do
            src = joinpath(@__DIR__, "..", "examples", "plugins", "ThermalBlocks")
            m = Model("heated room")
            add_block!(m, "stat", "control.gain")
            m.graph.blocks["room"] = Block(
                "room", "thermal.room", 1, "Room", Dict{String, Any}("T0" => 5.0),
                nothing, Dict{String, Any}("fromTheFuture" => 1))
            m.graph.blocks["ctl"] = Block("ctl", "thermal.thermostat", 1, "Thermostat",
                Dict{String, Any}(), nothing, Dict{String, Any}())
            removeblock!(m, "stat")
            connect!(m, "room.T" => "ctl.T")
            connect!(m, "ctl.q" => "room.q")
            experiment!(m; tStop = 36000)
            text = PL.canonical(PL.todict(m))

            # opening a file never installs or runs anything: the missing package is named
            @test isempty(PL.loadplugins!())
            d = filter(q -> q.code == "unknown-block", check(m))
            @test length(d) == 2 && all(q -> occursin("thermal", q.hint), d)
            @test PL.canonical(PL.todict(PL.parsemodel(text))) == text      # and its data survives a save

            @test PL.addplugin(src) == "ThermalBlocks"
            st = only(PL.loadplugins!())
            @test st["ok"] &&
                  Set(st["blocks"]) == Set(["thermal.room", "thermal.thermostat"])
            @test only(filter(q -> q["type"] == "thermal.room", Base.invokelatest(PL.catalog)))["origin"] ==
                  "ThermalBlocks"
            r = Base.invokelatest(simulate, m)
            @test r.status === :success && 19 < r["room.T"][end] < 21 &&
                  r.ledger["relativeResidual"] < 1e-6
            j = joinpath(dir, "replay.jl")
            write(j, PL.exportjulia(m))
            @test occursin("thermal.room", read(j, String))

            # a package for another engine version, one that is broken, and one whose folder has gone
            function fake(name, api, body)
                p = mkpath(joinpath(dir, name, "src"))
                write(joinpath(dir, name, "Project.toml"),
                    "name = \"$name\"\nuuid = \"$(string(Base.UUID(hash(name) % UInt128 + (UInt128(4) << 76))))\"\nversion = \"0.1.0\"\n" *
                    (api === nothing ? "" : "[opendynamics]\napi = \"$api\"\n"))
                write(joinpath(p, "$name.jl"), "module $name\n$body\nend\n")
                return joinpath(dir, name)
            end
            PL.addplugin(fake("OldBlocks", "0", "register() = nothing"))
            PL.addplugin(fake("BrokenBlocks", "1", "register() = error(\"boom\")"))
            gone = fake("GoneBlocks", "1", "register() = nothing")
            PL.addplugin(gone)
            rm(gone; recursive = true)
            st = Dict(q["name"] => q for q in PL.loadplugins!())
            @test st["ThermalBlocks"]["ok"]
            @test !st["OldBlocks"]["ok"] &&
                  occursin("block API 0", st["OldBlocks"]["message"])
            @test !st["BrokenBlocks"]["ok"] &&
                  occursin("boom", st["BrokenBlocks"]["message"])
            @test !st["GoneBlocks"]["ok"] &&
                  occursin("no longer exists", st["GoneBlocks"]["message"])

            PL.removeplugin("ThermalBlocks")
            @test !any(q -> q["name"] == "ThermalBlocks", PL.readplugins())
            @test_throws ArgumentError PL.removeplugin("ThermalBlocks")
            PL.loadplugins!()
            @test PL.blockdef("thermal.room") === nothing &&
                  count(q -> q.code == "unknown-block", check(m)) == 2
        end
    end
end

@testset "a package may not replace built-in blocks" begin
    dd = PL.blockdef("control.gain")
    alien = BlockDef(; type = "control.gain", title = "x", category = "x", origin = "Elsewhere")
    @test_throws ArgumentError register_block!(alien)
    @test PL.blockdef("control.gain") === dd
    twice = BlockDef(; type = "test.twice", title = "x", category = "x", ports = q -> (
        [port(:a)], [port(:a)]))
    @test_throws ArgumentError register_block!(twice)
end
