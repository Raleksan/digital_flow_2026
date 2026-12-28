#!/bin/bash
# Keep the original shortcut, using the same sources and options as make.
set -eu
cd "$(dirname "$0")/.."
case "$#" in
    0) exec make sim_rtl ;;
esac
if [[ $1 == -nogui ]]; then
    shift
    exec make lab6 "$@"
fi
exec make "$@"
