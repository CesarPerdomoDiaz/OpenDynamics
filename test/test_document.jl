# The document format and G02: every invalid model explains itself before execution.
using OpenDynamics, Test
using .RefModels
const OD2 = OpenDynamics

@testset "round trip" begin
    m = RefModels.first_loop()
    s = OD2.canonical(OD2.todict(m))
    q = OD2.parsemodel(s)
    @test OD2.canonical(OD2.todict(q)) == s
    @test simulate(q).data == simulate(m).data
    # moving one block changes one line
    q.layout["scope"]["x"] = 700
    a, b = split(s, '\n'), split(OD2.canonical(OD2.todict(q)), '\n')
    @test length(a) == length(b) && count(a .!= b) == 1
    @test OD2.mathdigest(q) == OD2.mathdigest(m)
    setparam!(q, "gain.K", 3)
    @test OD2.mathdigest(q) != OD2.mathdigest(m)
    # data this release does not understand survives
    d = OD2.parsejson(s)
    d["futureField"] = Dict("a" => 1)
    d["blocks"]["gain"]["vendor"] = "kept"
    q = OD2.modelfromdict(d)
    @test OD2.todict(q)["futureField"] == Dict("a" => 1) &&
          OD2.todict(q)["blocks"]["gain"]["vendor"] == "kept"
end

@testset "atomic save" begin
    mktempdir() do dir
        f = joinpath(dir, "móde lo ☀.od.json")
        m = RefModels.first_loop()
        savemodel(f, m)
        first = read(f, String)
        setparam!(m, "gain.K", 9)
        savemodel(f, m)
        @test read(f * ".bak", String) == first
        @test loadmodel(f).graph.blocks["gain"].params["K"] == 9
        good = read(f, String)
        m.experiment["tStop"] = NaN                 # serialisation fails: the file must be untouched
        @test_throws ArgumentError savemodel(f, m)
        @test read(f, String) == good
        @test length(readdir(dir)) == 2
    end
end

@testset "migration from format 1" begin
    old = """{"format":"opendynamics-model","formatVersion":1,"id":"old","name":"Old","stopTime":5,
      "blocks":{"ref":{"type":"control.step","x":0,"y":80},"err":{"type":"control.sum","params":{"signs":"+-"},"x":170,"y":80},
       "gain":{"type":"control.gain","params":{"K":2},"x":280,"y":70},"plant":{"type":"control.first_order","x":430,"y":70},"scope":{"type":"control.scope","x":640,"y":70}},
      "wires":[{"src":"ref.y","dst":"err.u1"},{"src":"err.y","dst":"gain.u"},{"src":"gain.y","dst":"plant.u"},{"src":"plant.y","dst":"err.u2"},{"id":"out","src":"plant.y","dst":"scope.u1"}]}"""
    m = OD2.parsemodel(old)
    @test m.layout["gain"]["x"] == 280 && haskey(m.graph.wires, "out")
    @test simulate(m)["plant.y"] == simulate(RefModels.first_loop())["plant.y"]
    @test_throws ModelError OD2.parsemodel(replace(old, "\"formatVersion\":1" => "\"formatVersion\":99"))
end

codes(m) = [d.code for d in check(m)]
@testset "G02 diagnostics" begin
    has(m, code, block) = any(
        d -> d.code == code &&
             (d.block == block || block in d.related), check(m))
    m = RefModels.first_loop()
    delete!(m.graph.wires, "gain-y--plant-u")
    @test has(m, "missing-input", "plant")
    m = RefModels.motor_open()
    setparam!(m, "supply.unit", "rpm")
    @test has(m, "unit-mismatch", "motor")
    m = RefModels.motor_open()
    setparam!(m, "supply.unit", "kV")
    @test has(m, "unit-mismatch", "motor") &&
          any(d -> occursin("Unit Conversion", d.hint), check(m))
    m = RefModels.first_loop()
    m.graph.blocks["gain"].type = "vendor.magic"
    @test has(m, "unknown-block", "gain")
    @test OD2.todict(m)["blocks"]["gain"]["params"]["K"] == 2          # nothing lost
    m = RefModels.first_loop()
    connect!(m, "ref.y" => "plant.u")
    @test has(m, "two-drivers", "plant")
    for bad in ("{",
        "[]",
        "{\"format\":\"x\"}",
        """{"format":"opendynamics-model","formatVersion":2,"blocks":{"a/../b":{"type":"control.gain"}}}""",
        """{"format":"opendynamics-model","formatVersion":2,"blocks":{"a":{"type":"control.gain"}},"wires":{"w":{"from":{"block":"a"}}}}""")
        @test_throws ModelError OD2.parsemodel(bad)
    end
    # unbroken gain loop, and the same loop through an integrator
    m = Model("loop")
    add_block!(m, "one", "control.constant")
    add_block!(m, "sum", "control.sum")
    add_block!(m, "k", "control.gain"; K = 0.5)
    add_block!(m, "s", "control.scope")
    RefModels.wire!(
        m, "one.y" => "sum.u1", "sum.y" => "k.u", "k.y" => "sum.u2", "k.y" => "s.u1")
    @test has(m, "algebraic-loop", "k") && has(m, "algebraic-loop", "sum")
    m = Model("ok")
    add_block!(m, "one", "control.constant")
    add_block!(m, "sum", "control.sum")
    add_block!(m, "k", "control.integrator")
    add_block!(m, "s", "control.scope")
    RefModels.wire!(
        m, "one.y" => "sum.u1", "sum.y" => "k.u", "k.y" => "sum.u2", "k.y" => "s.u1")
    @test isempty(check(m)) && simulate(m).status === :success
    # a state-space block closes a loop only through a nonzero direct term
    m = Model("ssloop")
    add_block!(m, "one", "control.constant")
    add_block!(m, "sum", "control.sum")
    add_block!(m, "g", "control.state_space"; A = [-1;;], B = [1;;], C = [1;;], D = [0;;])
    add_block!(m, "s", "control.scope")
    RefModels.wire!(
        m, "one.y" => "sum.u1", "sum.y" => "g.u", "g.y" => "sum.u2", "g.y" => "s.u1")
    @test isempty(check(m))
    setparam!(m, "g.D", [0.5;;])
    @test "algebraic-loop" in codes(m)
    m = Model("shape")
    add_block!(m, "c", "control.constant"; value = [1, 2, 3])
    add_block!(m, "p", "control.first_order")
    connect!(m, "c.y" => "p.u")
    @test has(m, "shape-mismatch", "p")
    m = Model("kinds")
    add_block!(m, "c", "control.constant")
    add_block!(m, "r", "electrical.resistor")
    connect!(m, "c.y" => "r.p")
    @test has(m, "kind-mismatch", "r")
    m = RefModels.first_loop()
    setparam!(m, "plant.tau", -1)
    @test has(m, "bad-parameter", "plant")
    m = RefModels.first_loop()
    add_block!(m, "tf", "control.transfer_function"; num = [1, 0, 0], den = [1, 1])
    @test any(d -> d.code == "bad-parameter" && occursin("improper", d.message), check(m))
