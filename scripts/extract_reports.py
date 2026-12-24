#!/usr/bin/env python3
"""Extract resource/timing summaries from Quartus reports into results/."""
from __future__ import annotations

import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "results"
VARIANTS = {
    "varA_dsp": (
        ROOT / "boards/agilex5_e065b_mdk/quartus/varA_dsp/output_files",
        "qick_varA",
    ),
    "varC_tensor": (
        ROOT / "boards/agilex5_e065b_mdk/quartus/varC_tensor/output_files",
        "qick_varC",
    ),
}


def read_text(path: Path) -> str:
    if not path.exists():
        return ""
    return path.read_text(encoding="utf-8", errors="ignore")


def find_first(patterns: list[str], text: str) -> str:
    for pat in patterns:
        m = re.search(pat, text, re.IGNORECASE | re.MULTILINE)
        if m:
            return m.group(1).replace(",", "")
    return ""


def extract_variant(name: str, outdir: Path, prefix: str) -> dict:
    fit = read_text(outdir / f"{prefix}.fit.summary")
    sta = read_text(outdir / f"{prefix}.sta.rpt")
    if not sta:
        sta = read_text(outdir / f"{prefix}.sta.summary")
    fit_rpt = read_text(outdir / f"{prefix}.fit.rpt")

    fmax = find_first(
        [
            r";\s*([\d.]+)\s*MHz\s*;\s*[\d.]+\s*MHz\s*;\s*clk_100",
            r"Fmax.*?([\d.]+)\s*MHz",
        ],
        sta,
    )
    slack = find_first([r";\s*clk_100\s*;\s*(-?[\d.]+)\s*;"], sta)

    return {
        "variant": name,
        "alms": find_first([r"Logic utilization \(in ALMs\) : ([\d,]+)"], fit),
        "registers": find_first([r"Total dedicated logic registers : ([\d,]+)"], fit),
        "dsp_blocks": find_first([r"Total DSP Blocks : ([\d,]+)"], fit),
        "m20k_ram_blocks": find_first([r"Total RAM Blocks : ([\d,]+)"], fit),
        "block_memory_bits": find_first([r"Total block memory bits : ([\d,]+)"], fit),
        "fmax_mhz": fmax,
        "setup_slack_ns": slack,
        # Count only fitter operation-mode strings, not RTL module names like tensor_fxp_*.
        "tensor_mode_hits": str(
            len(re.findall(r"\bTENSOR_FXP\b|Tensor Fixed-Point|tensor fixed-point", fit_rpt, re.I))
        ),
        "source_fit": str(outdir / f"{prefix}.fit.summary"),
        "source_sta": str(outdir / f"{prefix}.sta.rpt"),
    }


def main() -> None:
    RESULTS.mkdir(parents=True, exist_ok=True)
    rows = [extract_variant(n, d, p) for n, (d, p) in VARIANTS.items()]

    out_csv = RESULTS / "resource_timing_auto.csv"
    with out_csv.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)

    print(f"Wrote {out_csv}")
    for r in rows:
        print(r)


if __name__ == "__main__":
    main()
