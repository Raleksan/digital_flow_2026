# ============================================================
# Lab 6: SimVision screenshots of the saved VCDs (run via simvision_shots.sh)
# ============================================================
# Each shot: one waveform window with signals from one or more runs,
# a time window and cursors. Xvfb -fbdir keeps the screen in SHOT_FB (XWD);
# the frame is copied to SHOT_OUT/<name>.xwd.

set RUN $::env(SHOT_RUN)
# SimVision puts goes to its own console: progress goes to a file
set LOG [open $::env(SHOT_OUT)/shots.log w]
proc log {s} { puts $::LOG $s; flush $::LOG }
foreach {db dir} {
    rtl   sim_rtl_no_gui
    nosdf sim_netlist_no_sdf_no_gui
    sdf   sim_netlist_no_gui
    sdf2  sim_netlist_no_gui_in2
} {
    database open $RUN/$dir/wave.trn -name $db
}

proc shot {args} {
    if {[catch {eval shot_ $args} m]} { log "FAIL [lindex $args 0]: $m" }
}

proc shot_ {name sigs from to cursors} {
    # a fresh window per shot; the previous one is closed afterwards
    set W [window new WaveWindow -name "W_$name" -geometry 1600x1000+0+0]
    #  items become labelled separator rows; signal names are
    # coloured by run so the same signal from several runs can be told apart
    array set col {rtl white nosdf cyan sdf yellow sdf2 orange}
    foreach s $sigs {
        set id [waveform add -using $W -signals [list $s]]
        set db [lindex [split $s :] 0]
        catch {waveform format $id -radix %x -height 22 -namecolor $col($db)}
    }
    waveform xview limits -using $W $from $to
    set i 0
    foreach t $cursors {
        set c [lindex {TimeA TimeB TimeC} $i]
        if {[catch {cursor set -using $c -time $t}]} { cursor new -name $c -time $t }
        incr i
    }
    update; after 3000; update
    exec cp $::env(SHOT_FB) $::env(SHOT_OUT)/$name.xwd
    # unused cursors are parked at 0, outside every shot's time window
    foreach c {TimeB TimeC} { catch {cursor set -using $c -time 0} }
    window close $W
    log "SNAP $name"
}

set TB blockB_tb
# escaped netlist names need a literal double backslash in SimVision paths
set CNT "$TB.dut.\\\\counter_reg\[0\] "
set FF  "$TB.dut.\\\\summator_reg\[0\] "

# 1. Same first counting cycles in all three runs: outputs change exactly on
#    the clk edge in RTL and netlist without SDF, slightly later with SDF.
#    Rows: clk rst_n valid_in data_in | count RTL/noSDF/SDF | sum RTL/noSDF/SDF
shot compare_start [list \
    rtl::$TB.clk rtl::$TB.rst_n rtl::$TB.valid_in rtl::$TB.data_in \
    rtl::$TB.count nosdf::$TB.count sdf::$TB.count \
    rtl::$TB.sum nosdf::$TB.sum sdf::$TB.sum] 20ns 75ns {35ns}

# 2. Zoom on the selected transition count[0] 0->1 after the 35 ns edge,
#    through the clock tree to the output port (SDF run).
#    Rows: RTL clk, count | SDF clk, CTS_1, counter_reg[0]/CLK, /Q, count
shot sdf_count0_path [list \
    rtl::$TB.clk rtl::$TB.count \
    sdf::$TB.clk sdf::$TB.dut.CTS_1 sdf::${CNT}.CLK sdf::${CNT}.Q sdf::$TB.count] \
    34.9ns 35.5ns {35ns 35.382ns}

# 3. Clock skew: the same edge at the earliest and latest flop CLK pins.
#    Rows: clk, CTS_2, CTS_1, min_reg[24]/CLK, counter_reg[0]/CLK, summator_reg[31]/CLK
shot sdf_clock_skew [list \
    sdf::$TB.clk sdf::$TB.dut.CTS_2 sdf::$TB.dut.CTS_1 \
    "sdf::$TB.dut.\\\\min_reg\[24\] .CLK" sdf::${CNT}.CLK \
    "sdf::$TB.dut.\\\\summator_reg\[31\] .CLK"] 35.05ns 35.15ns {35.102ns 35.113ns}

# 4. First setup violation (T8, sum saturation): D of summator_reg[0] settles
#    108 ps before CLK with 125 ps required, notifier toggles, Q becomes X.
#    Rows: clk valid_in data_in | summator_reg[0] D CLK notifier Q | sum RTL/SDF
shot sdf_setup_violation [list \
    sdf::$TB.clk sdf::$TB.valid_in sdf::$TB.data_in \
    sdf::${FF}.D sdf::${FF}.CLK sdf::${FF}.notifier sdf::${FF}.Q \
    rtl::$TB.sum sdf::$TB.sum] 764ns 792ns {774.998ns 775.106ns}

# 4b. Zoom on that edge: D rises at 774.998 ns, CLK at 775.106 ns (108 ps < 125 ps).
shot sdf_setup_violation_zoom [list \
    sdf::$TB.clk sdf::${FF}.D sdf::${FF}.CLK sdf::${FF}.notifier sdf::${FF}.Q sdf::$TB.sum] \
    774.85ns 775.6ns {774.998ns 775.106ns}

# 5. Same moment, inputs 2 ns after the edge (SDC input delay): no violation.
#    The clock is high for 2 ns, so the same edge is at 778 ns.
#    Rows: clk valid_in data_in | summator_reg[0] D CLK notifier Q | sum
shot sdf2_no_violation [list \
    sdf2::$TB.clk sdf2::$TB.valid_in sdf2::$TB.data_in \
    sdf2::${FF}.D sdf2::${FF}.CLK sdf2::${FF}.notifier sdf2::${FF}.Q \
    sdf2::$TB.sum] 767ns 795ns {778ns}

close $LOG
exit
