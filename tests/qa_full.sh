#!/bin/bash
# The complete QA gate, in order, with every result written to build/qa-final/ and archived as an evidence set:
#   all.sh full  ->  journeys (real UI, fresh installs)  ->  kill -9 journeys  ->  QA mutation harness  ->  engine mutation check
# usage: tests/qa_full.sh <evidence-label>      (about 2 hours in one go)       Exit code 0 only if every stage passed.
# A background job is limited to 2 hours: PART=1 runs all-full, PART=2 then runs journeys, kill journeys and both mutation stages and archives
# the evidence of all five stages together. Without PART everything runs in one go.
cd "$(dirname "$0")/.." || exit 2
L=${1:?evidence label}
F=build/qa-final; PART=${PART:-0}
# A gate result is only evidence for the commit it ran on: refuse to start with tracked changes (untracked files are recorded, not allowed to hide changes).
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then echo "refusing: tracked files are modified; commit first so the evidence names a real commit"; git status --short --untracked-files=no | head; exit 2; fi
# A background job is limited to two hours, so the gate runs in parts that each fit; stage rows accumulate in stages.txt:
#   PART=0 everything in one go                    PART=1 all.sh segment a (checks, long career, format and calendar simulations)
#   PART=2 all.sh segment c (exploit sweeps, soaks)   PART=3 all.sh segment b (UI bots, audits, screenshots), journeys, kill journeys
#   PART=4 mutations M01-M89 as far as the two-hour limit allows (its log is kept as qa_mutation_part1.log), PART=5 mutations M90-M104 and the engine mutations, then GATE.txt and the archive
#   (PART=5 judges part 1 from its log: every mutation line caught, none missed, broken or skipped, and none missing from the first 89)
[ "$PART" = 0 ] || [ "$PART" = 1 ] && rm -rf $F
mkdir -p $F
[ "$PART" = 0 ] || [ "$PART" = 1 ] && { echo "commit $(git rev-parse HEAD)"; echo "tracked_files_modified 0"; echo "godot $(godot --version 2>/dev/null)"; echo "command PART=$PART tests/qa_full.sh $L"; echo "started $(date -u +%FT%TZ)"; echo "environment headless Linux container, no physical device"; } > $F/START.txt
ST=()
[ "$PART" -ge 2 ] && [ -f $F/stages.txt ] && mapfile -t ST < $F/stages.txt
stage() { local name=$1; shift; local t0=$(date +%s); "$@" > "$F/$name.txt" 2>&1; local rc=$?; ST+=("$(printf '%-34s %s  (%ss)' "$name" "$([ $rc -eq 0 ] && echo PASS || echo FAIL)" $(( $(date +%s) - t0 )))"); }
if [ "$PART" = 0 ] || [ "$PART" = 1 ]; then
SEG=a stage all-full-a  tests/all.sh full
printf '%s\n' "${ST[@]}" > $F/stages.txt
[ "$PART" = 1 ] && exit 0
fi
if [ "$PART" = 0 ] || [ "$PART" = 2 ]; then
SEG=c stage all-full-c  tests/all.sh full
printf '%s\n' "${ST[@]}" > $F/stages.txt
[ "$PART" = 2 ] && exit 0
fi
if [ "$PART" = 0 ] || [ "$PART" = 3 ]; then
SEG=b stage all-full-b  tests/all.sh full
rm -rf $F/test-report; cp -r build/test-report $F/test-report
stage journeys          tests/journeys.sh
stage journey-kill      tests/journey_kill.sh
printf '%s\n' "${ST[@]}" > $F/stages.txt
[ "$PART" = 3 ] && exit 0
fi
if [ "$PART" = 0 ]; then
stage qa-mutation       tests/qa_mutation.sh build/qa-final/qa_mutation.log
fi
if [ "$PART" = 4 ]; then
stage qa-mutation-1     tests/qa_mutation.sh build/qa-final/qa_mutation_part1.log
exit 0
fi
if [ "$PART" = 5 ]; then
P1=$F/qa_mutation_part1.log
N1=$(grep -c '^MUTATION M' $P1); C1=$(grep -c 'caught by' $P1); LAST=$(grep '^MUTATION M' $P1 | tail -n 1 | sed 's/^MUTATION M0*\([0-9]*\)-.*/\1/')
if [ "$N1" = "$C1" ] && [ "$N1" -ge 1 ] && ! grep -qE 'MISSED|BROKEN|SKIPPED' $P1 && [ "$N1" = "$LAST" ]; then R1=PASS; else R1=FAIL; fi
ST+=("$(printf '%-34s %s  (M01-M%s: %s caught; the job limit ended this part, its log is complete up to there)' qa-mutation-1 $R1 "$LAST" "$C1")")
stage qa-mutation-2     env FROM=$((LAST+1)) TO=999 tests/qa_mutation.sh build/qa-final/qa_mutation_part2.log
fi
if [ "$PART" = 0 ] || [ "$PART" = 5 ]; then
stage engine-mutation   tests/mutation_check.sh
fi
{ echo "QA gate $L  $(date -u +%FT%TZ)  commit $(git rev-parse --short HEAD)"; printf '%s\n' "${ST[@]}"; } | tee $F/GATE.txt
tools/qa_archive.sh "$L" > /dev/null
D=docs/qa/evidence/$L
mkdir -p $D/journeys $D/journey6-kill-resume $D/mutation
cp $F/all-full-a.txt $D/all-full-a.txt; cp $F/all-full-c.txt $D/all-full-c.txt; cp $F/all-full-b.txt $D/all-full-b.txt; cp $F/journeys.txt $D/journeys/summary.txt; cp build/journeys/*.log $D/journeys/ 2>/dev/null
cp $F/journey-kill.txt $D/journey6-kill-resume/summary.txt; cp build/journey/*.log $D/journey6-kill-resume/ 2>/dev/null
cp $F/qa_mutation.log $D/mutation/qa_mutation.log 2>/dev/null; cp $F/qa_mutation_part1.log $F/qa_mutation_part2.log $D/mutation/ 2>/dev/null; cp $F/engine-mutation.txt $D/mutation/engine_mutation.txt
cp $F/GATE.txt $D/GATE.txt
for f in $D/journeys/*.log $D/journey6-kill-resume/*.log; do [ -f "$f" ] && tail -n 80 "$f" > "$f.t" && mv "$f.t" "$f"; done
(cd $D && find . -type f ! -name MANIFEST.txt -exec sha256sum {} \; | sort -k2 > /tmp/manifest.$$ ; { sed -n 1,5p MANIFEST.txt; echo "files:"; cat /tmp/manifest.$$; } > MANIFEST.new && mv MANIFEST.new MANIFEST.txt)
grep -q FAIL $F/GATE.txt && exit 1 || exit 0
