# QICK Algorithms on Agilex 5 — DSP vs Tensor Benchmark

Hardware-first port of classical **QICK** signal-processing kernels (not neural readout)
to the Agilex 5 E065B Premium Dev Kit, with an apples-to-apples comparison of:

| Variant | ID | MAC mapping |
|---------|----|-------------|
| Standard DSP | `varA_dsp` | Inferred `*` / Agilex variable-precision DSP (PFB FIR + FFT butterflies) |
| AI Tensor | `varC_tensor` | Native AI Optimized DSP Agilex FPGA IP (`TENSOR_FXP`) |

Also includes a classical QICK TX/RX path (DDS/NCO + complex mixer + FIR decimate + integrate)
built with standard DSP for functional bring-up.

## Target

- Kit: `DK-A5E065BB32AEA` / `MK-A5E065BB32AEA`
- Device: `A5ED065BB32AE4S` (Agilex 5, AI tensor-capable DSP)
- Quartus Prime Pro: 26.3 (or later)

## Layout

```text
qick-agilex5/
  AGENTS.md
  docs/ALGORITHM_MAP.md
  hw/common/          streaming harness + Avalon-MM control
  hw/classic/         DDS + mixer + FIR + avg (standard DSP)
  hw/varA_dsp/        PFB FIR+FFT MAC core (standard DSP)
  hw/varC_tensor/     same MAC workload on TENSOR_FXP IP
  boards/agilex5_e065b_mdk/
  tb/                 SystemVerilog unit tests
  sw/                 System Console Tcl
  scripts/            IP generate, compile, report extract
  results/            CSVs and fitter extracts
```

## Build

From a Quartus shell (`C:\altera_pro\26.3`):

```bat
cd qick-agilex5
scripts\gen_tensor_ip.bat
scripts\compile_varA.bat
scripts\compile_varC.bat
scripts\extract_reports.py
```

Virtual pins are used for non-clock I/O so fabric resource/timing comparison does not
depend on board pinout. Clock is constrained at 300 MHz.

## Metrics

Latency (cycles), DSP/ALM/M20K, Fmax, INT8-equivalent MACs per DSP block, and
fitter DSP operation mode (`TENSOR_FXP` required for varC).

## License

QICK algorithm mapping references MIT-licensed QICK (`../qick-main`). Do not copy
Xilinx IP `.xci` or Xilinx-only RTL into this tree; reimplement against Altera IP/RTL.