end

@testset "documents are data" begin
    for (f, n) in (
        ("run(`cmd`)", 1), ("@eval 1", 1), ("u1; rm(\"x\")", 1), ("Base.exit()", 1),
        ("u3", 2), ("\"\$(1)\"", 1), ("eval(u1)", 1), ("[u1]", 1))
        m = Model("x")
        add_block!(m, "e", "control.expression"; expr = f, n)
        @test any(d -> d.code == "bad-parameter", check(m))
    end
    m = Model("x")
    add_block!(m, "c", "control.constant"; value = [2.0])
    add_block!(m, "e", "control.expression"; expr = "u1^2 + sin(t)", n = 1)
    add_block!(m, "s", "control.scope")
    connect!(m, "c.y" => "e.u1")
    connect!(m, "e.y" => "s.u1")
    r = simulate(m; tStop = 1)
    @test maximum(abs.(r["e.y"] .- (4 .+ sin.(r.t)))) < 1e-12
    m = Model("path")
    add_block!(m, "d", "control.profile"; data = Dict("path" => "../../secret.csv"))
    @test any(d -> occursin("relative", d.message), check(m))
end

@testset "Open Power System Data import" begin
    dir = mktempdir()
    src = joinpath(dir, "household_data_15min_singleindex.csv")
    # An invented file in the published layout. The second time format is the one its documentation states.
    rows = ["2016-06-01T00:00:00Z,x,,10.0,1", "2016-06-01T00:15:00Z,x,,10.25,2",
        "2016-06-01T003000Z,x,DE_KN_house_grid_import; ,10.75,3",
        "2016-06-01T00:45:00Z,x,,10.75,"]
    write(src,
        "utc_timestamp,cet_cest_timestamp,interpolated,DE_KN_house_grid_import,DE_KN_house_pv\n" *
        join(rows, "\n") * "\n")
    path, n, filled = OpenDynamics.importopsd(src, joinpath(dir, "load.csv");
        column = "DE_KN_house_grid_import", from = "2016-06-01")
    @test (n, filled) == (4, 1)
    pr = OpenDynamics.readprofile(read(path, String))
    @test pr.v ≈ [1000, 2000, 0, 0] && pr.unit == "W"
    @test occursin("Open Power System Data. 2020.", read(path, String))
    @test_throws ArgumentError OpenDynamics.importopsd(
        src, path; column = "DE_KN_house_grid_import", from = "2016-06-01")             # never overwrites
    @test_throws ArgumentError OpenDynamics.importopsd(
        src, joinpath(dir, "b.csv"); column = "DE_KN_house_pv", from = "2016-06-01")   # a reading is missing
    @test_throws ArgumentError OpenDynamics.importopsd(
        src, joinpath(dir, "c.csv"); column = "nothing", from = "2016-06-01")
    @test_throws ArgumentError OpenDynamics.importopsd(
        src, joinpath(dir, "d.csv"); column = "DE_KN_house_grid_import", from = "soon")
end

@testset "the editor's own copy of the block catalogue is current" begin
    # after changing a block: julia --project=. docs/make_blocks.jl, then rebuild the editor
    include(joinpath(@__DIR__, "..", "docs", "make_blocks.jl"))
    @test read(joinpath(@__DIR__, "..", "docs", "blocks.md"), String) == blockreference()
    for f in ("editor/public/catalog.json", "editor/dist/catalog.json")
        @test read(joinpath(@__DIR__, "..", f), String) == OpenDynamics.catalogtext()
    end
end
