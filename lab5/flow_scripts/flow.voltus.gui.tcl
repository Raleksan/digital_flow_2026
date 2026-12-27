source $::env(FLOW_DIR)/voltus_results.tcl

set mode $::env(MODE)
if {$mode ni {static dynamic}} { error "Choose MODE=static or MODE=dynamic" }
set POWER_DB $::env(VOLTUS_GUI_POWER_DB)
set RAIL_STATE $::env(VOLTUS_GUI_RAIL_STATE)
if {$POWER_DB eq "" && $RAIL_STATE eq ""} {
    set kind [string toupper $mode]
    set POWER_DB [file join $::env(VOLTUS_${kind}_POWER_DIR) ${mode}_power.db]
    set RAIL_STATE [lab5_state $mode]
} elseif {$POWER_DB eq "" || $RAIL_STATE eq ""} {
    error "Override both VOLTUS_GUI_POWER_DB and VOLTUS_GUI_RAIL_STATE together"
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

# Keep the GUI open for inspecting the layers, sources and dynamic waveforms.
set picture [file join $::env(VOLTUS_REPORT_DIR) [file tail $RAIL_STATE]_$::env(VOLTUS_GUI_PLOT).png]
gui_write_picture $picture -format png -width 1600 -height 2000
puts "INFO: saved $picture"
