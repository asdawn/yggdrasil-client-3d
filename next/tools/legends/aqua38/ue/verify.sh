#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p tmp out Content
python3 prepare.py
for phase in ingest readback capture; do
  if ! bash run_capture.sh "$phase" > "$phase.log" 2>&1; then
    grep -E 'LogPython: Error:|LogInit: Display: .*Error:|Assertion failed' "$phase.log" | tail -14 | cut -c1-210
    exit 1
  fi
  grep -E 'LogPython: (IMPORT_RESULT|READBACK|MATERIAL_INPUT|CAP_RESULT)|LogInit: Display: (Success|.*Warning:)|DeviceName: NVIDIA' "$phase.log" | cut -c1-345 | tee "out/$phase.txt"
done
(cd out && sha256sum *.png *.glb *.json *.txt > sums)
