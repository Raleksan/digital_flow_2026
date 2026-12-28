# Как проследить `processing_unit` от Genus до Voltus

[План подготовки](README.md) · [Теория](01_theory.md) · [Вопросы](03_questions.md)

**Цель показа** — выбрать одну ячейку, подтвердить её напряжение числом и объяснить результат по топологии и токам. Все команды терминала выполняются из `lab5/`. Для подготовки расчётов есть [инструкция запуска](../REPORT.md). Если результаты уже получены, начни с `make voltus.summary`. Повторный `make lab5` перезапишет часть данных.

## 1. Как связаны файлы

```mermaid
flowchart TD
    A["RTL и ограничения"] --> B["Genus → netlist"]
    B --> C["Innovus"]
    D["Планировка и кольца NanGate45"] --> C
    C --> E["База после routing"]
    C --> F["Сигнальный SPEF"]
    E --> G["Power analysis"]
    F --> G
    H["Liberty, SDC и активность"] --> G
    J["LEF и QRC"] --> K["PGV techonly.cl"]
    K --> G
    G --> L["Токи ячеек"]
    L --> M["Rail analysis"]
    K --> M
    E --> M
    C --> N["VDD.pp и VSS.pp"] --> M
    M --> P["Rail state"]
    G --> Q["Power DB"]
    Q --> R["GUI Voltus"]
    P --> R
    E --> R
```

| Если преподаватель указывает на файл | Что он даёт расчёту |
|---|---|
| [RTL](../data/processing_unit/processing_unit.sv) и netlist | RTL описывает логику. После синтеза появляются экземпляры библиотечных ячеек. CTS и оптимизация могут добавить новые экземпляры |
| `.lib` | Логическая функция, задержки, входные ёмкости и модели мощности при заданных условиях |
| Technology LEF и cell LEF | Слои, переходы, правила, габариты и физические выводы ячеек. Технологический LEF читается первым |
| `NG45.tch` и `NanGate45_lefdef.layermap` | Данные для экстракции электрических параметров и соответствие имён слоёв |
| `DB.processing_unit.Route.enc` | Сохранённый проект с размещением, разводкой, физической сетью питания и настройками анализа |
| `processing_unit.typ.spef.gz` | Паразитные параметры сигнальных соединений. Важны для нагрузки драйверов и временных данных. Геометрия кольца берётся из физической базы |
| `techonly.cl` | Упрощённая Power Grid View для связи токовых нагрузок с выводами питания. Детальная внутренняя сеть каждой ячейки здесь не моделируется |
| `.pp` | Координаты и слой идеальных источников. Номинальные потенциалы заданы отдельно в Tcl |
| `.ptiavg` | Данные токов, передаваемые из power analysis в rail analysis. Важно, в каком режиме они рассчитаны |
| `*_power.db` и каталог `CORE_*` | Данные мощности и сохранённое состояние rail analysis одного запуска для GUI |

## 2. Где искать решения в коде

### Шаг 1. Условия расчёта

Открой [Makefile](../Makefile), [MMMC](../data/mmmc_45Gate.view) и [SDC](../data/processing_unit/processing_unit.sdc).

- `create_clock` задаёт `clk` с периодом 10 нс. $1/(10\ \text{нс})=100$ МГц. В RTL синхронный активный низкий `rst_n`. В Voltus для него заданы `-activity 0.0 -duty 1.0`. При `valid_in=0` регистр результата сохраняет значение, но комбинационная логика может переключаться.
- В MMMC режим `func` связан с SDC. Для setup и hold выбран `typ` (1,10 В, 25 °C). Это единственный доступный угол стандартных ячеек NanGate45 в проекте. В [списке RTL](../data/processing_unit/processing_unit.lst) пакет `processing_pkg.sv` стоит перед модулем.
- В Voltus `power_view` выбирает представление анализа мощности, а `read_spef -rc_corner` указывает угол паразитных параметров. Оба названы `typ`. Параметр `-temperature` у rail analysis сам по себе не переключает Liberty.
- `VOLTUS_ACTIVITY_PERIOD=10.0` нормирует исходную активность в единицах Liberty. `VOLTUS_CLOCK_GATE_RATIO=0.5` задаёт предположение о выходах элементов clock gating. Это число ничего не говорит о доле регистров с gating в готовом дизайне.

### Шаг 2. Что взято готовым и что добавлено

В [steps.innovus.tcl](../flow_scripts/steps.innovus.tcl) найди `user_read_floorplan` и `user_check_sources`. [Сценарий NanGate45](../data/processing_unit/floorplan/processing_unit_ng45.tcl) сохраняет группы портов и целевую плотность ядра 50% из lab4. Команда `connect_global_net` задаёт принадлежность PG-выводов сетям, `add_rings` создаёт кольца, `route_special` подводит к ним шины рядов.

