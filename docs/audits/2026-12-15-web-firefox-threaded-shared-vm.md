---
title: Firefox Threaded two live same-origin VMs — opt-in shared admission prototype
status: Current
document-kind: evidence
scope: Whether the batched Firefox Threaded build (c6b2c1e6, run 49657097978) can sustain two live same-origin Workbenches with exclusive profile custody; an opt-in, default-off admission prototype; isolated local headless evidence only, Draft/HOLD
canonical-for: []
last-reviewed: 2026-12-15
related-documents: [2026-12-15-web-firefox-threaded-loader-oom.md, ../operations/web-cumulative-qualification-004.md]
---

# Firefox Threaded: two live same-origin VMs (2026-12-15)

This is dated evidence for branch `claude/web-firefox-shared-vm-001`, based on
`c6b2c1e616407b3d5d8dfff7bbb7e4d947ec6e57`. Only `tools/web/browser_startup.js`, one new
test and this audit change. The harness, scenario helpers, workflows, the cumulative
qualification document, defaults and existing gates are untouched.

**HOLD.** Nothing here was run on the hosted gates.

## Two locks, two jobs

| Lock | Owner | Purpose | Status |
|---|---|---|---|
| `cybersand.threaded.firefox.runtime.v1` | `browser_startup.js` | Admission of Firefox Threaded VMs | Added because one unbatched VM used about 86% of a content process's executable budget ([loader audit](2026-12-15-web-firefox-threaded-loader-oom.md)). |
| The profile Web Lock | `web_persistent_storage.gd` | Single-writer native profile custody | Produces the original "This persistent profile is open in another browser tab." refusal. |

**Why the gates conflict.** The runtime-resilience gate expects the runtime lock to refuse a
second same-origin VM. The original persistence-adversarial predicate needs a second
**working** launcher, refused only by the profile lock. Both can hold only if admission is
selectable per document.

## Measurements

**Setup.**
- *Payload.* The sealed `c6b2c1e6` Threaded payload from artifact 16933929545, archive
  `39d1cb03…`, with `index.js` `83895ecc…` and `loader_transform`
  `firefox-batched-undefined-symbol-wrappers-v1`. For the prototype rows, its inlined
  startup script is replaced by this branch's `browser_startup.js`.
- *Browser.* Disposable local origin (127.0.0.1 with COOP/COEP) and Firefox (Playwright
  build 1495), headless, driven through its built-in WebDriver BiDi endpoint. A throwaway
  profile with the probe's three Firefox prefs.
- *Driver.* [lab/vm2.mjs](2026-12-15-web-firefox-threaded-shared-vm/lab/vm2.mjs) uses
  ordinary pointer and wheel input located from the published `window.cybersand.controls`,
  with `web_test=1`, as the harness does.
- *Resources.* Raw logs stay in local scratch. Memory is the summed private bytes of the
  Firefox process tree, sampled every 2 s.

### Concurrency at real capacity

All VMs below were opened at once in one ordinary context. A lab copy raised the slot cap
to 6 so the ceiling could be measured.

| Live VMs | Slowest to ready | Pool per VM | Wrapper-module slots left in the process | Peak private memory |
|---|---|---|---|---|
| 1 | 12.7 s | 4 running / 28 unused | 13,810 | 2.6 GB |
| 2 | 22.9 s (first 12.9 s) | 4 / 28 each | 11,271 | 4.9 GB |
| 4 | 44.3 s | 4 / 28 each | 6,193 | 8.5 GB |
| 6 | 66.0 s | 4 / 28 each | 1,113 | 12.9 GB |

- **One process.** All same-origin tabs shared one content process: the slots left fall
  linearly, by about 2,540 per VM.
- **Batched loader: memory binds first.** About 2.2 GB of private memory per VM, plus
  startup serialisation (the second VM takes about 1.8× as long).
- **Sealed unbatched loader: code budget binds first.** A second VM is impossible: one live
  VM leaves only 2,277 slots ([loader audit](2026-12-15-web-firefox-threaded-loader-oom.md)).
- **Refusals with two live (prototype capacity 2).** A third shared tab is refused before
  the engine ("All 2 shared Firefox Threaded slots…"). A default tab is refused with the
  original message. Both live VMs keep rendering (about 120 frames per 2 s each).

