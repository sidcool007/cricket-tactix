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
[ "$PART" != 2 ] && [ "$PART" != 3 ] && rm -rf $F
mkdir -p $F
[ "$PART" = 0 ] || [ "$PART" = 1 ] && { echo "commit $(git rev-parse HEAD)"; echo "tracked_files_modified 0"; echo "godot $(godot --version 2>/dev/null)"; echo "command PART=$PART tests/qa_full.sh $L"; echo "started $(date -u +%FT%TZ)"; echo "environment headless Linux container, no physical device"; } > $F/START.txt
ST=()
[ "$PART" = 2 ] && [ -f $F/stages.txt ] && mapfile -t ST < $F/stages.txt
# PART=3 re-runs only the two mutation stages after a mutation was corrected: it keeps the rows of every stage that already ran (from GATE.txt)
[ "$PART" = 3 ] && mapfile -t ST < <(grep -E "^(all-full|journeys|journey-kill) " $F/GATE.txt)
stage() { local name=$1; shift; local t0=$(date +%s); "$@" > "$F/$name.txt" 2>&1; local rc=$?; ST+=("$(printf '%-34s %s  (%ss)' "$name" "$([ $rc -eq 0 ] && echo PASS || echo FAIL)" $(( $(date +%s) - t0 )))"); }
if [ "$PART" = 0 ] || [ "$PART" = 1 ]; then
stage all-full          tests/all.sh full
cp -r build/test-report build/qa-final/test-report
printf '%s\n' "${ST[@]}" > $F/stages.txt
[ "$PART" = 1 ] && exit 0
fi
if [ "$PART" != 3 ]; then
stage journeys          tests/journeys.sh
stage journey-kill      tests/journey_kill.sh
fi
stage qa-mutation       tests/qa_mutation.sh build/qa-final/qa_mutation.log
stage engine-mutation   tests/mutation_check.sh
{ echo "QA gate $L  $(date -u +%FT%TZ)  commit $(git rev-parse --short HEAD)"; printf '%s\n' "${ST[@]}"; } | tee $F/GATE.txt
tools/qa_archive.sh "$L" > /dev/null
D=docs/qa/evidence/$L
mkdir -p $D/journeys $D/journey6-kill-resume $D/mutation
cp $F/journeys.txt $D/journeys/summary.txt; cp build/journeys/*.log $D/journeys/ 2>/dev/null
cp $F/journey-kill.txt $D/journey6-kill-resume/summary.txt; cp build/journey/*.log $D/journey6-kill-resume/ 2>/dev/null
cp $F/qa_mutation.log $D/mutation/qa_mutation.log 2>/dev/null; cp $F/engine-mutation.txt $D/mutation/engine_mutation.txt
cp $F/GATE.txt $D/GATE.txt
for f in $D/journeys/*.log $D/journey6-kill-resume/*.log; do [ -f "$f" ] && tail -n 80 "$f" > "$f.t" && mv "$f.t" "$f"; done
(cd $D && find . -type f ! -name MANIFEST.txt -exec sha256sum {} \; | sort -k2 > /tmp/manifest.$$ ; { sed -n 1,5p MANIFEST.txt; echo "files:"; cat /tmp/manifest.$$; } > MANIFEST.new && mv MANIFEST.new MANIFEST.txt)
grep -q FAIL $F/GATE.txt && exit 1 || exit 0
