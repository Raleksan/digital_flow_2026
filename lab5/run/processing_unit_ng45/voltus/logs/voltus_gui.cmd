#######################################################
#                                                     
#  Voltus IC Power Integrity Solution Command Logging File                     
#  Created on Mon Dec 28 02:55:45 2026                
#                                                     
#######################################################

#@(#)CDS: Voltus IC Power Integrity Solution v23.10-p001_1 (64bit) 11/29/2023 19:09 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: NanoRoute 23.10-p001_1 NR231114-2051/23_10-UB (database version 18.20.618) {superthreading v2.20}
#@(#)CDS: AAE 23.10-p001 (64bit) 11/29/2023 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: CTE 23.10-p002_1 () Nov 19 2023 21:41:46 ( )
#@(#)CDS: SYNTECH 23.10-p001_1 () Nov 17 2023 11:21:41 ( )
#@(#)CDS: CPE v23.10-p002

#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/flow.voltus.gui.tcl (pre)
#@ source $::env(FLOW_DIR)/voltus_results.tcl
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/voltus_results.tcl (pre)
proc lab5_state {mode} {
    set kind [string toupper $mode]
    set marker [file join $::env(VOLTUS_${kind}_POWER_DIR) rail_state.txt]
    if {![file isfile $marker]} { error "Missing $marker. Run make voltus.$mode first." }
    set fd [open $marker r]
    set name [string trim [read $fd]]
    close $fd
    set state [file join $::env(VOLTUS_${kind}_RAIL_DIR) $name]
    if {![string match CORE_* $name] || ![file isdirectory $state/Reports]} {
        error "No completed $mode rail state in $marker"
    }
    return $state
}
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/voltus_results.tcl
set mode $::env(MODE)
if {$mode ni {static dynamic}} {...}
set POWER_DB $::env(VOLTUS_GUI_POWER_DB)
set RAIL_STATE $::env(VOLTUS_GUI_RAIL_STATE)
if {$POWER_DB eq "" && $RAIL_STATE eq ""} {
set kind [string toupper $mode]
set POWER_DB [file join $::env(VOLTUS_${kind}_POWER_DIR) ${mode}_power.db]
set RAIL_STATE [lab5_state $mode]
}
foreach f [list $::env(VOLTUS_DESIGN_DB) $POWER_DB $RAIL_STATE/Reports] {
    if {![file exists $f]} { error "Missing GUI input: $f" }
}
puts "INFO: loading $POWER_DB with $RAIL_STATE"
read_db -physical_data $::env(VOLTUS_DESIGN_DB)
gui_show
read_power_rail_results -power_db $POWER_DB -rail_directory $RAIL_STATE
gui_fit
if {$::env(VOLTUS_GUI_PLOT) eq "ir"} {
foreach layer {node_net node_inst node_cell node_blockage node_row node_track pinObj instName} {
        set_layer_preference $layer -is_visible 0
    }
}
gui_set_power_rail_display -plot $::env(VOLTUS_GUI_PLOT) -legend ne
gui_set_power_rail_display -enable_voltage_sources true
set picture [file join $::env(VOLTUS_REPORT_DIR) [file tail $RAIL_STATE]_$::env(VOLTUS_GUI_PLOT).png]
gui_write_picture $picture -format png -width 1600 -height 2000
puts "INFO: saved $picture"
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/flow.voltus.gui.tcl
gui_pan 10.85850 -7.59900
