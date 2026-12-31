# Shafts, motion, heat and magnetism on the canvas: parts of the electrical library with such terminals, alone and with the
# older mechanical parts, against solutions in closed form and against the older parts alone.
using OpenDynamics
isdefined(Main, :LibraryRuns) || include("library.jl")
using .LibraryRuns: EB
const SH = OpenDynamics

"""
The simplest motor with a shaft: a resistance and a transformer from voltage to speed. Torque is `flux` times the current.
Only for these tests, so they do not depend on the machines of the package.
"""
struct TestMotor <: EB.TerminalBlock
    flux::Float64
    resistance::Float64
    inductance::Float64
    inertia::Float64
    start_speed::Float64
end
function EB.settings(::Type{<:TestMotor})
    [EB.Setting(n, :number, v)
     for (n, v) in (("flux", 0.5), ("resistance", 1.0), ("inductance", 0.01),
        ("inertia", 0.02), ("start_speed", 0.0))]
end
function EB.about(::Type{<:TestMotor})
    EB.About("Test motor"; group = "Tests", help = "A motor.",
        source = "Newton and Ohm", symbol = "")
end
EB.terminals(::TestMotor) = ["p", "n", "shaft"]
EB.kinds(::TestMotor) = [:electric, :electric, :rotation]
function EB.parts(b::TestMotor)
    C = EB.Circuits
    return [
        C.resistor("copper", 1, 4, b.resistance), C.inductor("winding", 4, 5, b.inductance),
        C.transformer("field", 5, 2, 3, 0, b.flux), C.capacitor(
            "rotor", 3, 0, b.inertia; x0 = b.start_speed)]
end
function EB.measures(::TestMotor)
    ["current" => (2, :i, "Current"), "speed" => (4, :speed, "Speed")]
end
"A gear without losses, also only for these tests."
struct IdealGear <: EB.TerminalBlock
    ratio::Float64
end
EB.settings(::Type{<:IdealGear}) = [EB.Setting("ratio", :number, 2.0)]
function EB.about(::Type{<:IdealGear})
    EB.About(
        "Ideal gear"; group = "Tests", help = "A gear.", source = "Definition", symbol = "")
end
EB.terminals(::IdealGear) = ["a", "b"]
EB.kinds(::IdealGear) = [:rotation, :rotation]
EB.parts(b::IdealGear) = [EB.Circuits.transformer("", 1, 0, 2, 0, b.ratio)]
for T in (TestMotor, IdealGear)
    haskey(SH.REGISTRY, SH.librarytype(T)) || SH.register_block!(SH.partdef(T))
end
join!(m, list...) = foreach(w -> connect!(m, w), list)
good(r) = (r.status === :success || error(r.message); r)
wrong(m) = [d for d in check(m) if d.severity === :error]
largest(a, b) = maximum(abs, a .- b) / max(1.0, maximum(abs, b))

"The motor at a supply of 24 V, with `more!(m)` on its shaft."
function motor(more!; stop = 0.5, prm...)
    m = Model("motor")
    add_block!(m, "u", "control.step"; time = 0.0, final = 24.0)
    add_block!(m, "supply", "library.voltage_source")
    add_block!(m, "motor", "library.test_motor"; prm...)
    add_block!(m, "earth", "electrical.ground")
    join!(m, "u.y" => "supply.voltage", "supply.p" => "motor.p", "supply.n" => "motor.n",
        "motor.n" => "earth.p")
    more!(m)
    experiment!(
        m; tStop = stop, outputInterval = stop / 200, reltol = 1e-10, abstol = 1e-12)
    return m
end

