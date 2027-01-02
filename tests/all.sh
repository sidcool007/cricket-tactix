#!/bin/bash
# One command that tests everything. Usage: tests/all.sh [quick|full]   (default quick, ~12 min; full adds strategy sweeps, ~35 min)
# Needs: godot on PATH, xvfb-run, python3 with Pillow. Writes build/test-report/ (logs, screenshots, contact sheets, summary.txt).
# Exit code 0 only if every check passed.
cd "$(dirname "$0")/.." || exit 2
MODE=${1:-quick}
SEG=${SEG:-all}      # a: checks and the long career, format and calendar simulations; c: exploit sweeps and soak simulations; b: UI bots, audits and screenshots; all: everything. c and b append to the report of the segments before them
R=build/test-report; [ "$SEG" = b ] || [ "$SEG" = c ] || rm -rf "$R"; mkdir -p "$R/shots" "$R/logs"
FAILS=0; ROWS=()
{ [ "$SEG" = b ] || [ "$SEG" = c ]; } && [ -f "$R/rows.txt" ] && while IFS= read -r l; do ROWS+=("$l"); case "$l" in *" FAIL "*) FAILS=$((FAILS+1));; esac; done < "$R/rows.txt"
row() { ROWS+=("$(printf '%-34s %-5s %s' "$1" "$2" "$3")"); [ "$2" = PASS ] || FAILS=$((FAILS+1)); }
# check <name> <log> <must-match regex> <must-not-match regex>
verdict() {
  local name=$1 log=$2 good=$3 bad=$4
  if grep -qE "$bad" "$log"; then row "$name" FAIL "$(grep -E "$bad" "$log" | head -n 1 | cut -c1-90)"
  elif grep -qE "$good" "$log"; then row "$name" PASS "$(grep -E "$good" "$log" | tail -n 1 | cut -c1-90)"
  else row "$name" FAIL "expected output not found (timeout or crash), see $log"; fi
}
BAD='SCRIPT ERROR|Parse Error|FAIL|violation: [^0]|Segmentation|crash'
gd() { local n=$1; shift; [ "$n" = cup ] && n=cup_integrity; timeout "${T:-900}" godot --headless --script "$@" > "$R/logs/$n.log" 2>&1; }

godot --headless --import > "$R/logs/import.log" 2>&1
verdict "import / compile" "$R/logs/import.log" "." "SCRIPT ERROR|Parse Error"
if [ "$SEG" = a ] || [ "$SEG" = all ]; then

gd unit tests/run_tests.gd;                     verdict "engine unit tests" "$R/logs/unit.log" "checks, 0 failures" "[1-9][0-9]* failures|SCRIPT ERROR"
gd fuzz tests/fuzz_engine.gd -- 100;            verdict "engine fuzzer (100 matches)" "$R/logs/fuzz.log" "no violations" "FUZZ RESULT: [^n]|SCRIPT ERROR"
XDG_DATA_HOME=$(mktemp -d) T=120 gd cup tests/cup_integrity.gd; verdict "Cup integrity (no free retries)" "$R/logs/cup_integrity.log" "CUP INTEGRITY OK" "CUP INTEGRITY FAIL|CUP FAIL|SCRIPT ERROR"
XDG_DATA_HOME=$(mktemp -d) T=600 gd spec tests/spec_rules.gd
verdict "executable rules and design spec" "$R/logs/spec.log" "SPEC SUMMARY (6[5-9]|[7-9][0-9]|[0-9]{3,}) requirements, 0 failed" "SPEC [A-Z0-9-]+ FAIL|SCRIPT ERROR|SPEC SUMMARY [0-9]+ requirements, [1-9]"
python3 - "$R/logs/spec.log" > "$R/spec_report.md" <<'PY'
import re,sys
rows=[l.split(" ",3) for l in open(sys.argv[1]) if l.startswith("SPEC R-")]
print("# Executable specification report\n\n| ID | Result | Requirement |\n|---|---|---|")
for r in rows:
    m=re.match(r"(PASS|FAIL) (.*)",r[3].strip() if len(r)>3 else "")
    print("| %s | %s | %s |"%(r[1],r[2],(r[3] if len(r)>3 else "").strip()))
