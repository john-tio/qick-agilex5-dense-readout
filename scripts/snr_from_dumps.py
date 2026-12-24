#!/usr/bin/env python3
"""Compute MSE / SNR of variant dumps vs INT16 golden (varA).

Dump format (from hw_paper_bench.tcl QICK_SNR=1):
  N beats × 8 × uint32 little-endian = 256-bit stream beat.
  Channels 0..3 carry complex IQ as int16 I + int16 Q in each uint32;
  channels 4..7 are unused (avg_hold NUM_CH=4).

By default reports lag-aligned, least-squares scale-normalized SNR so gain
differences from INT9/tensor FIR packing do not dominate the metric.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np


def load_dump(path: Path) -> np.ndarray:
    raw = path.read_bytes()
    if len(raw) % 32 != 0:
        raise SystemExit(f"{path}: length {len(raw)} not multiple of 32")
    nbeat = len(raw) // 32
    words = np.frombuffer(raw, dtype="<u4").reshape(nbeat, 8)
    i = (words & 0xFFFF).astype(np.int16).astype(np.float64)
    q = ((words >> 16) & 0xFFFF).astype(np.int16).astype(np.float64)
    return i + 1j * q


def snr_metrics(
    ref: np.ndarray,
    dut: np.ndarray,
    *,
    align: bool,
    scale: bool,
    maxlag: int,
) -> dict:
    r = ref[:, :4].ravel()
    d = dut[:, :4].ravel()
    n = min(r.size, d.size)
    best = None
    lags = range(-maxlag, maxlag + 1) if align else (0,)
    for lag in lags:
        if lag >= 0:
            rr, dd = r[lag:n], d[: n - lag]
        else:
            rr, dd = r[: n + lag], d[-lag:n]
        if rr.size < 8:
            continue
        if scale:
            den = np.vdot(rr, rr)
            s = (np.vdot(rr, dd) / den) if den != 0 else 1.0 + 0j
        else:
            s = 1.0 + 0j
        err = dd - s * rr
        p_sig = float(np.mean(np.abs(rr) ** 2))
        p_err = float(np.mean(np.abs(err) ** 2))
        if p_err <= 0.0:
            snr = float("inf")
        elif p_sig <= 0.0:
            snr = float("-inf")
        else:
            snr = 10.0 * math.log10(p_sig / p_err)
        max_abs = float(np.max(np.abs(err))) if rr.size else 0.0
        cand = {
            "mse": p_err,
            "snr_db": snr,
            "max_abs_err": max_abs,
            "lag": lag,
            "scale": complex(s),
            "nsamp": int(rr.size),
            "p_sig": p_sig,
        }
        if best is None or snr > best["snr_db"]:
            best = cand
    return best or {
        "mse": float("nan"),
        "snr_db": float("nan"),
        "max_abs_err": 0.0,
        "lag": 0,
        "scale": 1 + 0j,
        "nsamp": 0,
        "p_sig": 0.0,
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--golden", required=True, type=Path, help="varA dump")
    ap.add_argument("--dut", action="append", required=True, type=Path)
    ap.add_argument("--out", type=Path, default=None)
    ap.add_argument("--no-align", action="store_true")
    ap.add_argument("--no-scale", action="store_true")
    ap.add_argument("--maxlag", type=int, default=16)
    args = ap.parse_args()

    golden = load_dump(args.golden)
    align = not args.no_align
    scale = not args.no_scale
    lines = [
        "# Golden SNR (INT16 varA reference)",
        "",
        f"Golden: `{args.golden}` · beats={golden.shape[0]} · ch=0..3 IQ",
        f"Metric: lag-align={'yes' if align else 'no'}, "
        f"LS scale-norm={'yes' if scale else 'no'} (maxlag={args.maxlag})",
        "",
        "| DUT | nsamp | lag | |scale| | MSE | SNR (dB) | max |err| |",
        "|-----|------:|----:|--------:|----:|---------:|----------:|",
    ]
    print(f"golden {args.golden} beats={golden.shape[0]} align={align} scale={scale}")
    for p in args.dut:
        dut = load_dump(p)
        m = snr_metrics(golden, dut, align=align, scale=scale, maxlag=args.maxlag)
        snr = m["snr_db"]
        snr_s = "inf" if math.isinf(snr) and snr > 0 else f"{snr:.2f}"
        sc = abs(m["scale"])
        row = (
            f"| `{p.name}` | {m['nsamp']} | {m['lag']} | {sc:.3f} | "
            f"{m['mse']:.4e} | {snr_s} | {m['max_abs_err']:.1f} |"
        )
        lines.append(row)
        print(
            f"{p.name}: nsamp={m['nsamp']} lag={m['lag']} |s|={sc:.3f} "
            f"MSE={m['mse']:.6e} SNR_dB={snr_s} max_abs_err={m['max_abs_err']:.1f}"
        )

    lines.append("")
    lines.append(
        "Note: VarB/C FIR coeffs are full-scale matched quantizations of VarA "
        "with FIR-out ASR (B/C>>>5). MF: B matched INT16→INT9 (×255/1400); "
        "C matched INT16→INT8 (×127/1400), sat(ASR6), out>>>4. Scale-norm SNR "
        "isolates packing/sample-quant residual after gain match."
    )
    lines.append("")
    text = "\n".join(lines)
    if args.out:
        args.out.write_text(text, encoding="utf-8")
        print(f"wrote {args.out}")


if __name__ == "__main__":
    main()
