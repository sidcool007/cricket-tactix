#!/bin/bash
# usage: shotset.sh <outdir> [sizes...]   (dev seed: AI wins the toss, so elect=bat means the USER bowls)
cd "$(dirname "$0")/.."
O=$1; shift; mkdir -p $O
SIZES=${@:-720x1280}
for R in $SIZES; do
  tests/shot.sh match $O/${R}_bat.png $R 1.5 '{"role":"bat","balls":7}' match >/dev/null 2>&1
  tests/shot.sh match $O/${R}_bowl_ball.png $R 1.5 '{"role":"bowl","balls":0}' match startover >/dev/null 2>&1
  tests/shot.sh match $O/${R}_overstart.png $R 1.5 '{"role":"bowl","balls":0}' match >/dev/null 2>&1
  tests/shot.sh match $O/${R}_field.png $R 1.5 '{"role":"bowl","balls":7}' match field >/dev/null 2>&1
  tests/shot.sh match $O/${R}_pause.png $R 1.5 '{"role":"bat","balls":7}' match pause >/dev/null 2>&1
done