print("\n%d requirements" % len(rows))
PY
XDG_DATA_HOME=$(mktemp -d) T=2400 gd qa tests/qa_modules.gd
verdict "module QA checks (cup, daily, career, challenges, settings, data, profile)" "$R/logs/qa.log" "QA SUMMARY ([5-9][0-9]|[0-9]{3,}) checks, 0 failed" "QA [A-Z0-9-]+ FAIL|SCRIPT ERROR|QA SUMMARY [0-9]+ checks, [1-9]"
T=400 gd evseq tests/event_sequence.gd -- 3;  verdict "event-sequence referee + deterministic replay (18 matches, every format)" "$R/logs/evseq.log" "EVSEQ RESULT: no violations" "EVSEQ VIOLATION|SCRIPT ERROR"
gd smoke tests/smoke.gd;                        verdict "smoke (one full simulated match)" "$R/logs/smoke.log" "done in" "SCRIPT ERROR|FAIL"
gd calib tests/calibrate.gd -- 150 quick
# calibration bands: realistic T20 ranges, wide enough for N=150 noise
python3 - "$R/logs/calib.log" > "$R/logs/calib.check" <<'PY'
import re,sys
t=open(sys.argv[1]).read()
def g(p): 
    m=re.search(p,t); return float(m.group(1)) if m else None
checks=[("runs/over",g(r"runs/over ([\d.]+)"),7.0,9.2),("dot%",g(r"dot% ([\d.]+)"),34,48),("boundary%",g(r"boundary% ([\d.]+)"),12,20),
        ("wkts/inn",g(r"wkts/inn ([\d.]+)"),4.8,7.0),("chase win%",g(r"chase win ([\d.]+)"),42,62)]
bad=[f"{n}={v} outside {lo}-{hi}" for n,v,lo,hi in checks if v is None or not lo<=v<=hi]
print("CALIB OK "+", ".join(f"{n} {v}" for n,v,_,_ in checks) if not bad else "CALIB FAIL "+"; ".join(bad))
PY
verdict "calibration bands (150 matches)" "$R/logs/calib.check" "CALIB OK" "CALIB FAIL"
T=600 gd strength tests/strength_probe.gd -- 100;  verdict "team strength spread (best v worst 50-78%)" "$R/logs/strength.log" "team 0 beats team 7: (5[0-9]|6[0-9]|7[0-8])% of" "SCRIPT ERROR"
T=1800 gd experience tests/experience.gd -- 500;  verdict "experience guardrails (tension, boredom)" "$R/logs/experience.log" "EXPERIENCE SUMMARY 0 guardrails failed" "EXPERIENCE FAIL|SCRIPT ERROR"
T=1500 gd replay tests/replay_study.gd -- 12;  verdict "replayability guardrails (12 matches x 2 pairings)" "$R/logs/replay.log" "REPLAY SUMMARY 0 guardrail" "REPLAY FAIL|SCRIPT ERROR"
T=900 gd variety tests/commentary_variety.gd -- 30;  verdict "commentary variety guardrails (30 matches)" "$R/logs/variety.log" "VARIETY SUMMARY 0 guardrail" "SCRIPT ERROR"
T=300 gd indiv tests/individual_stats.gd -- 240;  verdict "individual statistics guardrails (240 innings)" "$R/logs/indiv.log" "INDIVIDUAL SUMMARY 0 guardrail" "SCRIPT ERROR"


