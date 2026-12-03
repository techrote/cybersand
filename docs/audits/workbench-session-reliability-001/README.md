---
title: Workbench session reliability qualification
status: Historical
document-kind: audit
scope: Source-specific implementation and functional qualification for WORKBENCH-SESSION-RELIABILITY-001
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../operations/workbench-session-reliability.md]
---

# WORKBENCH-SESSION-RELIABILITY-001

**Draft/HOLD; implementation and qualification in progress.** This independent
maintenance candidate begins at accepted main
`7b991938a2b66e3d82e062873eac654eada02282`. It follows the final, ordinary-session
mandate: application controls, supported lifecycle callbacks, pending user
operations, settings, functional regression and portable evaluation. It does
not investigate or claim correction of historical runtime faults.

## Reviewable corrections

| Increment | Demonstrated deficiency and intended behaviour | Evidence |
|---|---|---|
| Launcher and return | Menu left stale feature selection while F2 cleared it; both now delegate to the existing navigation authority. Refused and duplicate transitions remain coherent. | [A implementation and results](session-navigation.md), [machine-readable results](session-navigation-results.json) |
| Installed-scene status | Water completion guidance was overwritten by generic flyer guidance; retain it after normal panel refresh. | Same A comparison, original fixture retained |
| Worker preference | Saved requests 17–32 were displayed as 16 and invalid JSON values were inconsistently coerced. One strict bounded reader and the existing file transaction preserve the current worker and saved data. | [Principal local results](preferences-local.json) |
| Advanced controls | Existing FPS, physics, material publication and Pixel pacing values above 240 were clipped in the UI. Choose control ranges before assignment and restore the range with an advanced entry baseline. | Focused preference regression; cumulative final-source run pending |
| Engine Lab request ownership | A stopped trace's old timeout could finish a newer trace early. One scene-owned Timer and request identity now bound completion to the current session; Cancel, Pause and replacement have explicit outcomes. | [B review](specialist-b-review.md), [B original comparisons](specialist-b-results.json) |
| Session settings | Temporary FPS, physics and VSync overrides survived return to the launcher. Restore the observed entry settings on session exit; Hide retains the active session. | Same B fixtures, including an actual native Workbench return and reopening |
| Refused instance choice | A busy Reset/Restore refused selection but left OptionButton displaying the unadmitted choice. Restore the visible admitted choice and permit retry after acknowledgement. | [A unchanged two-arm regression](instance-selection-follow-on.md), [C cumulative execution](C/instance-selection-linux-qualification.json) |
| Action feedback | Periodic counters erased Save/refusal/restoration outcomes. Keep one latest action result beside live counters. | [Principal original comparison](feedback-local.json); same117 assertions, four original failures and zero corrected failures |

The [application session assessment](application-session-review.md) maps these
changes to the existing application owners and records the retained replacement,
Save/Reopen, preview and cancellation contracts.

## Qualification custody

The [C runner record](C/README.md) describes the bounded S01–S10 supplement to
the existing complete regression suite. Fixed repetitions use isolated profiles;
Save/Reopen uses separate processes. Source/runtime hashes, unchanged inputs,
complete functional footers, original logs and natural process outcomes remain
required. A successful assertion footer alone is insufficient.

Initial specialist results qualify their recorded application source only.
The principal cumulative implementation, hosted Windows, graphical execution and
actual portable archive still require their own retained receipts. All attempts,
including an independent cumulative import that exited `-9` before any fixture,
remain visible. Host resource pressure is a hypothesis for that incomplete
attempt, not an established cause or an application pass.

No native or dependency source has changed. Retained binaries must match their
declared source-input hashes before use. A passing scoped session matrix does
not replace the repository's mandatory complete admission suites.

## Delivery status

The [canonical session guide](../../operations/workbench-session-reliability.md)
owns current settings and transition semantics. Cross-programme adoption notes,
the final qualification register and any authenticated evaluator will be added
to this directory after the corresponding work completes. No evaluator or
physical Windows 11/NVIDIA acceptance is claimed at this checkpoint.
