# Builds the self-contained folder that runs without an installed Julia, Node or network.
#   julia bin/package/build.jl [output folder]
# The application lives inside the packaged Julia depot, so that its compiled code stays valid wherever the
# folder is moved. Building downloads the registered packages; the result downloads nothing.
using Pkg, TOML, SHA, Downloads
const ROOT = normpath(joinpath(@__DIR__, "..", ".."))
const VERSION_ = TOML.parsefile(joinpath(ROOT, "Project.toml"))["version"]
const NAME = "OpenDynamicsStudio-$VERSION_-$(Sys.iswindows() ? "windows" : Sys.isapple() ? "macos" : "linux")-$(Sys.ARCH)"
const OUT = abspath(isempty(ARGS) ? joinpath(ROOT, "build", "package", NAME) : ARGS[1])
ispath(OUT) && !isempty(readdir(OUT)) && error("$OUT is not empty. Remove it first.")
const DEPOT, JULIA = joinpath(OUT, "depot"), joinpath(OUT, "julia")
const APP = joinpath(DEPOT, "dev", "OpenDynamics")
step(s) = println("== ", s)

step("Julia $(VERSION)")
mkpath(OUT)
src = normpath(joinpath(Sys.BINDIR, ".."))
for f in readdir(src)
    f in ("unins000.exe", "unins000.dat") ||
        cp(joinpath(src, f), joinpath(JULIA, f) |> p -> (mkpath(dirname(p)); p); follow_symlinks = false)
end
for extra in (joinpath("share", "doc"),
    joinpath("share", "julia", "test"),
    joinpath(
    "share", "julia", "stdlib", "v$(VERSION.major).$(VERSION.minor)", "Pkg", "test"))
    rm(joinpath(JULIA, extra); recursive = true, force = true)
end

# Julia ships its standard libraries compiled twice. The second set, with forced bounds checks, serves only package tests.
let dropped = 0
    for (r, _, fs) in walkdir(joinpath(JULIA, "share", "julia", "compiled")),
        f in filter(endswith(".ji"), fs)

        flags = open(
            io -> (Base.isvalid_cache_header(io);
                Base.CacheFlags(Base.parse_cache_header(io, joinpath(r, f))[end])),
            joinpath(r, f))
        flags.check_bounds == 1 || continue
        for q in filter(startswith(first(splitext(f)) * "."), fs)
            dropped += filesize(joinpath(r, q))
            rm(joinpath(r, q))
        end
    end
    println(round(dropped / 2^20), " MiB of test-only code left out")
end

step("application")
for f in readlines(`git -C $ROOT ls-files`)
    startswith(f, "editor/") && !startswith(f, "editor/dist/") &&
        !startswith(f, "editor/server/") && continue          # sources of the editor stay in the repository
    any(d -> startswith(f, d), ("test/", "bin/package/", ".github/")) && continue
    mkpath(dirname(joinpath(APP, f)))
    cp(joinpath(ROOT, f), joinpath(APP, f))
end
exe = joinpath(JULIA, "bin", Sys.iswindows() ? "julia.exe" : "julia")
env = copy(ENV)
foreach(k -> delete!(env, k), ("JULIA_LOAD_PATH", "JULIA_PROJECT"))
sep = Sys.iswindows() ? ";" : ":"
env["JULIA_DEPOT_PATH"] = DEPOT * sep
env["JULIA_NUM_PRECOMPILE_TASKS"] = get(ENV, "JULIA_NUM_PRECOMPILE_TASKS", "4")
# one build for old and new processors, as Julia itself does
Sys.ARCH === :x86_64 && (env["JULIA_CPU_TARGET"] = "generic;haswell,-rdrnd,clone_all")

step("packages")
run(setenv(
    `$exe --startup-file=no --project=$(joinpath(APP, "editor", "server")) -e "using Pkg; Pkg.instantiate(; allow_autoprecomp=false)"`,
    env))
# Intel MKL and its OpenMP library are proprietary, 470 MB, and switched off in editor/server/LocalPreferences.toml.
# Compiling the packages that could use them fetches them again, so they are removed afterwards as well.
function removeintel()
    for a in readdir(joinpath(DEPOT, "artifacts"); join = true)
        isdir(a) &&
            any(f -> occursin(r"^(lib)?(mkl_|iomp5)"i, f), [f for (_, _, fs) in walkdir(a)
                                                            for f in fs]) &&
            rm(a; recursive = true)
    end
end
removeintel()
step("compiling")
run(setenv(
    `$exe --startup-file=no --project=$(joinpath(APP, "editor", "server")) -e "using Pkg; Pkg.precompile()"`,
    env))
removeintel()
for d in ("registries", "logs", "clones", "scratchspaces")
    rm(joinpath(DEPOT, d); recursive = true, force = true)
end

step("licences")
function licence(dir)
    fs = isdir(dir) ?
         [f
          for f in readdir(dir)
          if occursin(r"^(licen[sc]e|copying|notice)"i, f) && isfile(joinpath(dir, f))] :
         String[]
    isempty(fs) && return "", ""
    s = join((read(joinpath(dir, f), String) for f in fs), "\n\n")
    kind = occursin("GNU LESSER", s) ? "LGPL" :
           occursin("GNU GENERAL", s) ? "GPL" :
           occursin("Mozilla Public License", s) ? "MPL-2.0" :
           occursin("Apache License", s) ? "Apache-2.0" :
           occursin(r"permission is hereby granted, free of charge"i, s) ? "MIT" :
           occursin("SIL OPEN FONT", s) ? "OFL-1.1" :
           occursin(r"redistribution and use in source and binary"i, s) ? "BSD" :
           occursin(r"permission to use, copy, modify, and/or distribute"i, s) ? "ISC" :
           occursin("released into the public domain", s) ? "Unlicense" : "see text"
    return kind, s
