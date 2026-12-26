module OpenDynamicsStiffExt
using OpenDynamics, OrdinaryDiffEqRosenbrock, ADTypes
using PrecompileTools: @compile_workload, @setup_workload
# The generated right-hand side is specialised to Float64, so the Jacobian comes from differences.
OpenDynamics.algorithm(::Val{:rodas5p}) = Rodas5P(autodiff=AutoFiniteDiff())
@setup_workload begin
    @compile_workload simulate(OpenDynamics.warmupmodel(); solver="rodas5p")
    empty!(OpenDynamics.PROGRAMS); empty!(OpenDynamics.PROGRAM_ORDER); empty!(OpenDynamics.VERSIONS)
end
end
