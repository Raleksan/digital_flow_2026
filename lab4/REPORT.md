# Отчёт по лабораторной работе №4. Физическая реализация blockB

## 1. Исходные данные и запуск

| Параметр | Значение |
| --- | --- |
| Проект | `blockB` (32-битный накопитель: count / sum / max / min), 112 триггеров |
| Netlist | [data/blockB/netlist/blockB.v](data/blockB/netlist/blockB.v) — результат синтеза из лабораторной №2 |
| Ограничения | [data/blockB/blockB.sdc](data/blockB/blockB.sdc): `clk` 10 нс (100 МГц), input/output delay max 2,0 нс / min 0,0 нс |
| MMMC | [data/blockB/mmmc.view](data/blockB/mmmc.view): один view `typ` для setup и hold, RC corner `typ` |
| Floorplan | [data/blockB/floorplan/blockB_floorplan_4.fp](data/blockB/floorplan/blockB_floorplan_4.fp) из лабораторной №3, core 25 376 мкм² |
| Библиотека | IHP SG13G2 (130 нм), fillers `sg13g2_decap_4 sg13g2_fill_1`, tie-ячейки `sg13g2_tiehi sg13g2_tielo` |
| CTS-слои | Metal2 … Metal5 |
| Управляющий скрипт | [flow_scripts/flow.innovus.impl.tcl](flow_scripts/flow.innovus.impl.tcl), процедуры — [flow_scripts/steps.innovus.tcl](flow_scripts/steps.innovus.tcl) |
| ECO | [flow_scripts/eco.tcl](flow_scripts/eco.tcl), снимки пути — [flow_scripts/show_path.tcl](flow_scripts/show_path.tcl) |

Запуск из `lab4/`:

```bash
module load cadence/DDI/23.10.000
make innovus.impl
```

Последовательность в `flow.innovus.impl.tcl`:

1. `user_init_design`, `global_net`, `user_read_floorplan` — загрузка netlist, LEF, MMMC и floorplan.
2. `check_timing -verbose`, `report_clocks -description`, вывод активных views.
3. `user_preplace` — отчёты до размещения, база `prePlace`.
4. `user_place` — `place_opt_design`, отчёты, база `place`.
5. `add_tieoffs` — tie-ячейки для выводов, подключённых к константам (см. раздел 5).
6. `user_clock_tree_synthesis` — спецификация CTS, `clock_opt_design`, отчёты, база `Clock_tree_synthesis`.
7. `user_route` — `route_design -global_detail`, fillers, отчёты, база `Route`.
8. `user_extract_rc`, `user_sta` — экстракция RC и итоговый STA.
9. `report_timing` (late/early), `check_place`, `check_connectivity`, `check_drc`.
10. Экспорт LEF, GDS, Liberty, SPEF, netlist, SDF, DEF; итоговая база `final`.

Результаты взяты из запуска 13.12.2026 (журнал [run_logs/logs/innovus_impl.log](run_logs/logs/innovus_impl.log): 0 ошибок; повторный запуск дал те же числа). Копии отчётов — в [run_logs/reports/](run_logs/reports/).

## 2. Проверка до placement: `check_timing`

Отчёт: [run_logs/reports/init/check_timing.rpt](run_logs/reports/init/check_timing.rpt).

| Замечание | Количество | Разбор |
| --- | --- | --- |
| `ideal_clock_waveform` | 1 | Clock `clk` идеальный, потому что тактовая сеть ещё не построена. До CTS это ожидаемо, после CTS clock становится propagated. |
| `no_drive` | 36 | Для входных портов (`clk`, `rst_n`, `clear`, `valid_in`, `data_in[31:0]`) не задан драйвер (`set_driving_cell`), поэтому инструмент считает, что вход переключается идеальным фронтом. Оставлено намеренно: внешняя логика блока неизвестна, SDC взят из лабораторной №2 без изменений, а запас по setup велик (2,855 нс). В реальном проекте в SDC добавили бы `set_driving_cell` на входы и `set_load` на выходы. |