# Long-horizon simulations (full run only): whole careers, interrupted seasons, focus-mode matches, every league and format, hundreds of recorded matches
if [ "$MODE" = full ]; then
  XS=$(mktemp -d)
  sim() { local n=$1; shift; XDG_DATA_HOME=$XS/$n timeout 3000 godot --headless --script "$@" > "$R/logs/$n.log" 2>&1; }
  # two waves: nine long jobs on four cores otherwise starve each other past their time limit
  sim sim_cap tests/sim_career.gd -- kind=captain seeds=6 seasons=25 first=1 &
  sim sim_pl_bat tests/sim_career.gd -- kind=player role=BAT seeds=3 seasons=25 &
  sim sim_pl_bowl tests/sim_career.gd -- kind=player role=BOWL seeds=3 seasons=25 &
  sim sim_pl_ar tests/sim_career.gd -- kind=player role=AR seeds=3 seasons=25 first=9 &
  wait
  sim sim_jobs_amb tests/sim_jobs.gd -- policy=ambitious seeds=5 seasons=18 &
  sim sim_jobs_loyal tests/sim_jobs.gd -- policy=loyal seeds=4 seasons=18 first=20 &
  sim sim_jobs_rover tests/sim_jobs.gd -- policy=rover seeds=4 seasons=18 first=40 &
  sim sim_capt tests/sim_cap.gd -- role=BAT seeds=4 seasons=22 &
  sim sim_capt_bowl tests/sim_cap.gd -- role=BOWL seeds=3 seasons=22 first=20 &
  wait
  verdict "coach jobs sim: ambitious, 5 x 18 seasons" "$R/logs/sim_jobs_amb.log" "SIMJ SUMMARY .* violations=0" "SCRIPT ERROR|SIMJ VIOLATION"
  verdict "coach jobs sim: loyal, 4 x 18 seasons" "$R/logs/sim_jobs_loyal.log" "SIMJ SUMMARY .* violations=0" "SCRIPT ERROR|SIMJ VIOLATION"
  verdict "coach jobs sim: rover, 4 x 18 seasons" "$R/logs/sim_jobs_rover.log" "SIMJ SUMMARY .* violations=0" "SCRIPT ERROR|SIMJ VIOLATION"
  verdict "captaincy sim: batter, 4 x 22 seasons" "$R/logs/sim_capt.log" "SIMC2 SUMMARY .* violations=0" "SCRIPT ERROR|SIMC2 VIOLATION"
  verdict "captaincy sim: bowler, 3 x 22 seasons" "$R/logs/sim_capt_bowl.log" "SIMC2 SUMMARY .* violations=0" "SCRIPT ERROR|SIMC2 VIOLATION"
  verdict "career sim: captain, 6 x 25 seasons" "$R/logs/sim_cap.log" "SIMC SUMMARY .* violations=0" "SCRIPT ERROR|SIMC VIOLATION"
  verdict "career sim: batter, 3 x 25 seasons" "$R/logs/sim_pl_bat.log" "SIMC SUMMARY .* violations=0" "SCRIPT ERROR|SIMC VIOLATION"
  verdict "career sim: bowler, 3 x 25 seasons" "$R/logs/sim_pl_bowl.log" "SIMC SUMMARY .* violations=0" "SCRIPT ERROR|SIMC VIOLATION"
  verdict "career sim: all-rounder, 3 x 25 seasons" "$R/logs/sim_pl_ar.log" "SIMC SUMMARY .* violations=0" "SCRIPT ERROR|SIMC VIOLATION"
  # formats and the calendar: calibration per format, the format fuzzer (with a Test referee), and calendar / dual-duty seasons
  sim fcal_odi tests/format_calib.gd -- ODI 80 quick &
  sim fcal_odi_full tests/format_calib.gd -- ODI 24 full &
  sim fcal_h100 tests/format_calib.gd -- H100 80 quick &
  sim fcal_test tests/format_calib.gd -- TEST 100 quick &
  sim fuzz_formats tests/fuzz_formats.gd -- 40 &
  sim evseq_full tests/event_sequence.gd -- 40 &
  sim sim_cal_pl tests/sim_cal.gd -- kind=player seeds=4 seasons=14 &
  sim sim_cal_co tests/sim_cal.gd -- kind=coach seeds=3 seasons=12 first=5 &
  wait
  python3 - "$R/logs" > "$R/logs/fcal.check" <<'PY'
import re,sys
d=sys.argv[1]
bands={"fcal_odi":("ODI",{"rpo":(5.0,6.5),"dot%":(48,60),"boundary%":(7,13),"wkts/100b":(2.0,3.4),"inn_avg":(225,310),"allout%":(15,45)}),
 "fcal_odi_full":("ODI",{"rpo":(5.0,6.6),"inn_avg":(225,315),"allout%":(15,55)}),
 "fcal_h100":("H100",{"rpo":(6.4,7.9),"dot%":(34,46),"boundary%":(13,21),"wkts/100b":(3.4,5.8),"inn_avg":(130,165)}),
 "fcal_test":("TEST",{"rpo":(2.8,3.9),"dot%":(62,74),"boundary%":(3.5,7.5),"wkts/100b":(1.2,2.1),"allout%":(50,85),"draws":(3,25)})}
