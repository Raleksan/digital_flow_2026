#######################################################
#                                                     
#  Voltus IC Power Integrity Solution Command Logging File                     
#  Created on Mon Dec 28 02:53:44 2026                
#                                                     
#######################################################

#@(#)CDS: Voltus IC Power Integrity Solution v23.10-p001_1 (64bit) 11/29/2023 19:09 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: NanoRoute 23.10-p001_1 NR231114-2051/23_10-UB (database version 18.20.618) {superthreading v2.20}
#@(#)CDS: AAE 23.10-p001 (64bit) 11/29/2023 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: CTE 23.10-p002_1 () Nov 19 2023 21:41:46 ( )
#@(#)CDS: SYNTECH 23.10-p001_1 () Nov 17 2023 11:21:41 ( )
#@(#)CDS: CPE v23.10-p002

#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/flow.voltus.dynamic.tcl (pre)
set mode dynamic
#@ source $::env(FLOW_DIR)/voltus_analysis.tcl
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/voltus_analysis.tcl (pre)
set kind [string toupper $mode]
set POWER_DIR $::env(VOLTUS_${kind}_POWER_DIR)
set RAIL_DIR $::env(VOLTUS_${kind}_RAIL_DIR)
set DESIGN_DB $::env(VOLTUS_DESIGN_DB)
set SPEF_FILE $::env(VOLTUS_SPEF_FILE)
set PGV_FILE $::env(VOLTUS_PGV_LIBRARY)
set ANALYSIS_VIEW $::env(VOLTUS_ANALYSIS_VIEW)
set RC_CORNER $::env(VOLTUS_RC_CORNER)
set VOLTAGE $::env(VOLTUS_VOLTAGE)
set TEMPERATURE $::env(VOLTUS_TEMPERATURE)
set POWER_NET $::env(VOLTUS_POWER_NET)
set GROUND_NET $::env(VOLTUS_GROUND_NET)
file mkdir $POWER_DIR $RAIL_DIR
foreach input [list $DESIGN_DB $SPEF_FILE $PGV_FILE] {
    if {![file readable $input]} { error "Missing Voltus input: $input" }
}
foreach net {VDD VSS} {
    set path $::env(VOLTUS_${net}_PAD_FILE)
    set saved [file join $::env(INNOVUS_IMPL_RUN_DIR) in [file tail $path]]
    foreach src [list $path $saved] {
        set fd [open $src r]
        set contents($src) [read $fd]
        close $fd
    }
    if {$contents($path) ne $contents($saved)} {
        error "Source changed since innovus.impl: $path. Recheck the floorplan."
    }
}
read_db -physical_data $DESIGN_DB
read_spef -rc_corner $RC_CORNER -decoupled $SPEF_FILE
set_power_rail $POWER_NET -power -voltage $VOLTAGE -force
set_power_rail $GROUND_NET -ground
set_db power_view $ANALYSIS_VIEW
if {$mode eq "dynamic"} {
set_db power_method dynamic_vectorless
set_db power_disable_static false
set rail_options {-save_voltage_waveforms true -write_movies false}
}
set_db power_write_static_currents true
set_db power_write_db true
set_db power_db_name ${mode}_power.db
set_db power_grid_libraries [list $PGV_FILE]
set_power_output_dir $POWER_DIR
set_default_switching_activity -reset
set_switching_activity -reset
set_default_switching_activity \
    -input_activity $::env(VOLTUS_INPUT_ACTIVITY) \
    -period $::env(VOLTUS_ACTIVITY_PERIOD) \
    -clock_gates_output_ratio $::env(VOLTUS_CLOCK_GATE_RATIO)
if {$::env(ENV_DESIGN) eq "processing_unit"} {
set_switching_activity -input_port rst_n -activity 0.0 -duty 1.0
}
propagate_activity
if {$mode eq "dynamic"} {
set_dynamic_power_simulation -reset
set_dynamic_power_simulation -resolution $::env(VOLTUS_TIME_RESOLUTION)
}
set marker [file join $POWER_DIR rail_state.txt]
close [open $marker w]
set fd [open $POWER_DIR/conditions.txt w]
puts $fd [list DESIGN $::env(ENV_DESIGN)]
puts $fd [list TECHNOLOGY $::env(TECHNOLOGY)]
foreach setting {DESIGN_DB SPEF_FILE PGV_LIBRARY ANALYSIS_VIEW RC_CORNER VOLTAGE TEMPERATURE
                 INPUT_ACTIVITY ACTIVITY_PERIOD CLOCK_GATE_RATIO IR_DROP_FRACTION} {
    puts $fd [list $setting $::env(VOLTUS_$setting)]
}
foreach net {VDD VSS} {
    set path $::env(VOLTUS_${net}_PAD_FILE)
    file copy -force $path $POWER_DIR
}
close $fd
report_power -out_file ${mode}.rpt
set_rail_analysis_config -method $mode -accuracy xd \
    -analysis_view $ANALYSIS_VIEW -temperature $TEMPERATURE \
    -power_grid_libraries [list $PGV_FILE] {*}$rail_options
set_pg_nets -net $POWER_NET -voltage $VOLTAGE
set_pg_nets -net $GROUND_NET -voltage 0.0
set_rail_analysis_domain -domain_name CORE \
    -power_nets $POWER_NET -ground_nets $GROUND_NET \
    -threshold $::env(VOLTUS_IR_DROP_FRACTION)
set_power_pads -reset
set_power_pads -net $POWER_NET -format xy -file $::env(VOLTUS_VDD_PAD_FILE)
set_power_pads -net $GROUND_NET -format xy -file $::env(VOLTUS_VSS_PAD_FILE)
set currents [list $POWER_DIR/${mode}_${POWER_NET}.ptiavg $POWER_DIR/${mode}_${GROUND_NET}.ptiavg]
foreach input $currents {
    if {![file exists $input]} { error "Missing $mode current data: $input" }
}
set_power_data -reset
set_power_data -format current $currents
set previous [glob -nocomplain -types d -directory $RAIL_DIR CORE_*]
report_rail -output_dir $RAIL_DIR -type domain CORE
set created {}
foreach state [glob -nocomplain -types d -directory $RAIL_DIR CORE_*] {
    if {$state ni $previous} { lappend created $state }
}
if {[llength $created] == 1 && [file isdirectory [lindex $created 0]/Reports]} {
set fd [open $marker w]
puts $fd [file tail [lindex $created 0]]
close $fd
puts "INFO: $mode rail state: [lindex $created 0]"
}
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/voltus_analysis.tcl
if {$::env(ENV_BATCH)} {
exit 