Clocks: один `clk`, период 10 нс, фронты 0 / 5 нс ([report_clocks.rpt](run_logs/reports/init/report_clocks.rpt)). Unconstrained-путей и регистров без clock нет.

## 3. Результаты по этапам

Сводки `time_design`, view `typ`, группа `all`:

| Этап | Setup WNS, нс | Hold WNS, нс | TNS | Нарушающих путей | Ячеек | Площадь ячеек, мкм² | Плотность | Мощность, мВт |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| prePlace | 3,707 | 0,126 | 0 | 0 | 725 | 10 995 | 43,3 % | 0,603 |
| place | 2,900 | 0,140 | 0 | 0 | 725 | 10 995 | 43,3 % | 0,754 |
| CTS (+14 tie, +2 CTS-буфера) | 2,909 | 0,130 | 0 | 0 | 741 | 11 188 | 44,1 % | 0,842 |
| Route | 2,855 | 0,129 | 0 | 0 | 741 | 11 188 | 44,1 % (без fillers) | 0,843 |
| Итоговый STA после `extract_rc` | 2,855 | 0,122 | 0 | 0 | | | | |

Источники: `R.<stage>.summary.rpt`, `R.<stage>_hold.summary.rpt`, `report_area.rpt`, `report_power.rep` в [run_logs/reports/](run_logs/reports/), итог — [run_logs/reports/sta/](run_logs/reports/sta/).

Что изменилось на этапах:

- **Placement.** Setup slack снизился с 3,707 до 2,900 нс: появились оценочные длины соединений и их RC. Число ячеек не изменилось.
- **Tie-ячейки.** После placement вставлено 14 `sg13g2_tiehi` (по 8 выводов `RESET_B` на ячейку).
- **CTS.** Добавлено 2 буфера clock `CTS_ccl_a_buf_00001/2` (`sg13g2_buf_16`, по 56 приёмников). Clock стал propagated. Skew 0,012 нс (цель 0,117 нс), insertion delay 0,103 … 0,116 нс.
- **Routing.** Общая длина проводников 29 058 мкм (Metal1 698, Metal2 7 301, Metal3 8 821, Metal4 12 059, Metal5 179), 4 653 vias. Вставлено 2 936 filler/decap-ячеек (1 628 `decap_4` + 1 308 `fill_1`). Congestion: hotspot 0,00 — перегруженных областей нет. После трассировки и экстракции RC slack уменьшился на 0,054 нс (2,909 → 2,855).

Мощность после routing ([report_power.rep](run_logs/reports/Route/report_power.rep)): 0,843 мВт — внутренняя 77,2 %, переключения 22,7 %, утечка 0,1 %. 66 % потребляют триггеры.

Снимки этапов, сделанные flow (`*_Screenshot_{place,clock,cells}_mode.gif`), и снимок GUI после routing:

| Placement | CTS (тактовая сеть) | Routing |
| --- | --- | --- |
| ![place](run_logs/reports/place/R.place_Screenshot_place_mode.gif) | ![cts](run_logs/reports/Clock_tree_synthesis/R.Clock_tree_synthesis_Screenshot_clock_mode.gif) | ![route](run_logs/reports/Route/R.Route_Screenshot_place_mode.gif) |

![GUI после routing](run_logs/screens/01_route_full.png)

## 4. Разбор путей `report_timing`

### 4.1. Худший setup-путь

Отчёт: [run_logs/reports/final/timing_late.rpt](run_logs/reports/final/timing_late.rpt).

