source $::env(FLOW_DIR)/steps.innovus.tcl

file mkdir ./db ./out ./reports/final
user_init_design
# Reuse the same floorplan procedure even when innovus.fp was skipped.
user_read_floorplan
report_clocks -description > ./reports/clocks.rpt
check_timing -verbose > ./reports/check_timing_init.rpt

user_preplace
user_place
user_clock_tree_synthesis
opt_design -post_cts -hold
user_route

user_extract_rc
user_sta
check_place ./reports/final/check_place.rpt
check_connectivity -type all -out_file ./reports/final/connectivity.rpt
check_connectivity -nets {VDD VSS} -type special -out_file ./reports/final/pg_connectivity.rpt
check_drc -out_file ./reports/final/drc.rpt
user_check_sources ./reports/final/sources.rpt

# No physical changes between the two exports.
user_write_def
user_write_spef
write_db $::env(ENV_DB)

if {$::env(ENV_BATCH)} { exit }
gui_show
gui_fit
