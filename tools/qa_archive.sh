#!/bin/bash
# usage: tools/qa_archive.sh <label>   Archives build/test-report (the output of tests/all.sh) as an evidence set in docs/qa/evidence/<label>/.
# Logs are kept in full unless over 200 KB (then the last 300 lines); screenshots are not archived (contact sheets are, as JPEG).
# A MANIFEST records the commit, Godot version, UTC time and a SHA-256 of every archived file, so a PASS in a document can be traced to raw output.
set -e
cd "$(dirname "$0")/.."
L=${1:?label}
R=build/test-report; D=docs/qa/evidence/$L
[ -f $R/summary.txt ] || { echo "no $R/summary.txt: run tests/all.sh first"; exit 2; }
rm -rf "$D"; mkdir -p "$D/logs"
cp $R/summary.txt "$D/"; [ -f $R/spec_report.md ] && cp $R/spec_report.md "$D/"
for f in $R/logs/*; do
  b=$(basename "$f")
  if [ "$(stat -c %s "$f")" -gt 200000 ]; then tail -n 300 "$f" > "$D/logs/$b"; echo "[truncated to the last 300 lines; original $(stat -c %s "$f") bytes]" >> "$D/logs/$b"; else cp "$f" "$D/logs/$b"; fi
done
python3 - "$R" "$D" <<'PY'
import sys,glob,os
from PIL import Image
for f in glob.glob(sys.argv[1]+"/sheet_*.png"):
    Image.open(f).convert("RGB").save(sys.argv[2]+"/"+os.path.basename(f).replace(".png",".jpg"),quality=70)
PY
{ echo "label: $L"; echo "commit: $(git rev-parse HEAD)"; echo "tracked_files_modified: $(git status --porcelain --untracked-files=no | wc -l)"; echo "untracked_outside_evidence: $(git status --porcelain | grep "^??" | grep -vc " docs/qa/evidence/")"; echo "godot: $(godot --version 2>/dev/null)"; echo "environment: headless Linux container (no physical device; emulators only in CI)"; [ -f build/qa-final/START.txt ] && sed "s/^/start: /" build/qa-final/START.txt; echo "utc: $(date -u +%FT%TZ)"; echo "files:"; (cd "$D" && find . -type f ! -name MANIFEST.txt -exec sha256sum {} \; | sort -k2); } > "$D/MANIFEST.txt"
echo "archived $(find "$D" -type f | wc -l) files, $(du -sh "$D" | cut -f1) -> $D"
