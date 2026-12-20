#!/usr/bin/env sh
# Run every value-chain scenario in scenarios/value-chain/ and write
# results/value-chain/<name>.{json,csv}.
set -eu
lake build ai-society
mkdir -p results/value-chain
for f in scenarios/value-chain/*.json; do
  name=$(basename "$f" .json)
  .lake/build/bin/ai-society value-chain "$f" --out "results/value-chain/$name.json" \
    --csv "results/value-chain/$name.csv"
  echo "ran $name"
done
