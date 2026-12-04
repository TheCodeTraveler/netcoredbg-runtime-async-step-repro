# netcoredbg: Step Over on a suspending `await` leaves the method under runtime async

With .NET 11 runtime async (`runtime-async=on`), netcoredbg's Step Over on `await Task.Yield()` does not stop on the next line. It ends in the caller. netcoredbg has no runtime-async stepper (feature gap).

## Repro (one command)

```bash
./repro.sh
```

Needs SDK 11.0.100 (`global.json`) on linux-x64 or osx-arm64. It installs the pinned netcoredbg into `./.netcoredbg` if missing, builds both apps (`build.sh`), runs both cases (`run-leg.sh`) and prints `BUG SHOWN ... / CONTROL CLEAN ...`. It exits 0 only when the bug is shown and the control is clean.

## Observed vs expected

`Inner` has `int q = ...;` (line 23), `await Task.Yield();` (24), `int w = ...;` (25). Break on 23, then Step Over repeatedly.

| Case | Stops |
|---|---|
| Bug (runtime async on) | `Inner:24`, `Middle:17`, `Outer:10`, `Main:2`. Lines 25-27 are never stopped on |
| Control (classic state machine) | `Inner:24`, `Inner:25`, `Inner:26`, `Inner:27`, `Middle:17`, `Middle:18`, `Middle:19` |

Expected: runtime async steps like the classic build (24 then 25).

Breakpoints on lines 25 and 18 do hit under runtime async (the bug case asserts it with `breakpoint-commands.txt`), so only stepping is affected.

## Versions

- netcoredbg 3.2.0-1092 (latest release)
- Runner: ubuntu-24.04 (CI); also verified on macOS arm64
- .NET SDK 11.0.100, runtime 11.0.0
- The two cases differ only by `-p:RuntimeAsync=on|off` (the compiler feature `runtime-async=on`)

## CI

`.github/workflows/repro.yml` runs both cases on ubuntu-24.04. It is green only when the bug case shows the bug and the control case is clean. Each case also fails if the debugger or app did not run, or if the frame names do not prove the expected async model (`Chain.Inner()` vs `Chain.<Inner>d__N.MoveNext()`). The job summary has a table per case and the transcripts are uploaded as an artifact.

CI: [run 47409467652](https://github.com/TheCodeTraveler/netcoredbg-runtime-async-step-repro/actions/runs/47409467652)
Upstream issue: [Samsung/netcoredbg#266](https://github.com/Samsung/netcoredbg/issues/266)

## Root cause

netcoredbg's async step-over (`src/debugger/stepper_async.cpp`) relies on the classic state machine: the `<>t__builder` field, `ObjectIdForDebugger`, `SetNotificationForWaitCompletion` and the PDB's `AsyncMethodSteppingInformation`. A runtime-async method has none of these (the Roslyn PDB omits the blob by design, because the runtime now provides async debug info). netcoredbg falls back to a plain range step. A suspension is a real return, so the step ends in the caller.

## Possible fix

Needs a debugger change, so there is no fix case. On Step Over in a `MethodImpl(Async)` method that suspends, set a breakpoint at the IL offset after the await and filter it to the same logical invocation through the continuation chain (`AsyncDispatcherInfo.t_current` or `ICorDebugProcess12::GetAsyncStack`).