| Поле | Значение |
| --- | --- |
| Тип проверки | Setup (late), view `typ`, группа `clk` |
| Startpoint | входной порт `data_in[0]` (R) |
| Endpoint | `summator_reg[10]/D` (R), `sg13g2_dfrbp_1` |
| Launch | фронт 0 нс + input delay 2,000 нс |
| Data path | 5,014 нс: 32-разрядная цепочка переноса сумматора `add_35_33_*` (чередование `o21ai` / `a21oi`), затем `g7781` (`and2`) → `FE_DBTC4_n_0` (`inv_1`, fanout 32, задержка 0,384 нс) → `g7349` (`nand2`) |
| Arrival time | 2,000 + 5,014 = 7,014 нс |
| Capture clock | фронт 10,000 нс, source latency −0,110, через `CTS_ccl_a_buf_00001`: приход к CLK 9,998 нс |
| Setup триггера | 0,129 нс |
| Required time | 9,998 − 0,129 = 9,869 нс |
| Slack | 9,869 − 7,014 = **+2,855 нс** — условие setup выполнено |

Основную задержку даёт цепочка переноса (~4,3 нс). Самый медленный отдельный участок — инвертор `FE_DBTC4_n_0` с fanout 32: его выходной фронт 0,476 нс. Соседний путь в `summator_reg[11]` (slack 2,877 нс) идёт через тот же инвертор; он выбран для ECO.

### 4.2. Худший hold-путь

Отчёт: [run_logs/reports/final/timing_early.rpt](run_logs/reports/final/timing_early.rpt).

| Поле | Значение |
| --- | --- |
| Тип проверки | Hold (early), view `typ` |
| Startpoint | `data_in[3]` (F), input delay min 0 |
| Endpoint | `max_reg[3]/D` (F) |
| Путь | `g7443` (`a22oi_1`) → `g7393` (`inv_1`) → D; arrival 0,103 нс |
| Capture clock | фронт 0 нс, через `CTS_ccl_a_buf_00002`: 0,001 нс |
| Hold триггера | −0,021 нс → required time −0,019 нс |
| Slack | 0,103 − (−0,019) = **+0,122 нс** — условие hold выполнено |

## 5. Физические проверки

| Проверка | Результат | Отчёт |
| --- | --- | --- |
| `check_place` | Unplaced = 0, нарушений размещения нет | журнал, строки после `check_place` |
| `check_connectivity -type all` | «Found no problems or warnings» | [connectivity.rpt](run_logs/reports/final/connectivity.rpt) |
| `check_drc -check_only all` | «No DRC violations were found» | [drc.rpt](run_logs/reports/final/drc.rpt) |
| max_cap / max_tran | 0 нарушений | [sta.summary.rpt](run_logs/reports/sta/sta.summary.rpt) |
| max_fanout | **9 цепей** (11 с учётом clock) превышают лимит 8 (худшие: clock-буфер, 56; `n_62`, 38) | [sta.fanout.rpt](run_logs/reports/sta/sta.fanout.rpt) |

### Найденные замечания

1. **max_fanout.** Цепи управления, общие для всех 32 разрядов регистра (`n_62`, `n_50`, `n_48`, `n_3`, `FE_DBTN*`), имеют fanout 32–38. Временные проверки выполнены, поэтому это не нарушение setup/hold, но правило DRV не выполнено. Исправить можно буферизацией этих цепей (`opt_design -post_route -drv` или ECO). Для clock-буферов fanout 56 — результат CTS, его контролируют skew и transition, они в норме.
2. **RESET_B триггеров подключён к константе (исправлено).** RTL использует синхронный сброс, поэтому синтез поставил триггеры `sg13g2_dfrbp_1` и подключил их асинхронный вход `RESET_B` к `1'b1` (все 112 триггеров). В первом запуске (09.11) tie-ячеек не было, и эти выводы в топологии оставались физически неподключёнными; Innovus выдавал предупреждения `IMPDB-2136`, а `check_connectivity` их не показывал. В [flow.innovus.impl.tcl](flow_scripts/flow.innovus.impl.tcl) после placement добавлен `add_tieoffs` (`sg13g2_tiehi`/`sg13g2_tielo`, не более 8 выводов на ячейку) с проверкой результата. В новом запуске вставлено 14 `sg13g2_tiehi`, все 112 выводов подключены к цепям `LTIEHI_*_NET`. Оставшиеся `IMPDB-2136` в журнале выдаются при загрузке netlist, до `add_tieoffs`.
3. Остальные предупреждения: `IMPVL-159` — в LEF есть выводы VDD/VSS, которых нет в Liberty (норма для стандартной библиотеки); `IMPEXT-6197` — в RC corner не задан ни cap table, ни QRC tech file, поэтому экстракция использует удельные R/C слоёв из LEF (точность ниже, для учебного сравнения достаточно); `IMPSP-9025` — в проекте нет scan-цепей; `NRIF-95`, `IMPTR-210x` — сообщения трассировщика о шаге дорожек. На результат они не влияют.

