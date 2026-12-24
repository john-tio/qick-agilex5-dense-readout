param(
  [Parameter(Mandatory=$true)][ValidateSet("A","B","C")][string]$Name,
  [int]$VecLen = 8
)
$ErrorActionPreference = "Continue"
$env:PATH = "C:\altera_pro\26.3\quartus\bin64;C:\altera_pro\26.3\syscon\bin;" + $env:PATH
$sc = "C:\altera_pro\26.3\syscon\bin\system-console.exe"
$script = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\scripts\hw_paper_bench.tcl"
$results = "C:\work\Quantum\qick-agilex5\results"
$cable = "Agilex 5E065B MDK Module on 127.0.0.1:1370"
$sofs = @{
  A = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varA_dsp\output_files\qick_varA.sof"
  B = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varB_int9\output_files\qick_varB.sof"
  C = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varC_tensor\output_files\qick_varC.sof"
}

Get-Process system-console,quartus_pgm -EA SilentlyContinue | Stop-Process -Force -EA SilentlyContinue
Start-Sleep -Seconds 4
cmd /c "jtagconfig --addserver 127.0.0.1:1370 """ | Out-Null
$jc = cmd /c "jtagconfig" 2>&1 | Out-String
Write-Host $jc
$idx = 1
if ($jc -match "Module[\s\S]*?ARM_CORESIGHT") { $idx = 2 }
Write-Host "PGM $Name @$idx VEC=$VecLen"
cmd /c "quartus_pgm -m jtag -c `"$cable`" -o `"P;$($sofs[$Name])@$idx`"" 2>&1 | Select-String -Pattern "Successfully|Error|Configuration|Removed"
if ($LASTEXITCODE -ne 0) { throw "pgm failed" }
Start-Sleep -Seconds 20
$env:QICK_VECLEN = "$VecLen"
$log = Join-Path $results "hw_bench_${Name}_v${VecLen}.log"
cmd /c "`"$sc`" --script=`"$script`" >`"$log`" 2>&1"
Write-Host "SC_EXIT=$LASTEXITCODE"
Get-Content $log | Select-String -Pattern "BENCH_|PICK|OPEN|DIAG=|DONE STATUS|LATENCY|CYCLE|HOST_US|HW_BENCH|FAIL|TIMEOUT|NO_PHY|RESULT"
