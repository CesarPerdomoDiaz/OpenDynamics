# Writes the built-in block catalogue for the editor, which shows it while the engine is still starting.
#   julia --project=bridge bridge/catalog.jl      (run after changing a block, then rebuild the editor)
using OpenDynamics
write(joinpath(@__DIR__, "..", "studio", "public", "catalog.json"), OpenDynamics.catalogtext())
