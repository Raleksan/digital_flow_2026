if {[catch {
    set level $::env(LAB3_FP_LEVEL)
    if {$level ni {4 5}} {
        error "LAB3_FP_LEVEL must be 4 or 5"
    }
    if {![file readable $::env(ENV_NETLIST)]} {
        error "Cannot read synthesized netlist: $::env(ENV_NETLIST)"
    }
    if {$level == 5 && ![file readable processing_unit_floorplan_4.fp]} {
        error "Missing processing_unit_floorplan_4.fp from the first stage of make innovus.fp5"
    }

    source [file join $::env(FLOW_DIR) steps.innovus.tcl]
    user_init_design
    if {$level == 4} {
        write_floorplan processing_unit_import.fp
    } else {
        read_floorplan processing_unit_floorplan_4.fp
    }
    source [file join $::env(FLOW_DIR) floorplan_${level}.tcl]
} message options]} {
    puts stderr [dict get $options -errorinfo]
    exit 1
}

exit 0
