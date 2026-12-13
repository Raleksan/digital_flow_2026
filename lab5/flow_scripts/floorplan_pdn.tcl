# ============================================================
# Lab 5, mark 5: s13207 floorplan with power grid variant A or B
# ============================================================
# Variant is chosen by ENV_PDN (A|B), set from Makefile (PDN=A|B).
# Common geometry (both variants):
#   die 75 x 100 um, core 60 x 91 um (margins 7.5 left/right, 4.5 bottom/top)
#   M9: two vertical side rails per side, 2 um wide, 95 um long,
#       VSS outer (closer to die edge), VDD inner; supply at bottom ends
#   M8: horizontal stripes, M7: vertical stripes, VDD/VSS alternate
#   M7 -> M1 follow-pins via stacked vias; vias only between same-net shapes

# Per-variant stripe parameters: {count_per_net width pitch_same_net}
set ::PDN_PARAMS {
    A { m8 {10 0.8 9.1}  m7 {10 0.8 6.0} }
    B { m8 {20 1.0 4.55} m7 {15 1.0 4.0} }
}

# M9 side rails (absolute die coordinates, um). Gap VSS<->VDD = 1.5 um:
# metal9 needs 1.5 um spacing for wires >= 1.5 um wide (tech LEF SPACINGTABLE).
set ::M9_Y {0.5 95.5}
set ::M9_RAILS {
    VSS {0.5  2.5}
    VDD {4.0  6.0}
    VDD {69.0 71.0}
    VSS {72.5 74.5}
}
# M8 stripe ends: each net reaches across its own M9 rails on both sides
set ::M8_X { VDD {4.0 71.0} VSS {0.5 74.5} }

proc pdn_param {layer} {
    set v $::env(ENV_PDN)
    if {![dict exists $::PDN_PARAMS $v]} { error "ENV_PDN must be A or B, got '$v'" }
    return [dict get $::PDN_PARAMS $v $layer]
}

# Centers of 2*n alternating stripes (VDD first) spread symmetrically over [lo, hi]
proc pdn_centers {lo hi n pitch} {
    set step [expr {$pitch / 2.0}]
    set span [expr {(2 * $n - 1) * $step}]
    if {$span > $hi - $lo} { error "stripes do not fit: span $span > [expr {$hi - $lo}]" }
    set c0 [expr {$lo + ($hi - $lo - $span) / 2.0}]
    # snap to the 5 nm manufacturing grid, otherwise check_drc reports OFFGRID
    set c0 [expr {round($c0 / 0.005) * 0.005}]
    set res {}
    for {set i 0} {$i < 2 * $n} {incr i} {
        lappend res [expr {$i % 2 ? "VSS" : "VDD"}] [format %.4f [expr {$c0 + $i * $step}]]
    }
    return $res
}

proc user_place_pins {} {
    set ports [lsort -dictionary [get_db ports .name]]
    set n [llength $ports]
    set q [expr {int(ceil($n / 4.0))}]
    set sides {
        Bottom metal2 {10 0}   {65 0}
        Right  metal3 {75 8}   {75 92}
        Top    metal2 {65 100} {10 100}
        Left   metal3 {0 92}   {0 8}
    }
    set i 0
    foreach {side layer start end} $sides {
        set grp [lrange $ports $i [expr {$i + $q - 1}]]
        incr i $q
        if {[llength $grp] == 0} continue
        edit_pin -pin $grp -side $side -layer $layer -spread_type range \
            -start $start -end $end -fixed_pin 1 -fix_overlap 1
    }
}