bad=[];ok=[]
for f,(fmt,bs) in bands.items():
    t=open(d+"/"+f+".log").read()
    m=re.search(r"FCAL fmt=%s .*"%fmt,t)
    if not m: bad.append(f+" no result"); continue
    vals=dict(re.findall(r"(\S+)=([\d.]+)",m.group(0)))
    for k,(lo,hi) in bs.items():
        v=float(vals.get(k,"nan"))
        if not lo<=v<=hi: bad.append("%s %s=%s outside %s-%s"%(f,k,v,lo,hi))
    ok.append("%s rpo %s avg %s"%(fmt,vals.get("rpo"),vals.get("inn_avg")))
print("FCAL OK "+"; ".join(ok) if not bad else "FCAL FAIL "+"; ".join(bad))
PY
  verdict "format calibration bands (ODI quick+full, Hundred, Test)" "$R/logs/fcal.check" "FCAL OK" "FCAL FAIL"
  verdict "format fuzzer: every format, Test referee (240 matches)" "$R/logs/fuzz_formats.log" "FUZZF RESULT: no violations" "FUZZF VIOLATION|SCRIPT ERROR"
  verdict "event-sequence referee + deterministic replay (240 matches)" "$R/logs/evseq_full.log" "EVSEQ RESULT: no violations" "EVSEQ VIOLATION|SCRIPT ERROR"
  verdict "calendar sim: player with several teams, 4 x 14 seasons" "$R/logs/sim_cal_pl.log" "SIMCAL SUMMARY .* violations=0" "SCRIPT ERROR|SIMCAL VIOLATION"
  verdict "calendar sim: coach with a club and a country, 3 x 12 seasons" "$R/logs/sim_cal_co.log" "SIMCAL SUMMARY .* violations=0" "SCRIPT ERROR|SIMCAL VIOLATION"
fi

fi
# a segment ends here: its rows are kept for the next one, which writes the combined report
segment_end() { printf '%s\n' "${ROWS[@]}" > "$R/rows.txt"
  { echo "Cricket Tactix test report ($MODE, segment $SEG) $(date -u +%FT%TZ)"; printf '%s\n' "${ROWS[@]}"; echo; [ $FAILS -eq 0 ] && echo "SEGMENT $SEG PASS" || echo "$FAILS FAILED"; } | tee "$R/summary_$SEG.txt"
  exit $((FAILS>0)); }
[ "$SEG" = a ] && segment_end
# segment c: the exploit sweeps and the soak simulations (full mode only)
if [ "$SEG" = c ] || [ "$SEG" = all ]; then
if [ "$MODE" = full ]; then
  XS=$(mktemp -d)
  sim() { local n=$1; shift; XDG_DATA_HOME=$XS/$n timeout 3000 godot --headless --script "$@" > "$R/logs/$n.log" 2>&1; }
if [ "$MODE" = full ]; then
  T=3000 gd strat tests/strategies.gd -- 30 10 2
  python3 - "$R/logs/strat.log" > "$R/logs/strat.check" <<'PY'
import re,sys
w={m.group(1):int(m.group(2)) for m in re.finditer(r"^(\w+)\s+win% (\d+)",open(sys.argv[1]).read(),re.M)}
fixed=[v for k,v in w.items() if k.startswith("always")]
print("STRAT OK smart %d vs best fixed %d"%(w.get("smart",-1),max(fixed or [0])) if w.get("smart",-1)>max(fixed or [0]) else "STRAT FAIL smart %s vs fixed %s"%(w.get("smart"),fixed))
PY
  verdict "batting exploit sweep" "$R/logs/strat.check" "STRAT OK" "STRAT FAIL"
  T=3000 gd bowl tests/bowl_strategies.gd -- 20 20 2
  python3 - "$R/logs/bowl.log" > "$R/logs/bowl.check" <<'PY'
