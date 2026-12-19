#!/bin/bash
# Everything that can be checked without a window: the route tests in three parts, plus two real processes over the network.
cd "$(dirname "$0")/.."
G=/c/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe
run() { timeout 100 $G --headless --path . --log-file "$1" -- "${@:2}" 2>&1 | grep -E "FAIL|ERROR|passed|   at:|no option" | sort | uniq -c | head -15; }
for i in 1 2 3; do run run_t$i.log --test --part=$i/3 & done
run run_h.log --host-test & run run_j.log --join-test & wait
