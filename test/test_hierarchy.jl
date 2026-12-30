using OpenDynamics, Test
using .RefModels
const HI = OpenDynamics

# The first loop with its controller and plant inside two levels of subsystem.
function nested(K = 2.0)
    m = Model("nested")
    add_block!(m, "ref", "control.step")
    add_block!(m, "err", "control.sum")
    add_block!(m, "sys", "core.subsystem")
    add_block!(m, "sys/u", "core.inport")
    add_block!(m, "sys/y", "core.outport")
    add_block!(m, "sys/ctl", "core.subsystem")
    add_block!(m, "sys/ctl/in", "core.inport")
    add_block!(m, "sys/ctl/out", "core.outport")
    add_block!(m, "sys/ctl/gain", "control.gain"; K)
    add_block!(m, "sys/plant", "control.first_order")
    for w in ("ref.y" => "err.u1", "sys.y" => "err.u2", "err.y" => "sys.u",
        "sys/u.y" => "sys/ctl.in", "sys/ctl/in.y" => "sys/ctl/gain.u",
        "sys/ctl/gain.y" => "sys/ctl/out.u",
        "sys/ctl.out" => "sys/plant.u", "sys/plant.y" => "sys/y.u")
        connect!(m, w)
    end
    experiment!(m; tStop = 5)
    return m
end

@testset "nested subsystems equal the flat model" begin
    a, b = simulate(nested()), simulate(RefModels.first_loop(2.0); tStop = 5)
    @test maximum(abs, a["sys/plant.y"] .- b["plant.y"]) <= 1e-12
    q = HI.parsemodel(HI.canonical(HI.todict(nested())))
    @test simulate(q).data == a.data
    m = nested()
    removeblock!(m, "ref")
    d = only(filter(e -> e.code == "missing-input", check(m)))
    @test d.block == "err"
    # errors inside a subsystem point at the inner block by its full path
    m = nested()
    setparam!(m, "sys/ctl/gain.K", Inf)
    @test any(e -> e.block == "sys/ctl/gain", check(m))
end

@testset "an algebraic loop through subsystems is found" begin
    m = nested()
    removeblock!(m, "sys/plant")
    add_block!(m, "sys/plant", "control.gain"; K = 0.5)
    connect!(m, "sys/ctl.out" => "sys/plant.u")
    connect!(m, "sys/plant.y" => "sys/y.u")
    d = only(filter(e -> e.code == "algebraic-loop", check(m)))
    @test "err" in d.related && "sys/ctl/gain" in d.related
end

@testset "power terminals cross a subsystem boundary" begin
    m = Model("packed")
    add_block!(m, "bus", "microgrid.bus")
    add_block!(m, "load", "microgrid.load")
    add_block!(m, "ems", "microgrid.ems"; policy = "rule",
        assignments = Dict("branch/conv" => "slow"))
    add_block!(m, "branch", "core.subsystem")
    add_block!(m, "branch/dc", "core.inport"; kind = "power")
    add_block!(m, "branch/conv", "microgrid.converter")
    add_block!(m, "branch/cell", "microgrid.battery_cell")
    for w in ("load.bus" => "bus.bus", "ems.bus" => "bus.bus", "branch.dc" => "bus.bus",
        "branch/conv.bus" => "branch/dc.t", "branch/conv.i" => "branch/cell.i",
        "branch/cell.v" => "branch/conv.v", "branch/cell.status" => "branch/conv.status")
        connect!(m, w)
    end
    r = simulate(m; tStop = 5.0)
    @test r.status === :success && r.ledger["relativeResidual"] < 1e-7
    @test r["branch/conv.p"][end] ≈ 1000 atol = 1
end

@testset "bundles" begin
    mktempdir() do dir
        write(joinpath(dir, "power.csv"), "# unit: kW\nt,P\n0,1\n1,2\n2,1\n")
        m = Model("with data")
        m.basedir = dir
        add_block!(m, "src", "control.profile";
            data = Dict("path" => "power.csv", "unit" => "W"), unit = "W")
        r = simulate(m; tStop = 2.0)
        @test r["src.y"][[1, end]] == [1000, 1000]         # kW in the file, W in the block
        # the file's own declaration wins over the model; what it does not declare may be given in the model
        write(joinpath(dir, "bare.csv"), "t,P\n0,1\n1,2\n2,1\n")
        write(joinpath(dir, "meter.csv"), "time,E\n00:00,10\n00:15,10.5\n00:30,10.5\n")
        for (raw, want) in ((Dict("path" => "power.csv", "unit" => "MW"), 1000),
            (Dict("path" => "bare.csv", "unit" => "MW"), 1e6),
            (Dict("path" => "bare.csv"), 1),
            (Dict("path" => "meter.csv", "unit" => "kWh", "kind" => "cumulative"), 2000))
            q = deepcopy(m)
            setparam!(q, "src.data", raw)
            @test simulate(q; tStop = 2.0)["src.y"][1] ≈ want
        end
        setparam!(m, "src.unit", "V")
        @test any(d -> occursin("cannot convert", d.message), check(m))
        setparam!(m, "src.unit", "W")
        f = HI.writebundle(joinpath(dir, "study"), m, r)["path"]
        out = joinpath(dir, "unpacked")
        q = simulate(loadmodel(HI.extractbundle(f, out)); tStop = 2.0)
        @test q.data == r.data && r["src.y"][1] == 1000
        @test_throws ModelError HI.extractbundle(f, out)          # refuses to write into a used folder
        for bad in ("../evil.txt", "/abs.txt", "C:/x.txt", "a/../../b", "con.txt", "a\\b", "a//b")
            g = joinpath(dir, "bad.od-bundle")
            write(g,
                HI.canonical(Dict{String, Any}("format" => "opendynamics-bundle",
                    "formatVersion" => 1,
                    "files" => Dict{String, Any}("model.od.json" => "e30=", bad => "AAAA"))))
            @test_throws ModelError HI.extractbundle(g, joinpath(dir, "bad"))
            @test !ispath(joinpath(dir, "bad"))
        end
        # data that changed after saving is refused, not silently used
        setparam!(m,
            "src.data",
            Dict("path" => "power.csv", "unit" => "W",
                "sha256" => bytes2hex(HI.sha256(read(joinpath(dir, "power.csv"))))))
        @test isempty(check(m))
        write(joinpath(dir, "power.csv"), "# unit: kW\nt,P\n0,1\n1,3\n2,1\n")
        @test any(d -> occursin("digest", d.message), check(m))
    end
end
