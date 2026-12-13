if {![namespace exists ::IMEX]} { namespace eval ::IMEX {} }
set ::IMEX::dataVar [file dirname [file normalize [info script]]]
set ::IMEX::libVar ${::IMEX::dataVar}/libs

create_library_set -name worst\
   -timing\
    [list ${::IMEX::libVar}/mmmc/sg13g2_stdcell_slow_1p08V_125C.lib]
create_library_set -name best\
   -timing\
    [list ${::IMEX::libVar}/mmmc/sg13g2_stdcell_fast_1p32V_m40C.lib]
create_library_set -name typ\
   -timing\
    [list ${::IMEX::libVar}/mmmc/sg13g2_stdcell_typ_1p20V_25C.lib]
create_opcond -name worst -process 1 -voltage 1.08 -temperature 125
create_opcond -name best -process 1 -voltage 1.32 -temperature -40
create_opcond -name typ -process 1 -voltage 1.2 -temperature 25
create_timing_condition -name worst\
   -library_sets [list worst]\
   -opcond worst
create_timing_condition -name best\
   -library_sets [list best]\
   -opcond best
create_timing_condition -name typ\
   -library_sets [list typ]\
   -opcond typ
create_rc_corner -name worst\
   -pre_route_res 1\
   -post_route_res 1\
   -pre_route_cap 1\
   -post_route_cap 1\
   -post_route_cross_cap 1\
   -pre_route_clock_res 0\
   -pre_route_clock_cap 0\
   -temperature 125
create_rc_corner -name best\
   -pre_route_res 1\
   -post_route_res 1\
   -pre_route_cap 1\
   -post_route_cap 1\
   -post_route_cross_cap 1\
   -pre_route_clock_res 0\
   -pre_route_clock_cap 0\
   -temperature -40
create_rc_corner -name typ\
   -pre_route_res 1\
   -post_route_res 1\
   -pre_route_cap 1\
   -post_route_cap 1\
   -post_route_cross_cap 1\
   -pre_route_clock_res 0\
   -pre_route_clock_cap 0\
   -temperature 25
create_delay_corner -name worst\
   -timing_condition {worst}\
   -rc_corner worst
create_delay_corner -name best\
   -timing_condition {best}\
   -rc_corner best
create_delay_corner -name typ\
   -timing_condition {typ}\
   -rc_corner typ
create_constraint_mode -name func\
   -sdc_files\
    [list ${::IMEX::dataVar}/mmmc/modes/func/func.sdc]
create_analysis_view -name view_worst -constraint_mode func -delay_corner worst -latency_file ${::IMEX::dataVar}/mmmc/views/view_worst/latency.sdc
create_analysis_view -name view_best -constraint_mode func -delay_corner best -latency_file ${::IMEX::dataVar}/mmmc/views/view_best/latency.sdc
set_analysis_view -setup [list view_worst] -hold [list view_best]