@testset "a motor of the library on older shafts" begin
    # an inertia behind a gear: the same as one larger inertia in the motor
    geared = good(simulate(motor() do m
        add_block!(m, "gear", "shaft.gear"; ratio = 4.0)
        add_block!(m, "wheel", "shaft.inertia"; J = 0.8)
        join!(m, "motor.shaft" => "gear.a", "gear.b" => "wheel.shaft")
    end))
    alone = good(simulate(motor(; inertia = 0.02 + 0.8 / 16) do m
        add_block!(m, "end", "library.open_end")
        connect!(m, "motor.shaft" => "end.a")
    end))
    record("LB30", "gear and wheel against one inertia in the motor",
        max(largest(geared["motor.speed"], alone["motor.speed"]),
            largest(geared["motor.current"], alone["motor.current"]),
            largest(4 .* geared["wheel.w"], alone["motor.speed"])), 1e-8)
    # a fan has friction that is not linear. At rest again: k·i = T(ω) and 24 = R·i + k·ω
    fan = good(simulate(motor(; stop = 3.0) do m
        add_block!(m, "fan", "shaft.load"; kind = "fan", T = 2.0, wn = 40.0)
        add_block!(m, "bearing", "shaft.inertia"; J = 0.01, b = 0.001)
        join!(m, "motor.shaft" => "fan.shaft", "motor.shaft" => "bearing.shaft")
    end))
    a, b, c = 2 / 1600, 0.25 + 0.001, -12.0
    w = (-b + sqrt(b^2 - 4a * c)) / 2a
    record("LB31", "steady speed with a fan [rad/s] against $(round(w; digits = 3))",
        abs(fan["motor.speed"][end] - w), 1e-6)
    record("LB31", "energy balance of circuit and fan", fan.ledger["relativeResidual"], 1e-8)
    @test 24 * fan["motor.current"][end] > 0 && fan.ledger["served"] > 0
end

@testset "a motor of the library drives a vehicle" begin
    m = motor(; stop = 8.0, flux = 0.4, resistance = 0.05, inertia = 0.05) do m
        setparam!(m, "u.final", 300.0)
        setparam!(m, "u.time", 0.5)
        add_block!(m, "gear", "shaft.gear"; ratio = 9.0, b = 0.002)
        add_block!(m, "car", "ev.vehicle"; v0 = 5.0)
        add_block!(m, "slope", "control.constant"; value = 0.02)
        setparam!(m, "motor.start_speed", 5.0 / 0.32 * 9)
        join!(m, "motor.shaft" => "gear.a", "gear.b" => "car.shaft", "slope.y" => "car.slope")
    end
    r = good(simulate(m))
    # the same by hand: one equation for the current and one for the speed of the motor
    J, k, R, L = 0.05 + (1600 * 0.32^2 + 4) / 81, 0.4, 0.05, 0.01
    function f(x, t)
        i, w = x
        v = 0.32w / 9
        F = 0.5 * 1.2 * 0.62 * v * abs(v) + 0.01 * 1600 * 9.81 * tanh(v / 0.1) +
            1600 * 9.81 * 0.02
        return [
            ((t >= 0.5 ? 300.0 : 0.0) - R * i - k * w) / L, (k * i - 0.002w - 0.32F / 9) /
                                                            J]
    end
    x, h, worst, at = [0.0, 5 / 0.32 * 9], 1e-4, 0.0, 1
    for n in 0:80_000
        t = n * h
        if n % 400 == 0
            q = findlast(s -> abs(s - t) < 1e-9, r.t)
            worst = max(worst, abs(r["car.v"][q] - 0.32x[2] / 9) / 10, abs(r["motor.current"][q] -
                                                                           x[1]) / 1000)
        end
        s = t + 1e-9      # the step of the voltage counts from its instant on
        a = f(x, s)
        b = f(x + h / 2 * a, s + h / 2)
        c = f(x + h / 2 * b, s + h / 2)
        d = f(x + h * c, t + h - 1e-9)
        x += h / 6 * (a + 2b + 2c + d)
    end
    record("LB32", "speed and current against equations by hand", worst, 1e-6)
    record("LB32", "energy balance from supply to slope", r.ledger["relativeResidual"], 1e-8)
end

"An induction machine switched on to the grid, with gear and vehicle: of the library, or the older one in turning axes."
function trolley(new)
    m = Model("trolley")
    if new
        add_block!(m, "wave", "library.three_phase_sine"; amplitude = 400 * sqrt(2 / 3))
        add_block!(m, "grid", "library.three_phase_voltage_source";
            resistance = 0.0, inductance = 0.0)
        add_block!(m, "earth", "electrical.ground")
        add_block!(
            m, "motor", "library.induction_motor"; resistance = 0.8, rotor_resistance = 0.6,
            leakage_inductance = 4e-3, rotor_leakage_inductance = 4e-3,
            magnetising_inductance = 0.12, pole_pairs = 2, inertia = 0.05, viscous_friction = 0.0)
        join!(m, "wave.phases" => "grid.voltage", "grid.n" => "earth.p", "grid.abc" => "motor.abc")
    else
        add_block!(m, "grid", "ac.grid")
        add_block!(
            m, "motor", "machine.induction"; start = "switched on", J = 0.05, b = 0.0)
        connect!(m, "grid.ac" => "motor.ac")
    end
    add_block!(m, "gear", "shaft.gear"; ratio = 9.0, b = 0.001)
    add_block!(m, "car", "ev.vehicle"; m = 150.0, r = 0.2, Jw = 0.2)
    join!(m, "motor.shaft" => "gear.a", "gear.b" => "car.shaft")
    experiment!(m; tStop = 1.0, outputInterval = 1e-3, reltol = 1e-9, abstol = 1e-10)
    return good(simulate(m))
