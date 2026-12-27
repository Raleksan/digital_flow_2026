# ------------------------------------------------------------------------------
# Start
# ------------------------------------------------------------------------------

source $::env(FLOW_DIR)/steps.genus.tcl


step_genus_global_options
step_genus_read_mmmc

# NanGate45: load technology and cell LEFs together before init_design
# processes the QRC corner. Keep the IHP flow logical-only.
if {$::env(TECHNOLOGY) eq "NanGate45"} {
    if {![info exists ::env(ENV_LEF_FILES)] || [llength $::env(ENV_LEF_FILES)] < 2} {
        error "ENV_LEF_FILES must list the technology LEF followed by the cell LEF"
    }
    foreach lef_file $::env(ENV_LEF_FILES) {
        if {![file isfile $lef_file] || ![file readable $lef_file] || [file size $lef_file] == 0} {
            error "Missing, unreadable or empty LEF: $lef_file"
        }
    }
    puts "Genus: reading NanGate45 LEFs: $::env(ENV_LEF_FILES)"
    read_physical -lef $::env(ENV_LEF_FILES)
}

step_genus_read_hdl
step_genus_elaborate
step_genus_init_design
step_genus_gen
step_genus_map
step_genus_opt





# ------------------------------------------------------------------------------
# Finish
# ------------------------------------------------------------------------------
puts "============================"
puts "Synthesis Finished"
puts "============================"

if {$::env(ENV_BATCH)} { exit }
gui_show