import re,sys
w={m.group(1):int(m.group(2)) for m in re.finditer(r"^(\w+)\s+concede [\d.]+\s+wkts [\d.]+\s+win% (\d+)",open(sys.argv[1]).read(),re.M)}
fixed=[v for k,v in w.items() if k in("good","yorker","short","slower")]
print("BOWL OK best fixed %d vs hint %d"%(max(fixed or [0]),w.get("hint",-1)) if fixed and max(fixed)<=w.get("hint",-1)+10 else "BOWL FAIL %s"%w)
PY
  verdict "bowling exploit sweep" "$R/logs/bowl.check" "BOWL OK" "BOWL FAIL"
fi
  sim sim_focus tests/sim_soak.gd -- mode=focus n=60 &
  sim sim_resume tests/sim_soak.gd -- mode=resume n=24 &
  sim sim_profile tests/sim_soak.gd -- mode=profile n=150 &
  sim sim_worlds tests/sim_soak.gd -- mode=worlds n=240 &
  sim sim_faults tests/sim_soak.gd -- mode=faults &
  sim sim_coach tests/sim_soak.gd -- mode=coach n=8 &
  wait
  verdict "focus-mode matches (60, every role)" "$R/logs/sim_focus.log" "SOAK SUMMARY focus .* violations=0" "SCRIPT ERROR|SOAK VIOLATION"
  verdict "interrupted seasons equal uninterrupted (24)" "$R/logs/sim_resume.log" "SOAK SUMMARY resume .* violations=0" "SCRIPT ERROR|SOAK VIOLATION"
  verdict "profile soak (150 recorded matches)" "$R/logs/sim_profile.log" "SOAK SUMMARY profile .* violations=0" "SCRIPT ERROR|SOAK VIOLATION"
  verdict "assistant coach plays whole matches (4 plans x 8)" "$R/logs/sim_coach.log" "SOAK SUMMARY coach .* violations=0" "SCRIPT ERROR|SOAK VIOLATION"
  verdict "fault injection (bad saves, wrong-phase calls)" "$R/logs/sim_faults.log" "SOAK SUMMARY faults .* violations=0" "SCRIPT ERROR|SOAK VIOLATION"
  verdict "all leagues and formats (240 matches)" "$R/logs/sim_worlds.log" "SOAK SUMMARY worlds .* violations=0" "SCRIPT ERROR|SOAK VIOLATION"
fi
fi
[ "$SEG" = c ] && segment_end
# UI bots on the real scenes (software GL under xvfb)
XD=$(mktemp -d)
ui() { local n=$1; shift; XDG_DATA_HOME=$XD/$n timeout 400 xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 -- "$@" > "$R/logs/$n.log" 2>&1; }
ui drive --drive=1 --matches=1 --scale=8;       verdict "UI bot: full match" "$R/logs/drive.log" "DRIVE OK" "SCRIPT ERROR|DRIVE FAIL|orphans=[1-9]"
verdict "new player: taps to first decision (<= 14)" "$R/logs/drive.log" "DRIVE FIRST_DECISION taps=([1-9]|1[0-4]) " "DRIVE FIRST_DECISION taps=(1[5-9]|[2-9][0-9])"
ui assist --drive=1 --matches=1 --scale=8 --assist=1; verdict "UI bot: full match with the assistant coach" "$R/logs/assist.log" "DRIVE OK presses=([0-9]|[1-5][0-9]) " "SCRIPT ERROR|DRIVE FAIL|DRIVE TIMEOUT"
ui pacing --pacing=30;                          verdict "pacing (match duration at 1x/2x)" "$R/logs/pacing.log" "PACING OK" "PACING FAIL|SCRIPT ERROR"
ui drive_odi --drive=1 --matches=1 --scale=10 --format=ODI;   verdict "UI bot: full ODI" "$R/logs/drive_odi.log" "DRIVE OK" "SCRIPT ERROR|DRIVE FAIL|DRIVE TIMEOUT"
ui drive_h100 --drive=1 --matches=1 --scale=10 --format=H100; verdict "UI bot: full Hundred" "$R/logs/drive_h100.log" "DRIVE OK" "SCRIPT ERROR|DRIVE FAIL|DRIVE TIMEOUT"
ui drive_test --drive=1 --matches=1 --scale=10 --format=TEST; verdict "UI bot: full Test (declarations, break panels, four innings)" "$R/logs/drive_test.log" "DRIVE OK" "SCRIPT ERROR|DRIVE FAIL|DRIVE TIMEOUT"
ui cup --drive=cup --scale=8;                   verdict "UI bot: Tactix Cup" "$R/logs/cup.log" "DRIVE OK" "SCRIPT ERROR|DRIVE FAIL"
ui chaos --drive=chaos --scale=10;              verdict "UI chaos soak (3000 actions)" "$R/logs/chaos.log" "soft_locks=0 violations=0" "SCRIPT ERROR|soft_locks=[1-9]|violations=[1-9]"
verdict "touch targets >= 82 px" "$R/logs/chaos.log" "small touch targets \(<82 px tall at 720 wide\): 0" "small touch targets \(<82 px tall at 720 wide\): [1-9]"

