# Sequential board SOF rebuild after latency_counter fix
$ErrorActionPreference = "Continue"
$env:PATH = "C:\altera_pro\26.3\quartus\bin64;" + $env:PATH
$root = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus"
$logdir = "C:\work\Quantum\qick-agilex5\results"

$jobs = @(
  @{ Dir="varA_dsp";   Proj="qick_varA"; Log="varA_rebuild_cyclefix.log" },
  @{ Dir="varB_int9";  Proj="qick_varB"; Log="varB_rebuild_cyclefix.log" },
  @{ Dir="varC_tensor"; Proj="qick_varC"; Log="varC_rebuild_cyclefix.log" }
)

foreach ($j in $jobs) {
  Write-Host "==== COMPILE $($j.Proj) ===="
  Push-Location (Join-Path $root $j.Dir)
  quartus_sh --flow compile $j.Proj 2>&1 | Tee-Object (Join-Path $logdir $j.Log)
  $code = $LASTEXITCODE
  Pop-Location
  Write-Host "EXIT_$($j.Proj)=$code"
  if ($code -ne 0) { exit $code }
}
Write-Host "==== ALL COMPILES OK ===="
