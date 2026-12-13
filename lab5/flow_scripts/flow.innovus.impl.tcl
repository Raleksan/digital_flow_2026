
#  ___       _ _   
# |_ _|_ __ (_) |_ 
#  | || '_ \| | __|
#  | || | | | | |_ 
# |___|_| |_|_|\__|

source $::env(FLOW_DIR)/steps.innovus.tcl
source $::env(FLOW_DIR)/floorplan_pdn.tcl

file mkdir ./db ./reports ./out ./reports/final

user_init_design
global_net
# Floorplan, pins and power grid variant $::env(ENV_PDN) built from Tcl
user_create_floorplan

check_timing -verbose > ./reports/final/check_timing_init.rpt

user_preplace
user_place
user_clock_tree_synthesis
# The supplied flow never fixes hold: min input delay 0 gives small hold
# violations on in->reg paths, so fix them once the clock is propagated
opt_design -post_cts -hold
user_route

user_extract_rc
user_sta

# Final checks on the routed design
check_place ./reports/final/check_place.rpt
check_connectivity -type all -out_file ./reports/final/connectivity.rpt
check_connectivity -nets {VDD VSS} -type special -ignore_dangling_wires \
    -out_file ./reports/final/pg_connectivity.rpt
check_drc -out_file ./reports/final/drc.rpt
report_power -out_file ./reports/final/innovus_power.rpt
user_report_pdn ./reports/final/pdn_summary.rpt

user_write_def
user_write_spef

gui_show
gui_fit
write_to_gif ./reports/final/route_$::env(ENV_PDN).gif

if {[info exists ::env(ENV_BATCH)] && $::env(ENV_BATCH)} { exit }
