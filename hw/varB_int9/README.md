# Variant B — INT9 vector mode (`m9x9_sumof6`)

Uses **Native Fixed Point DSP Agilex FPGA IP** (`agilex_native_fixed_point_dsp`)
in `operation_mode=m9x9_sumof6` — sum of six signed 9×9 multiplies per DSP block.

- IP: `ip/native_int9_sum6.ip`
- DUT: `pfb_fft_mac_int9` (same streaming interface as varA/varC)
- FIR: 10 taps → two sum-of-6 blocks per lane/I/Q
- FFT butterflies: shared `dsp_complex_mac` (standard DSP)

Validity: fitter DSP usage should show **9x9 sum-of-6** (or equivalent wording).