## 6. Сохранённые базы и экспорт

Базы Innovus в `run/innovus_impl/db/` (в git не добавлены):

`DB.blockB.prePlace.enc`, `DB.blockB.place.enc`, `DB.blockB.Clock_tree_synthesis.enc`, `DB.blockB.Route.enc`, `DB.blockB.final.enc`.

Открыть: `make innovus.debug` (по умолчанию `ENV_DB` = `DB.blockB.Route.enc`, другую базу можно передать `make innovus.debug ENV_DB=<путь>`); скрипт отладки выполняет `read_db` и `gui_show`.

Экспорт в `run/innovus_impl/out/` (шесть сдаваемых файлов скопированы в [run_logs/outputs/](run_logs/outputs/)):

| Файл | Назначение |
| --- | --- |
| `blockB.lef` | Абстракт блока: размеры, пины, препятствия до Metal5. Нужен для размещения блока на верхнем уровне. |
| `blockB.gds` | Полная геометрия топологии. Для сборки кристалла и signoff DRC/LVS. |
| `blockB_typ.lib` | Временная модель блока (ETM) для view `typ`. Для STA на верхнем уровне. |
| `blockB.typ.spef.gz` | Паразитные R и C соединений, RC corner `typ`. Для расчёта задержек во внешнем STA. |
| `blockB.v` | Итоговый netlist с CTS-буферами и tie-ячейками. Для LEC, моделирования, LVS. |
| `blockB.sdf` | Рассчитанные задержки ячеек и цепей. Для моделирования с задержками. |
| `blockB.def.gz` | Дополнительно: размещение и трассировка в текстовом виде. |

Все файлы выгружены в одном запуске из одного состояния (после `extract_rc` и итогового STA).

## 7. Ответы на основные вопросы

1. **Placement** — расстановка стандартных ячеек по рядам core с учётом связей и timing. Затем легализация (нет перекрытий, ячейки в рядах) и оптимизация: смена размеров ячеек, буферы. У нас 725 ячеек заняли 43 % площади core.
2. **CTS** строит тактовую сеть от порта `clk` до всех 112 триггеров так, чтобы clock приходил почти одновременно (skew 12 пс). В схеме появляются буферы clock (у нас 2 × `buf_16`), clock становится propagated.
3. **Routing** — прокладка реальных проводников и vias по слоям металла с соблюдением правил. После него вставляются fillers и выполняется экстракция RC.
4. **Setup** — данные успевают установиться до фронта захвата; **hold** — не меняются слишком рано после фронта. Slack — запас: положительный означает, что условие выполнено, отрицательный — нарушение. Формулы: setup `required − arrival`, hold `arrival − required`.
5. **База** сохраняет полное состояние проекта, из неё можно продолжить работу (ECO, отладка) без повторного маршрута. **Отчёты** фиксируют результат каждого этапа. Открыть: `make innovus.debug` с нужным `ENV_DB`.
6. См. таблицу в разделе 6.
7. См. раздел 4.1: startpoint `data_in[0]`, endpoint `summator_reg[10]/D`, view `typ`, arrival 7,014 нс, required 9,869 нс, slack +2,855 нс ≥ 0 — условие выполнено.
8. `time_design` даёт сводку по группам путей (all / reg2reg / default) отдельно для setup и `-hold`. **WNS** — худший slack, **TNS** — сумма отрицательных slack, **Violating Paths** — число нарушающих endpoints. Сводка показывает состояние всего проекта, а `report_timing` — разбор одного пути по ячейкам.

