@echo off
setlocal
if "%QUARTUS_ROOTDIR%"=="" set QUARTUS_ROOTDIR=C:\altera_pro\26.3\quartus
set PATH=%QUARTUS_ROOTDIR%\bin64;%QUARTUS_ROOTDIR%\sopc_builder\bin;%PATH%
cd /d %~dp0
qsys-script --script=gen_tensor_ip.tcl
if errorlevel 1 (
  echo qsys-script failed or unavailable — placeholder .qsys written by Tcl if possible.
)
echo.
echo Also try IP Catalog GUI: Native AI Optimized DSP Agilex FPGA IP, TENSOR_FXP.
endlocal
