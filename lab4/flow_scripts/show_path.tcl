# Highlight one timing path in the Innovus GUI and save a screenshot.
# Usage (Innovus console, design DB already open):
#   source $::env(FLOW_DIR)/show_path.tcl
#   show_path {data_in[0]} {summator_reg[11]/D} ./reports/path_pre_eco.gif
# Optional 4th arg: extra instance(s) to mark in another color, e.g. the ECO buffer.

proc show_path {from to gif {mark {}}} {
    set tp [report_timing -from $from -to $to -late -collection]
    if {[llength $tp] == 0} { error "no timing path $from -> $to" }
    set pins  [get_db $tp .timing_points.pin]
    # startpoint/endpoint may be ports, which have no .inst attribute
    set insts [lsort -unique [get_db [get_db $pins -if {.obj_type == pin}] .inst]]
    set nets  [lsort -unique [get_db $pins .net]]

    # command names differ between Innovus versions/modes: use whichever exists
    set hl [lindex [concat [info commands gui_highlight] [info commands highlight]] 0]
    set cl [lindex [concat [info commands gui_clear_highlight] [info commands dehighlight]] 0]
    if {$hl eq ""} { error "no highlight command; run: info commands *highlight*" }

    gui_show
    if {$cl ne ""} { $cl -all }
    deselect_obj -all
    $hl $nets  -color yellow
    $hl $insts -color red
    if {$mark ne ""} { $hl [get_db insts $mark] -color cyan }
    # no select_obj: selection draws cyan fly-lines that hide the path
    gui_fit                                ;# whole block, path stands out in color
    # hide ordinary routing and fillers so the highlighted path stands out (same prefs as user_reports)
    set_layer_preference node_net -is_visible 0
    set_layer_preference phyCell  -is_visible 0
    write_to_gif $gif
    set_layer_preference node_net -is_visible 1
    set_layer_preference phyCell  -is_visible 1
    # no slack here: after read_db the session uses pre-route RC; take slacks from reports/ECO.*
    puts "path $from -> $to: [llength $insts] insts -> $gif"
}