## 8. Задание на «5» (ECO)

### 8.1. Порядок эксперимента

Все шаги выполнены в `run/innovus_debug` командами из [flow_scripts/eco.tcl](flow_scripts/eco.tcl). После каждого изменения процедура `eco_finish` выполняет: `place_detail -eco true` → `check_place` → `route_eco` → `add_fillers` → `check_connectivity` / `check_drc` → `reset_parasitics` + `extract_rc` → `time_design -post_route` (setup и hold) → `report_timing` выбранного пути → `write_db`. Перед изменением fillers удаляются (`delete_filler`), чтобы освободить место.

| Шаг | Исходная база | Команда | Итоговая база | Отчёты |
| --- | --- | --- | --- | --- |
| 0. Исходное состояние | `run/innovus_impl/db/DB.blockB.Route.enc` | `write_db` (копия) | `DB.blockB.pre_eco.enc` | [eco/baseline](run_logs/reports/eco/baseline/) |
| 1. Вставка буфера | `DB.blockB.pre_eco.enc` | `eco_add_repeater -cells sg13g2_buf_4 -pins g7350__5107/A` | `DB.blockB.ECO.insert_buf4_01.enc` | [eco/insert_buf4_01](run_logs/reports/eco/insert_buf4_01/) |
| 2. Удаление буфера | `DB.blockB.ECO.insert_buf4_01.enc` | `eco_delete_repeater -insts FE_ECOC0_FE_DBTN4_n_0` | `DB.blockB.ECO.delete_buf4_01.enc` | [eco/delete_buf4_01](run_logs/reports/eco/delete_buf4_01/) |
| 3. Замена ячейки | состояние после шага 2 | `eco_update_cell -insts FE_DBTC4_n_0 -cells sg13g2_inv_4` | `DB.blockB.ECO.resize_inv4_01.enc` | [eco/resize_inv4_01](run_logs/reports/eco/resize_inv4_01/) |

Базы — в `run/innovus_debug/db/`. Журналы: [шаг 1](run_logs/logs/innovus_eco_step1.log), [шаги 2–3](run_logs/logs/innovus_eco_steps23.log).

Исследуемый путь: `data_in[0]` → `summator_reg[11]/D`, view `typ`, setup (late). Это тот же путь сумматора, что в разделе 4.1, в соседний разряд. Буфер вставлен перед одним потребителем сети `FE_DBTN4_n_0` (fanout 32) — входом `A` элемента `g7350__5107` (`nand2_1`). Для замены выбран инвертор `FE_DBTC4_n_0` (`inv_1` → `inv_4`): у него наибольшая задержка на пути.

### 8.2. Результаты

Выбранный путь (`report_timing -from data_in[0] -to summator_reg[11]/D`):

| Параметр | 0. Исходный | 1. Вставка `buf_4` | 2. Удаление | 3. `inv_1` → `inv_4` |
| --- | --- | --- | --- | --- |
| `g7781` (`and2_1`): задержка, нс | 0,097 | 0,097 | 0,097 | **0,130** |
| `FE_DBTC4_n_0`: ячейка | `inv_1` | `inv_1` | `inv_1` | `inv_4` |
| `FE_DBTC4_n_0`: входной фронт, нс | 0,046 | 0,046 | 0,046 | 0,079 |
| `FE_DBTC4_n_0`: задержка, нс | 0,387 | 0,388 | 0,388 | **0,157** |
| `FE_ECOC0_FE_DBTN4_n_0` (`buf_4`): задержка, нс | — | 0,187 | — | — |
| Фронт на входе `g7350/A`, нс | 0,476 | **0,040** | 0,477 | 0,152 |
| `g7350` (`nand2_1`): задержка, нс | 0,094 | 0,035 | 0,094 | 0,062 |
| Setup триггера, нс | 0,124 | 0,115 | 0,124 | 0,115 |
| Data path, нс | 4,994 | 5,124 | 4,995 | 4,765 |
| **Slack пути, нс** | **2,877** | **2,757** (−0,120) | **2,876** (−0,001) | **3,116** (+0,239) |
| Hold slack пути, нс | 1,413 | 1,413 | 1,413 | 1,413 |

