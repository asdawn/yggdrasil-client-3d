#!/bin/bash
set -eu
cd "$(dirname "$0")"
export TMPDIR="$PWD/tmp"
export UE_ROOT="${UE:-$HOME/unreal/UE_5.5.4}"
export UE_LocalDataCachePath="$PWD/DDC"
export UE_SHARED_DDC_PATH=None
export OMP_NUM_THREADS=4
export SDL_AUDIODRIVER=dummy
run=("$UE_ROOT/Engine/Binaries/Linux/UnrealEditor-Cmd" "$PWD/AssetBridge.uproject" -run=pythonscript "-script=$PWD/$1.py" -nop4 -NoSound -NoSplash -Unattended -NoLogTimes -stdout -FullStdOutLogOutput -NoAutoP4 -NoLiveCoding -NoAnalytics -NoCrashDialog -ddc=InstalledNoZenLocalFallback "-abslog=$PWD/$1.ue.log")
if [ "${2:-gpu}" = cpu ]; then
  exec "${run[@]}" -nullrhi
else
  exec xvfb-run -a -s '-screen 0 1280x720x24' "${run[@]}" -NoTextureStreaming -RenderOffscreen -vulkan -AllowCommandletRendering
fi
