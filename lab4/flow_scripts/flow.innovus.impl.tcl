#  ___       _ _   
# |_ _|_ __ (_) |_ 
#  | || '_ \| | __|
#  | || | | | | |_ 
# |___|_| |_|_|\__|

file mkdir ./db ./reports ./out

source $::env(FLOW_DIR)/steps.innovus.tcl

user_init_design
user_read_floorplan
global_net

set precheck_dir ./reports/precheck
file mkdir $precheck_dir

set design_name [get_db current_design .name]
set setup_views [get_db [get_db analysis_views -if {.is_setup}] .name]
set hold_views [get_db [get_db analysis_views -if {.is_hold}] .name]

set precheck_report [open [file join $precheck_dir analysis_views.rpt] w]
puts $precheck_report "Design: $design_name"
puts $precheck_report "Setup analysis views: $setup_views"
puts $precheck_report "Hold analysis views: $hold_views"
close $precheck_report

check_timing -verbose > [file join $precheck_dir check_timing.rpt]
report_clocks -description > [file join $precheck_dir clocks.rpt]

user_preplace
user_place
user_clock_tree_synthesis
user_route
user_sta

user_write_lef TopMetal2
user_write_gds
user_write_def
user_write_lib $setup_views $hold_views
# Restoring the analysis views after ETM invalidates the extracted RC corners.
user_extract_rc
user_write_spef
user_write_netlist
user_write_sdf [lindex $setup_views 0]
write_db ./db/DB.${design_name}.final.enc
