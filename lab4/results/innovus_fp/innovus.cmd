#######################################################
#                                                     
#  Innovus Command Logging File                     
#  Created on Sun Nov 29 22:55:13 2026                
#                                                     
#######################################################

#@(#)CDS: Innovus v21.14-s109_1 (64bit) 06/29/2022 09:53 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: NanoRoute 21.14-s109_1 NR220628-1629/21_14-UB (database version 18.20.582) {superthreading v2.17}
#@(#)CDS: AAE 21.14-s031 (64bit) 06/29/2022 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: CTE 21.14-s031_1 () Jun 22 2022 10:32:17 ( )
#@(#)CDS: SYNTECH 21.14-s014_1 () May 29 2022 20:47:50 ( )
#@(#)CDS: CPE v21.14-s062
#@(#)CDS: IQuantus/TQuantus 21.1.1-w001 (64bit) Wed Jun 1 22:42:35 PDT 2022 (Linux 3.10.0-693.el7.x86_64)

#@ source /home/d.zavarnitsyn/digital_flow_2026/lab4/flow_scripts/flow.innovus.lab3.tcl
#@ Begin verbose source (pre): source /home/d.zavarnitsyn/digital_flow_2026/lab4/flow_scripts/flow.innovus.lab3.tcl
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab4/flow_scripts/steps.innovus.tcl (pre)
proc user_clock_tree_synthesis {args} \
{
    
    #   ____ _            _       _                                    _   _               _     
    #  / ___| | ___   ___| | __  | |_ _ __ ___  ___    ___ _   _ _ __ | |_| |__   ___  ___(_)___ 
    # | |   | |/ _ \ / __| |/ /  | __| '__/ _ \/ _ \  / __| | | | '_ \| __| '_ \ / _ \/ __| / __|
    # | |___| | (_) | (__|   <   | |_| | |  __/  __/  \__ \ |_| | | | | |_| | | |  __/\__ \ \__ \
    #  \____|_|\___/ \___|_|\_\   \__|_|  \___|\___|  |___/\__, |_| |_|\__|_| |_|\___||___/_|___/
    #                                                      |___/     

    puts "\033\]2;[file tail $::env(PWD)] - [get_db current_design .name] \
        - [set STAGE "Clock_tree_synthesis"] [clock format [clock seconds] -format "%R     %d / %m / %C%y"]\a"
    # ------------------
    # CTS options
    # ------------------

    # NDR for clock routing
    create_route_rule -name CTS_2W2S -width_multiplier "$::env(TOP_CTS_LAYER_name):$::env(BOT_CTS_LAYER_name) 2"  -spacing_multipliproc user_write_lef {top_layer} \
{
    write_lef_abstract -stripe_pins -top_layer $top_layer -no_cut_obs ./out/[get_db current_design .name].lef
}
proc user_route {args} \
{

    #  ____             _       
    # |  _ \ ___  _   _| |_ ___ 
    # | |_) / _ \| | | | __/ _ \
    # |  _ < (_) | |_| | ||  __/
    # |_| \_\___/ \__,_|\__\___|

    puts "\033\]2;[file tail $::env(PWD)] - [get_db current_design .name] \
        - [set STAGE "Route"] [clock format [clock seconds] -format "%R     %d / %m / %C%y"]\a"


    route_design -global_detail
    add_fillers -base_cells $::env(ENV_FILLER_CELLS) -prefix FILLER 

    # ------------------
    # reports
    # ------------------
    time_design -post_route -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} 
    time_design -post_route -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} -hold

    user_reports

    # write db 
    write_db ./db/DB.$::env(ENV_DESIGN).${STAGE}.enc

        
}
proc user_write_spef {args} \
{
    all_rc_corners -active
    write_parasitics -spef_file ./out/[get_db current_design .name].typ.spef.gz -rc_corner typ
}
proc user_write_gds {args} \
{
    write_stream ./out/[get_db current_design .name].gds -lib_name DesignLib -unit 1000 -mode ALL
}
proc user_init_design {} \
{
 
    # ------------------
    # Init design
    # ------------------
    if {[info exists ::env(TECH_SIZE)] && $::env(TECH_SIZE) ne ""} {
        set_db design_process_node $::env(TECH_SIZE)
    }

    set_db init_netlist_files  $::env(ENV_NETLIST)
    set_db init_lef_files      $::env(ENV_LEF_FILES)
    set_db init_power_nets     $::env(ENV_POWER_NETS)
    set_db init_ground_nets    $::env(ENV_GROUND_NETS)
    set_db init_mmmc_files     $::env(ENV_MMMC)

    read_mmmc     $::env(ENV_MMMC)
    read_physical -lef $::env(ENV_LEF_FILES)

    read_netlist  $::env(ENV_NETLIST) -top $::env(ENV_DESIGN)
    init_design


}
proc global_net {} \
{
    connect_global_net VDD -type pg_pin -pin_base_name VDD -inst_base_name *
    connect_global_net VSS -type pg_pin -pin_base_name VSS -inst_base_name *
}
proc user_read_floorplan {} {
    # ----------------------------------------------------------
    # Floorplan file Ã¡Ã¥Ã°Â¸Ã¬ Ã¨Ã§ ENV_FLOORPLAN_FILE (Ã±Ã¬. Makefile)
    # ENV_INNOVUS_FP Â Ã½Ã²Ã® Ã¨Ã¬Ã¿ Ã§Ã Ã¯Ã³Ã±ÃªÃ Ã¥Ã¬Ã®Ã© Ã³Ã²Ã¨Ã«Ã¨Ã²Ã», ÃÃ Ã´Ã Ã©Ã« floorplan
    # ----------------------------------------------------------
    set fp_file ""

    if {[info exists ::env(ENV_FLOORPLAN_FILE)] && $::env(ENV_FLOORPLAN_FILE) ne ""} {
        set fp_file $::env(ENV_FLOORPLAN_FILE)
    }

    if {$fp_file eq ""} {
        puts "WARN: ENV_FLOORPLAN_FILE is not set, skip read_floorplan"
        return
    }

    if {![file exists $fp_file]} {
        puts "WARN: floorplan file not found: $fp_file"
        return
    }

    # ÃÃ¨Ã²Ã Ã¥Ã¬ floorplan
    read_floorplan $fp_file

    # ÃÃ®Ã¯Ã¨Ã°Ã³Ã¥Ã¬ Ã¨Ã±ÃµÃ®Ã¤Ã­Ã»Ã© .fp Ã¨ Ã¥Ã£Ã® .spr (Ã¥Ã±Ã«Ã¨ Ã¥Ã±Ã²Ã¼) Ã¢ ./in
proc user_preplace {args} \
{
    
    #                       _                
    #  _ __  _ __ ___ _ __ | | __ _  ___ ___ 
    # | '_ \| '__/ _ \ '_ \| |/ _` |/ __/ _ \
    # | |_) | | |  __/ |_) | | (_| | (_|  __/
    # | .__/|_|  \___| .__/|_|\__,_|\___\___|
    # |_|            |_|  

    puts "\033\]2;[file tail $::env(PWD)] - [get_db current_design .name] \
        - [set STAGE "prePlace"] [clock format [clock seconds] -format "%R     %d / %m / %C%y"]\a"
        
    delete_buffer_trees

    # ------------------
    # reports
    # ------------------
    time_design -pre_place -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} 
    time_design -pre_place -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} -hold

    user_reports

    # write db 
    write_db ./db/DB.$::env(ENV_DESIGN).${STAGE}.enc




}
proc user_extract_rc {args} \
{
   
    #            _                  _   ____   ____ 
    #   _____  _| |_ _ __ __ _  ___| |_|  _ \ / ___|
    #  / _ \ \/ / __| '__/ _` |/ __| __| |_) | |    
    # |  __/>  <| |_| | | (_| | (__| |_|  _ <| |___ 
    #  \___/_/\_\\__|_|  \__,_|\___|\__|_| \_\\____|

    puts "\033\]2;[file tail $::env(PWD)] - [get_db current_design .name] \
        - [set STAGE "extract_rc"] [clock format [clock seconds] -format "%R     %d / %m / %C%y"]\a"
                  
    reset_parasitics
    extract_rc
}
proc user_sta {args} \
{
    time_design -post_route -report_only -expanded_views -report_dir ./reports/sta -report_prefix sta 
    time_design -post_route -report_only -expanded_views -report_dir ./reports/sta -report_prefix sta -hold
}
proc user_write_netlist {args} \
{
    write_netlist ./out/[get_db current_design .name].v
    # write_netlist ./out/[get_db current_design .name]_flat.v -flat -line_length 10000

}
proc user_write_sdf {sdf_view} \
{
    
    write_sdf ./out/[get_db current_design .name].sdf -target_application verilog -precision 4 \
        -view "${sdf_view}"
}
proc user_write_lib {setup_views hold_views } \
{

    set_analysis_view -setup $setup_views -hold $hold_views

    set list [concat $setup_views $hold_views]

    foreach view $list {
    write_timing_model \
        -view $view \
        -blackbox_2d -force -include_power_ground \
        -lib_name [get_db current_design .name]_${view} -cell_name [get_db current_design .name] \
        ./out/[get_db current_design .name]_${view}.lib
    }
    
}
proc user_write_def {args} \
{
    write_def ./out/[get_db current_design .name].def.gz -floorplan -netlist -routing -routing_to_specialnet -scan_chain 
}
proc user_reports {} {
    upvar 1 STAGE STAGE
    mkdir -p ./reports/R.${STAGE}
    check_timing -verbose > ./reports/R.${STAGE}/checkTiming.rpt
    check_netlist -out_file ./reports/R.${STAGE}/checkNetlist.rpt
    report_area > ./reports/R.${STAGE}/report_area.rpt
    report_power -out_file ./reports/R.${STAGE}/report_power.rep
    user_report_Screenshot      
    puts "${STAGE} [clock format [clock seconds] -format "%R     %d / %m / %C%y"]" >> ./reports/time_log.rep
}
proc user_report_Screenshot {} {
        upvar 1 STAGE STAGE
        set_layer_preference node_layer -is_visible 1
        set_layer_preference node_net -is_visible 1
        set_layer_preference phyCell -is_visible 1
        gui_set_draw_view place
        gui_show
        gui_fit
        write_to_gif ./reports/R.${STAGE}/R.${STAGE}_Screenshot_place_mode.gif
        delete_drc_markers
        set_layer_preference node_net -is_visible 0
        set_layer_preference clock -is_visible 1
        write_to_gif ./reports/R.${STAGE}/R.${STAGE}_Screenshot_clock_mode.gif

        set_layer_preference node_layer -is_visible 0
        write_to_gif ./reports/R.${STAGE}/R.${STAGE}_Screenshot_cells_mode.gif

        set_layer_preference node_layer -is_visible 1
        set_layer_preference node_cell -is_visible 0
        set_layer_preference node_net -is_visible 1
        gui_hide

    }
