# ngspice as a library: the same on Windows, Linux and macOS, without temporary files and without text to parse. (Its command-line program cannot
# create its temporary file on Windows without administrator rights.) The package ngspice_jll brings it, 10 MB. Most of it is under the modified BSD
# licence and a few files under others, so it is used in tests only and never shipped with the program.
module NgSpice
using ngspice_jll: libngspice
struct VectorInfo
    name::Cstring
    type::Cint
    flags::Cshort
    real::Ptr{Cdouble}
    complex::Ptr{Cvoid}
    length::Cint
end
const LOG, READY = String[], Ref(false)
said(s::Cstring, ::Cint, ::Ptr{Cvoid})::Cint = (push!(LOG, unsafe_string(s)); Cint(0))
leave(::Cint, ::Bool, ::Bool, ::Cint, ::Ptr{Cvoid})::Cint = Cint(0)
function command(s)
    ccall((:ngSpice_Command, libngspice), Cint, (Cstring,), s) == 0 ||
        error("ngspice refused \"$s\"\n" * join(last(LOG, 8), "\n"))
end
"""
    transient(netlist, vectors; tstop, step, options)

Time and the named vectors of a transient analysis from given initial conditions. It is an error if ngspice stops early.
"""
function transient(netlist, vectors; tstop, step,
        options = "reltol=1e-6 abstol=1e-11 vntol=1e-8 method=gear maxord=2")
    if !READY[]
        ccall((:ngSpice_Init, libngspice),
            Cint,
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid},
                Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            @cfunction(said, Cint, (Cstring, Cint, Ptr{Cvoid})), C_NULL, @cfunction(leave,
                Cint, (Cint, Bool, Bool, Cint, Ptr{Cvoid})),
            C_NULL, C_NULL, C_NULL, C_NULL)
        READY[] = true
    end
    empty!(LOG)
    lines = String["* reference"; split(strip(netlist), '\n'); ".options $options";
                   ".tran $step $tstop 0 $step uic"; ".end"]
    GC.@preserve lines begin
        pointers = Cstring[[Base.unsafe_convert(Cstring, l) for l in lines];
                           Cstring(C_NULL)]
        ccall((:ngSpice_Circ, libngspice), Cint, (Ptr{Cstring},), pointers) == 0 ||
            error("ngspice did not accept the circuit\n" * join(LOG, "\n"))
    end
    command("run")
    function values(name)
        p = ccall((:ngGet_Vec_Info, libngspice), Ptr{VectorInfo}, (Cstring,), name)
        p == C_NULL && error("ngspice has no vector \"$name\"")
        v = unsafe_load(p)
        return copy(unsafe_wrap(Array, v.real, Int(v.length)))
    end
    out = [values(n) for n in ["time"; vectors]]
    command("destroy all")
    command("remcirc")
    isempty(out[1]) && error("ngspice did not begin\n" * join(last(LOG, 5), "\n"))
    out[1][end] >= tstop * (1 - 1e-9) || error("ngspice stopped at t = $(out[1][end])\n" *
          join(last(filter(l -> !occursin('%', l), LOG), 5), "\n"))
    return out
end
end