# Screenshot matrix: every screen at every brief size, then automated sanity (not blank, nothing painted past the safe bottom margin)
SIZES="540x960 720x1280 720x1560 800x1066"
: > "$R/logs/shots.log"        # this stage only: an earlier run's lines must never decide this run's verdict
for sz in $SIZES; do
  for s in menu setup tournament challenges teams stats settings; do tests/shot.sh $s "$R/shots/${sz}_$s.png" $sz 1.2 >> "$R/logs/shots.log" 2>&1; done
  tests/shot.sh result "$R/shots/${sz}_result.png" $sz 1.0 '{}' result >> "$R/logs/shots.log" 2>&1
  tests/shot.sh result "$R/shots/${sz}_result_analysis.png" $sz 1.0 '{}' result tab_analysis >> "$R/logs/shots.log" 2>&1
  tests/shotset.sh "$R/shots" $sz >> "$R/logs/shots.log" 2>&1
done
# more states for the audit: setup steps, toss, innings break, Cup in progress, career tabs, player card, many-extras over, first-run guide
for sz in 540x960 720x1280; do
  AUDIT="st_${sz}_setup2" tests/shot.sh setup "$R/shots/st_${sz}_setup2.png" $sz 1.2 '{"mode":"quick","step":1}' >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_setup3" tests/shot.sh setup "$R/shots/st_${sz}_setup3.png" $sz 1.2 '{"mode":"quick","step":2}' >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_toss" tests/shot.sh match "$R/shots/st_${sz}_toss.png" $sz 1.2 '{}' toss >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_break" tests/shot.sh match "$R/shots/st_${sz}_break.png" $sz 1.5 '{"role":"bat","balls":2}' match break >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_cup" tests/shot.sh tournament "$R/shots/st_${sz}_cup.png" $sz 1.2 '{}' cup >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_records" tests/shot.sh stats "$R/shots/st_${sz}_records.png" $sz 1.0 '{}' '' tab_records >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_achievements" tests/shot.sh stats "$R/shots/st_${sz}_achievements.png" $sz 1.0 '{}' '' tab_achievements >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_playercard" tests/shot.sh teams "$R/shots/st_${sz}_playercard.png" $sz 1.0 '{}' '' playercard >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_odds" tests/shot.sh match "$R/shots/st_${sz}_odds.png" $sz 1.5 '{"role":"bat","balls":7}' match odds >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_new" tests/shot.sh career "$R/shots/st_${sz}_career_new.png" $sz 1.2 '{}' >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_mid" tests/shot.sh career "$R/shots/st_${sz}_career_mid.png" $sz 1.2 '{"midseason":true}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_off" tests/shot.sh career "$R/shots/st_${sz}_career_off.png" $sz 1.2 '{"seasons":1}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_player" tests/shot.sh career "$R/shots/st_${sz}_career_player.png" $sz 1.2 '{"kind":"player","seasons":1}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_offers" tests/shot.sh career "$R/shots/st_${sz}_career_offers.png" $sz 1.2 '{"seasons":3,"rep":60}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_dual" tests/shot.sh career "$R/shots/st_${sz}_career_dual.png" $sz 1.2 '{"seasons":3,"rep":85,"country":true}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_sacked" tests/shot.sh career "$R/shots/st_${sz}_career_sacked.png" $sz 1.2 '{"seasons":2,"sacked":true}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_capoffer" tests/shot.sh career "$R/shots/st_${sz}_career_capoffer.png" $sz 1.2 '{"kind":"player","seasons":1,"capoffer":true}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_dual" tests/shot.sh career "$R/shots/st_${sz}_career_dual.png" $sz 1.2 '{"kind":"player","dual":true}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_calendar" tests/shot.sh calendar "$R/shots/st_${sz}_calendar.png" $sz 1.2 '{"kind":"player","dual":true}' career >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_actions" tests/shot.sh career "$R/shots/st_${sz}_career_actions.png" $sz 1.2 '{"midseason":true}' career >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_test_hud" tests/shot.sh match "$R/shots/st_${sz}_test_hud.png" $sz 1.5 '{"role":"bat","balls":160,"format":"TEST"}' match >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_odi_hud" tests/shot.sh match "$R/shots/st_${sz}_odi_hud.png" $sz 1.5 '{"role":"bat","balls":90,"format":"ODI"}' match >> "$R/logs/shots.log" 2>&1
  XDG_DATA_HOME=$(mktemp -d) AUDIT="st_${sz}_career_captain" tests/shot.sh career "$R/shots/st_${sz}_career_captain.png" $sz 1.2 '{"kind":"player","seasons":1,"captain":true}' career >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_roster" tests/shot.sh roster "$R/shots/st_${sz}_roster.png" $sz 1.2 '{"team":3}' >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_twoline" tests/shot.sh match "$R/shots/st_${sz}_twoline.png" $sz 1.5 '{"role":"bat","balls":7,"twoline":true}' match >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_over14" tests/shot.sh match "$R/shots/st_${sz}_over14.png" $sz 1.5 '{"role":"bat","balls":7}' match overdemo14 >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_result_sc" tests/shot.sh result "$R/shots/st_${sz}_result_sc.png" $sz 1.0 '{}' result tab_scorecard >> "$R/logs/shots.log" 2>&1
  AUDIT="st_${sz}_commentary" tests/shot.sh match "$R/shots/st_${sz}_commentary.png" $sz 1.5 '{"role":"bat","balls":40}' match commentary >> "$R/logs/shots.log" 2>&1
