# Лабораторная работа № 5. Анализ мощности и сети питания `processing_unit`

Для варианта на «4» по §8.1 выбран **`processing_unit` из lab4 на IHP SG13G2 (130 нм)**. В lab5 Genus заново синтезирует блок, Innovus использует готовый floorplan из lab4, а Voltus рассчитывает питание одной и той же реализации в статическом и динамическом режимах. Измерения и карты для lab5 ещё предстоит получить на сервере.

## Как работает исследуемый блок

[Модуль processing_unit](data/processing_unit/processing_unit.sv) принимает два 16-разрядных операнда `data_a` и `data_b`. Двухбитный код `operation` выбирает сложение, вычитание, XOR или умножение. Коды операций определены в [processing_pkg.sv](data/processing_unit/processing_pkg.sv).

На положительном фронте `clk` при `rst_n=1` регистр `valid_out` принимает значение `valid_in`. При `valid_in=1` в 32-разрядный регистр `result` записывается результат выбранной операции. При `valid_in=0` регистр сохраняет значение, но изменение операндов всё ещё может вызвать переключения в комбинационной логике. Поэтому по активности одного `result` нельзя оценить потребление всего блока.

Для обоих расчётов задана оценочная активность входов. Полученная мощность относится ко всему `processing_unit`. Чтобы сравнить потребление отдельных операций, нужны отдельные сценарии с контролируемыми `operation`, `valid_in` и потоком операндов.

## Где проверить имя модуля после запуска

| Этап | Отчёт относительно `lab5/run/` | Ожидаемый признак |
|---|---|---|
| Genus | `genus.syn/reports/syn_opt/report_timing.rpt` | В поле `Module` указан `processing_unit` |
| Genus | `genus.syn/reports/syn_opt/report_power.rpt` | Верхний экземпляр `/processing_unit` |
| Innovus | `innovus_impl/reports/final/sources.rpt` | `Design: processing_unit`, планировка `processing_unit_floorplan_4.fp` и координаты VDD/VSS |
| Voltus static | `voltus.static/out/static_power/static.rpt` | `Design: processing_unit` |
| Voltus dynamic | `voltus.dynamic/out/dynamic_power/dynamic.rpt` | `Design: processing_unit` |
| Сводка | `voltus/reports/summary.rpt` | `Design: processing_unit`, `view_worst`, RC corner `worst`, пути к базе и SPEF |

В сводке поле `Design` относится ко всему блоку. Поле `Worst cell` указывает конкретный экземпляр внутри него с минимальным локальным напряжением.

## Запуск на сервере

Для синтеза достаточно каталогов `lab5` и `PDK/IHP_Open_PDK` в общей родительской папке. Из `lab5` запусти

```bash
make genus.syn
```

В `data/processing_unit/` лежат точные копии RTL, списка файлов, SDC, MMMC и floorplan из `lab4`. Genus читает `processing_pkg.sv` перед `processing_unit.sv`, затем `mmmc.view` подключает `processing_unit.sdc` через режим `func`. В SDC период `clk` равен 10 нс, входные и выходные задержки min/max равны 0/2 нс.

| Угол | Напряжение | Температура | Назначение в MMMC |
|---|---:|---:|---|
| `worst` | 1,08 В | 125 °C | `view_worst` для setup |
| `typ` | 1,20 В | 25 °C | Угол описан, отдельный analysis view отсутствует |
| `best` | 1,32 В | −40 °C | `view_best` для hold |

**Для полного запуска с Voltus** на сервере укажи в `VOLTUS_QRC_TECH_FILE` абсолютный путь к файлу экстракции SG13G2. Если имена слоёв отличаются, задай также `VOLTUS_LEF_LAYER_MAP`. Технологии QRC для SG13G2 в репозитории нет. Файл `NG45.tch` подходит только для NanGate45. Без QRC доступны синтез и маршрут Innovus с настройками экстракции lab4.

После настройки окружения полный маршрут с повторным синтезом запускается так

```bash
make lab5
make voltus.summary
make voltus.gui MODE=static
make voltus.gui MODE=dynamic
```

Первая команда последовательно запускает шесть этапов с `ENV_BATCH=1`. Для сводки нужен `tclsh`, для GUI нужен графический сеанс. После просмотра первой карты выйти из Voltus командой `exit`. При запуске GUI скрипт сохраняет PNG и оставляет окно открытым. Для другой карты можно добавить, например, `VOLTUS_GUI_PLOT=tc`.

Для отладки каждый этап доступен отдельно. По умолчанию отдельная команда оставляет сессию открытой для проверки. Завершить её через `exit` перед следующим этапом.

| Команда | Что проверить внутри `run/` |
|---|---|
| `make genus.syn` | Нет неразрешённых модулей. Создан `genus.syn/out/syn_opt/processing_unit.v`. В отчёте setup проверь `view_worst` |
| `make innovus.fp` | В `innovus_fp/reports/` изучить `sources.rpt`, `pg_connectivity.rpt` и `pg_drc.rpt`. Проверить переходы в четырёх углах каждого кольца |
| `make innovus.impl` | В `innovus_impl/reports/` проверить `clocks.rpt`, `sta/` для setup и hold, в `final/` проверить размещение, полную связность, связность VDD/VSS, DRC и точки подачи |
| `make voltus.pgv` | В `voltus.pgv/reports/` и `logs/voltus_pgv.log` проверить слои, переходы, ячейки и выводы питания. Сохранить весь `voltus.pgv/out/pgv/tech_pgv/techonly.cl` |
| `make voltus.static` | В `voltus.static/out/static_power/` найти `static.rpt`, `static_power.db`, оба файла `.ptiavg`. Проверить каталог состояния в `voltus.static/reports/static_rail/` |
| `make voltus.dynamic` | В `voltus.dynamic/out/dynamic_power/` найти `dynamic.rpt`, `dynamic_power.db`, оба файла `.ptiavg`. Проверить `voltus.dynamic/reports/dynamic_rail/`, такт и интервал моделирования в `voltus.dynamic/logs/voltus_dynamic.log` |

