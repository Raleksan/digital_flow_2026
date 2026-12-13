#!/bin/bash
# Lab 6: SimVision screenshots of the four saved runs without a real display.
# usage (from lab6/, on the CAD server, after the sims): flow_scripts/simvision_shots.sh
# Output: run/shots/<name>.xwd; convert: magick xwd:<f>.xwd -crop 1600x1000+0+0 <f>.png
set -e
L=$(cd "$(dirname "$0")/.." && pwd)
for d in sim_rtl_no_gui sim_netlist_no_sdf_no_gui sim_netlist_no_gui sim_netlist_no_gui_in2; do
    (cd "$L/run/$d" && simvisdbutil blockB_tb.vcd -SST2 -OUTPUT wave -OVERWRITE -QUIET)
done
export SHOT_RUN=$L/run SHOT_OUT=$L/run/shots
mkdir -p "$SHOT_OUT"
fb=$(mktemp -d /tmp/sv_fb.XXXXXX); export SHOT_FB=$fb/Xvfb_screen0
disp=:$((200 + RANDOM % 300))
# -fbdir makes Xvfb keep its screen in an XWD file: the server has no xwd/import
Xvfb $disp -screen 0 1600x1000x24 -fbdir "$fb" -nolisten tcp & xp=$!
trap 'kill $xp 2>/dev/null; rm -rf "$fb"' EXIT
sleep 2
cd "$SHOT_OUT"
DISPLAY=$disp timeout 600 simvision -nosplash -input "$L/flow_scripts/simvision.shots.tcl" > simvision.out 2>&1
cat shots.log
