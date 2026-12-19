#!/bin/bash
# Staged pictures in four parallel hidden desktops. Usage: tools/shots.sh [WxH]
cd "$(dirname "$0")/.."
[ -f tools/local.env ] && . tools/local.env; PY=${PY:-python}; G=C:/Tools/Godot/Godot_v4.7.2-stable_win64.exe
i=0; O=${2:-title,den,range,board,rack,card nite,shop,wheel,fight,dark ram,boom,smoke,paid,dead pawn,vault,smash,alley,cops}
for set in $O; do
	i=$((i+1)); CAPTURE_LOG=run$i.log timeout 110 $PY -I tools/capture.py $G --fixed-fps 60 -- --shots --only=$set --size=${1:-2560x1080} &
done
wait
grep -hE "ERROR|error" run[1-4].log | sort | uniq -c | head
