#!/bin/bash
# Proves the suite can fail: applies deliberate bugs one at a time and requires that the matching check goes red.
# Usage: tests/mutation_check.sh   (~6 min). Restores every touched file via git checkout, even on Ctrl-C. Needs a clean tree for those files.
cd "$(dirname "$0")/.." || exit 2
FILES="src/engine/cricket_match.gd src/engine/resolver.gd"
git diff --quiet -- $FILES || { echo "refusing: uncommitted changes in $FILES"; exit 2; }
trap 'git checkout -- $FILES' EXIT
FAILS=0
expect_red() { # name, sed-file, sed-expr, command, regex that must appear
  local name=$1 file=$2 expr=$3 cmd=$4 rx=$5
  sed -i "$expr" "$file"
  if git diff --quiet -- "$file"; then echo "MUTATION $name: SKIPPED (pattern not found, update this script)"; FAILS=$((FAILS+1)); return; fi
  if timeout 300 bash -c "$cmd" 2>&1 | grep -qE "$rx"; then echo "MUTATION $name: caught"; else echo "MUTATION $name: MISSED"; FAILS=$((FAILS+1)); fi
  git checkout -- "$file"
}
expect_red "extra run on every four"    src/engine/cricket_match.gd '0,/inn.runs += total/s//inn.runs += total + (1 if total == 4 else 0)/' "godot --headless --script tests/run_tests.gd" "FAIL:"
expect_red "extra run (fuzzer)"         src/engine/cricket_match.gd '0,/inn.runs += total/s//inn.runs += total + (1 if total == 4 else 0)/' "godot --headless --script tests/fuzz_engine.gd -- 30" "FUZZ VIOLATION"
expect_red "boundaries far too easy"    src/engine/resolver.gd 's/"b4": 0.84, "b6": 0.85/"b4": 1.6, "b6": 1.7/' "godot --headless --script tests/calibrate.gd -- 100 quick | python3 -c \"import re,sys;t=sys.stdin.read();v=float(re.search(r'runs/over ([0-9.]+)',t).group(1));print('BAND FAIL' if not 7.0<=v<=9.2 else 'in band')\"" "BAND FAIL"
echo; [ $FAILS -eq 0 ] && echo "ALL MUTATIONS CAUGHT" || echo "$FAILS NOT CAUGHT"; exit $((FAILS>0))
