#!/usr/bin/env bash
# Linux, Bash. No production accounts, save paths, or generated code.
set -eu
cd "$(dirname "$0")/../src"
scratch=$(mktemp -d)
echo "Logs: $scratch"
go_bin=${GO_BIN:-go}
if [[ -z ${GO_BIN:-} ]] && ! command -v go >/dev/null && [[ -x $HOME/.local/opt/go/bin/go ]]; then
  go_bin="$HOME/.local/opt/go/bin/go"
fi
server() (
  cd ../../../yggdrasil/next/src/server
  "$go_bin" test -mod=readonly -count=1 "$@"
)
client() {
  local name=$1 rc=0 log="$scratch/$1.log"
  shift
  [[ -f client/tests/$name.gd ]] || { echo "Missing test $name" >&2; return 1; }
  HOME="$scratch" XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache" \
    timeout -k 3s 30s "${GODOT_BIN:-godot}" --headless --path client --script "res://tests/$name.gd" "$@" >"$log" 2>&1 || rc=$?
  tail -n 10 "$log"
  if ((rc != 0)); then echo "Godot exit $rc" >&2; return "$rc"; fi
  if grep -Eq 'ERROR:| FAIL' "$log" || ! grep -Eq 'checks=[1-9][0-9]* fails=0$' "$log"; then
    echo "Missing clean assertion summary for $name" >&2
    return 1
  fi
}
case "${1:-all}" in
  server) server ./internal/next/... ./internal/directory ./internal/gate ./internal/nxstore ./internal/m0 ./internal/sim/... ./cmd/road-lab ;;
  go)
    [[ $# == 3 && $2 =~ ^[a-z0-9_/]+$ && $3 =~ ^Test[A-Za-z0-9_]+$ ]] || exit 2
    server "./internal/$2" -run "^$3$" -v >"$scratch/go.log" 2>&1 || { tail -n 50 "$scratch/go.log"; exit 1; }
    tail -n 8 "$scratch/go.log"
    grep -Fq -- "--- PASS: $3 (" "$scratch/go.log" || { echo "Missing PASS for $3" >&2; exit 1; }
    if grep -q -- '--- SKIP:' "$scratch/go.log"; then echo 'Skipped case' >&2; exit 1; fi ;;
  gd)
    [[ $# == 2 && $2 =~ ^[a-z0-9_]+$ ]] || exit 2
    client "$2" -- --shots=0 ;;
  all)
    failed=0
    server ./internal/next/... ./internal/directory ./internal/gate ./internal/nxstore ./internal/m0 ./internal/sim/... ./cmd/road-lab || failed=1
    for suite in v01_verify m1_verify art_verify live_mobs_verify lion_road_verify p01_replay p02_parity p05_kit p04_road p06_outcome p07_echo phase_c d01_party expedition_journal phase_h phase_i beta; do client "$suite" -- --shots=0 || failed=1; done
    exit "$failed" ;;
  *) echo "Usage: bash $0 {server|go PACKAGE TestName|gd SCRIPT_STEM|all}" >&2; exit 2 ;;
esac
