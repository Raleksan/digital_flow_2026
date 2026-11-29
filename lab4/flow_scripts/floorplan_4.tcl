namespace eval ::lab3 {}

proc ::lab3::require_design {} {
    if {[get_db current_design .name] ne "processing_unit"} {
        error "Import processing_unit before running the floorplan script"
    }
}

proc ::lab3::as_box {value} {
    while {[llength $value] == 1 && [lindex $value 0] ne $value} {
        set value [lindex $value 0]
    }
    if {[llength $value] == 2} {
        set value [concat {*}$value]
    }
    if {[llength $value] != 4} {
        error "Expected a rectangular bounding box, got: $value"
    }
    foreach coordinate $value {
        if {![string is double -strict $coordinate]} {
            error "Invalid bounding box: $value"
        }
    }
    return $value
}

proc ::lab3::object_box {object} {
    return [as_box [get_db $object .rect]]
}

proc ::lab3::area {box} {
    lassign $box x0 y0 x1 y1
    return [expr {($x1-$x0)*($y1-$y0)}]
}

proc ::lab3::envelope {objects} {
    if {[llength $objects] == 0} {
        error "Cannot measure an empty object list"
    }
    lassign [object_box [lindex $objects 0]] x0 y0 x1 y1
    foreach object [lrange $objects 1 end] {
        lassign [object_box $object] a b c d
        set x0 [expr {min($x0,$a)}]
        set y0 [expr {min($y0,$b)}]
        set x1 [expr {max($x1,$c)}]
        set y1 [expr {max($y1,$d)}]
    }
    return [list $x0 $y0 $x1 $y1]
}

proc ::lab3::inset {box distance} {
    lassign $box x0 y0 x1 y1
    return [list [expr {$x0+$distance}] [expr {$y0+$distance}] \
                 [expr {$x1-$distance}] [expr {$y1-$distance}]]
}

proc ::lab3::frame {die thickness} {
    return [frame_between $die [inset $die $thickness]]
}

proc ::lab3::frame_between {die interior} {
    lassign $die x0 y0 x1 y1
    lassign $interior xl yb xr yt
    return [list \
        [list $x0 $y0 $xl $y1] \
        [list $xr $y0 $x1 $y1] \
        [list $xl $y0 $xr $yb] \
        [list $xl $yt $xr $y1]]
}

proc ::lab3::geometry {} {
    set die  [as_box [get_db current_design .bbox]]
    set core [as_box [get_db current_design .core_bbox]]
    lassign $die x0 y0 x1 y1
    if {$x1-$x0 < 200.0 || $y1-$y0 < 200.0} {
        error "Die is smaller than 200 um on at least one side: $die"
    }

    lassign $core cx0 cy0 cx1 cy1
    set margins [list [expr {$cx0-$x0}] [expr {$cy0-$y0}] \
                      [expr {$x1-$cx1}] [expr {$y1-$cy1}]]
    puts "Die $die | core $core | margins L B R T $margins"
    puts [format "Core area %.3f um^2 | utilization %.3f%%" \
        [area $core] [expr {100.0*16269.422/[area $core]}]]
    return [list $die $core]
}

proc ::lab3::bus {name count} {
    set pins {}
    for {set bit 0} {$bit < $count} {incr bit} {
        lappend pins [format {%s[%d]} $name $bit]
    }
    return $pins
}

proc ::lab3::pin_at {pin side x y} {
    edit_pin -pin [list $pin] -side $side -layer Metal3 \
        -assign $x $y -pin_width 0.240 -pin_depth 1.000 -snap track
}

proc ::lab3::spread {pins side fixed lo hi} {
    set last [expr {[llength $pins]-1}]
    set index 0
    foreach pin $pins {
        set position [expr {$lo+($hi-$lo)*$index/double($last)}]
        if {$side eq "Bottom"} {
            pin_at $pin $side $position $fixed
        } else {
            pin_at $pin $side $fixed $position
        }
        incr index
    }
}

proc ::lab3::place_pins {die} {
    lassign $die x0 y0 x1 y1
    set W [expr {$x1-$x0}]
    set H [expr {$y1-$y0}]
    set data [concat [bus data_a 16] [bus data_b 16]]
    set outputs [concat [bus result 32] {valid_out}]
    set controls [concat {rst_n valid_in} [bus operation 2]]

    # Allow room for track snapping at both ends of each interval.
    spread $data Left $x0 \
        [expr {$y0+0.35*$H+0.48}] [expr {$y0+0.65*$H-0.48}]
    spread $outputs Right $x1 \
        [expr {$y0+0.10*$H+0.48}] [expr {$y0+0.90*$H-0.48}]
    spread $controls Bottom $y0 \
        [expr {$x0+0.30*$W}] [expr {$x0+0.70*$W}]
    pin_at clk Top [expr {($x0+$x1)/2.0}] $y1
}

proc ::lab3::connect_pg {} {
    foreach net {VDD VSS} {
        connect_global_net $net -type pg_pin \
            -pin_base_name $net -inst_base_name *
    }
}

proc ::lab3::pg_objects {net attribute} {
    set object [get_db pg_nets $net]
    if {[llength $object] != 1} {
        error "Expected one PG net named $net, got: $object"
    }
    return [get_db $object $attribute]
}

proc ::lab3::check_inset {die actual expected label} {
    set target [inset $die $expected]
    foreach a $actual b $target {
        if {abs($a-$b) > 0.006} {
            error "$label: expected box $target, measured $actual"
        }
    }
}