end

@testset "the induction motor of the library against the older machine, both with gear and vehicle" begin
    a, b = trolley(true), trolley(false)
    k = [findlast(==(t), b.t) for t in a.t]
    here = findall(!isnothing, k)
    record("LB33", "speed of the vehicle [m/s] through the start",
        maximum(abs, a["car.v"][here] .- b["car.v"][k[here]]), 1e-6)
    record("LB33", "torque of the motor [N·m] through the start",
        maximum(abs, a["motor.torque"][here] .- b["motor.torque"][k[here]]), 1e-3)
    record("LB33", "energy balance from grid to road", a.ledger["relativeResidual"], 1e-8)
end

@testset "speeds at the start" begin
    build(own, older) = motor(; start_speed = own) do m
        add_block!(m, "wheel", "shaft.inertia"; J = 0.1, w0 = older)
        connect!(m, "motor.shaft" => "wheel.shaft")
    end
    @test good(simulate(build(50.0, 0.0)))["wheel.w"][1] == 50.0      # 0 means that the others decide
    @test good(simulate(build(50.0, 50.0)))["wheel.w"][1] == 50.0
    d = only(wrong(build(0.0, 50.0)))
    @test d.code == "speed-conflict" && occursin("50.0 rad/s", d.message)
    # two older bodies on both sides of a gear of the library, one of them without a start speed
    m = motor(; start_speed = 40.0) do m
        add_block!(m, "wheel", "shaft.inertia"; J = 0.1)
        add_block!(m, "gear", "library.ideal_gear"; ratio = 4.0)
        add_block!(m, "slow", "shaft.inertia"; J = 0.3)
        join!(m, "motor.shaft" => "wheel.shaft", "wheel.shaft" => "gear.a", "gear.b" => "slow.shaft")
    end
    r = good(simulate(m))
    @test r["wheel.w"][1] ≈ 40.0 && r["slow.w"][1] ≈ 10.0
    @test largest(4 .* r["slow.w"], r["motor.speed"]) < 1e-12
end

@testset "shafts of both kinds, in and out of a subsystem" begin
    m = motor() do m
        add_block!(m, "s", "core.subsystem")
        add_block!(m, "s/in", "core.inport"; kind = "rotation")
        add_block!(m, "s/wheel", "shaft.inertia"; J = 0.05)
        connect!(m, "in.t" => "wheel.shaft"; within = "s")
        connect!(m, "motor.shaft" => "s.in")
    end
    plain = motor(; inertia = 0.07) do m
        add_block!(m, "end", "library.open_end")
        connect!(m, "motor.shaft" => "end.a")
    end
    @test largest(good(simulate(m))["s/wheel.w"], good(simulate(plain))["motor.speed"]) <
          1e-8
    # nothing else fits to a shaft
    connect!(m, "s.in" => "supply.p")
    @test any(d -> d.code == "kind-mismatch" && occursin("shaft", d.message), wrong(m))
end

@testset "a ground holds a shaft" begin
    # the motor against a spring at the wall: at rest, k φ = flux · V / R
    m = motor(; stop = 20.0) do m
        add_block!(m, "spring", "shaft.flexible"; k = 30.0, d = 0.5)
        add_block!(m, "wall", "electrical.ground")
        join!(m, "motor.shaft" => "spring.a", "spring.b" => "wall.p")
    end
    r = good(simulate(m))
    record(
        "LB34", "twist of a spring at a wall", abs(r["spring.twist"][end] -
                                                   0.5 * 24 / 30), 1e-8)
    @test all(iszero, r["motor.speed"][1:1]) && r.ledger["relativeResidual"] < 1e-8
end

foreach(T -> delete!(SH.REGISTRY, SH.librarytype(T)), (TestMotor, IdealGear))      # other tests compare the list of blocks
