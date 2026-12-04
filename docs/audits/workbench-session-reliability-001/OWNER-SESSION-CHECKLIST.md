# Workbench session owner checklist

Draft/HOLD. **No portable evaluator has yet been built or qualified.** This
supplements the proposed package's `OWNER-EVALUATION.md` and the
[portable evaluation contract](C/portable-evaluation.md). The expected controls
include the feedback correction `e93eb319d5710393b5ac1c939c124481182523cf`, present
in cumulative checkpoint `8da92a59629542884c3d9d018dddc1e73d866278`. A delivered
package must declare its actual source in its manifest. Physical Windows 11
acceptance remains pending for the intended Ryzen 5 5600X, TITAN RTX, 1920×1080
Compatibility renderer environment.

Use a disposable Workbench session for these checks. Record the package manifest
source and archive identity with the results. Open **Open Workbench.cmd** when a
verified evaluator is available. It opens Workbench directly. For subsequent
sessions, use **Menu [F2]** and choose **Development workbench — blank canvas,
flyer fleet, materials and solver controls**. Keep the console available when
reporting a failure.

## Temporary settings and saved preferences

| Control or action | Intended lifetime |
| --- | --- |
| Engine Lab frame-rate cap, VSync and Rapier callback cadence | Current Workbench session. Returning to the launcher restores their observed entry values. |
| Engine Lab window close button | Hides the panel. It preserves current-session settings and an active capture. Reopen with **Engine Lab…**. |
| **Restore baseline** | Restores baseline rates, coupling and ACK settings. It leaves the saved worker request unchanged. |
| **Native worker count (0 = automatic)** | A pending preference in the control until explicitly saved. Editing or saving it does not reconfigure the current native worker. |
| **Save worker request for next Workbench session** | Persists the request for the next Workbench opened from the launcher and for later application launches using the same profile. |

The portable package keeps that profile under its extracted `userdata` folder.
The request, pool capacity and observed task participants are separate values;
the preference checks below concern the requested count.

## Checks through the existing controls

1. **Observe and restore session settings.** Open **Engine Lab…** and note the
   initial **Frame-rate cap (0 = uncapped)**, **VSync mode** and **Rapier callback
   cadence (Hz)**. Change the frame-rate cap to a different modest value. Close
   only the Engine Lab window, then reopen it: the change should remain. Press
   **Restore baseline**: the displayed cap should return to its initial value.
   Change it once more, use **Menu [F2]**, reopen Development workbench and Engine
   Lab, and confirm the previous session's override did not carry over.

2. **Save a worker preference.** In the main Workbench, open **Details** and note
   the `native pool` request. In Engine Lab choose a different small count, such
   as 1 or 2, then press **Save worker request for next Workbench session**. The
   current Workbench's `native pool` request should remain unchanged. Use
   **Menu [F2]**, open a new Development workbench, and confirm both the saved
   Engine Lab field and the new `native pool` request agree. Close the application
   normally and reopen the same package to check persistence across processes.
   Restore and save the original preference afterwards if desired.

3. **Check an Advanced saved value if required.** Enable **Advanced override —
   unlock up to 1000 Hz and 32 workers**. A saved request of 32 should reopen as
   32, with Advanced already enabled, rather than displaying 16. Turning
   Advanced off limits the visible field to the ordinary range; it does not
   change the saved preference until **Save worker request for next Workbench
   session** is pressed. Record the requested value separately from any observed
   active-thread count.

4. **Cancel and retry a benchmark.** Choose a flyer under **Pilot**, wait for its
   installation, then use **Play / Pause [P]** to enter Play. In Engine Lab press
   **Measure while I fly**, then **Cancel capture** before ten seconds. The output
   should retain `"capture_status": "cancelled"` and `"reason": "Cancelled by
   user."`. Start another benchmark and leave it uninterrupted. It should finish
   after its own approximately ten-second interval, show a new report path, and
   report `"capture_status": "completed"`. Retain that report if evaluating
   timing; this checklist sets no performance threshold.

5. **Pause during an active capture.** Start another benchmark, then press the
   main Workbench's **Play / Pause [P]** button to pause. The output should report
   cancellation with reason `Workbench paused, changed owner or started a
   replacement.` Resume Play and start another request to confirm recovery. A
   capture requested while paused should be refused with `Start Play before
   capturing an active session.`

6. **Stop and restart a pose trace.** With the flyer installed and Play active,
   press **Trace poses: manual**, wait briefly, then **Stop trace**. Stop saves
   the trace recorded so far. Immediately start another manual trace; its own
   ten-second interval should govern completion. **Cancel capture** instead marks
   the active trace as cancelled and retains its partial-trace result. Returning
   through **Menu [F2]** closes the session and retires any capture it owned.

## Expected feedback and reporting

The follow-on Engine Lab keeps its latest reported action result below a separate
live-counter display. Save, cancellation, refusal and restoration messages should
survive the periodic counter refresh. A later operation that reports a result
replaces that message; changing a numerical field does not necessarily replace
it. The cancellation JSON, saved report path and reopened preference provide
additional checks of the corresponding result.

| Event | Latest reported result |
| --- | --- |
| Explicit cancellation | `Capture cancelled · Cancelled by user.` |
| Pause or session change | `Capture cancelled · Workbench paused, changed owner or started a replacement.` |
| Successful worker save | `Native workers saved. Return to the launcher and open a new Workbench to apply; the current worker is unchanged.` |
| Failed worker save | Starts with `Worker setting was not saved.` and includes the existing write error. |
| Baseline restoration | `Baseline rates, coupling and ACK restored. Saved worker setting unchanged.` |
| Accepted texture-mode request or retry | `Texture mode request accepted. Requested and Active modes are shown above.` The separate Requested and Active fields still describe the mode state. |

Historical comparison: at `a14873014fb5912e3749c46e8d7aa70a26a3ffb9`, periodic
counters reused the action-result label, so messages could be brief. That is
not the expected behavior of the feedback follow-on. The original graphical
Pause failures combined capture state and status in one assertion; their missing
operands prevent attributing those failures to the label alone.

The local cumulative `8da` attempt ended during editor import with signal 9 and
ran **zero fixture processes**. Its cause is unknown; it supplies no application
qualification. The [retained limitation](B-review/local-8da-preflight-limitation.json)
and [original graphical campaign](https://github.com/techrote/cybersand/actions/runs/47001643868) remain
separate from subsequent source or owner evaluation.

For each check record pass, fail or not exercised, the actual visible values and
the action that preceded any mismatch. For a failure retain the original console
output, package manifest, saved report or cancellation output, and the exact
sequence. Record whether normal application close completed. These owner results
remain separate from hosted fixture results and do not imply a reliability rate.

Source references: [Engine Lab](../../../godot/scripts/workbench_engine_lab.gd),
[worker preferences](../../../godot/scripts/workbench_worker_preferences.gd),
[Workbench controls](../../../godot/scripts/shared_workbench.gd), and
[launcher](../../../godot/scripts/feature_launcher.gd).
