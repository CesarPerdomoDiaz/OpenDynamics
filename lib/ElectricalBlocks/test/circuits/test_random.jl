# Every random circuit has to run to its end or be refused for a reason. While it runs, each
# diode is right after every step, each position obeys Kirchhoff's laws and the law of every
# part, and no change of position moves a stored value. A refused jump has to happen in the same
# circuit with tiny resistances and leakages.

function report(id, what, q)
    counts = ["$n $k" for (k, n) in sort!(collect(q.seen); by = last, rev = true)]
    println("      ", what, ": ", join(counts, ", "), "; $(q.changes) changes of position")
    foreach(f -> println("      ! ", f), first(q.failures, 10))
    record(id, "$what not solved or wrong", length(q.failures), 0)
    record(id, "  a diode beyond its range, of full scale", q.violation, 1e-8)
    record(id, "  Kirchhoff's laws and the laws of the parts", q.laws, 1e-10)
    record(id, "  a state moved by a change of position", q.moved, 1e-6)
    # an ideal switch may join capacitors that are a few µV apart
    record(id, "  share with a move above 3e-8", q.shifted / q.seen["ran"], 0.002)
end

@testset "random circuits" begin
    for seed in (1047, 1473, 1676, 3454, 3929)      # the study could not solve these
        @test run(STUBBORN[seed]).changes > 10
    end
    @test run(STUBBORN[52]).changes > 100           # two capacitors meet after a fast discharge
    # A diode that conducts for 10 µs near the top of a sine, eight times. The study missed the
    # later ones and ended at -84.0558 V.
    @test run(STUBBORN[2161]).x[1] ≈ -84.0604 atol = 1e-4
    @test says(refusal(() -> run(STUBBORN[1300])), "Capacitor12", "Switch9")      # joined with 2 mV between them
    @test says(refusal(() -> run(STUBBORN[2531])), "Capacitor13", "Switch11")     # 57 mV
    q = campaign(1:4002)
    report("E15", "4,002 random circuits", q)
    @test q.seen["ran"] > 3200
    report("E16", "1,000 random circuits with thyristors", campaign(1:1000; thyristors = true))
end

@testset "random circuits without the slope of the sources" begin
    # Many simulators do not know how fast an input changes. The outcome has to be the same.
    worst, other, more, lk = 0.0, 0, [0, 0], ReentrantLock()
    outcome(seed, rates) =
        try
            run(randomcase(seed; thyristors = true); rates)
        catch e
            e isa Refusal ? e.code : rethrow()
        end
    Threads.@threads :dynamic for seed in [1:700; 855; 2970; 3124]
        a, b = outcome(seed, true), outcome(seed, false)
        lock(lk) do
            if a isa Symbol || b isa Symbol
                other += a !== b
            else
                full = [k === :C ? a.z[end - 1] : a.z[end] for k in kinds(seed)]
                worst = maximum(abs.(a.x - b.x) ./ full; init = worst)
                more .+= [a.changes, b.changes]
            end
        end
    end
    println("      changes of position with and without the slope: ", join(more, " and "))
    record("E17", "703 circuits that end differently without the slope", other, 0)
    record("E17", "  largest difference of a state, of full scale", worst, 1e-6)
end

@testset "any parts between any nodes" begin
    q = everyposition(1:2000)
    println("      ", join(
        ["$n $k"
         for (k, n) in sort!(collect(q.seen); by = last, rev = true)], ", "))
    foreach(f -> println("      ! ", f), first(q.failures, 10))
    record("E30", "2,000 networks of any parts, neither calculated nor refused", length(q.failures), 0)
    record("E30", "  Kirchhoff's laws and the laws of the parts, every position", q.laws, 1e-9)
    @test q.seen["made"] > 500
end
