#!/usr/bin/env python3
"""Lab 6: compare blockB_tb VCDs of several runs.

Usage: python3 flow_scripts/vcd_compare.py REF.vcd OTHER.vcd [...]

For each OTHER run against REF:
  stimuli  - the input vector {rst_n, clear, valid_in, data_in} seen at every
             rising clk edge (the moment the DUT samples it) must be identical,
             edge by edge; edges are counted, so runs with a different clk
             waveform are compared by edge number, not by time;
  outputs  - count, sum, min, max sampled at every falling clk edge (the
             moment the testbench checks them) must match REF.
Prints the first mismatch per signal and the number of mismatching samples.
"""
import sys

INPUTS = ["rst_n", "clear", "valid_in", "data_in"]
OUTPUTS = ["count", "sum", "min", "max"]


def read_vcd(path):
    """Return {name: [(time, value), ...]} for blockB_tb top-level signals."""
    ids, chg, depth, t = {}, {}, 0, 0
    with open(path) as f:
        for line in f:
            tok = line.split()
            if not tok:
                continue
            if tok[0] == "$scope":
                depth += 1
            elif tok[0] == "$upscope":
                depth -= 1
            elif tok[0] == "$var" and depth == 1:
                ids.setdefault(tok[3], tok[4])
            elif tok[0] == "$enddefinitions":
                break
        for line in f:
            c = line[0]
            if c == "#":
                t = int(line[1:])
            elif c == "b":
                v, i = line[1:].split()
                if i in ids:
                    chg.setdefault(ids[i], []).append((t, v))
            elif c in "01xzXZ" and len(line.strip()) > 1:
                i = line[1:].strip()
                if i in ids:
                    chg.setdefault(ids[i], []).append((t, c))
    return chg


def norm(v):
    v = v.lower().lstrip("0") or "0"
    return v


def sample(changes, times):
    """Value of a signal at each time (after all changes at that time)."""
    out, j, cur = [], 0, "x"
    for t in times:
        while j < len(changes) and changes[j][0] <= t:
            cur = changes[j][1]
            j += 1
        out.append(norm(cur))
    return out


def negedges(clk):
    return [t for (t, v), (_, p) in zip(clk[1:], clk) if v == "0" and p == "1"]


def posedges(clk):
    return [t for (t, v), (_, p) in zip(clk[1:], clk) if v == "1" and p == "0"]


def vectors(chg, edges):
    """Input vector at each edge. Inputs change on negedge, so the value at
    the posedge time is the one the DUT samples."""
    cols = [sample(chg[s], edges) for s in INPUTS]
    return list(zip(*cols))


def main():
    ref_path, others = sys.argv[1], sys.argv[2:]
    ref = read_vcd(ref_path)
    ref_neg = negedges(ref["clk"])
    ok = True
    for path in others:
        run = read_vcd(path)
        neg = negedges(run["clk"])
        print(f"== {path} vs {ref_path}")
        n = min(len(neg), len(ref_neg))
        if len(neg) != len(ref_neg):
            print(f"   clk negedges differ: {len(neg)} vs {len(ref_neg)}")
            ok = False
        pa, pb = posedges(ref["clk"]), posedges(run["clk"])
        va, vb = vectors(ref, pa), vectors(run, pb)
        bad = [k for k in range(min(len(va), len(vb))) if va[k] != vb[k]]
        same = len(va) == len(vb) and not bad
        ok &= same
        detail = f"first differs at edge {bad[0]}" if bad else f"{len(pa)} vs {len(pb)} edges"
        print(f"   stimulus {'/'.join(INPUTS)} at each rising clk edge: "
              f"{'identical' if same else 'DIFFERENT'} ({len(pb)} edges{'' if same else ', ' + detail})")
        for s in OUTPUTS:
            a, b = sample(ref[s], ref_neg[:n]), sample(run[s], neg[:n])
            bad = [k for k in range(n) if a[k] != b[k]]
            if bad:
                ok = False
                k = bad[0]
                print(f"   output   {s:8s} {len(bad)} of {n} samples differ, first at "
                      f"negedge {k} (t={neg[k]} ps): ref {a[k]} got {b[k]}")
            else:
                print(f"   output   {s:8s} all {n} samples match")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
