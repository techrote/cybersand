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

## Completed actor failure in the cancelled graphical lane

The old Windows graphical lane retained 46 completed cases before cancellation.
Its qualification receipt is explicitly incomplete. Two completed cases failed:
the already diagnosed headless fragment test, and the actual windowed
`test_object_shard_mainline_actor_publication` compound. The latter completed
134 checks, exited 1 naturally after 121.325 seconds, and failed only the
assertion requiring more than two distinct material uploads. It observed 57
completed actor steps, zero invalid actor frames, 116 actual draw observations
and zero incoherent or foreign draw callbacks. The subsequent windowed live
publication and capacity compounds passed, but those results do not erase the
actor failure or complete the cancelled campaign. Original artifact
`15293157946`, SHA-256
`477e3a2e7a6f203770f8ee866445508625c180148d229fc91701197f7be7feb8`,
and the failed actor log, SHA-256
`8454e97f35c51a337853d5d5acdcbbd620d61c5937fb469483da0c924d9650f8`,
remain retained.

The original compound removed its supports before its observation window and
introduced no changing ordinary terrain. Its final raw grid contained only
Empty and Wall, while Wood and Brick remained in owned structural inventory.
Accepted publication deliberately retains a material image across native ticks
when the World revision does not change. The failed receipt did not retain a
per-frame revision timeline, so it cannot establish that every skipped upload
in that Windows execution was correct.

A separate exact-runtime Linux diagnostic retained the original assertions and
added read-only identity observations at a 30 FPS callback cap. Native and
uploaded World revision 53/render serial 53 remained unchanged for 59 observed
callbacks while native ticks advanced from 28 to 86, actor ticks from 27 to 86
and structural publication sequence from 83 to 200. After the first callback,
all 58 remaining observations had no pending material payload and an ACK of 53.
Later incidental terrain changes allowed that diagnostic's original assertion
to pass. This establishes that repeated body motion alone does not guarantee
the original fixture's material-upload count; it does not reconstruct the exact
Windows execution.

The strengthened compound now admits three separate ordinary Sand brush edits
during live actor and structural progression. A preliminary one-cell-brush
probe correctly failed its initial premise: the ordinary authored brush still
clamps to radius two even though the structural pointer control permits zero.
That failed diagnostic is retained. The supported radius-two workload checks
all thirteen initially Empty cells of each disjoint footprint, observes the
drained worker queue, changed native and uploaded revisions, a new upload serial
and coherent visible counts of 13, 26 and 39, and finally checks exactly 39 Sand
cells against the independent raw native grid and total ownership census. It
retains the original upload-count, actor ownership, 90-tick progression, exact
Wood/Brick accounting and actual Rapier assertions. A bounded identity timeline
records omitted observations explicitly.

That stronger workload exposed a separate production concern. Its first local
30 FPS execution passed all 362 assertions and the exact raw Sand total, but
the first admitted terrain edit advanced from native tick 26 to 417 before its
coherent upload, and the third from 420 to 839. Worker material revisions and
render serials changed while the visible upload remained old. The eventual
success receives no claim of satisfactory live publication latency. The raw
trace is retained; this observation is distinct from legitimate static-material
image reuse.

The Workbench specialist independently captured the actual upload gate: an
otherwise ready structural frame could have a World revision one newer than
Main's ordinary material snapshot. The next callback received that snapshot
during an active interval, then completed another native tick before retrying
the upload. Continually changing material could therefore stay hidden across
many completed physical intervals. The narrow Main correction consumes the
ordinary serial-guarded snapshot once more after the already bounded structural
poll. It then rechecks structural ownership, because ordinary snapshot
reconciliation may replace the scene, before the existing publication retry.
Native state, ownership equality, actor clocks, configured material deadlines
and step policies remain unchanged.

The regression now also samples actual uploaded Sand pixels at the first
coherent exact-count publication of each stamp. Its isolated nine-cell-wide
column must initially contain no Sand above `y=272`, then contain Sand there
when the edit first becomes visible. That plane is halfway from the lowest
starting stamp at `y=80` to the authored floor at `y=464`. The fixed plane was
chosen before the paired controls and was not changed after their results.
All later inventory and physical assertions continue even when this visible
free-fall witness fails. Direct monotonic timestamps separately retain actual
queue-admission-to-coherent-observation latency.

| Local 30 FPS control | Result | First coherent observation after each admission | Upper-air Sand counts | Final raw Sand |
|---|---|---|---|---:|
| Original production, first attempt | 305 checks, pass | 1.865 s / 3.513 s / 3.392 s | 13 / 13 / 13 | 39 |
| Original production, one declared repeat | 365 checks, two liveness failures | 0.124 s / 11.248 s / 16.141 s | 13 / 0 / 0 | 39 |
| Corrected Main, identical fixture and selected profile | 215 checks, pass | 0.117 s / 0.156 s / 0.088 s | 13 / 13 / 13 | 39 |

The old repeat failed only the two actual early-visible assertions; every later
quantity, ownership and Rapier check still passed. Its second and third uploads
waited 334 and 485 native ticks respectively. The corrected control observed 43
distinct material uploads and 105 completed actor steps with zero invalid actor
frames. The first old passing attempt remains part of the evidence population;
the fault depends on asynchronous callback ordering. Check counts vary with the
number of natural fragments inspected after the different waits, while the
assertion code is identical.

All 386 production script, shader, scene and project inputs were compared to
the recorded baseline; only the explicit Main correction differs. The controls
share the exact hosted native library, pinned Godot, fixture bytes and accepted
selectors. These are local headless observations, not a general performance
benchmark, a Windows rerun or a physical display acceptance. The machine-readable
review retains every control, source hash, command, timestamp and original log
hash. The new committed source still requires the hosted campaign.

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
