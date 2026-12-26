# Saturating PI — exported from OpenDynamics Studio, model digest 10ec94693df9e87d
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("Saturating PI"; id="saturating-pi")
    add_block!(m, "err", "control.step"; name="err", final=0, initial=2, time=1)   # y(t) = initial for t < t₀, final for t ≥ t₀
    add_block!(m, "pi", "control.discrete_pid"; name="pi", Kd=0, Ki=1, Kp=1, Ts=0.1, antiwindup="conditional", lower=-1, method="forward", upper=1)   # v[k] = Kp·(b·r[k] − y[k]) + I[k] + D[k]; D[k] = (Tf·D[k−1] + Kd·(δ[k] − δ[k−1]))/(Tf + Ts),  δ = c·r − y; u[k] = min(max(v[k], lower), upper); I[k+1] = I[k] + Ki·Ts·e[k], unless v is beyond a limit and e pushes further out
    add_block!(m, "scope", "control.scope"; name="scope")   # 
    add_block!(m, "zero", "control.constant"; name="zero", value=0)   # y = value
    connect!(m, "err.y" => "pi.r"; id="err-y--pi-r")
    connect!(m, "pi.u" => "scope.u1"; id="pi-u--scope-u1")
    connect!(m, "zero.y" => "pi.y"; id="zero-y--pi-y")
    experiment!(m; abstol=1.0e-10, mode="dynamic", outputInterval=0.05, reltol=1.0e-8, seed=1, solver="tsit5", tStart=0, tStop=2)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