end
rows, texts = Tuple{String, String, String, String}[], joinpath(OUT, "licenses")
mkpath(texts)
function note(group, name, version, dir)
    kind, s = licence(dir)
    pkg = joinpath(dir, "package.json")            # some npm packages state their licence only here
    if isempty(kind) && isfile(pkg)
        q = match(r"\"license\"\s*:\s*\"([^\"]+)\"", read(pkg, String))
        q === nothing || (kind = q[1] * " (stated in package.json)")
    end
    isempty(s) ||
        write(joinpath(texts, replace("$group-$name.txt", r"[^A-Za-z0-9._-]" => "_")), s)
    push!(rows, (group, name, version, isempty(kind) ? "NOT FOUND" : kind))
end
for d in filter(isdir, readdir(joinpath(DEPOT, "packages"); join = true)),
    v in readdir(d; join = true)

    f = joinpath(v, "Project.toml")
    note("julia", basename(d), isfile(f) ? get(TOML.parsefile(f), "version", "") : "", v)
end
for a in readdir(joinpath(DEPOT, "artifacts"); join = true)
    lic = joinpath(a, "share", "licenses")
    isdir(lic) && for d in readdir(lic; join = true)
        note("binary", basename(d), "", d)
    end
end
cp(joinpath(JULIA, "LICENSE.md"), joinpath(texts, "Julia.md"); force = true)
# Julia itself contains libraries under the GPL and LGPL: their list, the texts of these licences and where the source is
Downloads.download(
    "https://raw.githubusercontent.com/JuliaLang/julia/v$VERSION/THIRDPARTY.md",
    joinpath(texts, "Julia-THIRDPARTY.md"))
for f in readdir(joinpath(@__DIR__, "licenses"))
    cp(joinpath(@__DIR__, "licenses", f), joinpath(texts, f); force = true)
end
npm = joinpath(ROOT, "editor", "package-lock.json")
for m in eachmatch(
    r"\"node_modules/([^\"]+)\": \{\s*\"version\": \"([^\"]+)\"(.*?)\n    \}"s,
    read(npm, String))
    occursin("\"dev\": true", m[3]) || occursin("\"devOptional\": true", m[3]) ||
        note("editor", m[1], m[2], joinpath(ROOT, "editor", "node_modules", m[1]))
end
sort!(rows)
open(joinpath(OUT, "THIRD-PARTY.md"), "w") do io
    println(io,
        "# Third-party software in this package\n\nOpenDynamics Studio itself is MIT licensed. Full texts are in `licenses`. Julia and the libraries it contains are described in `licenses/Julia.md` and `licenses/Julia-THIRDPARTY.md`. Some of them, such as SuiteSparse, GMP, MPFR and libgit2, are under the GPL or LGPL and are included unchanged. Their complete source code is `julia-$VERSION-full.tar.gz`, offered next to this package and at https://github.com/JuliaLang/julia/releases/tag/v$VERSION.\n\n| Part | Name | Version | Licence |\n|---|---|---|---|")
    foreach(r -> println(io, "| ", join(r, " | "), " |"), rows)
end

step("launchers")
for f in ("bin/opendynamics.cmd", "bin/opendynamics", "LICENSE")
    cp(joinpath(ROOT, f), joinpath(OUT, basename(f)))
end
write(
    joinpath(OUT, "START-HERE.txt"), """
OpenDynamics Studio $VERSION_

Windows:        double-click opendynamics.cmd
Linux, macOS:   ./opendynamics

The editor opens in your web browser. It runs entirely on this computer and needs no network.
Close the browser tab to finish; the program ends by itself two minutes later.
Your models are kept in the folder "OpenDynamics" in your home directory.

Command line:   opendynamics help
Help and labs:  depot/dev/OpenDynamics/docs/guide.md and depot/dev/OpenDynamics/examples/labs
""")
size = sum(filesize(joinpath(r, f)) for (r, _, fs) in walkdir(OUT) for f in fs)
step("archive")
# tar is part of Windows 10 and later, macOS and Linux; it writes zip files on the first two
const ARCHIVE = OUT * (Sys.iswindows() ? ".zip" : ".tar.gz")
rm(ARCHIVE; force = true)
# The folder inside is called OpenDynamics: with the long name, unpacking in a Downloads folder exceeds the 260 characters that Windows allows.
const SHORT = joinpath(dirname(OUT), "OpenDynamics")
mv(OUT, SHORT)
try
    Sys.iswindows() ?
    run(`$(joinpath(ENV["SystemRoot"], "System32", "tar.exe")) -a -c -f $ARCHIVE -C $(dirname(SHORT)) OpenDynamics`) :
    run(`tar -czf $ARCHIVE -C $(dirname(SHORT)) OpenDynamics`)
finally
    mv(SHORT, OUT)
end
write(ARCHIVE * ".sha256", bytes2hex(open(sha256, ARCHIVE)), "  ", basename(ARCHIVE), "\n")
println(basename(ARCHIVE), ": ", round(filesize(ARCHIVE) / 2^20), " MiB to download")
println("\n", OUT, "\n", round(size / 2^20), " MiB, ", length(rows),
    " third-party parts, licence not found for: ",
    join([r[2] for r in rows if r[4] == "NOT FOUND"], ", "))