done
XDG_DATA_HOME=$(mktemp -d) AUDIT="st_fresh_menu_guide" tests/shot.sh menu "$R/shots/st_fresh_menu_guide.png" 720x1280 1.5 '{}' >> "$R/logs/shots.log" 2>&1
for sz in 540x960 720x1280; do
  AUDIT="long_${sz}_bat" tests/shot.sh match "$R/shots/long_${sz}_bat.png" $sz 1.5 '{"role":"bat","balls":7,"long":true}' match >> "$R/logs/shots.log" 2>&1
  AUDIT="long_${sz}_overstart" tests/shot.sh match "$R/shots/long_${sz}_overstart.png" $sz 1.5 '{"role":"bowl","balls":0,"long":true}' match >> "$R/logs/shots.log" 2>&1
  AUDIT="long_${sz}_card" tests/shot.sh match "$R/shots/long_${sz}_card.png" $sz 1.5 '{"role":"bat","balls":30,"long":true}' match card >> "$R/logs/shots.log" 2>&1
  AUDIT="long_${sz}_pause" tests/shot.sh match "$R/shots/long_${sz}_pause.png" $sz 1.5 '{"role":"bat","balls":7,"long":true}' match pause >> "$R/logs/shots.log" 2>&1
done
grep -E "^AUDIT" "$R/logs/shots.log" > "$R/logs/audit.log"
python3 - "$R/logs/audit.log" > "$R/logs/audit.check" <<'PY'
import sys,re
errs=[];warns=[];done=0
for l in open(sys.argv[1]):
    p=l.split(" ",3)
    if len(p)<3: continue
    tag,kind=p[1],p[2]
    if kind=="DONE": done+=1
    elif kind=="ERROR": errs.append(l.strip())
    elif kind=="WARN" and not tag.startswith("long_"): errs.append(l.strip()+"  (warnings are errors for normal-length content)")
    elif kind=="WARN": warns.append(l)
