# Лабораторная работа № 5. Анализ мощности и сети питания `processing_unit`

Для варианта на «4» по §8.1 выбран **`processing_unit` из lab4 на NanGate45**. Genus заново синтезирует блок, Innovus строит планировку и сеть питания по параметрам, адаптированным из lab4. Voltus сравнивает статическую и динамическую нагрузку на одной реализации. Измерения и карты нужно получить на сервере.

## Как работает исследуемый блок

[Модуль processing_unit](data/processing_unit/processing_unit.sv) принимает два 16-разрядных операнда `data_a` и `data_b`. Двухбитный код `operation` выбирает сложение, вычитание, XOR или умножение. Коды операций определены в [processing_pkg.sv](data/processing_unit/processing_pkg.sv).

На положительном фронте `clk` при `rst_n=1` регистр `valid_out` принимает значение `valid_in`. При `valid_in=1` в 32-разрядный регистр `result` записывается результат выбранной операции. При `valid_in=0` регистр сохраняет значение, но изменение операндов всё ещё может вызвать переключения в комбинационной логике. Поэтому по активности одного `result` нельзя оценить потребление всего блока.

Для обоих расчётов задана оценочная активность входов. Полученная мощность относится ко всему `processing_unit`. Чтобы сравнить потребление отдельных операций, нужны отдельные сценарии с контролируемыми `operation`, `valid_in` и потоком операндов.

## Где проверить имя модуля после запуска

| Этап | Отчёт относительно `lab5/run/processing_unit_ng45/` | Ожидаемый признак |
|---|---|---|
| Genus | `genus.syn/reports/syn_opt/report_timing.rpt` | В поле `Module` указан `processing_unit` |
| Genus | `genus.syn/reports/syn_opt/report_power.rpt` | Верхний экземпляр `/processing_unit` |
| Innovus | `innovus_impl/reports/final/sources.rpt` | `Design: processing_unit`, планировка `processing_unit_ng45.tcl` и координаты VDD/VSS |
| Voltus static | `voltus.static/out/static_power/static.rpt` | `Design: processing_unit` |
| Voltus dynamic | `voltus.dynamic/out/dynamic_power/dynamic.rpt` | `Design: processing_unit` |
| Сводка | `voltus/reports/summary.rpt` | `Design: processing_unit`, `typ`, RC corner `typ`, пути к базе и SPEF |

В сводке поле `Design` относится ко всему блоку. Поле `Worst cell` указывает конкретный экземпляр внутри него с минимальным локальным напряжением.

## Запуск на сервере

В общей родительской папке должны находиться `lab5` и `PDK/NanGate45`. Команда `make check.tech` проверяет наличие технологических файлов, MMMC, SDC и сценария floorplan до старта синтеза. Она также входит в `make lab5`.

Из lab4 перенесены RTL, список файлов и SDC. Genus читает `processing_pkg.sv` перед `processing_unit.sv`. Период `clk` равен 10 нс, входные и выходные задержки min/max равны 0/2 нс.

В [MMMC](data/mmmc_45Gate.view) режим `func` подключает [processing_unit.sdc](data/processing_unit/processing_unit.sdc). Для стандартных ячеек доступна одна библиотека `NangateOpenCellLibrary_typical.lib`. Поэтому setup и hold проверяются в `typ` при 1,10 В и 25 °C. Проверка охватывает только этот угол. Для экстракции используется `PDK/NanGate45/qrc/NG45.tch`, при создании PGV также подключается `NanGate45_lefdef.layermap`.

После смены технологии запусти из `lab5` полный маршрут. Результаты пишутся в `run/processing_unit_ng45/`. Старые файлы IHP, включая netlist, DB, SPEF и координаты источников, для этого прогона непригодны.

```bash
make lab5
make voltus.summary
make voltus.gui MODE=static
make voltus.gui MODE=dynamic
```

Первая команда последовательно запускает шесть этапов с `ENV_BATCH=1`. Для сводки нужен `tclsh`, для GUI нужен графический сеанс. После просмотра первой карты выйти из Voltus командой `exit`. При запуске GUI скрипт сохраняет PNG и оставляет окно открытым. Для другой карты можно добавить, например, `VOLTUS_GUI_PLOT=tc`.

