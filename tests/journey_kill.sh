#!/bin/bash
# Journey 6 (real process kill): play a match in the real app, SIGKILL it at a chosen point, relaunch, and compare what the app restored with
# the last checkpoint it wrote. usage: tests/journey_kill.sh   Output lines: JOURNEY <case> PASS|FAIL <detail>; exit 0 only if all pass.
cd "$(dirname "$0")/.." || exit 2
OUT=${JOURNEY_OUT:-build/journey}; rm -rf "$OUT"; mkdir -p "$OUT"
FAILS=0
run_app() { # data-dir log args...
  local d=$1 log=$2; shift 2
  XDG_DATA_HOME=$d CT_TRACE_SAVES=1 xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 -- "$@" > "$log" 2>&1
}
case_run() { # name  wait-regex  extra-saves
  local name=$1 rx=$2 extra=${3:-0}
  local d; d=$(mktemp -d); local log1=$OUT/$name.play.log log2=$OUT/$name.resume.log
  XDG_DATA_HOME=$d CT_TRACE_SAVES=1 xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 -- --drive=1 --matches=1 --scale=3 --anim=1 > "$log1" 2>&1 &
  local pid=$!
  local waited=0
  while ! grep -qE "$rx" "$log1" 2>/dev/null; do sleep 0.2; waited=$((waited+1)); [ $waited -gt 600 ] && break; done
  local n=0; while [ $n -lt $extra ]; do sleep 0.3; n=$((n+1)); done
  # SIGKILL the whole process tree (xvfb-run, Xvfb and godot): no chance to save, flush or shut down
  pkill -9 -P $pid 2>/dev/null; pkill -9 -f "XDG_DATA_HOME=$d" 2>/dev/null; kill -9 $pid 2>/dev/null
  for p in $(pgrep -f "godot --path \. --rendering-driver opengl3 --resolution 720x1280 -- --drive=1 --matches=1 --scale=3"); do kill -9 $p 2>/dev/null; done
  sleep 1; wait $pid 2>/dev/null
  local last; last=$(grep "SAVED_MATCH" "$log1" | tail -n 1)
  if [ -z "$last" ]; then echo "JOURNEY $name FAIL no checkpoint was written before the kill (pattern '$rx' never matched)"; FAILS=$((FAILS+1)); return; fi
  run_app "$d" "$log2" --drive=resume
  local disk; disk=$(grep "RESUME DISK" "$log2" | head -n 1); local rest; rest=$(grep "RESUME RESTORED" "$log2" | head -n 1)
  local lsha; lsha=$(echo "$last" | sed -n 's/.*sha=\([0-9a-f]*\).*/\1/p'); local lball; lball=$(echo "$last" | sed -n 's/.*ball=\([0-9]*\).*/\1/p')
  local dsha; dsha=$(echo "$disk" | sed -n 's/.*sha=\([0-9a-f]*\).*/\1/p'); local dball; dball=$(echo "$disk" | sed -n 's/.*ball=\([0-9]*\).*/\1/p')
  local rsha; rsha=$(echo "$rest" | sed -n 's/.*sha=\([0-9a-f]*\).*/\1/p'); local rball; rball=$(echo "$rest" | sed -n 's/.*ball=\([0-9]*\).*/\1/p')
  if [ -z "$rest" ]; then echo "JOURNEY $name FAIL the app did not restore the match: $(grep -E 'RESUME (FAIL|NONE)' "$log2" | head -n 1)"; FAILS=$((FAILS+1)); return; fi
  # 1) the file on disk is the last checkpoint the app reported (or the one after it, if the kill landed between the write and the print)
  # 2) what the app restored equals the disk, except for the AI's next-over preparation (bowler, field, bouncer count): the AI picks those when
  #    the next over starts, and that choice is proven deterministic by test Q-REC-08. Any other difference is a failure.
  local other; other=$(grep "RESUME DIFF" "$log2" | grep -vE "/inn\[[0-9]+\]/(bowler|last_bowler|field|field_stale|over_bouncers|over_started|over_runs) " | head -n 3)
  if { [ "$dsha" = "$lsha" ] || [ "$dball" -eq $((lball+1)) ]; } && [ "$rball" = "$dball" ] && [ -z "$other" ]; then
    echo "JOURNEY $name PASS killed after checkpoint ball=$lball ($(echo "$last" | grep -o 'phase=[a-z]*')); disk ball=$dball is that checkpoint; restored ball=$rball; differences from disk: $(grep -c 'RESUME DIFF' "$log2") (next-over AI preparation only)"
  else
    echo "JOURNEY $name FAIL last_printed ball=$lball sha=$lsha | disk ball=$dball sha=$dsha | restored ball=$rball | unexpected differences: $other"; FAILS=$((FAILS+1))
  fi
}
case_run kill-after-12-checkpoints "SAVED_MATCH phase=play ball=1[2-9] " 0
case_run kill-mid-innings-2        "SAVED_MATCH phase=play ball=[4-9][0-9] " 1
case_run kill-at-innings-break     "SAVED_MATCH phase=break" 0
case_run kill-during-animation     "SAVED_MATCH phase=play ball=2[0-9] " 0
[ $FAILS -eq 0 ] && echo "JOURNEY SUMMARY all kill/resume cases passed" || echo "JOURNEY SUMMARY $FAILS case(s) failed"
exit $((FAILS>0))