print("AUDIT FAIL %d issue(s): %s"%(len(errs),errs[0][:150]) if errs else "AUDIT OK %d screens audited, 0 layout errors (%d graceful ellipsis warnings under the long-name stress)"%(done,len(warns)))
PY
# render cost proxy: draw calls per frame on every screen state (software renderer, but the count is renderer-independent batching work).
# Budget 600; the match screen measured 1946 before its static scenery was baked into one texture and 134 after (docs/qa/evidence/perf_drawcalls_before_after.txt).
grep -E "^DRAWCALLS" "$R/logs/shots.log" > "$R/logs/drawcalls.log"
python3 - "$R/logs/drawcalls.log" > "$R/logs/drawcalls.check" <<'PY'
import sys
rows=[l.split() for l in open(sys.argv[1]) if l.strip()]
worst=max(rows,key=lambda r:int(r[2])) if rows else None
bad=[r for r in rows if int(r[2])>600]
print("DRAWCALLS FAIL %d screen(s) over 600, worst %s=%s"%(len(bad),bad[0][1],bad[0][2]) if bad else ("DRAWCALLS OK %d screens measured, worst %s = %s per frame (budget 600)"%(len(rows),worst[1],worst[2]) if rows else "DRAWCALLS FAIL no measurements"))
PY
verdict "draw calls per frame (<= 600)" "$R/logs/drawcalls.check" "DRAWCALLS OK" "DRAWCALLS FAIL"
verdict "layout audit (touch, clip, overlap, size)" "$R/logs/audit.check" "AUDIT OK" "AUDIT FAIL"
python3 - "$R/shots" > "$R/logs/shots.check" <<'PY'
import sys,glob,os
from PIL import Image,ImageStat
d=sys.argv[1]; bad=[]; files=sorted(glob.glob(d+"/*.png"))
for f in files:
    im=Image.open(f).convert("RGB"); sd=sum(ImageStat.Stat(im).stddev)/3
    if sd<6: bad.append(os.path.basename(f)+" looks blank")
exp=4*(7+2+5)+8+23
if len(files)<exp: bad.append("only %d of %d screenshots produced"%(len(files),exp))
# contact sheets per size for quick human review
for sz in ["540x960","720x1280","720x1560","800x1066"]:
    fs=[f for f in files if os.path.basename(f).startswith(sz+"_")]
    if not fs: continue
    th=[Image.open(f).convert("RGB") for f in fs]; h=520
    th=[t.resize((int(t.width*h/t.height),h)) for t in th]
    cols=7; rows=(len(th)+cols-1)//cols; w=max(sum(t.width+6 for t in th[r*cols:(r+1)*cols]) for r in range(rows))
    sh=Image.new("RGB",(w,rows*(h+6)),(25,25,25))
    for r in range(rows):
        x=0
        for t in th[r*cols:(r+1)*cols]: sh.paste(t,(x,r*(h+6))); x+=t.width+6
    sh.save(d+"/../sheet_"+sz+".png")
print("SHOTS FAIL "+"; ".join(bad) if bad else "SHOTS OK %d screenshots, none blank, contact sheets in build/test-report/sheet_*.png"%len(files))
PY
verdict "screenshot matrix (4 sizes)" "$R/logs/shots.check" "SHOTS OK" "SHOTS FAIL"
grep -E "SCRIPT ERROR" "$R/logs/shots.log" > "$R/logs/shots.errors"; [ -s "$R/logs/shots.errors" ] && row "script errors while rendering" FAIL "$(head -n 1 "$R/logs/shots.errors")" || row "script errors while rendering" PASS "none"

{ echo "Cricket Tactix test report ($MODE) $(date -u +%FT%TZ)"; printf '%s\n' "${ROWS[@]}"; echo; [ $FAILS -eq 0 ] && echo "ALL PASS" || echo "$FAILS FAILED"; } | tee "$R/summary.txt"
exit $((FAILS>0))
