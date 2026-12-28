"""Check the flat Innovus export from lab4 before starting any simulations."""
import re
import sys
from pathlib import Path


def instances(pairs):
    names = {}
    for cell, instance in pairs:
        # Verilog escapes the whole identifier, SDF escapes each bracket.
        name = instance.replace("\\", "")
        if name in names:
            sys.exit("Duplicate instance: " + name)
        names[name] = cell
    return names


def used_models(netlist, model):
    """Keep original specify blocks, timescales and UDP definitions verbatim."""
    cells = instances(re.findall(r"^\s*(sg13g2_\w+)\s+(\S+)\s*\(", netlist, re.M))
    if not cells:
        sys.exit("No IHP SG13G2 instances in the netlist")
    types = set(cells.values())
    # The full library also contains unused scan cells with edge-sensitive
    # ifnone paths. Some Verilog readers reject them even when not instantiated.
    selected = re.sub(r"`celldefine\s+module\s+(\w+)\b.*?`endcelldefine",
                      lambda match: match[0] if match[1] in types else "", model, flags=re.S)
    present = set(re.findall(r"\bmodule\s+(\w+)\s*\(", selected))
    if types != present:
        sys.exit("Unexpected IHP model set: " + str(sorted(types ^ present)))
    return cells, selected


def check(netlist, sdf, model):
    if not re.search(r"\bmodule\s+processing_unit\s*\(", netlist):
        sys.exit("Expected the routed processing_unit module")
    if not re.search(r'\(DESIGN\s+"processing_unit"\)', sdf):
        sys.exit("Unexpected SDF design")
    cells, _ = used_models(netlist, model)
    annotated = instances(re.findall(
        r'\(CELLTYPE\s+"([^"]+)"\)\s*\(INSTANCE\s+([^\s)]+)\)', sdf))
    if not cells or cells != annotated:
        mismatch = sorted(set(cells.items()) ^ set(annotated.items()))
        sys.exit("Netlist/SDF mismatch (instance, type): " + str(mismatch[:5]))
    if cells.get("result_reg[6]") != "sg13g2_dfrbp_1":
        sys.exit("Check the measured result_reg[6] path in this implementation")
    print("IHP SG13G2: {} instances matched, {} cell types".format(
        len(cells), len(set(cells.values()))))
    for kind in ("INTERCONNECT", "IOPATH", "SETUPHOLD", "RECREM", "WIDTH"):
        count = sdf.count("(" + kind + " ")
        if not count:
            sys.exit("Missing SDF records: " + kind)
        print("SDF {}: {}".format(kind, count))


if __name__ == "__main__":
    try:
        if len(sys.argv) == 5 and sys.argv[1] == "--models":
            _, data = used_models(*(Path(n).read_text(encoding="utf-8") for n in sys.argv[2:4]))
            Path(sys.argv[4]).write_text(data, encoding="utf-8")
        elif len(sys.argv) == 4:
            check(*(Path(name).read_text(encoding="utf-8") for name in sys.argv[1:]))
        else:
            sys.exit("Usage: check_inputs.py NETLIST SDF STDCELL_MODEL")
    except OSError as exc:
        sys.exit(str(exc))
