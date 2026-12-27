# The marker is relative so a complete run directory can be moved together.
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
