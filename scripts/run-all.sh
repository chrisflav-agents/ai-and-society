#!/usr/bin/env sh
# Run every scenario and write results/<name>.{json,csv} (calibrated scenarios),
# results/provisional/<name>.* and results/backtest/<name>.*.
set -eu
lake build ai-society
for dir in scenarios scenarios/provisional scenarios/backtest; do
  out=results${dir#scenarios}
  mkdir -p "$out"
  for f in "$dir"/*.json; do
    name=$(basename "$f" .json)
    [ "$name" = schema ] && continue
    .lake/build/bin/ai-society run "$f" --out "$out/$name.json" --csv "$out/$name.csv"
    echo "ran $dir/$name"
  done
done
