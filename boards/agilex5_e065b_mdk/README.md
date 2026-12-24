# Agilex 5 E065B MDK PRQ — QICK HW benchmark builds

- Kit: `DK-A5E065BB32AEA` / `MK-A5E065BB32AEA` (PRQ)
- Device: `A5ED065BB32AE4S`

## Board I/O

| Signal | Pin | Notes |
|--------|-----|-------|
| `clk_hvio_6a_100m` | BK31 | 100 MHz OSC → IOPLL refclk |
| `fpga_resetn` | BU28 | |
| `gpio_led` | CF12 | heartbeat ∧ `pll_locked` |

## Variant SOFs (ready for HW test)

| Variant | Project | SOF | Fabric clock | Setup slack |
|---------|---------|-----|--------------|-------------|
| **A** standard DSP | `quartus/varA_dsp` | `output_files/qick_varA.sof` | **125 MHz** (`sys_iopll_a`) | +0.86 ns |
| **B** INT9 sum-of-6 | `quartus/varB_int9` | `output_files/qick_varB.sof` | **250 MHz** (`sys_iopll`) | +0.030 ns |
| **C** TENSOR_FXP | `quartus/varC_tensor` | `output_files/qick_varC.sof` | **250 MHz** (`sys_iopll_c`) | +0.03 ns |

Clocks are set to the highest rate that closed timing with the board shell (JTAG + CDC + Reset Release). Use HVIO reconfig (`0x0003_xxxx`) only if you intentionally change divide settings and recalibrate.

## Common bring-up stack

- Reset Release (`ninit_done`)
- HVIO IOPLL + dynamic reconfig Avalon
- JTAG-to-Avalon master @ 100 MHz
- Avalon CDC → fabric harness + DUT

### JTAG Avalon map

| Base | Use |
|------|-----|
| `0x0000_0000` | CTRL/STATUS (word addrs 0–8) |
| `0x0001_0000` | host vector (8×32-bit → 256-bit beat) |
| `0x0002_0000` | expected vector |
| `0x0003_0000` | IOPLL HVIO reconfig (8-bit data) |

### Host script

`scripts/hw_bench_sysconsole.tcl` — System Console helpers:

```
source hw_bench_sysconsole.tcl
qick_open
qick_status
qick_run 64
```

## HW test checklist

1. Program the SOF for the variant under test (`quartus_pgm` / Programmer).
2. Confirm LED blinks (PLL locked + heartbeat).
3. Open System Console → JTAG Avalon master → `qick_open`.
4. Load host/expected vectors (or `qick_run` zero-smoke).
5. Record STATUS, ERROR_COUNT, RESULT_COUNT, LATENCY, CYCLE from `qick_status`.
6. Repeat for A, B, C; note fabric MHz when reporting throughput.

## Rebuild

```powershell
$env:QUARTUS_ROOTDIR = "C:\altera_pro\26.3\quartus"
$env:PATH = "$env:QUARTUS_ROOTDIR\bin64;" + $env:PATH
cd boards\agilex5_e065b_mdk\quartus\varA_dsp   ; quartus_sh --flow compile qick_varA
cd ..\varB_int9                                 ; quartus_sh --flow compile qick_varB
cd ..\varC_tensor                               ; quartus_sh --flow compile qick_varC
```
