#!/bin/bash
# Lab 5: render the Voltus IR map of one saved result without a real display.
# usage (from lab5/, on the CAD server): flow_scripts/voltus_gui_shots.sh <A|B> <static|dynamic>
# Output: run/shots/<PDN>_<kind>/ir.png
set -e
v=$1; k=$2
L=$(cd "$(dirname "$0")/.." && pwd)
export SHOT_DB=$L/run/innovus_impl_$v/db/DB.s13207.Route.enc
export SHOT_POWER_DB=$L/run/voltus.${k}_$v/out/${k}_power/${k}_power.db
export SHOT_STATE=$(ls -d "$L"/run/voltus.${k}_$v/reports/${k}_rail/CORE_* | tail -1)
export SHOT_OUT=$L/run/shots/${v}_$k
rm -rf "$SHOT_OUT"; mkdir -p "$SHOT_OUT"
cd "$SHOT_OUT"
xvfb-run -a -s "-screen 0 1920x1200x24" timeout 900 voltus -stylus \
    -init "$L/flow_scripts/flow.voltus.shots.tcl" -log voltus.log < /dev/null > stdout.txt 2>&1
grep -h '^SNAP' voltus.log*
