"""Compare lab6 Xcelium runs. Use only observed samples and the SDF log."""
import argparse
import csv
import re
import sys
from pathlib import Path

MODES = (("RTL", "sim_rtl"), ("GL без SDF", "sim_netlist_no_sdf"),
         ("GL с SDF", "sim_netlist"))
INPUTS = ("id", "clk_ps", "sample_ps", "rst_n", "valid_in", "op", "a", "b")
OUTPUTS = ("valid_out", "result")
CHECKS = 409


def values(row, fields):
    return tuple(row[field].lower() for field in fields)


def rows(path):
    with path.open(encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def annotation(log, report, errors):
    report.extend(["", "## Аннотация на processing_unit_tb.dut", ""])
    lines = [line.strip() for line in log.splitlines()
             if re.search(r"No\.\s+of\s+(?:Pathdelays|Tchecks)|Path Delays|\$(?:setuphold|width|recrem)", line, re.I)]
    if lines:
        report.extend(["~~~text", *lines, "~~~"])
    for name in ("Pathdelays", "Tchecks"):
        match = re.search(r"No\.\s+of\s+" + name +
                          r"\s*=\s*(\d+).*?Disabled\s+" + name +
                          r"\s*=\s*(\d+).*?Annotated\s*=.*?\(\s*(\d+)\s*/\s*(\d+)\s*\)",
                          log, re.I)
        if not match:
            errors.append("В sdf.log не найдена сводка {}. Проверить журнал вручную.".format(name))
            continue
        total, disabled, applied, available = map(int, match.groups())
        if applied == 0 or applied != available or available != total - disabled:
            errors.append("{} — применено {} из {} доступных.".format(
                name, applied, total - disabled))


def compare(run, gui):
    report = ["# ЛР № 6. Сравнение processing_unit на IHP SG13G2", "",
              "Сравнивается переход result[6] из 0 в 1 при сложении 63 и 1. "
              "Все времена даны в пс относительно начала моделирования.", "",
              "| Режим | Проверок | Ошибок по модели | Фронт clk | Переход | Задержка |",
              "|---|---:|---:|---:|---:|---:|"]
    errors = []
    reference = None
    deltas = {}
    for label, target in MODES:
        folder = run / (target if gui else target + "_no_gui")
        try:
            data = rows(folder / "samples.csv")
            log = (folder / "logs/xrun.log").read_text(encoding="utf-8", errors="replace")
            if len(data) != CHECKS or not re.search(r"\[LAB6\] checks=409 failures=0\b", log):
                errors.append(label + " — нет подтверждения всех 409 проверок в xrun.log.")
            if not (folder / "waves.vcd").stat().st_size:
                errors.append(label + " — пустая осциллограмма waves.vcd.")
            mismatches = [row["id"] for row in data
                          if values(row, OUTPUTS) != values(row, ("exp_valid", "exp_result"))]
            if mismatches:
                errors.append("{} — первая ошибка по модели в проверке № {}.".format(label, mismatches[0]))
            if target == "sim_rtl":
                reference = data
            elif reference is not None:
                for row, ref in zip(data, reference):
                    if values(row, INPUTS) != values(ref, INPUTS):
                        errors.append("{} — отличаются стимулы или время в строке {}.".format(label, ref["id"]))
                        break
                    if values(row, OUTPUTS) != values(ref, OUTPUTS):
                        errors.append("{} — первое отличие от RTL в проверке № {}.".format(label, ref["id"]))
                        break
            if re.search(r"timing violation|\*W,TIMING|\*[EF],", log, re.I):
                errors.append(label + " — проверить сообщения Xcelium в " + folder.name + "/logs/xrun.log.")
            edge, = rows(folder / "transition.csv")
            clk, rise, delay = (int(edge[k]) for k in ("clk_ps", "rise_ps", "delay_ps"))
            if clk != 105000 or rise - clk != delay or not 0 <= delay < 2000:
                errors.append(label + " — некорректное окно измерения result[6].")
            if target == "sim_netlist" and delay == 0:
                errors.append("Нулевая задержка с SDF. Проверить область аннотации и модель.")
            deltas[target] = delay
            report.append("| {} | {} | {} | {} | {} | {} |".format(
                label, len(data), len(mismatches), clk, rise, delay))
        except (OSError, ValueError, KeyError, AttributeError, csv.Error) as exc:
            errors.append("{} — нет полных данных в {} ({})".format(label, folder.name, exc))
    if len(deltas) == 3:
        report.extend(["", "Изменение задержки с SDF относительно RTL составляет {:+d} пс, "
                       "относительно GL без SDF {:+d} пс.".format(
                           deltas["sim_netlist"] - deltas["sim_rtl"],
                           deltas["sim_netlist"] - deltas["sim_netlist_no_sdf"])])
    sdf = run / ("sim_netlist" if gui else "sim_netlist_no_gui") / "sdf.log"
    try:
        annotation(sdf.read_text(encoding="utf-8", errors="replace"), report, errors)
    except OSError as exc:
        errors.append(str(exc))
    report.extend(["", "## Итог", ""])
    if errors:
        report.extend("- " + msg for msg in errors)
    else:
        report.append("Во всех 409 проверках стимулы, моменты выборки и значения valid_out и result "
                      "совпали. Аннотированы все доступные задержки и временные проверки.")
    return "\n".join(report) + "\n", errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("run", type=Path)
    parser.add_argument("--gui", action="store_true")
    args = parser.parse_args()
    args.run.mkdir(exist_ok=True, parents=True)
    result, issues = compare(args.run, args.gui)
    output = args.run / ("comparison_gui.md" if args.gui else "comparison.md")
    output.write_text(result, encoding="utf-8")
    print(result)
    sys.exit(1 if issues else 0)
