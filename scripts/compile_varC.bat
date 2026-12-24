@echo off
setlocal
if "%QUARTUS_ROOTDIR%"=="" set QUARTUS_ROOTDIR=C:\altera_pro\26.3\quartus
set PATH=%QUARTUS_ROOTDIR%\bin64;%PATH%
cd /d %~dp0..\boards\agilex5_e065b_mdk\quartus\varC_tensor
quartus_sh --flow compile qick_varC
endlocal
