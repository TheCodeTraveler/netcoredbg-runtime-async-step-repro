#!/usr/bin/env bash
# Usage: run-leg.sh <on|off> <netcoredbg-dir>
# Builds the app, steps over `await Task.Yield()` in netcoredbg, writes results/<leg>/{transcript.txt,stops.txt,result.json}.
# Exit code 0 = the leg behaved as expected for its role: "on" must show the bug, "off" must be clean.
set -uo pipefail
mode="$1"; dbg="$2"
here="$(cd "$(dirname "$0")" && pwd)"
leg=$([ "$mode" = on ] && echo bug || echo control)
out="$here/results/$leg"; rm -rf "$out"; mkdir -p "$out"

dotnet build "$here/StepRepro.csproj" -c Debug --no-incremental -p:RuntimeAsync="$mode" -o "$here/out-$mode" > "$out/build.txt" 2>&1 || { echo "FAIL build"; tail -20 "$out/build.txt"; exit 1; }

cd "$here"
timeout 180 "$dbg/netcoredbg" --interpreter=cli --command=step-commands.txt -- dotnet "out-$mode/StepRepro.dll" > "$out/transcript.txt" 2>&1
echo "netcoredbg exit code $?" >> "$out/transcript.txt"

# One line per stop: "<method>:<line>"
sed -nE 's/.*frame=\{(.*) at .*Program\.cs:([0-9]+)\}.*/\1:\2/p' "$out/transcript.txt" > "$out/stops.txt"
echo "stops:"; cat "$out/stops.txt"

fail=()
grep -q 'breakpoint 1 hit' "$out/transcript.txt" || fail+=("breakpoint on line 23 was not hit (debugger or app did not run)")
grep -q '^result 117' "$out/transcript.txt" || fail+=("app did not print 'result 117' (app did not run to completion)")
first=$(head -n1 "$out/stops.txt")

if [ "$mode" = on ]; then
  case "$first" in "Chain.Inner():23") ;; *) fail+=("runtime async not active: first stop is '$first', expected 'Chain.Inner():23'");; esac
  grep -q '^Chain.Inner():24$' "$out/stops.txt" || fail+=("expected a stop on line 24 (the await)")
  grep -qE 'Inner.*:(25|26|27)$' "$out/stops.txt" && fail+=("BUG NOT SHOWN: stepped on a line after the await inside Inner")
  grep -q '^Chain.Middle():17$' "$out/stops.txt" || fail+=("BUG NOT SHOWN: Step Over from the await did not end in the caller Middle():17")
  observed="Inner:24 -> Middle:17 -> Outer:10 -> Main:2"
else
  case "$first" in "Chain.<Inner>d__"*".MoveNext():23") ;; *) fail+=("classic state machine expected: first stop is '$first'");; esac
  grep -qE '^Chain\.<Inner>d__[0-9]+\.MoveNext\(\):25$' "$out/stops.txt" || fail+=("control: Step Over from the await did not stop on line 25")
  grep -qE '^Chain\.<Middle>d__[0-9]+\.MoveNext\(\):17$' "$out/stops.txt" || fail+=("control: never reached Middle line 17 after Inner finished")
  observed="Inner:24 -> Inner:25 -> Inner:26 -> Inner:27 -> Middle:17 -> Middle:18 -> Middle:19"
fi

status=pass; [ ${#fail[@]} -gt 0 ] && status=fail
{
  printf '{"leg":"%s","runtimeAsync":"%s","status":"%s","stops":"%s","problems":[' "$leg" "$mode" "$status" "$(paste -sd'>' "$out/stops.txt")"
  sep=""; for f in "${fail[@]+"${fail[@]}"}"; do printf '%s"%s"' "$sep" "${f//\"/\\\"}"; sep=","; done
  printf ']}\n'
} > "$out/result.json"
if [ "$status" = pass ]; then echo "PASS ($leg): $observed"; else printf 'FAIL (%s): %s\n' "$leg" "${fail[*]}"; exit 1; fi