Для отладки каждый этап доступен отдельно. По умолчанию отдельная команда оставляет сессию открытой для проверки. Завершить её через `exit` перед следующим этапом.

| Команда | Что проверить внутри `run/processing_unit_ng45/` |
|---|---|
| `make genus.syn` | Нет неразрешённых модулей. Создан `genus.syn/out/syn_opt/processing_unit.v`. В отчёте setup проверь `typ` |
| `make innovus.fp` | В `innovus_fp/reports/` изучить `sources.rpt`, `pg_connectivity.rpt` и `pg_drc.rpt`. Проверить переходы в четырёх углах каждого кольца |
| `make innovus.impl` | В `innovus_impl/reports/` проверить `clocks.rpt`, `sta/` для setup и hold, в `final/` проверить размещение, полную связность, связность VDD/VSS, DRC и точки подачи |
| `make voltus.pgv` | В `voltus.pgv/reports/` и `logs/voltus_pgv.log` проверить слои, переходы, ячейки и выводы питания. Сохранить весь `voltus.pgv/out/pgv/tech_pgv/techonly.cl` |
| `make voltus.static` | В `voltus.static/out/static_power/` найти `static.rpt`, `static_power.db`, оба файла `.ptiavg`. Проверить каталог состояния в `voltus.static/reports/static_rail/` |
| `make voltus.dynamic` | В `voltus.dynamic/out/dynamic_power/` найти `dynamic.rpt`, `dynamic_power.db`, оба файла `.ptiavg`. Проверить `voltus.dynamic/reports/dynamic_rail/`, такт и интервал моделирования в `voltus.dynamic/logs/voltus_dynamic.log` |

## Что изменено и почему

**Планировка и питание.** [Сценарий для NanGate45](data/processing_unit/floorplan/processing_unit_ng45.tcl) воспроизводит принцип планировки lab4. Целевая плотность ядра составляет 50%, отношение сторон равно 1. Входы данных расположены слева, выходы справа, управляющие входы снизу, такт сверху. Innovus рассчитывает размеры по площади синтезированных ячеек. Запрошенный отступ ядра составляет 10 мкм с каждой стороны.

Из [планировки lab4](data/processing_unit/floorplan/processing_unit_floorplan_4.fp) скрипт читает границы кристалла, стороны и координаты 70 сигнальных выводов. Координаты масштабируются по осям X и Y, затем Innovus привязывает выводы к трекам `metal3` и `metal4`. Ряды ячеек и специальная разводка строятся заново под NanGate45.

Кольца шириной 2 мкм идут по `metal8` вертикально и по `metal9` горизонтально. Расстояние между кольцами и отступ от ядра заданы по 2 мкм. Команда `route_special` подключает шины рядов к кольцам.

| Файл в `innovus_impl/out/` | Источник | Угол своего кольца | Слой |
|---|---|---|---|
| `VDD.pp` | `vdd_bottom_left` | Левый нижний | `metal9` |
| `VSS.pp` | `vss_top_right` | Правый верхний | `metal9` |

Для каждой сети Innovus находит центр пересечения двух сторон кольца и записывает одну точку. После трассировки координаты в мкм и границы проверенного проводника доступны в `innovus_impl/reports/final/sources.rpt`. Оба режима Voltus используют эти же точки. Файлы `.pp` из `data/processing_unit/` относятся только к прежней конфигурации IHP.

**Физический маршрут.** Оба запуска Innovus выполняют один сценарий планировки. После `place_opt_design` вызываются `ccopt_design` и оптимизация hold. После трассировки и добавления filler-ячеек выполняется `route_eco -fix_drc`. Из одного состояния после экстракции RC сохраняются

- `run/processing_unit_ng45/innovus_impl/db/DB.processing_unit.Route.enc`
- `run/processing_unit_ng45/innovus_impl/out/processing_unit.typ.spef.gz`

**Условия анализа.** Voltus использует представление `typ` и соответствующий SPEF. Синхронный сброс `rst_n` активен при нуле. В обоих расчётах Voltus он удерживается в единице.

