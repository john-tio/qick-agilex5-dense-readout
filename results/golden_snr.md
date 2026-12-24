# Golden SNR (INT16 varA reference) — post Fmax/MF pipe SOFs

Probe: `PROBE_CTRL.avg_bypass=1` (full-scale MF INT16)  
Stimulus: tone amp=2000, DDC on, host INT16 MF taps  
`QICK_STIM_PERIOD` = beats/cycle (32 baseline, 16 second tone)  
Metric: lag-align + LS scale-norm (maxlag=32)  
Dumps: `snr_mf_{A,B,C}_p{32,16}.bin` · logs: `hw_snr_mf_*_p*.log`

## Period = 32 (baseline)

| DUT | nsamp | lag | \|scale\| | MSE | SNR (dB) |
|-----|------:|----:|----------:|----:|---------:|
| **B** (INT9) | 120 | −8 | 2.113 | 2.94e4 | **−0.59** |
| **C** (TENSOR) | 104 | 24 | 0.688 | 1.40e4 | **+3.39** |

## Period = 16 (second stimulus)

| DUT | nsamp | lag | \|scale\| | MSE | SNR (dB) |
|-----|------:|----:|----------:|----:|---------:|
| **B** (INT9) | 124 | −4 | 1.886 | 3.12e4 | **−1.22** |
| **C** (TENSOR) | 96 | 32 | 0.425 | 1.29e4 | **+3.83** |

**Takeaway:** On the re-fit SOFs, INT9 stays within ~1 dB of A across both tones; tensor remains ahead (~+3–4 dB). Prior pre-pipe period-32 reference was B −0.78 / C +4.05 dB.

FIR: matched packs + out ASR (B/C`>>>5`). MF: B `×255/1400`; C `×127/1400` + sat(ASR6), out`>>>4`.
