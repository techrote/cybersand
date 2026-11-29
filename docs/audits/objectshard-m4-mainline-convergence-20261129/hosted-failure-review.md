---
title: ObjectShard M4 first hosted failure review
status: Historical record
document-kind: audit
scope: Independent exact-source failure custody, diagnostic reproduction and narrow fixture corrections
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [independent-review.md, hosted-failure-review.json]
---

# First hosted failure review

The original application `4e87f072a267e5cc9d4a89d9b0ef5f1c1d23250a`
remains a failed qualification checkpoint. Its original failures are retained;
local corrections do not confer final hosted Windows, graphical or physical
acceptance. Production native and camera code is unchanged by these fixes.

## Actual Windows failures

[Scoped delivery run 46216164012](https://github.com/techrote/cybersand/actions/runs/46216164012),
Windows headless job `141203212021`, completed all 81 scheduled cases and failed
exactly two: `test_object_shard_m4_disabled_input` and
`test_object_shard_m4_fragment_reabsorption`. Both exited 1 naturally; neither
was killed by its process watchdog. The disabled-input test's own ordinary
erasure wait failed after 305.242 seconds; the fragment test failed its initial
pointer admission after 5.762 seconds. ZIP artifact `15292387573` is 5,962,627
bytes, SHA-256 `eacecd3b4a3b0d97c5aa7fbab5acf93db78e444ab23ff46bda731c1dc2ecef0c`.
The downloaded archive and both original failure-log hashes were independently
verified. The capacity compound passed in this scoped run.

Separately, [full GDE run 46216164008](https://github.com/techrote/cybersand/actions/runs/46216164008)
failed the capacity compound in Windows shard 20, job `141201830080`, after 123
checks. Its one failed assertion expected the one-cell Wood debit. Original
artifact `15292657517` and its raw witnesses remain retained. Independent
inspection found 1,088 actual owned Wood cells, no stored Wood, a complete
262,144-byte stored grid, a complete 524,288-byte rendered RG8 grid and zero
projection mismatches. This evidence did not establish native material loss.

## Capacity receipt and publication ordering

The native specialist and Workbench specialist challenged the test's wait.
An independently reviewed replay with the authentic hosted Linux native library
reproduced the problem without changing the original assertion: before the
edit, the visible inventory was 1,089 at publication 117/next transaction 17.
After the old wait, Main still displayed that same inventory and publication,
although Ready, coherent, physics-ready and pending-zero were all true. The
existing production `latest_edit_presented` fence correctly remained false.
After the real later publication, the inventory was 1,088 at publication 123/
next transaction 18 and the production fence was true.

The correction strengthens the original test. It verifies the authored 1,089
baseline against both complete presentation and an independent raw inventory,
waits for the existing receipt presentation fence, and independently verifies
transaction ordering, native/World/session ownership, body lifetime, exact
material and installed collider revisions, and the erased cell's Empty value.
It then executes the unchanged one-cell conservation assertion. No retry,
quantity tolerance, synthetic owner or production behavior change was added.

## Actual pointer mapping

Both failed pointer fixtures retained a legacy cell-to-local formula and
Godot's default 64-by-64 headless viewport. Their legacy roundtrip diagnostic
used the same obsolete model and therefore appeared correct. An independent
query-only fragment replay with the original injector and assertions requested
cell `(154,425)` but the actual submitted physical sample selected `(156,422)`;
the resulting empty-footprint refusal was correct.

The ordinary disabled-input diagnostic requested `(256,256)` while the actual
submitted sample selected `(264,248)`. Real right-button events erased the
latter cell while the requested cell remained Wall. The original diagnostic
wait was externally censored at 18 seconds after recording these observations;
it receives no pass credit. The authentic hosted failure completed its original
full wait and remains the authoritative failure record.

The two fixtures now use the established submitted camera event mapping and a
representative 1920-by-1080 headless viewport. An independent oracle reads the
actual terrain shader's `world_zero_screen` and `world_units_per_screen_pixel`,
samples the physical pixel center, and requires the requested cell and actual
submitted input to agree. Raw point, viewport and publication evidence is
retained. Real mounted GUI dispatch and every original erase, delayed receipt,
cancellation, fragmentation, physical contact and settled-return assertion
remain active. Headless input geometry is not renderer qualification.

## Local corrected controls and remaining gate

The proposed fixture changes passed on the authentic hosted Linux native
library `9e1d895197132a4c9ab440e57c866380e1289a2c8f43aacf367b31ec21ba5f56`
and pinned Godot runtime:

| Actual control | Checks | Exit | Wall duration |
|---|---:|---:|---:|
| Ordinary disabled structural authority and native erasure | 10 | 0 | 4.377 s |
| Fragmentation, delayed pointer receipt, cancellation and settled reabsorption | 145 | 0 | 7.235 s |

Both have zero failures. These are local validations of explicitly recorded
proposed fixture bytes; the final committed source must rerun the complete
Linux/Windows and graphical campaigns. The [machine-readable review](hosted-failure-review.json)
retains exact source, artifact, raw-log and fixture hashes and the original
failure/censorship boundaries. Draft/HOLD, opt-in and physical acceptance
constraints remain unchanged.