Весь проект (`time_design -post_route`, view `typ`):

| | 0. Исходный | 1. Вставка | 2. Удаление | 3. Замена |
| --- | --- | --- | --- | --- |
| Setup WNS, нс | 2,855 | 2,757 | 2,854 | 3,106 |
| Hold WNS, нс | 0,122 | 0,122 | 0,122 | 0,122 |
| TNS / нарушающих путей | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Плотность | 44,09 % | 44,14 % | 44,09 % | 44,11 % |
| `check_drc` / `check_connectivity` | чисто | чисто | чисто | чисто |

Снимки пути (`show_path`: цепи пути — жёлтые, ячейки — красные, вставленный буфер — голубой):

| Исходный | После вставки | После удаления | После замены |
| --- | --- | --- | --- |
| ![pre](run_logs/screens/02_path_pre_eco.gif) | ![insert](run_logs/screens/03_path_insert.gif) | ![delete](run_logs/screens/04_path_delete.gif) | ![resize](run_logs/screens/05_path_resize.gif) |

### 8.3. Выводы

1. **Вставка буфера ухудшила путь на 0,120 нс.** Буфер `buf_4` разгрузил вход `g7350`: фронт стал 0,040 нс вместо 0,476, задержка `nand2` упала с 0,094 до 0,035 нс, setup триггера — с 0,124 до 0,115 нс. Но сам буфер добавил 0,187 нс, а инвертор `inv_1` по-прежнему тянет 32 нагрузки, и его задержка не изменилась. Буфер перед одним потребителем помогает только этому потребителю, а сумма задержек выросла. Худший путь проекта сменился: им стал изменённый путь (WNS 2,855 → 2,757).
2. **Удаление вернуло исходную связность.** `FE_DBTN4_n_0` снова напрямую ведёт к `g7350/A`, задержки совпадают с исходными с точностью 1 пс. Разница в 0,001 нс — от другой геометрии проводника после `route_eco`.
3. **Замена `inv_1` → `inv_4` улучшила путь на 0,239 нс.** Более сильный инвертор быстрее перезаряжает ёмкость 32 нагрузок: его задержка 0,387 → 0,157 нс, выходной фронт 0,476 → 0,152 нс, поэтому ускорился и следующий `nand2` (0,094 → 0,062 нс). Обратная сторона: входная ёмкость `inv_4` больше, и предыдущий каскад `g7781` (`and2_1`) стал медленнее (0,097 → 0,130 нс, его выходной фронт 0,046 → 0,079 нс). Выигрыш больше потерь, а улучшились все 32 пути через эту сеть, поэтому WNS проекта вырос до 3,106 нс.
4. Hold на выбранном пути (1,413 нс) и hold WNS (0,122 нс) не изменились: короткий путь в `max_reg[3]` не проходит через изменённые ячейки.

### 8.4. Ответы на дополнительные вопросы

