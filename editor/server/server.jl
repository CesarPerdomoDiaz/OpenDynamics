# Entry point of the local web server. The code is in src/OpenDynamicsServer.jl.
using OpenDynamicsServer
OpenDynamicsServer.main(ARGS; folder = @__DIR__)
