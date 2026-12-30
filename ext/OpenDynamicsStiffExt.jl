module OpenDynamicsStiffExt
using OpenDynamics, OrdinaryDiffEqRosenbrock, ADTypes
using PrecompileTools: @compile_workload, @setup_workload
# The generated right-hand side is specialised to Float64, so the Jacobian comes from differences.
OpenDynamics.algorithm(::Val{:rodas5p}) = Rodas5P(autodiff = AutoFiniteDiff())

baremodule Warm        # receives the warm-up model's code: the main package's module is closed by now
end
@setup_workload begin
    @compile_workload begin
        OpenDynamics.TARGET[] = Warm
        simulate(OpenDynamics.warmupmodel(); solver = "rodas5p")
        OpenDynamics.TARGET[] = OpenDynamics.Generated
    end
    empty!(OpenDynamics.PROGRAMS)
    empty!(OpenDynamics.PROGRAM_ORDER)
    OpenDynamics.VERSIONS[] = nothing
end
end
