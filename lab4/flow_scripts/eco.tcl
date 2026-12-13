#  _____ ____ ___
# | ____/ ___/ _ \   Grade-5 ECO experiments (lab4 §7.2)
# |  _|| |  | | | |  Run AFTER opening the post-route DB interactively:
# | |__| |__| |_| |    make innovus.debug   (no ENV_DESIGN override: Makefile sets blockB)
# |_____\____\___/   then:  source $::env(FLOW_DIR)/eco.tcl  (or paste block-by-block)
#
# Reference recipe: README.extra.md §5.4.

# ---- Experiment parameters (blockB, worst setup path) -----------------------
# Names checked against the Dec 13 route DB; after re-running impl, check them against
# reports/final/timing_late.rpt before sourcing.
set eco_view     typ
set eco_start    {data_in[0]}         ;# startpoint: input port
set eco_end      {summator_reg[11]/D} ;# endpoint
set eco_sink_pin {g7350__5107/A}      ;# nand2 input on the path, driven by FE_DBTN4_n_0 (fanout 32)
set eco_ins_cell sg13g2_buf_4         ;# inserted non-inverting buffer
set eco_inst2    FE_DBTC4_n_0         ;# sg13g2_inv_1 on the path, largest delay (0.387 ns)
set eco_new_cell sg13g2_inv_4         ;# same function (inverter), higher drive

# ---- Common finish: place -> route -> fillers -> checks -> RC -> timing -----
# Runs the full physical close + signoff for one experiment and saves its DB.
proc eco_finish {tag} {
    global eco_start eco_end eco_view
    set rdir ./reports/ECO.$tag
    file mkdir $rdir ./db
    place_detail -eco true
    check_place
    route_eco
    add_fillers -base_cells $::env(ENV_FILLER_CELLS) -prefix FILLER
    check_place
    check_connectivity -type all      -out_file $rdir/connectivity.rpt
    check_drc          -check_only all -out_file $rdir/drc.rpt
    reset_parasitics
    extract_rc
    time_design -post_route -report_only -expanded_views       -report_dir $rdir -report_prefix setup
    time_design -post_route -report_only -expanded_views -hold -report_dir $rdir -report_prefix hold
    report_timing -from $eco_start -to $eco_end -view $eco_view -late  -path_type full_clock > $rdir/path_late.rpt
    report_timing -from $eco_start -to $eco_end -view $eco_view -early -path_type full_clock > $rdir/path_early.rpt
    write_db ./db/DB.[get_db current_design .name].ECO.$tag.enc
    # path picture for the report, when show_path.tcl was sourced first
    if {[info commands show_path] ne ""} { show_path $eco_start $eco_end ./reports/path_$tag.gif }
    puts "ECO '$tag' done. Reports: $rdir  DB: ./db/DB.[get_db current_design .name].ECO.$tag.enc"
}

# ---- 0. Baseline checkpoint (save ONCE, before the first edit) -------------
# skipped when it already exists, so re-sourcing from an ECO DB keeps the true baseline
set eco_base_db ./db/DB.[get_db current_design .name].pre_eco.enc
if {![file exists $eco_base_db]} {
    file mkdir ./db ./reports/ECO.baseline
    write_db $eco_base_db
    report_timing -from $eco_start -to $eco_end -view $eco_view -late  -path_type full_clock > ./reports/ECO.baseline/path_late.rpt
    report_timing -from $eco_start -to $eco_end -view $eco_view -early -path_type full_clock > ./reports/ECO.baseline/path_early.rpt
    if {[llength [get_pins $eco_sink_pin]] == 0} { error "ECO pin not found: $eco_sink_pin" }
}
if {[llength [get_db insts $eco_inst2]] == 0} { error "ECO instance not found: $eco_inst2" }

# ---- ECO mode (safe: honor design protections; defer place/timing) ---------
set_db eco_honor_dont_touch          true
set_db eco_honor_dont_use            true
set_db eco_honor_fixed_status        true
set_db eco_honor_fixed_wires         true
set_db eco_inherit_net_attribute     true
set_db eco_check_logical_equivalence true
set_db eco_refine_place              false
set_db eco_update_timing             false
set_db eco_prefix ECO

# ---- 1. Insert a non-inverting buffer --------------------------------------
# Done (open DB.blockB.pre_eco.enc to repeat): created FE_ECOC0_FE_DBTN4_n_0
# delete_filler -prefix FILLER
# eco_add_repeater -cells $eco_ins_cell -pins $eco_sink_pin
# eco_finish insert_buf4_01

# ---- 2. Delete that buffer -------------------------------------------------
# Run from DB.blockB.ECO.insert_buf4_01.enc (instance created in step 1):
set eco_inst FE_ECOC0_FE_DBTN4_n_0
delete_filler -prefix FILLER
eco_delete_repeater -insts $eco_inst
eco_finish delete_buf4_01

# ---- 3. Resize a cell to another drive (same logic function) ---------------
# inv_1 -> inv_4 on FE_DBTC4_n_0 (set above), continues from the step-2 state:
delete_filler -prefix FILLER
eco_update_cell -insts $eco_inst2 -cells $eco_new_cell
eco_finish resize_inv4_01

# ---- After the series: restore auto place/timing for ad-hoc edits ----------
# set_db eco_refine_place  true
# set_db eco_update_timing true
