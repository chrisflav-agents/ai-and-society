#!/usr/bin/env sh
# Re-run every calibration from the processed data in data/: writes the calibrated scenarios
# (scenarios/baseline.json, scenarios/backtest/computerisation*.json), the reports
# docs/calibration/<name>.md and the compared series docs/calibration/<name>-series.csv.
# Takes about half an hour (the sensitivity analysis re-calibrates many times).
set -eu
lake build ai-society
mkdir -p docs/calibration
for name in us-2025 us-1980-backtest us-1980-backtest-sbtc; do
  .lake/build/bin/ai-society calibrate "calibration/$name.json" \
    --report "docs/calibration/$name.md" --compare "docs/calibration/$name-series.csv"
done
