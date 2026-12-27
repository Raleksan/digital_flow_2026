# Run with tclsh via make voltus.summary. No Cadence license needed.
source $::env(FLOW_DIR)/voltus_results.tcl

proc lab5_read {path} {
    set fd [open $path r]
    set data [read $fd]
    close $fd
    return $data
}

proc lab5_summary {mode design fraction} {
    set state [lab5_state $mode]
    set kind [string toupper $mode]
    set power $::env(VOLTUS_${kind}_POWER_DIR)
    set rpt [lab5_read $power/${mode}.rpt]
    set result [list "$mode  [file tail $state]"]
    set identified 0
    foreach line [split $rpt "\n"] {
        if {[regexp -nocase {^\s*\*?\s*Design\s*:\s*(\S+)} $line -> name]} {
            set name [string trim $name {"}]
            if {$name ne $design} { error "$mode power report is for $name, expected $design" }
            set identified 1
        }
        if {[regexp {Power Units =|^Total (Internal |Switching |Leakage )?Power:|^Clock( Period)?:} $line]} {
            lappend result [string trim $line]
        }
    }

    # ELAPSE_EIV spans the simulation, including cells without a switching window.
    if {$mode eq "dynamic"} {
        set suffix worst
        set field ELAPSE_EIV
    } else {
        set suffix avg
        set field DIV
    }
    set file $state/Reports/VDD_VSS.$suffix.iv
    set iv [lab5_read $file]
    set count 0
    set violations 0
    set minV Inf
    foreach line [split $iv "\n"] {
        set fields [regexp -all -inline {\S+} $line]
        switch -- [lindex $fields 0] {
            DESIGN {
                set name [string trim [lindex $fields 1] {"}]
                if {$name ne $design} { error "$file is for $name, expected $design" }
                set identified 1
            }
            NOMINAL_VOLTAGE {
                set vnom [lindex $fields 1]
                set limit [expr {$vnom * (1.0 - $fraction)}]
            }
            INSTANCE_COUNT { set expected [lindex $fields 1] }
            INST_NAME {
                set col [lsearch -exact $fields $field]
                if {$col < 0} { error "Missing $field in $file" }
                incr col
            }
            "-" {
                lassign [lrange $fields $col end] vcell vdd vss
                foreach v [list $vcell $vdd $vss] {
                    if {![string is double -strict $v]} { error "Check connectivity: $line" }
                }
                if {abs($vcell - ($vdd - $vss)) > 0.00002} { error "Inconsistent voltages: $line" }
                incr count
                if {$vcell < $limit - 1e-9} { incr violations }
                if {$vcell < $minV} {
                    set minV $vcell
                    set worst [lindex $fields 1]
                    set drop [expr {1000 * ($vnom - $vdd)}]
                    set rise [expr {1000 * $vss}]
                }
            }
        }
    }
    if {!$identified} { error "Cannot identify the design in the $mode power or rail reports" }
    if {!$count || $count != $expected} { error "Incomplete instance data in $file ($count rows)" }
    lappend result "Worst cell ($field): $worst" \
        [format "VDD-VSS %.5f V, loss %.2f mV (VDD drop %.2f mV, VSS rise %.2f mV)" \
            $minV [expr {1000 * ($vnom - $minV)}] $drop $rise] \
        [format "Cells below %.5f V: %d / %d" $limit $violations $count]
    return [join $result "\n"]
}

# Report the sources used by both runs, even if the project inputs changed later.
set sources {}
foreach f {conditions.txt VDD.pp VSS.pp} {
    set saved [lab5_read $::env(VOLTUS_STATIC_POWER_DIR)/$f]
    if {$saved ne [lab5_read $::env(VOLTUS_DYNAMIC_POWER_DIR)/$f]} {
        error "Static and dynamic inputs differ: $f"
    }
    if {$f eq "conditions.txt"} {
        set conditions $saved
    } else {
        foreach line [split $saved "\n"] {
            set line [string trim $line]
            if {$line eq "" || [string index $line 0] eq "*"} { continue }
            lassign $line name x y layer
            lappend sources "[file rootname $f] source: $name ($x, $y) um on $layer"
        }
    }
}
set design $::env(ENV_DESIGN)
if {[dict exists $conditions DESIGN] && [dict get $conditions DESIGN] ne $design} {
    error "Saved conditions are for [dict get $conditions DESIGN], expected $design"
}
set fraction [dict get $conditions IR_DROP_FRACTION]
set report "Design: $design\n"
foreach key {TECHNOLOGY ANALYSIS_VIEW RC_CORNER VOLTAGE TEMPERATURE DESIGN_DB SPEF_FILE} {
    if {[dict exists $conditions $key]} {
        append report "$key: [dict get $conditions $key]\n"
    }
}
append report "[join $sources \n]\n"
append report "\n[lab5_summary static $design $fraction]\n\n[lab5_summary dynamic $design $fraction]"
puts $report
file mkdir $::env(VOLTUS_REPORT_DIR)
set fd [open $::env(VOLTUS_REPORT_DIR)/summary.rpt w]
puts $fd $report
close $fd