| Элемент | VDD | VSS |
|---|---|---|
| Угол кольца | Левый нижний | Правый верхний |
| Стороны | Левая metal8 и нижняя metal9 | Правая metal8 и верхняя metal9 |
| Источник на metal9 | `vdd_bottom_left` | `vss_top_right` |
| Файл в `innovus_impl/out/` | `VDD.pp` | `VSS.pp` |

Координаты вычисляются по пересечению проводников после построения колец. Сверь их с `innovus_impl/reports/final/sources.rpt`. В восстановленной базе проверь подводы к metal1 и переходы между слоями.

**Почему недостаточно подсчитать переходы?** Количество не показывает, что в каждом углу есть электрический контакт. Даже связная сеть может иметь незамкнутое кольцо. Покажи четыре угла каждой сети по слоям metal8 и metal9 с переходами между ними, затем отчёты связности и DRC.

Для просмотра в Innovus запусти `make innovus.debug`. Чтобы вывести прямоугольники из базы, в консоли Innovus выполни

```tcl
foreach net {VDD VSS} {
    foreach layer {metal8 metal9} {
        set shapes [get_db net:$net .special_wires -if ".layer.name == $layer"]
        if {[llength $shapes]} {
            puts "$net $layer [get_db $shapes .rect]"
        } else {
            puts "$net $layer EMPTY"
        }
    }
}
```

В [flow.innovus.impl.tcl](../flow_scripts/flow.innovus.impl.tcl) после placement выполняются CTS, оптимизация hold, routing, экстракция RC и STA. При изменении разводки обновляй базу и SPEF вместе. Иначе Voltus может оценить нагрузку по проводникам из другого прогона.

### Шаг 3. PGV и оба расчёта

В [flow.voltus.pgv.tcl](../flow_scripts/flow.voltus.pgv.tcl) проследи последовательность `read_physical` → `set_pg_library_mode -cell_type techonly` → `write_pg_library` → `check_pg_library`. Покажи отчёт проверки в `run/processing_unit_ng45/voltus.pgv/reports/`. Если есть предупреждения об отсутствующих PG-выводах или слоях, разбери их до интерпретации карты.

Обёртки [static](../flow_scripts/flow.voltus.static.tcl) и [dynamic](../flow_scripts/flow.voltus.dynamic.tcl) выбирают режим и вызывают [общий Tcl](../flow_scripts/voltus_analysis.tcl).

| Команда | Что объяснить |
|---|---|
| `read_db -physical_data`, `read_spef` | Восстанавливают физическую реализацию и подключают сигнальные паразитные параметры |
| `set_default_switching_activity`, `propagate_activity` | Задают оценку входной активности и распространяют её по логике |
| `set_db power_method` | Для статического расчёта выбран `static`, для временного сценария — `dynamic_vectorless` |
| `set_dynamic_power_simulation -resolution 50ps` | При периоде 10 нс на один период приходится 200 шагов такого размера. Фактическое окно расчёта смотри в логе |
| `report_power` | Формирует отчёт о мощности. Предыдущие настройки включают запись базы и токов |
| `set_pg_nets`, `set_rail_analysis_domain` | Задают потенциалы сетей, объединяют VDD/VSS в `CORE`, передают порог `0.02` |
| `set_power_pads`, `set_power_data` | Подключают координаты источников и файлы токов своего режима |
| `report_rail` | Рассчитывает напряжения. В динамике включено сохранение временных зависимостей |

## 3. Как предъявить доказательства на сервере

### Сначала проверить исходные данные

```bash
grep -m1 'Module:' run/processing_unit_ng45/genus.syn/reports/syn_opt/report_timing.rpt
grep -m1 'Instance:' run/processing_unit_ng45/genus.syn/reports/syn_opt/report_power.rpt
cat run/processing_unit_ng45/innovus_impl/reports/final/sources.rpt
cat run/processing_unit_ng45/innovus_impl/reports/final/pg_connectivity.rpt
cat run/processing_unit_ng45/innovus_impl/reports/final/drc.rpt
cat run/processing_unit_ng45/innovus_impl/reports/clocks.rpt
make voltus.summary
grep ' source:' run/processing_unit_ng45/voltus/reports/summary.rpt
```

Сверь строки `VDD source` и `VSS source` со значениями из `sources.rpt`. Сводка читает копии `.pp` из каталогов обоих расчётов и проверяет их совпадение.

В заголовках Genus найди `processing_unit` и `/processing_unit`. В Innovus проверь имя загруженного проекта и `processing_unit_ng45.tcl`. В заголовке сводки Voltus должны быть `Design: processing_unit`, база `DB.processing_unit.Route.enc` и файл `processing_unit.typ.spef.gz`. Если встречается имя другого проекта, проверь рабочий каталог и исходные отчёты обоих режимов.

