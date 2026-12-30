@echo off
rem OpenDynamics Studio. Without arguments: open the editor. With arguments: the command line (try "help").
setlocal EnableExtensions
set "OD_APP=%~dp0..\"
set "OD_JULIA="
if exist "%~dp0depot\dev\OpenDynamics\editor\server\server.jl" (
  rem Packaged copy: everything needed is in this folder, and nothing is downloaded.
  set "OD_APP=%~dp0depot\dev\OpenDynamics\"
  set "OD_JULIA=%~dp0julia\bin\julia.exe"
  set "JULIA_DEPOT_PATH=%LOCALAPPDATA%\OpenDynamics\depot;%~dp0depot;"
  set "JULIA_PKG_OFFLINE=true"
  goto run
)
for /f "delims=" %%j in ('where julia.exe 2^>nul') do if not defined OD_JULIA set "OD_JULIA=%%j"
if not defined OD_JULIA for /d %%d in ("%LOCALAPPDATA%\Programs\Julia-1.*") do if exist "%%d\bin\julia.exe" set "OD_JULIA=%%d\bin\julia.exe"
if not defined OD_JULIA (
  echo Julia 1.13 or newer was not found. Install it from https://julialang.org/downloads/ and run this again. 1>&2
  exit /b 1
)
if not exist "%OD_APP%editor\server\.ready" (
  echo First start: installing the Julia packages. This needs a network connection and several minutes. 1>&2
  "%OD_JULIA%" --startup-file=no "--project=%OD_APP%editor\server" -e "using Pkg; Pkg.instantiate(); Pkg.precompile()" 1>&2 || exit /b 1
  echo ready> "%OD_APP%editor\server\.ready"
)
:run
set "JULIA_LOAD_PATH="
set "JULIA_PROJECT="
if "%~1"=="" (
  "%OD_JULIA%" --startup-file=no "--project=%OD_APP%editor\server" "%OD_APP%editor\server\server.jl" --autoexit
) else if /i "%~1"=="studio" (
  "%OD_JULIA%" --startup-file=no "--project=%OD_APP%editor\server" "%OD_APP%editor\server\server.jl" %2 %3 %4 %5
) else (
  "%OD_JULIA%" --startup-file=no --threads=auto "--project=%OD_APP%editor\server" "%OD_APP%bin\opendynamics.jl" %*
)
exit /b %ERRORLEVEL%
