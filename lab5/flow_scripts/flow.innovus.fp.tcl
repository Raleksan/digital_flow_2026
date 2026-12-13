
#  ___       _ _   
# |_ _|_ __ (_) |_ 
#  | || '_ \| | __|
#  | || | | | | |_ 
# |___|_| |_|_|\__|

source $::env(FLOW_DIR)/steps.innovus.tcl
source $::env(FLOW_DIR)/floorplan_pdn.tcl

file mkdir ./db ./reports ./out

user_init_design
global_net
# Floorplan, pins and power grid variant $::env(ENV_PDN) built from Tcl
user_create_floorplan

gui_show
gui_fit

if {[info exists ::env(ENV_BATCH)] && $::env(ENV_BATCH)} { exit }
