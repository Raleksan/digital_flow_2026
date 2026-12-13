#!/usr/bin/env python3
"""Lab 5 comparison table from Voltus rail results.

Usage: python3 flow_scripts/ir_summary.py [run_dir]   (default: ./run)

Reads, per variant A/B and per analysis static/dynamic:
  power report  run/voltus.<kind>_<v>/out/<kind>_power/<kind>.rpt
  per-cell file run/voltus.<kind>_<v>/reports/<kind>_rail/CORE_*/Reports/VDD_VSS.{avg,worst}.iv
Each .iv row: "- inst VDD-VSS VDD VSS ..."; dynamic uses the ELAPSE_* triplet
(worst over the whole simulated interval).
"""
import glob
import os
import re
import sys

NOMINAL = 1.1
BUDGET = 0.022  # 2% of 1.1 V, VDD drop + VSS rise together


def power(rpt):
    txt = open(rpt).read()
    unit = re.search(r"Power Units = (\S+)", txt).group(1).replace("1mW", "мВт")
    parts = {k: float(re.search(rf"^Total {k} Power:\s+(\S+)", txt, re.M).group(1))
             for k in ("Internal", "Switching", "Leakage")}
    total = float(re.search(r"^Total Power:\s+(\S+)", txt, re.M).group(1))
    return unit, parts, total


def cells(iv):
    rows = []
    started = False
    col = 2  # static .avg.iv: INST_NAME IV PWR_IV GND_IV ...
    for line in open(iv):
        if line.startswith("INST_NAME") and "ELAPSE_EIV" in line:
            # dynamic .worst.iv: WIN_* is the worst inside the cell's own switching
            # window (NA if it has none), ELAPSE_* the worst over the whole run
            col = 1 + line.split().index("ELAPSE_EIV")
        if line.startswith("BEGIN"):
            started = True
            continue
        if not started or not line.startswith("- "):
            continue
        f = line.split()
        div, vdd, vss = float(f[col]), float(f[col + 1]), float(f[col + 2])
        # self-check: the first column must be VDD - VSS of the same cell
        assert abs(div - (vdd - vss)) < 2e-5, line
        rows.append((f[1], div, vdd, vss))
    assert rows, f"no cell rows in {iv}"
    return rows


def summary(run, kind, v):
    base = os.path.join(run, f"voltus.{kind}_{v}")
    unit, parts, total = power(os.path.join(base, "out", f"{kind}_power", f"{kind}.rpt"))
    state = sorted(glob.glob(os.path.join(base, "reports", f"{kind}_rail", "CORE_*")))[-1]
    name = "VDD_VSS.avg.iv" if kind == "static" else "VDD_VSS.worst.iv"
    rows = cells(os.path.join(state, "Reports", name))
    worst = min(rows, key=lambda r: r[1])
    return {
        "unit": unit, "parts": parts, "total": total, "state": os.path.basename(state),
        "vdd_drop": NOMINAL - min(r[2] for r in rows),
        "vss_rise": max(r[3] for r in rows),
        "worst": worst, "n": len(rows), "rows": rows,
    }


def main():
    run = sys.argv[1] if len(sys.argv) > 1 else "run"
    cols = [("A", "static"), ("A", "dynamic"), ("B", "static"), ("B", "dynamic")]
    res = {c: summary(run, c[1], c[0]) for c in cols}
    head = "| Показатель | " + " | ".join(f"{v} {k}" for v, k in cols) + " |"
    print(head)
    print("|---|" + "---|" * len(cols))

    def row(title, fn):
        print(f"| {title} | " + " | ".join(fn(res[c]) for c in cols) + " |")

    row("Общая средняя мощность", lambda r: f"{r['total']:.4f} {r['unit']}")
    for k in ("Internal", "Switching", "Leakage"):
        row(f"— {k}", lambda r, k=k: f"{r['parts'][k]:.4f} {r['unit']}")
    # dynamic: VDD/VSS taken at the moment of each cell's worst VDD-VSS (ELAPSE pair),
    # not an independent worst-over-time per net
    row("Макс. потеря VDD на выводах ячеек, мВ", lambda r: f"{r['vdd_drop'] * 1e3:.2f}")
    row("Макс. подъём VSS на выводах ячеек, мВ", lambda r: f"{r['vss_rise'] * 1e3:.2f}")
    row("Ячеек с подъёмом VSS > 11 мВ (по .iv)",
        lambda r: str(sum(1 for c in r['rows'] if c[3] > 0.011)))
    row("Ячеек в выборке .iv", lambda r: str(r['n']))
    row("Худшая ячейка (min VDD−VSS)", lambda r: f"`{r['worst'][0]}`")
    row("VDD−VSS у этой ячейки, В", lambda r: f"{r['worst'][1]:.5f}")
    row("Потеря у этой ячейки (VDD↓ + VSS↑), мВ",
        lambda r: f"{(NOMINAL - r['worst'][1]) * 1e3:.2f}")
    row("Соответствие бюджету 22 мВ у этой ячейки",
        lambda r: "да" if NOMINAL - r['worst'][1] <= BUDGET else "**нет**")
    row("Rail state", lambda r: f"`{r['state']}`")


if __name__ == "__main__":
    main()