proc ::lab3::rings {die core w s o} {
    lassign $die x0 y0 x1 y1
    lassign $core cx0 cy0 cx1 cy1
    set inner [expr {$o+2*$w+$s}]
    set offset {}
    foreach side {left bottom right top} margin \
        [list [expr {$cx0-$x0}] [expr {$cy0-$y0}] \
              [expr {$x1-$cx1}] [expr {$y1-$cy1}]] {
        set gap [expr {$margin-$inner}]
        if {$gap < 0.0} {
            error "Core-relative ring offset on $side is negative: $gap"
        }
        lappend offset $side [format %.3f $gap]
    }

    # Innovus can use the edge of the outermost row as the ring reference.
    # Measure the first ring and correct the individual offsets if necessary.
    for {set attempt 0} {$attempt < 2} {incr attempt} {
        add_rings -nets {VDD VSS} -type core_rings -follow core \
        -layer {top TopMetal1 bottom TopMetal1 left TopMetal2 right TopMetal2} \
        -width [list top $w bottom $w left $w right $w] \
        -spacing [list top $s bottom $s left $s right $s] \
        -offset $offset -center 0 -threshold 0 -jog_distance 0 \
        -snap_wire_center_to_grid none

        set outer [envelope [pg_objects VSS .special_wires]]
        lassign $outer ax0 ay0 ax1 ay1
        lassign [inset $die $o] tx0 ty0 tx1 ty1
        set adjustments [list [expr {$ax0-$tx0}] [expr {$ay0-$ty0}] \
                              [expr {$tx1-$ax1}] [expr {$ty1-$ay1}]]
        if {$attempt == 1 ||
            [lsearch -exact [lmap delta $adjustments {expr {abs($delta) > 0.006}}] 1] < 0} {
            break
        }
        foreach side {left bottom right top} delta $adjustments {
            dict set offset $side [format %.3f [expr {[dict get $offset $side]+$delta}]]
        }
        puts "Adjusting ring offsets from measured box $outer to $offset"
        foreach net {VDD VSS} {
            delete_obj [pg_objects $net .special_vias]
            delete_obj [pg_objects $net .special_wires]
        }
    }

    foreach net {VSS VDD} inset [list $o [expr {$o+$w+$s}]] {
        set wires [pg_objects $net .special_wires]
        check_inset $die [envelope $wires] $inset "$net ring"
        if {[llength [pg_objects $net .special_vias]] < 4} {
            error "$net ring has fewer than four corner vias"
        }
    }
}

proc ::lab3::rails {} {
    set layers {Metal1 TopMetal2}
    route_special -nets {VDD VSS} -connect {core_pin} \
        -core_pin_target {first_after_row_end} \
        -allow_layer_change 1 -allow_jogging 1 \
        -layer_change_range $layers \
        -crossover_via_layer_range $layers \
        -target_via_layer_range $layers
}

proc ::lab3::checks {} {
    check_pin_assignment
    check_connectivity -nets {VDD VSS} -type special
    if {[llength [info commands check_drc]]} {
        check_drc
    } else {
        verify_drc
    }
}

proc ::lab3::perimeter_blockages {die} {
    set expected_boxes [frame $die 14.0]
    set section "<PlacementBlockages>\n"
    foreach side {left right bottom top} rect $expected_boxes {
        lassign $rect llx lly urx ury
        append section [format {    <Blockage name="lab3_perimeter_%s" type="hard" >
        <Box llx=%s lly=%s urx=%s ury=%s />
    </Blockage>
} $side $llx $lly $urx $ury]
    }
    append section "</PlacementBlockages>"

    # The creation command and dbSet both snap hard blockage boxes on
    # some releases. Load the exact boxes from a native floorplan instead.
    set snapshot [file join [pwd] ".lab3-perimeter-[pid].fp"]
    try {
        write_floorplan $snapshot
        set channel [open $snapshot r]
        try {
            set floorplan [read $channel]
        } finally {
            close $channel
        }
        if {[regexp -line {^[ \t]*<PlacementBlockages>} $floorplan]} {
            if {![regsub {<PlacementBlockages>[[:space:]]*</PlacementBlockages>} \
                $floorplan $section floorplan]} {
                error "Expected a floorplan without existing placement blockages"
            }
        } else {
            append floorplan "\n$section\n"
        }
        set channel [open $snapshot w]
        try {
            puts -nonewline $channel $floorplan
        } finally {
            close $channel
        }
        read_floorplan $snapshot
    } finally {
        file delete -- $snapshot "${snapshot}.spr"
    }

    foreach side {left right bottom top} rect $expected_boxes {
        set name lab3_perimeter_$side
        set blockage [eval_legacy [list dbGet -p top.fplan.pBlkgs.name $name]]
        if {[llength $blockage] != 1 || [lindex $blockage 0] eq "0x0"} {
            error "Expected one placement blockage named $name, got: $blockage"
        }
        set boxes_attr "[lindex $blockage 0].boxes"
        set actual [as_box [eval_legacy [list dbGet $boxes_attr]]]
        foreach measured $actual expected $rect {
            if {abs($measured-$expected) > 0.001} {
                error "$name: expected $rect, measured $actual"
            }
        }
        puts "Placement blockage $name: $actual"
    }
}

proc ::lab3::build4 {} {
    require_design
    create_floorplan -site CoreSite -core_density_size 1.0 0.50 20 20 20 20
    lassign [geometry] die core

    connect_pg
    place_pins $die
    rings $die $core 4.0 2.0 4.0
    rails

    perimeter_blockages $die

    checks
    write_floorplan processing_unit_floorplan_4.fp
}

if {![info exists ::lab3_library_only]} {
    ::lab3::build4
}
