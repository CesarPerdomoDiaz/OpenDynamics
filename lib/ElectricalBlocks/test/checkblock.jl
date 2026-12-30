# Checks that every signal block has to pass, whatever it does.

"""
    checkblock(block, input, edges, tend; most)

Runs the block in the minimal simulator with the given inputs and checks at every step:
only declared inputs are read at the outputs, no function changes anything but its first
argument, and an event that is reported twice changes nothing the second time. Then: nothing is
allocated between events, and the block can be built again from its settings.
"""
function checkblock(b, input, edges, tend; most = Inf)
    T = typeof(b)
    @testset "$(about(b).title): what every block has to do" begin
        @test length(feedthrough(b)) == length(inports(b))
        @test allunique(p.name for p in inports(b)) &&
              allunique(p.name for p in outports(b))
        @test largest_step(b) > 0
        @test all(q -> !isempty(q),
            (about(b).title, about(b).group, about(b).help,
                about(b).source, about(b).symbol))
        for s in settings(b)
            @test !isempty(s.help) && EB.accepts(s, s.default)
        end
        given, clean, repeats, seen = settingvalues(b), true, 0, 0
        function watch(s, t)
            before = deepcopy((s.x, s.z, s.u))
            first_, second = outputs(s, t), outputs(s, t)
            a, d = rates(s, s.x, t), rates(s, s.x, t)
            on = [copy(s.now), copy(s.now)]
            conditions!(on[1], b, s.x, s.z, s.u, t)
            conditions!(on[2], b, s.x, s.z, s.u, t)
            clean &= isequal(first_, second) && a == d && on[1] == on[2] &&
                     all(isfinite, first_) && all(isfinite, a) && before == (s.x, s.z, s.u)
            if on[1] == s.handled                    # nothing has to change now
                for k in eachindex(s.handled)
                    x = copy(s.x)
                    event!(x, b, k, s.handled[k], s.z, s.u, t)
                    seen += 1
                    repeats += x != s.x
                end
            end
        end
        s = simulate(b, input, edges, tend; most, watch)
        @test clean
        @test repeats == 0 && (seen > 0 || condition_count(b) == 0)
        @test isequal(settingvalues(b), given)
        # nothing is allocated between events
        y, dx = [fill(0.0) for _ in outports(b)], similar(s.x)
        effort(1, b, y, dx, s.now, s.x, s.z, s.u, tend)
        @test (@allocated effort(1000, b, y, dx, s.now, s.x, s.z, s.u, tend)) < 1000
        # settings there and back
        again = build(T, given)
        @test isequal(settingvalues(again), given)
        @test simulate(again, input, edges, tend; most).x == s.x
        println("      ", b, ": ", s.events, " events, ", seen, " repeated without effect")
    end
end
function effort(n, b, y, dx, on, x, z, u, t)
    for _ in 1:n
        outputs!(y, b, x, z, u, t)
        EB.derivatives!(dx, b, x, z, u, t)
        conditions!(on, b, x, z, u, t)
    end
end