[Скрипт сводки](../flow_scripts/voltus_summary.tcl) сравнивает сохранённые `conditions.txt` и оба файла источников. Пути к базе и SPEF тоже входят в настройки. Одинаковый путь не гарантирует одинаковое содержимое, если между расчётами повторно запустить Innovus. Поэтому оба режима выполняют подряд на одной реализации.

### Затем показать первичные отчёты

Команды ниже читают имена состояний, записанные после `report_rail`. Запусти их в Bash из `lab5/`.

```bash
for mode in static dynamic; do
    base="run/processing_unit_ng45/voltus.$mode"
    power="$base/out/${mode}_power"
    state=$(cat "$power/rail_state.txt") || break
    rail="$base/reports/${mode}_rail/$state/Reports"
    printf '\n%s  %s\n' "$mode" "$state"
    grep -E 'Design:|Power Units|^Total .*Power:|^Clock( Period)?:' "$power/$mode.rpt"
    if [ "$mode" = static ]; then
        iv="$rail/VDD_VSS.avg.iv"
    else
        iv="$rail/VDD_VSS.worst.iv"
    fi
    grep -E '^(DESIGN|NOMINAL_VOLTAGE|INSTANCE_COUNT|INST_NAME)' "$iv"
done
```

Сначала прочитай `Power Units`. Затем укажи `Total Internal Power`, `Total Switching Power`, `Total Leakage Power` и `Total Power`. Для проверки конкретного экземпляра найди его по имени из `Worst cell` в соответствующем `.iv`.

| Режим | Файл | Поле для минимума по экземплярам |
|---|---|---|
| Static | `VDD_VSS.avg.iv` | `DIV` — разность локальных напряжений в статическом решении |
| Dynamic | `VDD_VSS.worst.iv` | `ELAPSE_EIV` — худшая разность за интервал моделирования |

В заголовке `VDD_VSS.worst.iv` указано окно `SWITCHING_AND_TIMING`. Сравни в [таблице результатов](../doc/processing_unit/instance_voltages.csv) два экземпляра. У `result_reg[6]` оба минимума равны 1,07445 В. У `g2838__1881` за весь интервал минимум `ELAPSE_EIV` равен 1,07625 В, а в собственном окне `WIN_EIV` равен 1,09653 В. Поэтому вторая ячейка нарушает порог только при проверке всего интервала.

### Наконец открыть GUI

```bash
make voltus.gui MODE=static
# После выхода из первой сессии
make voltus.gui MODE=dynamic
```

[Скрипт GUI](../flow_scripts/flow.voltus.gui.tcl) загружает согласованную пару баз и сохраняет снимок начальной карты в `run/processing_unit_ng45/voltus/reports/`. Проверь, что на снимке видны нужная сеть и легенда. Если вид изменился вручную, сохрани дополнительный снимок.

1. **Связность.** В Power & Rail Plots выбери `unc`. Разберись с неподключёнными узлами, прежде чем объяснять просадку.
2. **Где минимум.** Найди экземпляр из сводки. В Layers/Nets проверь сеть, слои и источники. В Attribute Viewer прочитай координаты и значение. Легенда может показывать потенциал или потерю.
3. **Почему здесь.** Сравни `tc` и `ip` с `ir`. Если токи близки, посмотри, где длиннее путь, меньше параллельных ветвей или переходов. Если путь похож, сравни ток группы соседних ячеек.
4. **Когда.** В Power & Rail → Dynamic Results → Waveforms открой окрестность 10 нс. По `results.json` минимум по сети VDD приходится на 9,95 нс, максимум по VSS — на 10,00 нс. Найди минимум VDD−VSS на самом `result_reg[6]` за все 20 нс и сравни токи его [соседей по ряду](../doc/processing_unit/row6.svg) в этот момент. Для сравнения двух карт проверь единицы, метрику и пределы шкалы.
5. **Что можно заключить.** Назови худшую ячейку, запас $1000(U_\mathrm{min}-1{,}078)$ мВ и число нарушений. В [сводке запуска](../doc/processing_unit/summary.txt) у `mul_18_31_g6033__2398` в статике запас +20,23 мВ, у `result_reg[6]` в динамике −3,55 мВ. В динамике зарегистрировано шесть нарушивших порог экземпляров. По этой цифре нельзя определить, одновременно ли они нарушили порог.

Для смены карты из консоли Voltus достаточно одной команды за раз.

```tcl
gui_set_power_rail_display -plot unc
gui_set_power_rail_display -plot ip
gui_set_power_rail_display -plot tc
gui_set_power_rail_display -plot ir
```
