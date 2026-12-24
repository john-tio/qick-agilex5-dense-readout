# signal_gen golden smoke (Python ↔ RTL model)

nsamp=64 pinc=0x04000000 gain=32767 env=I=0x7FFF,Q=0

| Check | Result | Detail |
|-------|--------|--------|
| outsel=1 DDS non-zero | PASS | max=32767 min=-32767 |
| outsel=2 table | PASS | all 32767 |
| outsel=3 zero | PASS | |
| outsel=0 ≈ DDS | PASS | max|err|=2 MSE=1.938 |

RTL modules: `qick_nco`, `qick_env_mem`, `qick_cmult_re`, `qick_tx_dut`, `qick_tx_csr`.
No DAC PHY. Single-lane subset of QICK `axis_signal_gen_v6`.
