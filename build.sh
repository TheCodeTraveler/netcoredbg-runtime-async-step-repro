#!/usr/bin/env bash
# Usage: build.sh; builds the app twice: out-on (runtime async on) and out-off (classic state machine).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
for mode in on off; do
  dotnet build "$here/StepRepro.csproj" -c Debug --no-incremental -p:RuntimeAsync="$mode" -o "$here/out-$mode" -v:q
done
