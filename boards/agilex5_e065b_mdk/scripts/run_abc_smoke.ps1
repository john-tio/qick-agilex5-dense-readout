# Isolated A/B/C program + paper smoke. One System Console at a time.
$ErrorActionPreference = "Continue"
$env:PATH = "C:\altera_pro\26.3\quartus\bin64;C:\altera_pro\26.3\syscon\bin;" + $env:PATH
$sc = "C:\altera_pro\26.3\syscon\bin\system-console.exe"
$script = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\scripts\hw_paper_smoke.tcl"
$results = "C:\work\Quantum\qick-agilex5\results"
$cableMod = "Agilex 5E065B MDK Module on 127.0.0.1:1370"
$cableCar = "Agilex 5E065B MDK Carrier on 127.0.0.1:1370"

$variants = @(
  @{ Name="A"; Sof="C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varA_dsp\output_files\qick_varA.sof" },
  @{ Name="B"; Sof="C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varB_int9\output_files\qick_varB.sof" },
  @{ Name="C"; Sof="C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varC_tensor\output_files\qick_varC.sof" }
)

function Clear-JtagClients {
  Get-Process system-console,quartus_pgm -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Get-Process java -ErrorAction SilentlyContinue | Where-Object {
    try {
      $cl = (Get-CimInstance Win32_Process -Filter "ProcessId=$($_.Id)").CommandLine
      $cl -match "system-console|syscon|jtag"
    } catch { $false }
  } | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 4
}

function Get-FpgaIndex([string]$cableName) {
  $jc = cmd /c "jtagconfig" 2>&1 | Out-String
  # Prefer Module section
  if ($jc -match "Module[\s\S]*?ARM_CORESIGHT") { return 2 }
  return 1
}

function Invoke-Smoke([string]$name) {
  $log = Join-Path $results "hw_smoke_var$name.log"
  Write-Host "==== SMOKE $name ===="
  cmd /c "`"$sc`" --script=`"$script`" >`"$log`" 2>&1"
  $code = $LASTEXITCODE
  Write-Host "SC_EXIT_$name=$code"
  Get-Content $log | Select-String -Pattern "SMOKE_|PICK|OPEN|CLAIM|DIAG|STATUS|LATENCY|CYCLE|DONE|TIMEOUT|FAIL|HW_BENCH|PRE |START|NO_PHY|ERR_|OPENED|CLAIMED"
  return $code
}

Clear-JtagClients
cmd /c "jtagconfig --addserver 127.0.0.1:1370 """ 2>&1 | Out-Null
cmd /c "jtagconfig"

foreach ($v in $variants) {
  Clear-JtagClients
  if (-not (Test-Path $v.Sof)) {
    Write-Host "MISSING_SOF $($v.Name)"
    continue
  }
  $idx = Get-FpgaIndex $cableMod
  Write-Host "==== PGM $($v.Name) Module @$idx ===="
  $pgmOut = cmd /c "quartus_pgm -m jtag -c `"$cableMod`" -o `"P;$($v.Sof)@$idx`"" 2>&1 | Out-String
  if ($pgmOut -notmatch "Successfully performed") {
    Write-Host "Module pgm failed; trying Carrier @1"
    $pgmOut = cmd /c "quartus_pgm -m jtag -c `"$cableCar`" -o `"P;$($v.Sof)@1`"" 2>&1 | Out-String
  }
  Write-Host ($pgmOut | Select-String -Pattern "Error|Successfully|Configuration|device index" | Out-String)
  Start-Sleep -Seconds 10
  $null = Invoke-Smoke $v.Name
  Clear-JtagClients
  Start-Sleep -Seconds 3
}

Write-Host "==== ALL DONE ===="
Get-ChildItem $results -Filter "hw_smoke_var*.log" | ForEach-Object {
  Write-Host "---- $($_.Name) ----"
  Get-Content $_.FullName | Select-String -Pattern "DIAG=|DONE STATUS|LATENCY=|HW_BENCH|TIMEOUT|FAIL|NO_PHY"
}
