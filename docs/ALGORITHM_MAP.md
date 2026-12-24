# Algorithm map: QICK → Agilex 5

Sources: `../qick-main/firmware/README.md`, `../qick-main/docs/firmware.rst`,
and RTL under `../qick-main/firmware/ip/`.

## Signal flow (classical)

```text
ADC samples
  → DDC (DDS × real samples)          [axis_readout_v2/v3]
  → FIR decimate                      [fir_compiler in readout]
  → avg / weighted matched filter     [axis_avg_buffer / axis_weighted_buffer]
  → DMA / tProc feedback

tProc
  → envelope × DDS                    [axis_signal_gen_v6]
  → DAC samples
```

## Mux / PFB readout (Tensor comparison target)

```text
ADC real lanes (or I/Q when DDC bypassed)
  → front-end DDC (shared NCO × 8)    [ddc_bus_8; QICK axis_readout mix]
  → polyphase FIR bank (8 lanes)      [axis_pfb_readout_v3/v4 pfb/fir]
  → SSR FFT (8×64)                    [ssr_fft_8x64, DSP48 butterflies]
  → channel select + per-channel DDS  [ddsprod / cmult]
  → weighted matched filter + avg     [matched_filter_bus_*, avg_hold]
```

## Mapping to this repo

| QICK IP | This repo module | DSP style |
|---------|------------------|-----------|
| `axis_signal_gen_v6` TX | `qick_tx_dut` (`qick_nco` + `qick_env_mem` + `qick_cmult_re`) | Standard DSP (`*`) |
| `axis_readout` RX mixer | `qick_complex_mixer` (real×complex; also used by dense DDC) | Standard DSP |
| `axis_readout_v2` DDC+FIR | `hw/classic/qick_ddc_fir.sv` | Standard DSP |
| `axis_avg_buffer` | `hw/classic/qick_avg.sv` | ALM / DSP add |
| `axis_weighted_buffer` | `hw/classic/qick_matched_filter.sv` | Standard DSP (4 real mults) |
| PFB FIR + SSR FFT + DDS + MF | `hw/varA_dsp/pfb_fft_mac_dsp.sv` | Standard DSP; FIR 4-stage; FFT ST_IDX→ST_ROW→ST_SAMP→FIRE |
| Same + INT9 FIR/MF | `hw/varB_int9/pfb_fft_mac_int9.sv` | Native Fixed Point `m9x9_sumof6` |
| Same + Tensor FIR/MF | `hw/varC_tensor/pfb_fft_mac_tensor.sv` | Native AI `TENSOR_FXP` |
| `axis_readout` DDC (dense path) | `ddc_bus_8.sv` ahead of PFB FIR | Shared NCO + 8× mixer (std DSP) |
| Weighted MF bank (A/B/C) | `matched_filter_bus_{dsp,int9,tensor}.sv` | Same packing as FIR; packs from CSR |
| `axis_weighted_buffer` weight DMA | `mf_weight_regs.sv` + Avalon words `0x10..0x24` | Host-loadable wi/wq (defaults = prior hardcodes) |

### Programmable matched-filter weights

QICK `axis_weighted_buffer` loads correlator weights from the host. This repo mirrors that with an Avalon-MM bank (`mf_weight_regs`):

| Word (byte) | Field |
|-------------|-------|
| `0x10` (`0x40`) … `0x19` (`0x64`) | `wi[0..9]` (INT16 A; packed INT9 B; INT8 C) |
| `0x1A` (`0x68`) … `0x23` (`0x8C`) | `wq[0..9]` |
| `0x24` (`0x90`) | `WEIGHT_LOAD` (write 1 to pulse); status `WEIGHTS_READY` |

On reset the bank preloads the prior hard-coded impulse response so benches that skip host writes still match. `hw_paper_bench.tcl` optionally writes a scale (`QICK_MF_SCALE`) then pulses `LOAD` before stream start.

### Front-end DDC (dense path)

Classical QICK readout mixes real ADC samples with an NCO before filtering. On the dense A/B/C path that is `ddc_bus_8` (shared `qick_nco` + 8× `qick_complex_mixer`) inserted ahead of the polyphase FIR. Mixers stay on inferred DSP for all variants.

