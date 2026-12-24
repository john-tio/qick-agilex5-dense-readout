# Classic QICK blocks (Agilex 5)

## RX bring-up
- `qick_classic_dut` — NCO → real×complex mix → FIR/decim → avg
- Mixer: `qick_complex_mixer` (ADC real × DDS)

## TX / signal_gen
- `qick_tx_dut` — envelope mem × NCO → `Re{env·DDS}` → gain → outsel
- `qick_cmult_re` — complex×complex, real part only (TX product)
- `qick_env_mem` — INT16 I/Q envelope table
- `qick_tx_csr` — Avalon words `0x30..0x37`
- Top: `boards/.../rtl/bench_top_classic_tx.sv`
- Quartus algo: `boards/.../quartus/classic_tx/`
- Golden: `scripts/signal_gen_golden.py`

Out of scope: DAC PHY, tProc pulse FIFO, multi-lane `N_DDS`.
