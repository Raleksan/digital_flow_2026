#######################################################
#                                                     
#  Innovus Command Logging File                     
#  Created on Mon Dec 28 02:40:15 2026                
#                                                     
#######################################################

#@(#)CDS: Innovus v21.14-s109_1 (64bit) 06/29/2022 09:53 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: NanoRoute 21.14-s109_1 NR220628-1629/21_14-UB (database version 18.20.582) {superthreading v2.17}
#@(#)CDS: AAE 21.14-s031 (64bit) 06/29/2022 (Linux 3.10.0-693.el7.x86_64)
#@(#)CDS: CTE 21.14-s031_1 () Jun 22 2022 10:32:17 ( )
#@(#)CDS: SYNTECH 21.14-s014_1 () May 29 2022 20:47:50 ( )
#@(#)CDS: CPE v21.14-s062
#@(#)CDS: IQuantus/TQuantus 21.1.1-w001 (64bit) Wed Jun 1 22:42:35 PDT 2022 (Linux 3.10.0-693.el7.x86_64)

#@ source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/flow.innovus.impl.tcl
#@ Begin verbose source (pre): source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/flow.innovus.impl.tcl
#@ source $::env(FLOW_DIR)/steps.innovus.tcl
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/steps.innovus.tcl (pre)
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
    route_eco -fix_drc

    # ------------------
    # reports
    # ------------------
    time_design -post_route -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} 
    time_design -post_route -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} -hold

    user_reports

}
proc user_write_spef {args} \
{
    write_parasitics -spef_file $::env(VOLTUS_SPEF_FILE) -rc_corner $::env(VOLTUS_RC_CORNER)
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
    set fp $::env(ENV_FLOORPLAN_FILE)
    file mkdir ./in ./out ./reports
    file copy -force $fp ./in
    if {[file extension $fp] eq ".tcl"} {
        file copy -force $::env(ENV_PIN_FLOORPLAN) ./in
        source $fp
    } else {
        file copy -force ${fp}.spr ./in
        read_floorplan $fp
        global_net
        if {$::env(ENV_DESIGN) eq "s13207"} { close_nangate_rings $fp }
    }
    user_check_sources ./reports/sources.rpt
}
proc close_nangate_rings {fp} {
    # The supplied SPR has M1 follow-pins and two M9 sides per net.
    # Close the outer VDD and inner VSS rings without rerouting the rows.
    foreach {net bottom top} {VDD 0.5 92.8 VSS 4.5 88.8} {
        set sides [get_db net:$net .special_wires -if {.layer.name == metal9}]
        if {[llength $sides] != 2} {
            error "Expected two metal9 sides for $net in ${fp}.spr, got [llength $sides]"
        }
        set rects [lsort -real -index 0 [get_db $sides .rect]]
        set left [lindex $rects 0 0]
        set right [lindex $rects 1 2]
        foreach rect $rects {
            lassign $rect x0 y0 x1 y1
            if {$y0 > $bottom || $y1 < $top + 2.0} {
                error "M9 does not span the $net ring: $rect"
            }
        }
        foreach y [list $bottom $top] {
            create_shape -net $net -layer metal10 -shape stripe -status fixed \
                -rect [list $left $y $right [expr {$y + 2.0}]]
        }
        set before [llength [get_db proc user_check_sources {report} {
    set lines [list "Design: [get_db current_design .name]" \
                    "Technology: $::env(TECHNOLOGY)" \
                    "Floorplan: [file tail $::env(ENV_FLOORPLAN_FILE)]"]
    set expected [expr {$::env(TECH_SIZE) == 130 ? "TopMetal2" : "metal9"}]
    if {[file extension $::env(ENV_FLOORPLAN_FILE)] eq ".tcl"} {
        lappend lines "Pin layout: [file tail $::env(ENV_PIN_FLOORPLAN)]"
    }
    foreach net {VDD VSS} {
        set path $::env(VOLTUS_${net}_PAD_FILE)
        # Both floorplan preview and implementation generate their own sources.
        if {[file extension $::env(ENV_FLOORPLAN_FILE)] eq ".tcl"} {
            set path ./out/${net}.pp
        }
        set fd [open $path r]
        set data [read $fd]
        close $fd
        set points {}
        foreach line [split $data "\n"] {
            set line [string trim $line]
            if {$line ne "" && [string index $line 0] ne "*"} { lappend points $line }
        }
        if {[llength $pointproc user_preplace {args} \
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
                  
    set_db extract_rc_engine post_route
    if {$::env(TECH_SIZE) == 130} {
        # Match the LEF-based RC extraction used with lab4's MMMC.
        set_db extract_rc_effort_level low
    }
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
    file mkdir ./reports/R.${STAGE}
    check_timing -verbose > ./reports/R.${STAGE}/checkTiming.rpt
    check_netlist -out_file ./reports/R.${STAGE}/checkNetlist.rpt
    report_area > ./reports/R.${STAGE}/report_area.rpt
    report_power -out_file ./reports/R.${STAGE}/report_power.rep
    if {!$::env(ENV_BATCH)} { user_report_Screenshot }
    set log [open ./reports/time_log.rep a]
    puts $log "$STAGE [clock format [clock seconds]]"
    close $log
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
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/flow_scripts/steps.innovus.tcl
file mkdir ./db ./out ./reports/final
user_init_design
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/data/mmmc_45Gate.view (pre)
create_rc_corner -name typ -temperature 25 \
    -qrc_tech $::env(VOLTUS_QRC_TECH_FILE)
create_library_set -name typ -timing [list $::env(NG45_LIB)]
create_opcond -name typ -process 1 -voltage 1.10 -temperature 25
create_timing_condition -name typ -opcond typ -library_sets typ
create_delay_corner -name typ -timing_condition typ -rc_corner typ
create_constraint_mode -name func -sdc_files [list $::env(ENV_DESIGN_DIR)/$::env(ENV_DESIGN).sdc]
create_analysis_view -name typ -constraint_mode func -delay_corner typ
set_analysis_view -setup typ -hold typ
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/data/mmmc_45Gate.view
user_read_floorplan
#@ Begin verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/data/processing_unit/floorplan/processing_unit_ng45.tcl (pre)
namespace eval ::ng45 {}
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
#@ End verbose source /home/d.zavarnitsyn/digital_flow_2026/lab5/data/processing_unit/floorplan/processing_unit_ng45.tcl
report_clocks -description > ./reports/clocks.rpt
check_timing -verbose > ./reports/check_timing_init.rpt
user_preplace
user_place
user_clock_tree_synthesis
#@ Begin verbose source ccopt_default.spec (pre)
if { [get_db clock_trees] != {} } {...}
namespace eval ::ccopt {}
namespace eval ::ccopt::ilm {}
set ::ccopt::ilm::ccoptSpecRestoreData {}
if { [catch {ccopt_check_and_flatten_ilms_no_restore}] } {...}
set ::ccopt::ilm::ccoptSpecRestoreData $::ccopt::ilm::ccoptRestoreILMState
set_db port:clk .cts_is_sdc_clock_root true
create_clock_tree -name clk -source clk -no_skew_group
set_db port:clk .cts_clock_period 10
set_db cts_timing_connectivity_info {}
create_skew_group -name clk/func -sources clk -auto_sinks
set_db skew_group:clk/func .cts_skew_group_include_source_latency true
set_db skew_group:clk/func .cts_skew_group_created_from_clock clk
set_db skew_group:clk/func .cts_skew_group_created_from_constraint_mode func
set_db skew_group:clk/func .cts_skew_group_created_from_delay_corners typ
check_clock_tree_convergence
if { [get_db ccopt_auto_design_state_for_ilms] == 0 } {...}
#@ End verbose source ccopt_default.spec
opt_design -post_cts -hold
user_route
user_extract_rc
user_sta
check_place ./reports/final/check_place.rpt
check_connectivity -type all -out_file ./reports/final/connectivity.rpt
check_connectivity -nets {VDD VSS} -type special -out_file ./reports/final/pg_connectivity.rpt
check_drc -out_file ./reports/final/drc.rpt
user_check_sources ./reports/final/sources.rpt
user_write_def
user_write_spef
write_db $::env(ENV_DB)
if {$::env(ENV_BATCH)} {
exit 
