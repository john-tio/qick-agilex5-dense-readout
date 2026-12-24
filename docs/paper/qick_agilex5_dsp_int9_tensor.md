# Mapping a QICK-Style PFB/FFT Kernel to Agilex 5 DSP, INT9, and Tensor Modes

**Draft — workshop / short paper**  
Device: Altera Agilex 5 E-Series `A5ED065BB32AE4S` · Quartus Prime Pro 26.3.0 · MDK `MK-A5E065BB32AEA`

---

## Abstract

We map an 8-lane QICK-style dense readout path—**front-end real×NCO DDC** (`axis_readout` style), polyphase FIR, SSR FFT 8×64, 4-channel DDS, **host-programmable weighted matched filter** (Avalon wi/wq), and avg-hold—onto three Agilex 5 MAC styles: inferred INT16 DSP, native INT9 (`m9x9_sumof6`), and native AI `TENSOR_FXP` for the FIR **and** matched filter, with DDC/FFT/DDS on standard DSP. Under a common 300 MHz algorithm-only constraint (deep FIR/FFT/MF pipe), **A/B/C all meet 300 MHz** (setup +0.06 / +0.01 / +0.18 ns; Fmax 305.5 / ≥300 / 316.7 MHz). Packing cuts ALMs ~21% / ~18% and DSP ~47% / ~84% vs INT16 (185 → 98 / 29 DSP). Board SOFs close at 100/200/200 MHz. On MDK silicon (`VEC_LEN=64`, DDC on), throughput is **4.44 / 8.83 / 8.83 Mbeat/s**; pre-avg SNR vs A is **−0.59 / +3.39 dB** (period 32) and **−1.22 / +3.83 dB** (period 16).

**Keywords:** Agilex 5, DSP packing, INT9, tensor MAC, QICK, PFB, FFT, DDC, FPGA

---

## 1. Introduction

Quantum control platforms such as QICK rely on dense fixed-point FIR and FFT datapaths in the readout path. On Agilex 5, designers can implement the same MAC graph with (i) inferred DSP multipliers, (ii) native INT9 sum-of-six vector modes, or (iii) native tensor fixed-point blocks. The practical question is how much area, Fmax, and power these packings buy for a *realistic* QICK-shaped kernel—not a synthetic GEMM microbench—when algorithm-only, board-shell, and silicon metrics are considered together.

This draft reports:

1. Apples-to-apples **algorithm-only** post-fit resources and Fmax at a common 300 MHz constraint.
2. **Board SOF** closure on the MDK (JTAG Avalon + HVIO IOPLL + CDC) at 100/200/200 MHz after the same Fmax/MF pipe.
3. **Silicon throughput** on boardspaces MDK (`VEC_LEN=64`, busy-gated cycle counts, DDC enabled).
4. **Fidelity** of packed INT9/tensor paths vs INT16 on silicon (pre-avg MF probe; multiple tone periods).
5. **Vectorless power** estimates (algo + board) from Quartus Power Analyzer.

---

## 2. Kernel and variants

**Workload.** **DDC** (shared `qick_nco` + 8× `qick_complex_mixer`; Avalon `DDC_CTRL`/`PINC`/`POFF`; default bypass) → FIR(10)×8 → skid → SSR FFT 8×64 → 4-ch DDS → **programmable weighted matched filter** (4 channels × 10-tap complex correlator; wi/wq via `mf_weight_regs`) → avg-hold. Classic FIR-decimate after DDC is intentionally omitted to keep the 8×64 SSR rate.

```mermaid
flowchart LR
  VIN[Vector RAM] --> DDC[DDC NCO×8]
  DDC --> FIR[FIR 10×8]
  FIR --> FFT[SSR FFT 8×64]
  FFT --> DDS[4-ch DDS]
  DDS --> MF[Weighted MF]
  MF --> AVG[Avg-hold]
  AVG --> VOUT[Result RAM]
```

| Variant | FIR + matched filter | DDC / FFT / DDS |
|---------|----------------------|-----------------|
| **A** | Inferred INT16 DSP | Standard DSP |
| **B** | Native INT9 `m9x9_sumof6` | Standard DSP |
| **C** | Native `TENSOR_FXP` | Standard DSP |

**Q-format match (fidelity).** Host CSR keeps INT16 wi/wq for all variants. B converts with registered mul-shift ≈`round(w·255/1400)`; C ≈`round(w·127/1400)` into INT8 banks (plus sample ASR/sat). FIR lanes use matched full-scale packs with output ASR on B/C so dynamic range tracks A. Golden SNR uses silicon capture of varA as the INT16 reference (same host stimulus / MF taps / DDC), not a separate SW bit-accurate model.

