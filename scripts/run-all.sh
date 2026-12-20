#!/usr/bin/env sh
# Run every scenario in scenarios/ and write results/<name>.{json,csv}.
set -eu
lake build ai-society
mkdir -p results
for f in scenarios/*.json; do
  name=$(basename "$f" .json)
  [ "$name" = schema ] && continue
  .lake/build/bin/ai-society run "$f" --out "results/$name.json" --csv "results/$name.csv"
  echo "ran $name"
done