## Что изменено и почему

**Floorplan и питание.** Пара `data/processing_unit/floorplan/processing_unit_floorplan_4.fp` и `.fp.spr` содержит кольца питания lab4. Горизонтальные стороны выполнены на TopMetal1, вертикальные на TopMetal2. Ширина проводников 4 мкм. Координаты для точек подачи сверены с `lab4/results/innovus_impl/out/processing_unit.def.gz`. Новую реализацию нужно проверить в Innovus.

| Файл | Источник | Угол кольца | X, мкм | Y, мкм | Слой |
|---|---|---|---:|---:|---|
| [VDD.pp](data/processing_unit/VDD.pp) | `vdd_bottom_left` | Левый нижний, внутреннее кольцо | 12,000 | 12,000 | TopMetal2 |
| [VSS.pp](data/processing_unit/VSS.pp) | `vss_top_right` | Правый верхний, внешнее кольцо | 217,680 | 211,980 | TopMetal2 |

Обе точки выбраны в центрах угловых переходов между TopMetal1 и TopMetal2. По DEF из lab4 левая шина VDD занимает по X от 10 до 14 мкм, правая шина VSS — от 215,68 до 219,68 мкм. Источники расположены на осях этих шин. Innovus проверяет попадание в металл своей сети до placement и после routing. Для статического и динамического анализа используются одинаковые координаты.

**Физический маршрут.** Оба запуска Innovus читают исходный floorplan одной процедурой, с готовыми кольцами. После `place_opt_design` используется `ccopt_design` из lab4 с последующей оптимизацией hold. После трассировки и добавления filler-ячеек выполняется `route_eco -fix_drc`. Из одного состояния после экстракции RC сохраняются

- `run/innovus_impl/db/DB.processing_unit.Route.enc`
- `run/innovus_impl/out/processing_unit.worst.spef.gz`

**Условия анализа.** Для Voltus выбран активный setup view `view_worst` из lab4 и соответствующий SPEF. Синхронный сброс `rst_n` активен при нуле. В обоих расчётах Voltus он удерживается в единице.

| Параметр | Значение |
|---|---|
| Analysis view, delay corner, RC corner | `view_worst`, `worst`, `worst` |
| VDD, VSS и температура | 1,08 В, 0 В, 125 °C |
| Такт и период нормировки активности | 10 нс, 100 МГц |
| Входная активность и коэффициент для clock gates | 0,2 и 0,5 |
| Динамический расчёт | `dynamic_vectorless`, шаг 50 пс, сохранение voltage waveforms |
| Бюджет суммарной потери | 2% от 1,08 В, то есть 21,6 мВ. Минимум VDD−VSS равен 1,0584 В |

**Расчёт и просмотр.** Оба сценария вызывают `flow_scripts/voltus_analysis.tcl`. В каждом каталоге мощности сохраняются `conditions.txt`, копии `.pp` и `rail_state.txt` с именем созданного состояния. GUI подбирает power DB и rail state одного режима. Если Voltus повторно использовал старое имя каталога и скрипт не определил новый rail state, сверить лог `report_rail` и явно передать пару `VOLTUS_GUI_POWER_DB` и `VOLTUS_GUI_RAIL_STATE` по §4.5 README.

## Результаты анализа `processing_unit`

`make voltus.summary` сверяет сохранённые настройки и точки подачи. В `run/voltus/reports/summary.rpt` попадут единицы, составляющие и сумма мощности, худший экземпляр, его потери и число ячеек ниже порога. Для статического анализа используется `DIV` из `VDD_VSS.avg.iv`, для динамического — `ELAPSE_EIV` из `VDD_VSS.worst.iv` за весь расчётный интервал. В обеих строках VDD и VSS относятся к одной ячейке. Складывать независимые экстремумы разных узлов или моментов времени нельзя.

1. Проверить отсутствие неподключённых узлов на `unc`. В обоих окнах проверить выбранную сеть, шкалу и источники. PNG сохраняются в `run/voltus/reports/*_ir.png`.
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
| Число ячеек ниже 1,0584 В | — | — |
| Объяснение максимума по картам и токам | — | — |

До повторного запуска или `make clean` сохранить весь `run/` вместе со скриптами, входными данными и версиями инструментов. Например, после закрытия GUI выполнить из `lab5`

```bash
mkdir -p results
tar -czf "results/lab5-$(date +%Y%m%d-%H%M%S).tar.gz" Makefile flow_scripts data/processing_unit run REPORT.md
```

Для повторного открытия понадобится доступ к тому же PDK и путям, записанным в базах. Проверить восстановление до удаления рабочих каталогов.

## Что проверено локально

Tcl-сценарии выполнены с имитацией команд Cadence. На сохранённых отчётах варианта A коллеги проверено чтение 1646 строк в каждом режиме, выбор худшего экземпляра и расчёт потери. Эти измерения относятся к другой сети питания. Реальный маршрут, PGV, результаты Voltus и снимки для данной работы требуют запуска на сервере.
