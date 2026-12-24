#!/usr/bin/env python3
"""Bit-accurate golden for qick_tx_dut (NCO LUT + cmult_re + gain + outsel).

Smoke checks:
  outsel=1 (DDS cos) vs LUT
  outsel=0 (product) with constant env I=0x7FFF,Q=0 ≈ cos (gain=0x7FFF)
  outsel=2 / 3 table / zero
Writes results/signal_gen_smoke.md and optional expected vectors.
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np

SINE = np.array(
    [
        0, 3212, 6393, 9512, 12540, 15447, 18205, 20788,
        23170, 25330, 27246, 28899, 30274, 31357, 32138, 32610,
        32767, 32610, 32138, 31357, 30274, 28899, 27246, 25330,
        23170, 20788, 18205, 15447, 12540, 9512, 6393, 3212,
        0, -3212, -6393, -9512, -12540, -15447, -18205, -20788,
        -23170, -25330, -27246, -28899, -30274, -31357, -32138, -32610,
        -32767, -32610, -32138, -31357, -30274, -28899, -27246, -25330,
        -23170, -20788, -18205, -15447, -12540, -9512, -6393, -3212,
    ],
    dtype=np.int32,
)


def nco_step(phase: int, pinc: int, poff: int) -> tuple[int, int, int]:
    """Return (new_phase, cos, sin) matching qick_nco.sv enable cycle.

    LUT index uses the pre-increment phase (NBA update order).
    """
    idx_s = ((phase + poff) & 0xFFFFFFFF) >> 26
    idx_c = (idx_s + 16) & 63
    new_phase = (phase + pinc) & 0xFFFFFFFF
    return new_phase, int(SINE[idx_c]), int(SINE[idx_s])


def _as_i32(x: int) -> int:
    x &= 0xFFFFFFFF
    return x - 0x100000000 if x >= 0x80000000 else x


def _as_i16(x: int) -> int:
    x &= 0xFFFF
    return x - 0x10000 if x >= 0x8000 else x


def cmult_re_sv(ai: int, aq: int, cos: int, sin: int) -> int:
    # Matches qick_cmult_re: signed 16×16 → 32, subtract, take [30:15]
    p_ac = _as_i32(_as_i16(ai) * _as_i16(cos))
    p_qs = _as_i32(_as_i16(aq) * _as_i16(sin))
    diff32 = _as_i32(p_ac - p_qs)
    return _as_i16(diff32 >> 15)


def gain_scale(prod: int, gain: int) -> int:
    gprod = _as_i16(prod) * _as_i16(gain)
    return _as_i16(gprod >> 15)


def gen_samples(
    n: int,
    *,
    pinc: int,
    poff: int,
    gain: int,
    outsel: int,
    env_i: np.ndarray,
    env_q: np.ndarray,
) -> np.ndarray:
    phase = 0
    out = np.zeros(n, dtype=np.int16)
    for k in range(n):
        phase, cos, sin = nco_step(phase, pinc, poff)
        ai = int(env_i[k % len(env_i)])
        aq = int(env_q[k % len(env_q)])
        prod = cmult_re_sv(ai, aq, cos, sin)
        g = gain_scale(prod, gain)
        if outsel == 0:
            out[k] = g
        elif outsel == 1:
            out[k] = cos
        elif outsel == 2:
            out[k] = ai
        else:
            out[k] = 0
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=Path("results/signal_gen_smoke.md"))
    ap.add_argument("--nsamp", type=int, default=64)
    args = ap.parse_args()

    pinc = 0x04000000
    poff = 0
    gain = 32767
    env_i = np.full(args.nsamp, 32767, dtype=np.int16)
    env_q = np.zeros(args.nsamp, dtype=np.int16)

    dds = gen_samples(args.nsamp, pinc=pinc, poff=poff, gain=gain, outsel=1,
                      env_i=env_i, env_q=env_q)
    prod = gen_samples(args.nsamp, pinc=pinc, poff=poff, gain=gain, outsel=0,
                       env_i=env_i, env_q=env_q)
    tab = gen_samples(args.nsamp, pinc=pinc, poff=poff, gain=gain, outsel=2,
                      env_i=env_i, env_q=env_q)
    zero = gen_samples(args.nsamp, pinc=pinc, poff=poff, gain=gain, outsel=3,
                       env_i=env_i, env_q=env_q)

    # Constant full-scale env × DDS with gain≈1 should track DDS (small rounding)
    err = prod.astype(np.int32) - dds.astype(np.int32)
    max_err = int(np.max(np.abs(err)))
    mse = float(np.mean(err.astype(np.float64) ** 2))
    ok_dds = np.any(dds != 0)
    ok_tab = np.all(tab == 32767)
    ok_zero = np.all(zero == 0)
    ok_prod = max_err <= 2  # allow 1–2 LSB rounding vs pure cos

    lines = [
        "# signal_gen golden smoke (Python ↔ RTL model)",
        "",
        f"nsamp={args.nsamp} pinc=0x{pinc:08X} gain={gain} env=I=0x7FFF,Q=0",
        "",
        "| Check | Result | Detail |",
        "|-------|--------|--------|",
        f"| outsel=1 DDS non-zero | {'PASS' if ok_dds else 'FAIL'} | max={int(dds.max())} min={int(dds.min())} |",
        f"| outsel=2 table | {'PASS' if ok_tab else 'FAIL'} | all 32767 |",
        f"| outsel=3 zero | {'PASS' if ok_zero else 'FAIL'} | |",
        f"| outsel=0 ≈ DDS | {'PASS' if ok_prod else 'FAIL'} | max|err|={max_err} MSE={mse:.3f} |",
        "",
        "RTL modules: `qick_nco`, `qick_env_mem`, `qick_cmult_re`, `qick_tx_dut`, `qick_tx_csr`.",
        "No DAC PHY. Single-lane subset of QICK `axis_signal_gen_v6`.",
        "",
    ]
    text = "\n".join(lines)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(text, encoding="utf-8")
    print(text)
    if not (ok_dds and ok_tab and ok_zero and ok_prod):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
