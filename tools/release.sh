#!/bin/bash
# Export the Windows build, then check that build itself: route tests, two processes over the network, pictures.
cd "$(dirname "$0")/.."
G=/c/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe; [ -f tools/local.env ] && . tools/local.env; PY=${PY:-python}
D=dist/NightOwl; X=$D/NightOwl.exe; mkdir -p $D; cp -n /c/Tools/GodotSteam-4.7.2/win64/steam_api64.dll $D/
$G --headless --path . --export-release "Windows Desktop" $X 2>&1 | grep -iE "error"
cp steam_appid.txt $D/; ls -la $D
run() { timeout 100 $X --headless --log-file "$PWD/$1" -- "${@:2}" >/dev/null 2>&1; grep -hE "FAIL|ERROR|passed|   at:" "$1" | sort | uniq -c | head -12; }
for i in 1 2 3; do run run_t$i.log --test --part=$i/3 & done
run run_h.log --host-test & run run_j.log --join-test & wait
i=0; for s in title,den,fight,boom pawn,smash,cops,board; do i=$((i+1)); CAPTURE_LOG=run$i.log timeout 90 $PY -I tools/capture.py $X --fixed-fps 60 -- --shots --only=$s --size=1920x1080 & done
CAPTURE_LOG=run_mix.log timeout 70 $PY -I tools/capture.py $X -- --shots --only=mix --size=1280x720 & wait
grep -hE "ERROR|MIX" run1.log run2.log run_mix.log | head; ls $D/shots
