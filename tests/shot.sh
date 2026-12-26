#!/bin/bash
# usage: tests/shot.sh <screen> <out.png> [WxH] [wait] [json args] [devsetup] [after]
cd "$(dirname "$0")/.."
RES=${3:-1280x720}
timeout 90 xvfb-run -a -s "-screen 0 ${RES}x24" godot --rendering-driver opengl3 --resolution $RES -- --shot=$1 --out=$2 --wait=${4:-1.0} --args="${5:-{\}}" ${6:+--devsetup=$6} ${7:+--after=$7} --audit="${AUDIT:-$(basename "$2" .png)}" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|saved|ERROR:|^AUDIT|^DRAWCALLS" | grep -v ALSA | head -60
