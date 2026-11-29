set ::lab3_library_only 1
try {
    source [file join [file dirname [info script]] floorplan_4.tcl]
} finally {
    unset ::lab3_library_only
}

proc ::lab3::clear_level4 {} {
    set frame [get_db place_blockages lab3_perimeter_*]
    if {[llength $frame] != 4} {
        error "Load the level-4 floorplan with four lab3_perimeter blockages"
    }
    delete_obj $frame

    foreach net {VDD VSS} {
        foreach attribute {.special_vias .special_wires} {
            set objects [pg_objects $net $attribute]
            if {[llength $objects]} {
                delete_obj $objects
            }
        }
    }
}

proc ::lab3::ring_dimensions {die} {
    lassign $die x0 y0 x1 y1
    set W [expr {$x1-$x0}]
    set L [expr {min($W,$y1-$y0)}]
    set w [expr {0.010*round(min(0.02*$L,20.0)/0.010)}]
    set o [expr {0.005*round(min(0.02*$L,20.0)/0.005)}]

    # Match spacing parity to die width to keep stripe edges on grid.
    set width_ticks [expr {round($W/0.005)}]
    set spacing_ticks [expr {round(min(0.01*$L,20.0)/0.005)}]
    if {$spacing_ticks % 2 != $width_ticks % 2} {
        if {$spacing_ticks == 4000} {
            incr spacing_ticks -1
        } else {
            incr spacing_ticks
        }
    }
    set s [expr {0.005*$spacing_ticks}]
    return [list $w $s $o]
}

proc ::lab3::center_stripes {die core w s} {
    lassign $die x0 y0 x1 y1
    set core_left [lindex $core 0]
    set left [expr {($x0+$x1-2*$w-$s)/2.0}]
    set offset [expr {$left-$core_left}]

    foreach net {VDD VSS} {
        set before($net) [pg_objects $net .special_wires]
    }

    add_stripes -nets {VDD VSS} -layer TopMetal2 -direction vertical \
        -width $w -spacing $s -start_from left \
        -start_offset [format %.3f $offset] -number_of_sets 1

    foreach net {VDD VSS} expected [list $left [expr {$left+$w+$s}]] {
        set count 0
        foreach wire [pg_objects $net .special_wires] {
            if {$wire in $before($net)} {
                continue
            }
            lassign [object_box $wire] a b c d
            if {$d-$b < ($y1-$y0)/2.0} {
                continue
            }
            if {abs($a-$expected) > 0.006 || abs($c-$a-$w) > 0.006} {
                error "$net stripe is off target: [object_box $wire]"
            }
            incr count
        }
        if {$count != 1} {
            error "Expected one central vertical stripe for $net, found $count"
        }
    }
}

proc ::lab3::cut_periphery {die t} {
    set rows_before [get_db rows]
    lassign [envelope $rows_before] bx0 by0 bx1 by1
    lassign [inset $die $t] xl yb xr yt

    if {$bx0 >= $xl || $by0 >= $yb || $bx1 <= $xr || $by1 <= $yt} {
        error "The requested bands do not intersect initial rows on all sides"
    }

    # Round inward before handing the bands to Innovus, so each cut
    # consumes whole placement sites and the top/bottom consume whole rows.
    set cut_box [list \
        [expr {$bx0+0.48*ceil(($xl-$bx0)/0.48-1e-8)}] \
        [expr {$by0+3.78*ceil(($yb-$by0)/3.78-1e-8)}] \
        [expr {$bx0+0.48*floor(($xr-$bx0)/0.48+1e-8)}] \
        [expr {$by0+3.78*floor(($yt-$by0)/3.78+1e-8)}]]
    puts "Row cut: initial box [list $bx0 $by0 $bx1 $by1] | site-aligned interior $cut_box"

    try {
        foreach side {left right bottom top} rect [frame_between $die $cut_box] {
            create_place_blockage -name lab3_cut_$side \
                -type hard -no_cut_by_core -rects [list $rect]
        }
        if {[llength [info commands cut_rows]]} {
            cut_rows
        } elseif {[llength [info commands cut_row]]} {
            cut_row
        } else {
            eval_legacy {cutRow}
        }
    } finally {
        set temporary [get_db place_blockages lab3_cut_*]
        if {[llength $temporary]} {
            delete_obj $temporary
        }
    }

    set rows [get_db rows]
    lassign [envelope $rows] ax0 ay0 ax1 ay1
    if {$ax0 < $xl-0.0001 || $ay0 < $yb-0.0001 ||
        $ax1 > $xr+0.0001 || $ay1 > $yt+0.0001} {
        error "Rows still violate the 2 um clearance from VDD: measured [list $ax0 $ay0 $ax1 $ay1], allowed [list $xl $yb $xr $yt]"
    }

    set rows_area 0.0
    foreach row $rows {
        set rows_area [expr {$rows_area+[area [object_box $row]]}]
    }
    puts [format "Remaining rows %.3f um^2 | utilization %.3f%%" \
        $rows_area [expr {100.0*16269.422/$rows_area}]]
}

proc ::lab3::relative_rect {die left bottom right top} {
    lassign $die x0 y0 x1 y1
    set W [expr {$x1-$x0}]
    set H [expr {$y1-$y0}]
    set rect {}
    foreach coordinate [list [expr {$x0+$left*$W}] \
                             [expr {$y0+$bottom*$H}] \
                             [expr {$x0+$right*$W}] \
                             [expr {$y0+$top*$H}]] {
        lappend rect [format %.3f [expr {0.005*round($coordinate/0.005)}]]
    }
    return $rect
}

proc ::lab3::build5 {} {
    require_design
    clear_level4

    # Allow a full 48th row after Innovus snaps the Y dimensions.
    create_floorplan -site CoreSite -die_size \
        212.160 212.520 15.360 15.360 15.360 15.360
    lassign [geometry] die core

    connect_pg
    place_pins $die
    lassign [ring_dimensions $die] w s o
    set t [expr {$o+2*$w+$s+2.0}]
    puts [format "Ring w=%.3f s=%.3f o=%.3f | row cut t=%.3f" $w $s $o $t]

    rings $die $core $w $s $o
    center_stripes $die $core $w $s
    cut_periphery $die $t
    rails

    set ab [relative_rect $die 0.20 0.57 0.36 0.74]
    set cd [relative_rect $die 0.65 0.27 0.81 0.44]
    create_place_blockage -name lab3_hard_AB -type hard -rects [list $ab]
    create_route_blockage -name lab3_route_CD -layers {Metal4} -rects [list $cd]
    puts "Hard blockage AB $ab | Metal4 routing blockage CD $cd"

    checks
    write_floorplan processing_unit_floorplan_5.fp
}

::lab3::build5
