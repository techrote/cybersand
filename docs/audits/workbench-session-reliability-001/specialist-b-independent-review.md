# Specialist B: qualification and pending-operation review

Disposition: Draft/HOLD. Ordinary application maintenance only.

Reviewed the cumulative source checkpoint `d7c01a6dc` after delivery of the
Engine Lab correction. Specialist A separately inspected the committed Engine
Lab source, all ten original retained log hashes and terminal receipts, and the
four candidate source hashes. That review reported no merge blocker or evidence
mismatch. It did not execute additional application processes.

## Qualification corrections

The first session runner covered preference write/read, but the fixture's
invalid-profile and Advanced-control checks execute only in its ordinary unit
phase. The manifest now includes unit, write and read. It retains the same
isolated profile for the dependent write/read pair; the unit fixture restores
its own temporary saved file. The complete registered matrix is ten cases and
fourteen process phases per repeat, before the separate import preflight.

The runner now prepares a bounded `phase-context.json` from the exact registered
phase environment and isolated profile passed to execution. After completion,
that file includes the original process receipt, log hash, command and PID. The
campaign report binds its file hash. Campaign identity, repeat, fixture input
hash, source commit/tree, phase, profile directory and hosted run/attempt are
explicit. A fresh local campaign identifier distinguishes separate local runs.
Original Godot output is not rewritten. These are execution-custody records,
not additional application assertions or a replacement for native readback.

When a fixture declares its source in a JSON footer, that source must match the
executed checkout. Existing text-only completions remain unchanged. Import and
ordinary phases must both report complete natural zero exit, without timeout,
launch, diagnostic or skipped-case evidence. The final unchanged-input gate now
rehashes the selected Godot executable as well as both extensions and source
inputs. For the official Windows console entry point it also hashes and
rechecks the sibling engine executable.

Ordinary synthetic qualification passed **29 unit tests**. They cover prior
runner controls plus wrong-source footers, wrong registered phase/profile,
independent campaign identity, unchanged original logs, incomplete import,
selected-engine replacement and Windows console-companion identity. The
registered-list command reports ten cases and fourteen phases. No Godot
process was run for this review increment. The independent package reducer
must consume the new context fields before using this campaign for admission.

## Deferred Art capture note

At accepted main, `godot/scripts/art_batch_panel.gd` in `send_next` hides its
floating windows for an image capture, awaits `RenderingServer.frame_post_draw`,
then reads the viewport and restores the previous window visibility before
checking its captured `ui_epoch`. `stop_all` invalidates that epoch. The ordinary
close action intentionally means Hide and does not cancel ongoing authoring.

This ordering deserves a focused graphical cancellation test: determine whether
Stop, return-to-launcher or a deliberate Hide during the pending capture can
cause an obsolete capture to restore windows or consume a view after its
request was cancelled. This is a source-review hypothesis, not an observed
application failure in this mission. Root explicitly kept Art unchanged for
this candidate because its graphical behavior has not been qualified and
active authoring work owns that feature. Any follow-up should preserve Hide's
continue policy, use supported window and request interfaces, and exercise a
local fixture without sending an external provider request.

## Independent delivery apparatus review

The subsequent delivery review exercised synthetic receipts and ordinary benign
Python process groups on Linux. Compact receipts and the SHA-256 manifest are
in [B-review](B-review/manifest.json). Original logs remain in the separately
identified external evidence directory and archive; no raw logs are committed.
These records establish the following narrower claims; they do not establish
Windows or shipped-package execution:

- The initial 58-test apparatus suite passed. Independent receipt probes
  accepted a complete registered context and refused a version-only command
  substituted for import, a missing project path, and a duplicate script
  argument. The review records the exact four script hashes it inspected.
- After the launcher adopted the existing bounded process-owner helper, all
  61 apparatus tests passed. The existing owner suite separately declared 11
  cases: eight executed and passed on Linux, and three Windows-only cases were
  explicitly skipped. Original results and external logs are retained unchanged.
- The helper's new environment and output parameters apply only to the owned
  child. Its existing ownership, cleanup and refusal rules remain in place.
  Launcher qualification rejects retained owned descendants and retirement
  errors. Existing Windows exact-handle proof limitations remain explicit.

The original hosted attempt subsequently stopped before any Godot execution.
Its Windows test compared canonical engine identity paths with temporary paths
using a DOS short-name alias. The isolated test correction
`f0879ef4238cfc90101fedf35df07969b9d2c8d5` resolves both expected paths, as the
production identity already does. It preserves selected-engine and companion
hash checks, missing-companion refusal, and companion-byte mutation sensitivity.
All 61 apparatus tests passed on Linux after this change. That local result is
not a Windows pass; the next hosted attempt must validate it there. The original
log is `/dev/shm/workbench-session-b/windows-path-correction-tests.log`; its hash
and command are recorded in [windows-path-correction.json](B-review/windows-path-correction.json).

The older launcher source hash in the first receipt predates the later
process-owner integration. Each receipt retains its own source hashes and scope;
the earlier runs are not relabelled as tests of the final cumulative source.

## Remaining scope

The original Specialist B native Engine Lab results establish real start/Pause
cancellation and two ordinary Workbench sessions with F2, Hide and
session-setting restoration. Specialist A subsequently extended that fixture
with an uninterrupted ten-second native benchmark and retained 27 successful
assertions with natural exit zero; see [native-benchmark-local.json](native-benchmark-local.json).
Graphical VSync behavior, the principal's exact-source cumulative campaigns and
Windows package execution remain independent qualification steps. No historical
runtime fault or complete application-shutdown cure is claimed by these
application corrections.