**Fmax pipe.** (i) VarA FIR is 4-stage (delay → operand capture → products → sum); (ii) SSR FFT `ST_IDX` → `ST_ROW` (banked 8×8:1) → `ST_SAMP` → `ST_FIRE`; (iii) B/C MF weight scale is loc → mul → round → sat.

A separate classic `signal_gen` TX DUT (`qick_tx_dut`) is kept out of dense A/B/C; no DAC PHY in this cut.

---

## 3. Methodology

- **Tool / part:** Quartus Prime Pro 26.3.0, `A5ED065BB32AE4S`.
- **Algorithm-only:** Virtual-pin DUT, no JTAG/IOPLL/CDC/harness; identical 300 MHz SDC for A/B/C.
- **Board:** MDK PRQ shell — Reset Release, HVIO IOPLL, JTAG-to-Avalon @ 100 MHz, Avalon CDC to fabric, host/expected vector RAMs. Clocks: A **100 MHz**; B/C **200 MHz**. §4.2 board fits are the **2026-12-24 re-fit** of the same Fmax/MF-piped RTL as §4.1.
- **HW:** `boardspaces-cli` jumphost → Module `phy_0`; `hw_paper_bench.tcl` (`QICK_VECLEN=64`, DDC on by default). Claim with LF-normalized pubkey (`-A`); held ProxyCommand; Module-only masters.
- **SNR:** `QICK_SNR=1`, amp=2000, `avg_bypass=1`, dump `@0x50000`; `QICK_STIM_PERIOD` selects tone period (32 = baseline, 16 = second stimulus). Offline: `scripts/snr_from_dumps.py`.
- **Power:** `quartus_pow` vectorless on final snapshots; confidence **Low** (no toggle vectors)—relative A/B/C trends only.

---

## 4. Results

### 4.1 Algorithm-only post-fit @ 300 MHz

| Variant | ALMs | Registers | DSP | Fmax (MHz) | Rest. Fmax | Meet 300 MHz? |
|---------|-----:|----------:|----:|------------:|-----------:|:-------------:|
| **A** | 15,880 | 18,057 | **185** | **305.5** | 305.5 | **Yes** (+0.06 ns) |
| **B** | **12,527** | 13,337 | **98** | 250.6 | 250.6 | **Yes** (+0.01 ns) |
| **C** | 13,089 | **10,844** | **29** | **316.7** | 316.7 | **Yes** (+0.18 ns) |

**Δ vs A:** B −21% ALM / −47% DSP; C −18% ALM / −84% DSP.

**Takeaway.** Deep pipe + banked FFT writeback + NCO index pipe + Aggressive Performance closes **A/B/C @ 300 MHz**.

### 4.2 Board-integrated SOFs (post Fmax/MF pipe re-fit)

| Variant | ALMs | Registers | DSP | RAM | Fabric Fmax* | Timing vs target |
|---------|-----:|----------:|----:|----:|-------------:|------------------|
| **A** | 16,906 | 15,773 | **184** | 66 | 160.6 MHz | **Pass** @ 100 MHz (+3.772 ns) |
| **B** | 13,647 | 13,487 | **98** | 60 | 206.2 MHz | **Pass** @ 200 MHz (+0.150 ns) |
| **C** | 13,343 | **10,526** | **29** | 60 | 213.6 MHz | **Pass** @ 200 MHz (+0.319 ns) |

\*Restricted Fmax, Slow corner, `*|clk_fab`. Source: `results/resource_timing_board.csv`. Board DSP now matches algo (184/98/29). Prior ≈−0.09 ns board-B episode is cleared (+0.150 ns).

### 4.3 Silicon throughput (boardspaces MDK, DDC enabled)

`VEC_LEN=64`, Module `phy_0`, busy-gated `CYCLE`; throughput = `VEC_LEN × f_clk / CYCLE`. DDC `pinc=0x04000000`, enable=1. Logs: `results/hw_bench_{A,B,C}_v64.log` (post-pipe SOFs).

| Variant | ALMs | Registers | DSP | f_clk | LATENCY | CYCLE | Throughput |
|---------|-----:|----------:|----:|------:|--------:|------:|-----------:|
| **A** | 16,906 | 15,773 | **184** | 100 MHz | 364 | **1441** | **4.44 Mbeat/s** |
| **B** | 13,647 | 13,487 | **98** | 200 MHz | 368 | **1449** | **8.83 Mbeat/s** |
| **C** | 13,343 | **10,526** | **29** | 200 MHz | 368 | **1449** | **8.83 Mbeat/s** |

All three: PLL locked, `done=1`, `err=0`. FFT `ST_IDX/ST_SAMP` raises CYCLE vs the pre-pipe cut (1305/1065/1065 → **4.90 / 12.02 / 12.02 Mbeat/s**).

### 4.4 Golden SNR vs INT16 A (silicon, pre-avg MF probe)

Post-pipe SOFs; `avg_bypass=1`; maxlag=32. Source: `results/golden_snr.md`.