| Word (byte) | Field |
|-------------|-------|
| `0x25` (`0x94`) | `DDC_CTRL` `[0]=enable` (default **0** = I/Q bypass, matched latency) |
| `0x26` (`0x98`) | `DDC_PINC` (default `0x0400_0000`) |
| `0x27` (`0x9C`) | `DDC_POFF` (default `0`) |

When enabled, lane real sample = `in_data[g*32 +: 16]` (Q half ignored). `hw_paper_bench.tcl` enables DDC by default; set `QICK_DDC=0` for bypass regression.

### Golden SNR capture (B/C vs INT16 A)

Host Avalon map additions for silicon MSE/SNR:

| Region / CTRL | Meaning |
|---------------|---------|
| CTRL `[2]` | `capture_full` — wait for `RESULT_COUNT >= VEC_LEN` (or flush timeout) |
| CTRL `[3]` | `compare_en` — HW exact-match (default 1; clear for SNR) |
| `0x28` (`0xA0`) | `PROBE_CTRL` `[0]=avg_bypass` — pass full-scale MF INT16 (skip avg-hold `[30:15]`) |
| `0x0005_0000` | Result RAM readback (same 8×u32 / beat packing as host) |

`QICK_SNR=1` in `hw_paper_bench.tcl` loads a real cosine tone, forces INT16 MF taps, enables `avg_bypass`, dumps results to `QICK_SNR_OUT`. Offline: `scripts/snr_from_dumps.py --golden snr_A.bin --dut snr_B.bin --dut snr_C.bin`.

### Classic TX / signal_gen (separate from dense A/B/C)

Single-lane subset of QICK `axis_signal_gen_v6`: envelope BRAM × NCO → `Re{env·DDS}` → gain → `outsel` → INT16 real sample. **No DAC PHY**, no tProc FIFO, no `N_DDS` parallelism.

```text
Host envelope load (Avalon)
  → qick_env_mem (I/Q INT16)
Play ticks (harness)
  → qick_nco + qick_cmult_re + gain + outsel
  → INT16 real “DAC” samples (compare / capture)
```

| Word (byte) | Field |
|-------------|-------|
| `0x30` (`0xC0`) | `TX_CTRL` write `[0]=phrst` |
| `0x31` (`0xC4`) | `TX_PINC` |
| `0x32` (`0xC8`) | `TX_POFF` |
| `0x33` (`0xCC`) | `TX_GAIN` INT16 (default `0x7FFF`) |
| `0x34` (`0xD0`) | `TX_OUTSEL` `0=product 1=DDS 2=table 3=zero` |
| `0x35` (`0xD4`) | `TX_ENV_BASE` |
| `0x36` (`0xD8`) | `TX_ENV_WADDR` |
| `0x37` (`0xDC`) | `TX_ENV_WDATA` `{q,i}`, auto-increment |

Top: `bench_top_classic_tx` · Quartus: `quartus/classic_tx/` · golden smoke: `scripts/signal_gen_golden.py`.

## Why Tensor on PFB/FFT

SSR FFT butterflies and polyphase FIR taps are dense, regular MAC arrays.
DDS/NCO and sparse mixers stay on standard DSP (Tensor does not help phase
accumulation or low arithmetic intensity).

## Precision

| Path | Sample / coeff | Notes |
|------|----------------|-------|
| Classic / varA | INT16 × INT16 → INT32 | Prototype taps `qick_pkg::FIR_COEFF16` |
| varB INT9 FIR | INT9 × INT9 → INT32 | FIR: `FIR_COEFF9`, samples `din[15:7]`, out `>>>5`; MF: matched `×255/1400` (mul-shift) wi/wq |
| varC Tensor MAC | INT8 × INT8 → INT32 | FIR: `FIR_COEFF8`, samples `[15:8]`, out `>>>5`; MF: matched `×127/1400` (mul-shift) wi/wq @ load, sat(ASR6) samples, out `>>>4` |
| Comparison | Same frame size / lane count | Matched FIR shape + level; SNR vs A isolates packing/sample quant |
