# ============================================================
# Lab 5: Voltus GUI IR map of a saved rail result, rails only
# ============================================================
# Run through flow_scripts/voltus_gui_shots.sh <A|B> <static|dynamic>.
# gui_write_picture renders just the layout canvas at a fixed size, so the
# rails come out large and the colour scale is the compact in-canvas legend.

read_db -physical_data $::env(SHOT_DB)
gui_show
read_power_rail_results -power_db $::env(SHOT_POWER_DB) -rail_directory $::env(SHOT_STATE)

# Rails only: hide signal wires, cells, rows, tracks and pins
foreach l {node_net node_inst node_cell node_blockage node_row node_track pinObj instName} {
    set_layer_preference $l -is_visible 0
}
gui_set_power_rail_display -plot ir -legend ne
gui_set_power_rail_display -enable_voltage_sources true

# Die is 75 x 100 um; the extra 10 um on the right hold the legend. 20 px/um.
gui_zoom -rect {-1 -1 85 101}
gui_write_picture $::env(SHOT_OUT)/ir.png -format png -width 1720 -height 2040
puts "SNAP ir"
exit
