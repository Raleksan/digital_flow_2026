# Lab4 pin groups and target density, rebuilt on NanGate45 rows and tracks.
namespace eval ::ng45 {}

# Reuse the signal pin locations of lab4, without importing IHP layers,
# rows or special routing into the NanGate45 database.
proc ::ng45::place_pins {fp} {
    set fd [open $fp r]
    set lines [split [read $fd] "\n"]
    close $fd
    lassign [concat {*}[get_db current_design .bbox]] x0 y0 x1 y1
    set side(W) Left
    set side(E) Right
    set side(S) Bottom
    set side(N) Top
    set count 0
    foreach line $lines {
        if {[regexp {^Head Box:\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)} $line -> a b c d]} {
            set sx [expr {double($x1-$x0)/($c-$a)}]
            set sy [expr {double($y1-$y0)/($d-$b)}]
        } elseif {[regexp {^\s*<Pin name="([^"]+)"} $line -> pin]} {
            set pending $pin
        } elseif {[info exists pending] && [regexp {^\s*<Pref x=(\S+) y=(\S+) side=([WESN])} $line -> u v edge]} {
            set x [expr {$x0+($u-$a)*$sx}]
            set y [expr {$y0+($v-$b)*$sy}]
            set layer [expr {$edge in {W E} ? "metal3" : "metal4"}]
            edit_pin -pin [list $pending] -side $side($edge) -layer $layer \
                -assign $x $y -snap track -fixed_pin 1
            unset pending
            incr count
        }
    }
    if {$count != 70} { error "Expected 70 processing_unit pins in $fp, found $count" }
    puts "Imported $count signal pin locations from $fp"
}

# Measure rings before adding other special wires. Select the lower/left
# or upper/right side by geometry, independent of Innovus object order.
proc ::ng45::write_pad {net name index} {
    foreach {layer axis} {metal8 0 metal9 1} {
        set wires [get_db [get_db pg_nets $net] .special_wires -if ".layer.name == $layer"]
        if {[llength $wires] != 2} {
            error "Expected two $net ring sides on $layer, got [llength $wires]"
        }
        set side($layer) [lindex [lsort -real -index $axis [get_db $wires .rect]] $index]
    }
    lassign $side(metal8) xl yb xr yt
    lassign $side(metal9) left bottom right top
    set x0 [expr {max($xl,$left)}]
    set x1 [expr {min($xr,$right)}]
    set y0 [expr {max($yb,$bottom)}]
    set y1 [expr {min($yt,$top)}]
    if {$x0 >= $x1 || $y0 >= $y1} { error "No M8/M9 overlap for $name" }
    set fd [open ./out/${net}.pp w]
    puts $fd "*vsrc_name x y layer_name"
    puts $fd [format "%s %.4f %.4f metal9" $name [expr {($x0+$x1)/2.0}] [expr {($y0+$y1)/2.0}]]
    close $fd
}

create_floorplan -site FreePDK45_38x28_10R_NP_162NW_34O \
    -core_density_size 1.0 0.50 10 10 10 10
global_net
::ng45::place_pins $::env(ENV_PIN_FLOORPLAN)
check_pin_assignment
add_rings -nets {VDD VSS} -type core_rings -follow core \
    -layer {top metal9 bottom metal9 left metal8 right metal8} \
    -width {top 2 bottom 2 left 2 right 2} \
    -spacing {top 2 bottom 2 left 2 right 2} \
    -offset {top 2 bottom 2 left 2 right 2} \
    -center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid none
::ng45::write_pad VDD vdd_bottom_left 0
::ng45::write_pad VSS vss_top_right 1
route_special -nets {VDD VSS} -connect {core_pin} \
    -core_pin_target {first_after_row_end} -allow_layer_change 1 -allow_jogging 1 \
    -layer_change_range {metal1 metal9} -crossover_via_layer_range {metal1 metal9} \
    -target_via_layer_range {metal1 metal9}