1. **X1, X2, X4** — одна логическая функция, разная ширина транзисторов. Вариант X4 даёт больший выходной ток и быстрее перезаряжает нагрузку (меньше задержка и фронт при большом fanout), но имеет большую площадь, входную ёмкость и утечку. Пример — шаг 3: `inv_4` ускорил себя и следующий каскад, но замедлил предыдущий.
2. `eco_add_repeater` вставляет буфер (или пару инверторов) в сеть перед указанными выводами-приёмниками и делит сеть на две. `eco_delete_repeater` удаляет буфер и соединяет его входную и выходную сети обратно. `eco_update_cell` меняет библиотечную ячейку экземпляра на другую с совместимыми выводами, не меняя связей. Все три команды меняют только netlist; размещение и трассировку затем доделывают `place_detail -eco` и `route_eco`.
3. **RC-параметры** — сопротивление проводников и vias и ёмкость проводников на землю и на соседей. Они задают задержку соединений и фронты сигналов. **RC corner** задаёт технологический угол (толщины, ширины, диэлектрик, температуру) и файл экстракции (QRC tech / cap table), по которому эти значения рассчитываются, а также масштабные коэффициенты R/C. У нас один corner `typ` (25 °C, коэффициенты 1, без QRC/cap table).
4. **MMMC** (multi-mode multi-corner) позволяет анализировать проект сразу в нескольких режимах и технологических углах. Основные объекты: `library_set` (Liberty-файлы), `opcond` (процесс, напряжение, температура), `rc_corner`, `timing_condition`, `delay_corner` (условия + RC), `constraint_mode` (SDC), `analysis_view` (constraint mode + delay corner), и выбор views для setup и hold. У нас один view `typ` для обоих.
5. **Временной путь** — цепочка от точки запуска данных до точки захвата через комбинационную логику. Начинается на входном порту или clock-выводе триггера (выход Q), заканчивается на входе данных триггера (D) или выходном порту.
6. **Буфер** — неинвертирующий элемент, повторяющий сигнал. Используется, чтобы разгрузить драйвер с большим fanout или длинной линией, улучшить фронт, разделить критичные и некритичные нагрузки, исправить hold (добавить задержку) и строить тактовое дерево.
7. **Congestion** — нехватка дорожек трассировки в области, когда требуется больше соединений, чем помещается. Приводит к обходным маршрутам (больше задержка и ёмкость), DRC-нарушениям или неразведённым цепям. Лечится снижением плотности, перераспределением ячеек, изменением floorplan. У нас hotspot 0,00 при плотности 44 %.
8. **Мощность** складывается из внутренней (перезаряд внутренних узлов ячейки и сквозной ток при переключении), мощности переключения (перезаряд ёмкости нагрузки и проводников, ∝ C·V²·f·α) и утечки (статические токи). У нас 77 % / 23 % / 0,1 %.
9. **`check_timing`** проверяет полноту ограничений до анализа: нет ли триггеров без clock, неограниченных путей, входов без input delay или драйвера (`no_drive`), идеальных или неверно заданных clocks, комбинационных петель. Без этого STA может показать «хорошие» числа, потому что часть путей не проверяется.
10. **Filler cells** заполняют промежутки между ячейками в рядах, чтобы не рвались шины питания и слои well/implant (иначе DRC). **Decap cells** — fillers с конденсатором между VDD и VSS: дополнительно сглаживают провалы питания при переключениях. Ставятся после размещения, у нас 1 628 `decap_4` и 1 308 `fill_1`.

### 8.5. Как повторить

```bash
make innovus.debug                    # открыть DB.blockB.Route.enc
# в консоли Innovus: шаг 1 (в eco.tcl раскомментировать блок 1, закомментировать 2 и 3)
source $::env(FLOW_DIR)/show_path.tcl
source $::env(FLOW_DIR)/eco.tcl
```

```bash
# шаги 2 и 3 из базы после вставки (в eco.tcl они уже включены)
make innovus.debug ENV_DB=$PWD/run/innovus_debug/db/DB.blockB.ECO.insert_buf4_01.enc
```

Базовая копия (`pre_eco`) пишется только один раз. Если загружен `show_path.tcl`, `eco_finish` сам сохраняет снимок пути `reports/path_<шаг>.gif`.