proc user_build_pdn {} {
    lassign [lindex [get_db current_design .core_bbox] 0] cx0 cy0 cx1 cy1
    puts "INFO PDN: variant $::env(ENV_PDN), core {$cx0 $cy0 $cx1 $cy1}, die [get_db current_design .bbox]"

    delete_routes -net {VDD VSS} -type special

    # Follow-pins: cell VDD/VSS rails on metal1 along the rows
    route_special -connect core_pin -nets {VDD VSS}

    # M9 side rails
    lassign $::M9_Y y0 y1
    foreach {net xs} $::M9_RAILS {
        lassign $xs x0 x1
        create_shape -net $net -layer metal9 -rect [list $x0 $y0 $x1 $y1] -shape stripe -status fixed
    }

    # M8 horizontal stripes
    lassign [pdn_param m8] n w p
    foreach {net yc} [pdn_centers $cy0 $cy1 $n $p] {
        lassign [dict get $::M8_X $net] x0 x1
        create_shape -net $net -layer metal8 -shape stripe -status fixed \
            -rect [list $x0 [expr {$yc - $w / 2.0}] $x1 [expr {$yc + $w / 2.0}]]
    }

    # M7 vertical stripes over the full core height
    lassign [pdn_param m7] n w p
    foreach {net xc} [pdn_centers $cx0 $cx1 $n $p] {
        create_shape -net $net -layer metal7 -shape stripe -status fixed \
            -rect [list [expr {$xc - $w / 2.0}] $cy0 [expr {$xc + $w / 2.0}] $cy1]
    }

    # Vias in two passes so M8 never drops straight to the M1 follow-pins:
    #   M9<->M8 and M8<->M7 where same-net shapes cross,
    #   then stacked M7->M1 where M7 stripes cross follow-pins.
    update_power_vias -nets {VDD VSS} -add_vias 1 -bottom_layer metal7 -top_layer metal9
    update_power_vias -nets {VDD VSS} -add_vias 1 -bottom_layer metal1 -top_layer metal7
}

# Stripe counts and via counts per layer, for the report
proc user_report_pdn {file} {
    set fh [open $file w]
    puts $fh "PDN variant $::env(ENV_PDN)"
    puts $fh "die  [get_db current_design .bbox]"
    puts $fh "core [get_db current_design .core_bbox]"
    foreach net {VDD VSS} {
        foreach layer {metal9 metal8 metal7} {
            set sw [get_db net:$net .special_wires -if ".layer.name == $layer"]
            # stripe width = the smaller side of each rectangle
            set ws {}
            foreach r [get_db $sw .rect] {
                if {[llength $r] == 1} { set r [lindex $r 0] }
                lassign $r x0 y0 x1 y1
                lappend ws [format %.2f [expr {min($x1 - $x0, $y1 - $y0)}]]
            }
            set ws [lsort -unique -real $ws]
            puts $fh [format "%-4s %-7s stripes=%-3d width=%s" $net $layer [llength $sw] $ws]
        }
        set vias [get_db net:$net .special_vias]
        foreach vd [lsort -unique [get_db $vias .via_def.name]] {
            puts $fh [format "%-4s via %-22s count=%d" $net $vd \
                [llength [get_db $vias -if ".via_def.name == $vd"]]]
        }
    }
    close $fh
    puts "INFO PDN report -> $file"
}

proc user_pdn_screens {dir} {
    gui_show
    gui_set_draw_view fplan
    foreach l {metal1 metal2 metal3 metal4 metal5 metal6 metal10} {
        set_layer_preference $l -is_visible 0
    }
    gui_fit
    write_to_gif $dir/pdn_$::env(ENV_PDN)_full.gif
    # Corner fragment: M9 rails, M8 ends, first M7 stripes and their vias
    gui_zoom -rect {0 0 22 22}
    write_to_gif $dir/pdn_$::env(ENV_PDN)_zoom.gif
    foreach l {metal1 metal2 metal3 metal4 metal5 metal6 metal10} {
        set_layer_preference $l -is_visible 1
    }
    gui_fit
}

proc user_create_floorplan {} {
    set STAGE Floorplan
    file mkdir ./reports/R.$STAGE

    create_floorplan -site FreePDK45_38x28_10R_NP_162NW_34O \
        -core_size {60 91 7.5 4.5 7.5 4.5}

    user_place_pins
    user_build_pdn

    check_connectivity -nets {VDD VSS} -type special -ignore_dangling_wires \
        -out_file ./reports/R.$STAGE/pg_connectivity.rpt
    check_drc -out_file ./reports/R.$STAGE/pg_drc.rpt
    user_report_pdn ./reports/R.$STAGE/pdn_summary.rpt
    user_pdn_screens ./reports/R.$STAGE

    write_db ./db/DB.$::env(ENV_DESIGN).$STAGE.enc
}
