#!/usr/bin/env bash
set -eu
client=$(cd "$(dirname "$0")/../src/client" && pwd)
cd "$(dirname "$0")/../../../yggdrasil/next/src/server"
go_bin=${GO_BIN:-go}
if [[ -z ${GO_BIN:-} ]] && ! command -v go >/dev/null && [[ -x $HOME/.local/opt/go/bin/go ]]; then
  go_bin="$HOME/.local/opt/go/bin/go"
fi
exec "$go_bin" run -mod=readonly ./cmd/road-lab -client "$client" -godot "${GODOT_BIN:-godot}" "$@"
