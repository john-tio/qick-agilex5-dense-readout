# Variant C — Native AI Tensor (`TENSOR_FXP`)

## Goal

Map the PFB polyphase FIR MACs (10 taps × 8 lanes × I/Q) onto the
**Native AI Optimized DSP Agilex FPGA IP** in `TENSOR_FXP` mode
(`agilex_native_tensor_dsp`), while keeping FFT butterflies on standard DSP
so the resource delta isolates tensor FIR mapping.

## IP generation

```bat
..\..\scripts\gen_tensor_ip.bat
```

This writes `ip/native_tensor_fxp/` via `qsys-script` / `qsys-generate`.

Then rebuild with `USE_NATIVE_IP=1` (see `quartus/varC_tensor` QSF define).

## Validity gate

After fit, extract DSP mode from the fitter report. Every tensor instance must
show tensor / fixed-point tensor mode. If synthesis fell back to independent
27×27 multipliers, the run is invalid.

## Behavioral default

`USE_NATIVE_IP=0` (default) uses `tensor_fxp_dot10` behavioral INT8 dots so
projects compile before IP generation. Numbers from that mode are for
functional bring-up only — quote only Native-IP fitter runs in comparisons.
