# Common operating point, source locations and activity for both analyses.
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
# Reject pad edits after Innovus checked the routed conductors.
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
} else {
    set_db power_method static
    set rail_options {-enable_rlrp_analysis true}
}
set_db power_write_static_currents true
set_db power_write_db true
set_db power_db_name ${mode}_power.db
set_db power_grid_libraries [list $PGV_FILE]
set_power_output_dir $POWER_DIR

# clk is defined in the SDC. Keep the active-low synchronous reset inactive.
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

# Invalidate the previous state selection before overwriting the power DB.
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

# Keep the exact new state even on repeated runs (e.g. _9 followed by _10).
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
} else {
    error "Cannot identify a unique new CORE state under $RAIL_DIR. Check the report_rail log."
}
