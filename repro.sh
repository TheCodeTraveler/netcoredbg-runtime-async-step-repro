#!/usr/bin/env bash
# Usage: repro.sh; installs the pinned netcoredbg if missing, builds both apps, runs both legs.
# Exit 0 only when the bug leg shows the bug and the control leg is clean.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dbg="${NETCOREDBG_DIR:-$here/.netcoredbg}"
[ -x "$dbg/netcoredbg" ] || "$here/install-netcoredbg.sh" "$dbg" || { echo "FAIL install"; exit 1; }
"$here/build.sh" || { echo "FAIL build"; exit 1; }
"$here/run-leg.sh" on "$dbg"; bug=$?
"$here/run-leg.sh" off "$dbg"; control=$?
if [ $bug -eq 0 ] && [ $control -eq 0 ]; then
  echo "BUG SHOWN (runtime async: Step Over on the await ends in the caller) / CONTROL CLEAN (classic: stays in the method)"
else
  echo "UNEXPECTED: bug leg rc=$bug, control leg rc=$control"; exit 1
fi
