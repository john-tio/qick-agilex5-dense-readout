# Paper-ready summary — QICK PFB/FFT on Agilex 5 E-Series (A5ED065)

**Workload:** DDC → FIR(10)×8 → SSR FFT 8×64 → 4-ch DDS → programmable weighted MF → avg-hold.  
**Mapping:** DDC/FFT/DDS = std DSP; FIR+MF = A INT16 / B INT9 / C TENSOR.  
**Device / tool:** `A5ED065BB32AE4S` · Quartus **26.3.0** · MDK `MK-A5E065BB32AEA`.  
**Draft:** `docs/paper/qick_agilex5_dsp_int9_tensor.md`

---

## 1. Algorithm-only @ 300 MHz (deep pipe)

| Variant | ALMs | Registers | DSP | Fmax | Rest. | @300 MHz |
|---------|-----:|----------:|----:|-----:|------:|:--------:|
| **A** | 15,880 | 18,057 | **185** | **305.5** | 305.5 | **Yes** (+0.06 ns) |
| **B** | **12,527** | 13,337 | **98** | 250.6 | 250.6 | **Yes (+0.01 ns)** |
| **C** | 13,089 | **10,844** | **29** | **316.7** | 316.7 | **Yes** (+0.18 ns) |

**vs A:** B −21% ALM / −47% DSP; C −18% ALM / −84% DSP.  
Pipe: FIR pairwise→fold; FFT ST_IDX→TW→ROW→SAMP→WRA/WRB (banked); NCO idx pipe; Aggressive Performance.

---

## 2. Board SOFs — A 100 / B·C 200 MHz

| Variant | ALMs | Registers | DSP | RAM | Fabric Fmax | Timing |
|---------|-----:|----------:|----:|----:|------------:|--------|
| **A** | 16,906 | 15,773 | **184** | 66 | 160.6 MHz | **Pass** @100 (+3.772 ns) |
| **B** | 13,647 | 13,487 | **98** | 60 | 206.2 MHz | **Pass** @200 (+0.150 ns) |
| **C** | 13,343 | **10,526** | **29** | 60 | 213.6 MHz | **Pass** @200 (+0.319 ns) |

---

## 3. Silicon throughput (DDC on, VEC_LEN=64)

| Variant | f_clk | LATENCY | CYCLE | Throughput |
|---------|------:|--------:|------:|-----------:|
| **A** | 100 MHz | 364 | **1441** | **4.44 Mbeat/s** |
| **B** | 200 MHz | 368 | **1449** | **8.83 Mbeat/s** |
| **C** | 200 MHz | 368 | **1449** | **8.83 Mbeat/s** |

---

## 4. Golden SNR (multi-period)

| Period | B (INT9) | C (TENSOR) |
|-------:|---------:|-----------:|
| 32 | **−0.59 dB** | **+3.39 dB** |
| 16 | **−1.22 dB** | **+3.83 dB** |

---

## 5. Power (quartus_pow; confidence Low)

| Build | A dyn/tot | B dyn/tot | C dyn/tot |
|-------|----------:|----------:|----------:|
| Algo | 1.589 / 2.338 W | **1.271 / 2.018 W** | 1.308 / 2.054 W |
| Board | **1.047 / 1.795 W** | 1.164 / 1.910 W | 1.118 / 1.862 W |

QSF `POWER_DEFAULT_TOGGLE_RATE=12.5%` set; still Low without SAIF/VCD.

---

## 6. Classic TX (algo-only)

1,027 ALM / 2 DSP / Fmax 230.5 MHz. Golden smoke **PASS**. No DAC PHY.

---

## 7. Gap status

| Item | Status |
|------|--------|
| Board re-fit / B −0.09 ns | **Done** |
| Silicon throughput + multi-period SNR | **Done** |
| Algo 300 MHz | **A/B/C all closed** (A +0.06 / B +0.01 / C +0.18 ns) |
| Power (relative) | **Done** (Low conf.; SAIF = remaining for Medium+) |
| DAC PHY / RF | **Out of scope** |

---

## 8. Suggested abstract wording

> We map a QICK-style dense readout onto Agilex 5 DSP / INT9 / tensor. Algorithm-only @ 300 MHz (deep pipe): INT9/tensor cut DSP ~47%/~84% vs INT16; **A/B/C all meet 300 MHz** (Fmax 305.5 / ≥300 / 316.7). Board SOFs close at 100/200/200 MHz. Silicon: **4.44 / 8.83 / 8.83 Mbeat/s**; SNR **−0.59 / +3.39 dB** (p32) and **−1.22 / +3.83 dB** (p16) vs A.
