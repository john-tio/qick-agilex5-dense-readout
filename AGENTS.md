# Project context: QICK algorithms on Agilex 5 (DSP vs Tensor)

## Goal
Port classical QICK signal-processing kernels (DDS/mixer/FIR/avg and PFB FIR+FFT)
to Agilex 5 and benchmark standard DSP (`varA_dsp`) against Native AI Tensor
(`varC_tensor`, `TENSOR_FXP`). Not the neural qubit-readout classifier.

## Hard rules
1. Never invent IP names, ports, or parameters. Quote official IP / UG sources.
2. Never invent performance numbers. Save raw Quartus/hardware outputs under `results/`.
3. varC is invalid unless the fitter report shows tensor / `TENSOR_FXP` DSP mode.
4. Keep QICK MIT attribution; do not copy Xilinx `dsp_macro` / `dds_compiler` / `fir_compiler` IP.
5. Prefer small, verifiable steps; report pass/fail after each stage.

## Environment
- Device: `A5ED065BB32AE4S`
- Kit: `DK-A5E065BB32AEA`
- Quartus Prime Pro: 26.3+
- DUT clock target: 300 MHz

## Interfaces
- DUT input: `valid`/`ready`, packed INT16 I/Q samples (8 lanes × 32-bit I/Q for PFB)
- DUT output: `valid`, packed results + inference/frame tag
- Harness: vector RAM → DUT → result RAM, 64-bit cycle counter, Avalon-MM

## Definitions
- Latency = result-valid cycle − first-input-accepted cycle
- MACs/DSP = network MACs per frame / DSP blocks used by DUT