### Profile custody with two live VMs

Two VMs were live in slots 0 and 1. A opened Persistent areas and saved (generation 3 → 4).

**Contention.** B opened Persistent areas on the same profile and was refused:
- message "This persistent profile is open in another browser tab.";
- not ready, generation 0, no areas adopted.

A was unaffected (same session, same checkpoints, no native failure). A then saved again
(generation 5) and released through Save & Menu.

**Results by flow:**

| Flow | Result |
|---|---|
| Orderly takeover (B "Retry safely" after A's Save & Menu) | Session continuity confirmed. B's ordinary "Retry safely" adopted the same profile session
(`4e9e719e…`, durable generation 8 ≥ A's last explicit save, generation 5), and was not
quarantined. B then saved generation 9. **Exact per-area checkpoint equality is not
claimed.** Unlike the gate, this driver did not pause the simulation, so A's Save & Menu
and B's adoption published newer generations (6–8) than the compared save. With two
Firefox instances running at once, peak private memory was 9.96 GB. |
| Abrupt owner close, then takeover, stale-write check, two reloads, durable reopen | **Single-writer safety held.** After A's save (generation 4), B was refused. A's tab was
then closed abruptly, with no menu or save.
- *Takeover:* B's "Retry safely" adopted the same session (`6dd62e57…`, generation 6 ≥ 4,
  not quarantined), with **per-area checkpoints exactly equal** to A's last durable save
  (native SHA-256, physical hash, completed tick).
- *No stale writes:* A's unsaved progress after generation 4 was never written.
- *Afterwards:* B saved generation 7. Two repeat reloads reached ready in 15.3 s and 14.6 s
  (slot 0, since A was gone). A durable reopen restored the same session (generation 9) with
  checkpoints exactly equal to B's save. |

**Lab timing note.** Opening the three-area Persistent workbench took about 280 s even with
one VM live in this headless software-rendered lab, against 120 s bounds in the hosted
harness. Lab timings for persistent scenes are not product latency.

**Independent profiles** (a separate user context or storage partition) were not exercised
with persistence in this pass. Earlier evidence in the [loader audit](2026-12-15-web-firefox-threaded-loader-oom.md)
shows that separate user contexts admit and reach ready while a same-origin owner is live.

## Prototype (default off)

**What it does.** Adding `?firefox_threaded_admission=shared` to a document admits up to
**2** Firefox Threaded VMs per storage partition. It works only when the loaded engine is
the batched loader (`Godot` contains `cybersandBatchWrap`); otherwise the document stays
exclusive.

**How it keeps the default safe.**
- Slot 0 is the original lock, so a default document still refuses while any shared VM
  holds slot 0.
- The default path (no flag) takes the identical single lock with the identical message.
- The snapshot reports an `admission` record: mode, requested mode, `batched_loader`,
  capacity and slot.

**What it does not change.** Pool sizes, budgets, pins, browser settings, harness, gates and
profile custody are all unchanged.

**Regression.** [`tools/web/test_firefox_threaded_admission.mjs`](../../tools/web/test_firefox_threaded_admission.mjs)
runs the real script against an in-memory Web Locks model. It checks:
- the default stays exclusive with the original refusal;
- shared mode admits slots 0 and 1 and refuses the third;
- a default tab is refused while shared tabs hold slot 0;
- unbatched loaders stay exclusive;
- non-Firefox documents are unguarded.

Existing `test_browser_shell` (Python 5 tests, Node 5 tests) passes.
`test_browser_shell_dom.mjs` needs Playwright and was not run.

## Decision needed

How a qualification run selects admission is the Web agent's harness decision:
- **Runtime resilience** keeps the default, which preserves its refusal.
- **Persistence-adversarial**'s original two-VM predicate would open both tabs with the
  shared flag on the batched build, so the profile lock, not the runtime lock, does the
  refusing.

**Limits:**
- two VMs is the prototype cap: about 5 GB private memory and about 23 s for the second
  VM's startup on this host;
- lab persistent-scene latency, noted above.

**Not covered:** the hosted Windows headful Firefox gate, Chromium, the original two-VM
adversarial timeout, and any default change.