proc user_place {args} \
{


    #        _                
    #  _ __ | | __ _  ___ ___ 
    # | '_ \| |/ _` |/ __/ _ \
    # | |_) | | (_| | (_|  __/
    # | .__/|_|\__,_|\___\___|
    # |_| 
        
    puts "\033\]2;[file tail $::env(PWD)] - [get_db current_design .name] \
        - [set STAGE "place"] [clock format [clock seconds] -format "%R     %d / %m / %C%y"]\a"

    place_opt_design

    # ------------------
    # reports
    # ------------------
    time_design -pre_cts -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} 
    time_design -pre_cts -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} -hold

    user_reports

    # write db 
    write_db ./db/DB.$::env(ENV_DESIGN).${STAGE}.enc

}
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab4/flow_scripts/steps.innovus.tcl
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab4/data/processing_unit/mmmc.view (pre)
set lib_list_worst {}
lappend lib_list_worst " $::env(PDK_DIR)/IHP_Open_PDK/sg13g2_stdcell/lib/sg13g2_stdcell_slow_1p08V_125C.lib"
create_rc_corner -name worst -temperature {125} -pre_route_res {1} -pre_route_cap {1} -pre_route_clock_res {0} -pre_route_clock_cap {0} -post_route_res {1} -post_route_cap {1} -post_route_cross_cap {1} -post_route_clock_res {0} -post_route_clock_cap {0}
create_library_set -name worst -timing $lib_list_worst
create_opcond -name worst -process {1} -voltage {1.08} -temperature {125}
create_timing_condition -name worst -opcond {worst} -library_sets {worst}
create_delay_corner -name worst -timing_condition {worst} -rc_corner {worst}
set lib_list_typ {}
lappend lib_list_typ  " $::env(PDK_DIR)/IHP_Open_PDK/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib"
create_rc_corner -name typ -temperature {25} -pre_route_res {1} -pre_route_cap {1} -pre_route_clock_res {0} -pre_route_clock_cap {0} -post_route_res {1} -post_route_cap {1} -post_route_cross_cap {1} -post_route_clock_res {0} -post_route_clock_cap {0}
create_library_set -name typ -timing $lib_list_typ
create_opcond -name typ -process {1} -voltage {1.20} -temperature {25}
create_timing_condition -name typ -opcond {typ} -library_sets {typ}
create_delay_corner -name typ -timing_condition {typ} -rc_corner {typ}
set lib_list_best {}
lappend lib_list_best  " $::env(PDK_DIR)/IHP_Open_PDK/sg13g2_stdcell/lib/sg13g2_stdcell_fast_1p32V_m40C.lib"
create_rc_corner -name best -temperature {-40} -pre_route_res {1} -pre_route_cap {1} -pre_route_clock_res {0} -pre_route_clock_cap {0} -post_route_res {1} -post_route_cap {1} -post_route_cross_cap {1} -post_route_clock_res {0} -post_route_clock_cap {0}
create_library_set -name best -timing $lib_list_best
create_opcond -name best -process {1} -voltage {1.32} -temperature {-40}
create_timing_condition -name best -opcond {best} -library_sets {best}
create_delay_corner -name best -timing_condition {best} -rc_corner {best}
create_constraint_mode -name func -sdc_files "$::env(ENV_DESIGN_DIR)/$::env(ENV_DESIGN).sdc"
create_analysis_view -name view_worst -constraint_mode {func} -delay_corner {worst}
create_analysis_view -name view_best -constraint_mode {func} -delay_corner {best}
set_analysis_view -setup {view_worst} -hold {view_best}
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab4/data/processing_unit/mmmc.view
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab4/flow_scripts/floorplan_4.tcl (pre)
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
        -offset $offset -center 0 -thproc ::lab3::rails {} {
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
                $proc ::lab3::build4 {} {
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
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab4/flow_scripts/floorplan_4.tcl
if {[catch {    set level $::env(LAB3_FP_LEVEL)    if {$level ni {4 5}} {        error "LAB3_FP_LEVEL must be 4 or 5"    }    if {![file readable $::env(ENV_NETLIST)]} {        error "Cannot read synthesized netlist: $::env(ENV_NETLIST)"    }    if {$level == 5 && ![file readable processing_unit_floorplan_4.fp]} {        error "Missing processing_unit_floorplan_4.fp from the first stage of make innovus.fp5"    }    source [file join $::env(FLOW_DIR) steps.innovus.tcl]    user_init_design    if {$level == 4} {        write_floorplan processing_unit_import.fp    } else {        read_floorplan processing_unit_floorplan_4.fp    }    source [file join $::env(FLOW_DIR) floorplan_${level}.tcl]} message options]} {...}
exit 0
