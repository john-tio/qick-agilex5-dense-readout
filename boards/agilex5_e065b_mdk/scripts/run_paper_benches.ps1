# After rebuild: claim board, held tunnel, program+bench A/B/C at VEC_LEN 8 and 64
$ErrorActionPreference = "Continue"
$env:PATH = "C:\altera_pro\26.3\quartus\bin64;C:\altera_pro\26.3\syscon\bin;" + $env:PATH
$cli = "C:\work\Quantum\boardspace-cli\boardspaces-cli.exe"
$sc = "C:\altera_pro\26.3\syscon\bin\system-console.exe"
$script = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\scripts\hw_paper_bench.tcl"
$results = "C:\work\Quantum\qick-agilex5\results"
$cableMod = "Agilex 5E065B MDK Module on 127.0.0.1:1370"
$key = "$env:USERPROFILE\.ssh\id_ecdsa"
# Boardspaces rejects CRLF authorized_keys; always claim with LF-normalized .pub
$pubLf = "C:\work\Quantum\boardspace-cli\id_ecdsa_lf.pub"

$sofs = @{
  A = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varA_dsp\output_files\qick_varA.sof"
  B = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varB_int9\output_files\qick_varB.sof"
  C = "C:\work\Quantum\qick-agilex5\boards\agilex5_e065b_mdk\quartus\varC_tensor\output_files\qick_varC.sof"
}

function Clear-Clients {
  Get-Process system-console,quartus_pgm -EA SilentlyContinue | Stop-Process -Force -EA SilentlyContinue
  Start-Sleep -Seconds 3
}

function Ensure-LfPub {
  $src = "$key.pub"
  $text = [System.IO.File]::ReadAllText($src) -replace "`r`n","`n" -replace "`r","`n"
  if (-not $text.EndsWith("`n")) { $text += "`n" }
  [System.IO.File]::WriteAllText($pubLf, $text, [System.Text.UTF8Encoding]::new($false))
}

function Ensure-Tunnel {
  Ensure-LfPub
  $list = & $cli boardclaim list 2>&1 | Out-String
  if ($list -notmatch "(?m)^agilex5-065b-mdk\s+Ready\s+") {
    if ($list -match "agilex5-065b-mdk") {
      & $cli boardclaim release agilex5-065b-mdk 2>&1 | Out-Host
      Start-Sleep -Seconds 2
    }
    & $cli board claim agilex5-065b-mdk --timeout 120 -A $pubLf 2>&1 | Out-Host
    for ($i=0; $i -lt 36; $i++) {
      $list = & $cli boardclaim list 2>&1 | Out-String
      if ($list -match "(?m)^agilex5-065b-mdk\s+Ready\s+") { break }
      Start-Sleep -Seconds 5
    }
    & $cli boardclaim power on agilex5-065b-mdk --all 2>&1 | Out-Host
    Start-Sleep -Seconds 15
    $list = & $cli boardclaim list 2>&1 | Out-String
  }
  if ($list -notmatch "(?m)^agilex5-065b-mdk\s+Ready\s+\S+\s+(\d+\.\d+\.\d+\.\d+)") { throw "no Ready IP" }
  $ip = $Matches[1]
  Write-Host "IP=$ip"

  Get-Process ssh -EA SilentlyContinue | Stop-Process -Force -EA SilentlyContinue
  Start-Sleep -Seconds 1
  $err = "C:\work\Quantum\boardspace-cli\jtag_held.err"
  $cmd = "ssh -4 -N -F NUL -o ConnectTimeout=25 -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o ExitOnForwardFailure=yes -o BatchMode=yes -o GSSAPIAuthentication=no -o PreferredAuthentications=publickey -i `"$key`" -o IdentitiesOnly=yes -o `"ProxyCommand=ssh -W ${ip}:22 -4 -F NUL -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o BatchMode=yes -o GSSAPIAuthentication=no -o PreferredAuthentications=publickey -i $key -o IdentitiesOnly=yes -p 22 boardspaces-rae.png.altera.com`" -L 127.0.0.1:1370:localhost:1309 $ip"
  $p = Start-Process -FilePath "cmd.exe" -ArgumentList @("/c", $cmd) -PassThru -WindowStyle Hidden -RedirectStandardError $err -RedirectStandardOutput "C:\work\Quantum\boardspace-cli\jtag_held.out"
  Start-Sleep -Seconds 12
  Write-Host "ssh_count=$((Get-Process ssh -EA SilentlyContinue).Count) cmd_exited=$($p.HasExited)"
  if (-not (Get-Process ssh -EA SilentlyContinue)) { throw "tunnel failed; see $err" }
  cmd /c "jtagconfig --addserver 127.0.0.1:1370 """ | Out-Null
  cmd /c "jtagconfig"
}

function Get-Idx {
  $jc = cmd /c "jtagconfig" 2>&1 | Out-String
  if ($jc -match "Module[\s\S]*?ARM_CORESIGHT") { return 2 }
  return 1
}

function Run-Bench($name, $sof, $veclen) {
  Clear-Clients
  $idx = Get-Idx
  Write-Host "==== PGM $name @$idx VEC=$veclen ===="
  cmd /c "quartus_pgm -m jtag -c `"$cableMod`" -o `"P;$sof@$idx`"" 2>&1 | Select-String -Pattern "Successfully|Error|Configuration"
  Start-Sleep -Seconds 12
  $env:QICK_VECLEN = "$veclen"
  $log = Join-Path $results "hw_bench_${name}_v${veclen}.log"
  cmd /c "`"$sc`" --script=`"$script`" >`"$log`" 2>&1"
  Write-Host "SC_EXIT_$name`_$veclen=$LASTEXITCODE"
  Get-Content $log | Select-String -Pattern "BENCH_|DIAG=|DONE STATUS|LATENCY|CYCLE_|HOST_US|HW_BENCH|TIMEOUT|FAIL|NO_PHY|RESULT"
  Clear-Clients
  Start-Sleep -Seconds 2
}

Ensure-Tunnel
foreach ($name in @("A","B","C")) {
  foreach ($v in @(8, 64)) {
    Run-Bench $name $sofs[$name] $v
  }
}

Write-Host "==== SUMMARY ===="
Get-ChildItem $results -Filter "hw_bench_*.log" | ForEach-Object {
  Write-Host "---- $($_.Name) ----"
  Get-Content $_.FullName | Select-String -Pattern "DIAG=|DONE STATUS|LATENCY=|CYCLE=|CYCLE_LO|HOST_US|FAIL|TIMEOUT"
}