| Параметр | Значение |
|---|---|
| Analysis view, delay corner, RC corner | `typ` для всех трёх |
| VDD, VSS и температура | 1,10 В, 0 В, 25 °C |
| Такт и период нормировки активности | 10 нс, 100 МГц |
| Входная активность и коэффициент для clock gates | 0,2 и 0,5 |
| Динамический расчёт | `dynamic_vectorless`, шаг 50 пс, сохранение voltage waveforms |
| Бюджет суммарной потери | 2% от 1,10 В, то есть 22 мВ. Минимум VDD−VSS равен 1,078 В |

**Расчёт и просмотр.** Оба сценария вызывают `flow_scripts/voltus_analysis.tcl`. В каждом каталоге мощности сохраняются `conditions.txt`, копии `.pp` и `rail_state.txt` с именем созданного состояния. GUI подбирает power DB и rail state одного режима. Если Voltus повторно использовал старое имя каталога и скрипт не определил новый rail state, сверить лог `report_rail` и явно передать пару `VOLTUS_GUI_POWER_DB` и `VOLTUS_GUI_RAIL_STATE` по §4.5 README.

## Результаты анализа `processing_unit`

`make voltus.summary` сверяет сохранённые настройки и точки подачи. В `run/processing_unit_ng45/voltus/reports/summary.rpt` попадут единицы, составляющие и сумма мощности, худший экземпляр, его потери и число ячеек ниже порога. Для статического анализа используется `DIV` из `VDD_VSS.avg.iv`, для динамического — `ELAPSE_EIV` из `VDD_VSS.worst.iv` за весь расчётный интервал. В обеих строках VDD и VSS относятся к одной ячейке. Складывать независимые экстремумы разных узлов или моментов времени нельзя.

1. Проверить отсутствие неподключённых узлов на `unc`. В обоих окнах проверить выбранную сеть, шкалу и источники. PNG сохраняются в `run/processing_unit_ng45/voltus/reports/*_ir.png`.
2. Найти экземпляр из строки `Worst cell`. Записать его координаты и локальные напряжения. Сопоставить карты `ir`, `tc` и `ip` с двумя путями тока — от VDD в левом нижнем углу к ячейке и от ячейки к VSS в правом верхнем углу.
3. В динамике открыть **Power & Rail → Dynamic Results → Waveforms**. Проверить момент минимума VDD−VSS и ток в это же время. Уточнить, показывает ли карта весь интервал или окно переключения.
4. Сравнить вклад падения VDD и подъёма VSS у выбранной ячейки. При диагональной подаче близость к одной точке может сочетаться с длинным путём до другой. Место минимума VDD−VSS определяют по расчёту с учётом токов и сопротивлений обеих сетей.

| Измерение | Static · `processing_unit` | Dynamic · `processing_unit` |
|---|---|---|
| Общая мощность и единицы | — | — |
| Internal power | — | — |
| Switching power | — | — |
| Leakage power | — | — |
| Худшая ячейка и координаты | — | — |
| Падение VDD и подъём VSS у неё, мВ | — | — |
| Минимум VDD−VSS, В | — | — |
| Число ячеек ниже 1,078 В | — | — |
| Объяснение максимума по картам и токам | — | — |

До повторного запуска или `make clean` сохранить весь `run/processing_unit_ng45/` вместе со скриптами, входными данными и версиями инструментов. Например, после закрытия GUI выполнить из `lab5`

```bash
mkdir -p results
tar -czf "results/lab5-$(date +%Y%m%d-%H%M%S).tar.gz" Makefile flow_scripts data/processing_unit data/mmmc_45Gate.view run/processing_unit_ng45 REPORT.md
```

Для повторного открытия понадобится доступ к тому же PDK и путям, записанным в базах. Проверить восстановление до удаления рабочих каталогов.

## Что проверено локально

Локальная проверка Tcl с имитацией команд Cadence позволяет проверить выбор углов колец и передачу координат между этапами. Геометрию реального проекта, связность, DRC, временные ограничения, PGV и результаты Voltus необходимо проверить на сервере.
