---
title: Owner handoff - recut a moving fragment (Windows evaluator, c641a3b0)
status: Current
document-kind: guide
scope: Short runnable owner route for the Recut Workshop on the existing Windows combined evaluator, covering exact package identity, launch and controls, expected behaviour, the immediate contact-capacity refusal and wait/retry, visible failures, what the package does not contain, and the scripted smoke record (not human play)
canonical-for: [objectshard-recut-owner-handoff-001]
last-reviewed: 2026-12-18
related-documents: [../audits/objectshard-recut-moving-child-2026-12-18/README.md]
---

# Owner handoff: recut a moving fragment (Windows evaluator, `c641a3b0`)

This is a play guide for a real route, not an acceptance claim. Owner physical acceptance,
supported rest and Deliver, and #1064 runtime publication all remain **HOLD**.

## What to download

| Item | Value |
| --- | --- |
| Artifact | `cumulative-mechanical-windows-evaluator-50206906938-1`, from <https://github.com/techrote/cybersand/actions/runs/50206906938/artifacts/17188242094> (about 115 MB, unexpired) |
| Zip | `CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-c641a3b065cbe77e03f87c68db23adf7edd1cb1c.zip` |
| Zip SHA-256 | `f78ad233c9a8b07630b1f66501c85ad590cf8579e27256c7cb161bf07a160e51` (matches its delivery receipt) |
| Source | `c641a3b065cbe77e03f87c68db23adf7edd1cb1c` (`qualification/m5-1063-1064-combined-06db879`) |
| Native DLL | `7b1401437b74aebcba87acc744371931ef6c8fe18bc338d57e9ac178de8c44a0`, built from `7adacc8c`, whose `native/` and `godot/native_extension/` trees are byte-identical to `c641a3b0` |
| Existing qualification | run 50204484479 on the same SHA: 142 jobs succeeded and 2 were skipped as expected (`ready validation scope`, `physical-actor-stress`) |

Extract the zip into a fresh folder, not over an older evaluator.

## Launch and reach the scene

1. Double-click **Open CyberSand Cumulative Workbench.cmd**.
2. Press **F2** for the feature launcher.
3. Choose **Destruction Workshop (Experimental)**.
4. In the Gallery list choose **Recut Workshop**, then reset or load it. The scene uses
   gravity 24, so cuts are easy to time.

Controls:
- **Space**: pause and resume.
- **Period**: one native interval.
- **Click**: select or inspect.
- **Cut selected**, **Release compact** and **Cut compact cell**: buttons in the left panel.
- **F2**: back to the launcher.

## The route

1. Select the beam and press **Cut selected**, then **Release compact**. Material then reads
   39 full + 39 compact.
2. Resume. Pause while the released piece is still **falling**.
3. Click its middle one-cell neck and press **Cut compact cell**. Two compact children appear
   (19 + 19), in the same place and turning the same way.
4. **Immediately**, before resuming or after one Period step, click the remaining neck of a
   19-cell child and press **Cut compact cell** again. Expect a refusal notice: *Too many
   contact points are present to verify every partner. Let the contact group separate, then
   retry.*
   - This is correct. Nothing changes and nothing holds; the simulation continues.
5. Press **Period** about five times (or resume briefly and pause) while the child is still
   moving. Select its neck again and press **Cut compact cell**. It should now be accepted
   (19 → 9 + 9).
6. Resume and watch the pieces fall and settle.

**Expected end state:** one 39-cell full body plus compacts of 19, 9 and 9 (76 RedBrick in
total). Children appear exactly where their parent was, keep its spin, and fly apart with its
motion; there is no jump or freeze.

## Visible failures worth reporting

- A piece jumps, teleports, freezes in mid-air or vanishes after a cut.
- The material census changes: RedBrick should stay 76.
- The status line shows **Held**, or Reset is needed to continue.
- A cut is refused with a reason other than the contact-capacity one above. A **third** split
  that needs two free compact slots is an expected refusal when three of the four slots are
  in use.

Report the notice text and the status line (tick and segments).

## Not in this package

- **Not included:** supported rest, the shared-wedge pair response and the Deliver support
  reaction from `claude/objectshard-supported-rest`. Those are research branches on HOLD; this
  evaluator has none of their toggles.
- **No acceptance:**
  - No owner physical acceptance, runtime publication or default change is implied.
  - Scripted runs below are not human play.

## Scripted smoke record (matched bits, 2026-12-18)

Setup:
- The artifact was downloaded and hash-verified, then extracted into an isolated scratch folder
  with Godot's self-contained `_sc_` marker.
- Smoke processes ran headless with `APPDATA` pointed at scratch.

Results:
- **Package's own gate**, `test_owner_playthrough_m5.gd --case=recut --recut-delay=30
  --require-corrected`: **PASS**, tick 271.
- **Moving-child probe** (`probe_object_shard_recut_gap.gd`, copied into the scratch extraction):
  **PASS**.
  - Refusal `micro_split_contact_report_capacity` at tick 32, retry accepted, final tick 157 /
    physics step 624, 76 RedBrick.
  - Receipts, continuity and every observation are identical to the Linux source-built run.

Save-folder isolation:
- The one-time headless import (before `APPDATA` was redirected) changed only the folder
  timestamp of `%APPDATA%\Godot\app_userdata\Cyber Sand Reference Sandbox`.
- No file inside changed: every entry predates today.
- The two smoke runs left it untouched.

Receipts: [audit record](../audits/objectshard-recut-moving-child-2026-12-18/README.md), with the
files `windows-evaluator-*.json`.
