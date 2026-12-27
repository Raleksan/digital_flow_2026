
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
    create_route_rule -name CTS_2W2S -width_multiplier "$::env(TOP_CTS_LAYER_name):$::env(BOT_CTS_LAYER_name) 2"  -spacing_multiplier "$::env(TOP_CTS_LAYER_name):$::env(BOT_CTS_LAYER_name) 2"
    create_route_type -name CTS_RULE   -bottom_preferred_layer $::env(BOT_CTS_LAYER_num) -top_preferred_layer $::env(TOP_CTS_LAYER_num) -route_rule CTS_2W2S

    # Use specified route rules for clock nets
    set_db cts_route_type_leaf   CTS_RULE
    set_db cts_route_type_trunk  CTS_RULE
    set_db cts_route_type_top    CTS_RULE

    create_clock_tree_spec -out_file ccopt_default.spec
    source ccopt_default.spec  
    if {$::env(ENV_DESIGN) eq "processing_unit"} {
        ccopt_design
    } else {
        # PODv2 flow used by the NanGate45 reference.
        clock_opt_design
    }
    # ------------------
    # reports
    # ------------------
    time_design -post_cts -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} 
    time_design -post_cts -report_only -expanded_views -report_dir ./reports/R.${STAGE} -report_prefix R.${STAGE} -hold

    user_reports

    # write db 
    write_db ./db/DB.$::env(ENV_DESIGN).${STAGE}.enc

}    



proc user_write_lef {top_layer} \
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
        set before [llength [get_db net:$net .special_vias]]
        update_power_vias -nets $net -add_vias 1 -bottom_layer metal9 -top_layer metal10
        set added [expr {[llength [get_db net:$net .special_vias]] - $before}]
        if {$added < 4} { error "$net ring: only $added new M9-M10 via objects" }
        puts "INFO: $net M9 sides $rects, M10 starts at y=$bottom and $top, added $added vias"
    }
}

# Check the actual shapes before placement and again on the routed design.
proc user_check_sources {report} {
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
        if {[llength $points] != 1 || [llength [lindex $points 0]] != 4} {
            error "Expected exactly one 'name x y layer' in $path"
        }
        lassign [lindex $points 0] name x y layer
        if {$layer ne $expected || ![string is double -strict $x] || ![string is double -strict $y]} {
            error "Invalid $expected source in $path"
        }
        set found 0
        set sides [get_db [get_db pg_nets $net] .special_wires -if ".layer.name == $layer"]
        if {![llength $sides]} { error "No $net wires on $layer" }
        foreach rect [get_db $sides .rect] {
            lassign $rect x0 y0 x1 y1
            if {$x0 < $x && $x < $x1 && $y0 < $y && $y < $y1} {
                lappend lines "$net $name ($x, $y) um inside $layer rectangle $rect"
                set found 1
                break
            }
        }
        if {!$found} { error "$path does not land inside a $net $layer conductor" }
        file copy -force $path ./in
    }
    set fd [open $report w]
    puts $fd [join $lines "\n"]
    close $fd
}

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


