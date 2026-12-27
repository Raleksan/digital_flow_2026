source $::env(FLOW_DIR)/steps.innovus.tcl

file mkdir ./db ./reports
user_init_design
user_read_floorplan
check_connectivity -nets {VDD VSS} -type special -out_file ./reports/pg_connectivity.rpt
check_drc -out_file ./reports/pg_drc.rpt
write_db ./db/DB.$::env(ENV_DESIGN).Floorplan.enc

if {$::env(ENV_BATCH)} { exit }
gui_show
gui_fit