| Period | DUT | nsamp | lag | \|scale\| | MSE | SNR (dB) |
|-------:|-----|------:|----:|----------:|----:|---------:|
| 32 | **B** | 120 | −8 | 2.113 | 2.94e4 | **−0.59** |
| 32 | **C** | 104 | 24 | 0.688 | 1.40e4 | **+3.39** |
| 16 | **B** | 124 | −4 | 1.886 | 3.12e4 | **−1.22** |
| 16 | **C** | 96 | 32 | 0.425 | 1.29e4 | **+3.83** |

INT9 stays within ~1 dB of A on both tones; tensor leads. Pre-pipe period-32 reference was −0.78 / +4.05 dB.

### 4.5 Vectorless power (Quartus Power Analyzer)

Confidence: **Low** (insufficient toggle data). Use for relative comparison only.

| Build | Variant | Dynamic (W) | Total on-chip (W) |
|-------|---------|------------:|------------------:|
| Algo @300 SDC | A | 1.589 | 2.338 |
| Algo @300 SDC | B | **1.271** | **2.018** |
| Algo @300 SDC | C | 1.308 | 2.054 |
| Board SOF | A @100 | **1.047** | **1.795** |
| Board SOF | B @200 | 1.164 | 1.910 |
| Board SOF | C @200 | 1.118 | 1.862 |

Sources: `results/power_algo.csv`, `results/power_board.csv`. `POWER_DEFAULT_TOGGLE_RATE=12.5%` set in QSF; confidence remains **Low** without SAIF/VCD. Relative algo dynamic: B/C ≈−20% / −18% vs A.

### 4.6 Classic TX (algo-only, out of dense path)

| ALMs | Registers | DSP | Fmax | @300 MHz |
|-----:|----------:|----:|-----:|:--------:|
| 1,027 | 1,672 | **2** | 230.5 MHz | No (−1.01 ns) |

Envelope × NCO → `Re{·}` → gain → outsel. Python golden smoke **PASS**. No DAC PHY / board SOF.

---

## 5. Discussion

- **Density:** Tensor wins DSP (29); INT9 wins ALMs.
- **Timing:** **A/B/C meet 300 MHz** algo (Fmax 305.5 / ≥300 / 316.7). Board clocks Pass (B +0.15 ns).
- **Throughput vs fidelity:** FFT pipe lowers silicon throughput vs pre-pipe cut; SNR stays near prior band across two tone periods.
- **Power:** Relative algo dynamic favors B/C; confidence Low until SAIF/VCD.
- **Limitations:** (i) power not SAIF-grade; (ii) no DAC PHY / RF; (iii) SNR is two cosine periods.

---

## 6. Conclusion

For a QICK-style DDC + FIR + SSR FFT + DDS + Avalon-programmable weighted MF path on Agilex 5, native INT9 and tensor mappings cut ALMs ~18–21% and DSP ~47% / ~84% versus inferred INT16. After deep re-pipelining (banked FFT, pairwise FIR fold, NCO index pipe), **A/B/C all close the 300 MHz algorithm target**. Board SOFs close at 100/200/200 MHz. On silicon, throughput is **4.44 / 8.83 / 8.83 Mbeat/s** with multi-period pre-avg SNR **≈−0.6…−1.2 dB (INT9)** / **≈+3.4…+3.8 dB (tensor)** vs A. Follow-on: SAIF-grade power.

---

## Acknowledgments

Board access via Altera boardspaces (`agilex5-065b-mdk`). QICK algorithm context from the open QICK firmware documentation.

---

## References (seed)

1. QICK project documentation / firmware (PFB readout, SSR FFT, `axis_readout` DDC, `axis_weighted_buffer`).  
2. Altera Agilex 5 Embedded Memory and DSP / Native Fixed Point / Native AI user guides (Quartus 26.3).  
3. Internal: `results/resource_timing.csv`, `results/resource_timing_board.csv`, `results/power_*.csv`, `results/paper_summary.md`.

---

## Appendix — artifact paths

| Artifact | Path |
|----------|------|
| Paper summary | `results/paper_summary.md` |
| Comparison table | `results/comparison_table.md` |
| Algo resource CSV | `results/resource_timing.csv` |
| Board resource CSV | `results/resource_timing_board.csv` |
| Power CSV | `results/power_algo.csv`, `results/power_board.csv` |
| HW bench logs | `results/hw_bench_{A,B,C}_v64.log` |
| Golden SNR | `results/golden_snr.md`, `snr_mf_*.bin` |
| Board README | `boards/agilex5_e065b_mdk/README.md` |
| Bench script | `boards/agilex5_e065b_mdk/scripts/hw_paper_bench.tcl` |
| Algorithm map | `docs/ALGORITHM_MAP.md` |
