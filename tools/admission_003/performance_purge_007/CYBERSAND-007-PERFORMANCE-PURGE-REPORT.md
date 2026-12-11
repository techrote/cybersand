# CyberSand 007 — performance purge, working engineering report

**Experimental / Draft / HOLD. No merge authorization.** This is a developing
checkpoint, not final product acceptance. Main and PR #966 remain untouched.

**Owner priority clarification:** hardware-accelerated performance decides
graphical feature retention. WARP/llvmpipe timings do not justify permanent
removal of valuable features and do not predict the owner's TITAN RTX. Preserve
the original features and experimental alternatives for physical comparison.
Software execution supports correctness, numerical qualification and bounded
causal investigation. CPU copying, allocation and synchronization are separately
investigated. Early comparable Windows delivery has priority over more software
frame benchmarking.

## Current product decision

Retain the original graphical presentation by default while simplifying two
CPU operations: vapour-source classification and validated padded-row copying.
The selected experimental launcher now uses this CPU candidate. Compact RGBA,
006A Water-neighbour reuse, 006C exact upload reuse and 006C emission reuse are
individually selectable, alongside their combined mode and the literal paths.
The earlier sealed evaluator remains recoverable with its original profile.
No graphical feature has been permanently removed or rejected on software data.

The compact writer stores straight RGBA16F with framebuffer blending disabled.
It evaluates one material fragment and fetches one cached texel per sample,
instead of evaluating two fragments and fetching the RGB/alpha pair. Final
composition, Water sampling, both material histories and material finishes stay
intact. All original cache capacity and physical work limits remain unchanged.

At a 480×270 logical view with Water coverage mode 1 or 2, the guarded paired target needs
1,060,928 texels, exceeding the original 1,048,576 cap. Compact storage needs
530,464. This identifies a concrete cause of cache refusal; it does not establish
a physical GPU speedup by itself. The actual ordinary PF recipe currently uses
presentation mode 0, where B's 968×274 paired target fits. The capacity cliff is
conditional and must not be generalized to every ordinary-play scene.

The new vapour scan uses the existing native, detached-image material bitmap.
It avoids duplicating and converting the full RG8 image to R8. Missing-helper,
refused-helper and R8 cases retain the literal implementation. No native input or
compiled binary changed. `CYBERSAND_VAPOUR_SEED_SCAN=literal` restores the old scan.

## Comparative evidence so far

The parent executed 64 isolated native processes in balanced main/B order, with
7,680 measured ticks and all original populations retained. The 16 case groups
covered empty, settled Wall, replenished Sand/Water and Wave Water at 512²/1024²
and one/four workers. Every matched physical/material hash and recorded work
total agreed. These are native and projection measurements, not application FPS.

Sand/Water mean native time improved by approximately 10–14% in B. Four-worker
Wave was slower in the short initial runs: 14.64% at 512² and 6.13% at 1024².
The longer follow-up did not reproduce that loss: 16 isolated processes retained
another 5,760 measured ticks, with B averaging 1.789 versus main 1.988 ms at 512²
and 5.663 versus 5.675 ms at 1024². All physical and work identities still matched.
Run-to-run variation is substantial. The first adverse population is preserved;
it is not a sufficient basis for changing the native Wave implementation.
The persistent worker-pool implementation is identical
between the two sources; do not attribute this observation to the 006B donor.

The rendering specialist's fixed-input software comparison found accepted-main
and B direct Water shader costs close: 145.340 and 144.883 ms mean intervals.
B's cache reduced this component to 54.592 ms. The simple-finish direct arm gave
68.487 ms, but it also changed the cache architecture. That comparison is
confounded and does not isolate the cost of material finishes. Preserve the
ablation for optional hardware comparison; no visual downgrade is selected.
This uses matched common material planes and a common appearance table; it is
not an accepted-main application comparison.

Compact storage passed 33 numerical rendered cases. All paired/RGBA decoded
framebuffers were exactly equal; the new 1920×1080/640×360 capacity case also
matched direct rendering. Repeated canonical-source and private-writer mutation
refusals passed. The original material-domain test passed 686 assertions.
An initial wider-view timing comparison improved mean software frame intervals
from 156.978 to 96.554 ms, with identical images. p99 did not improve. Actual Main,
Windows ANGLE and physical owner testing remain separate obligations.

The native scan passed 1,084 assertions across 541 exact-byte cases and the 62
original vapour-certificate assertions. Isolated scan timings improved roughly
2.7×. This accounts for only part of publication CPU work and does not explain
the inherited 122–138 ms upload boundary on its own.

The parent replaced per-byte GDScript compaction of validated padded rows with
native array slices/appends, only for rows of at least 16 bytes. Narrow rows and
all existing validation, ownership, ordering and ACK paths remain unchanged.
The independent image oracle matched all 528 retained CPU samples. Representative
16-byte by 1,024-row compaction fell from 560.88 to 108.67 microseconds; 4,096-byte
by 128-row compaction fell from 16,824.54 to 490 microseconds. These are isolated
copy costs, not whole-game improvements. A narrow-row adverse case motivated the
threshold. Genuine native packets confirmed padded edge rows can occur, without
establishing their gameplay prevalence. Original full-upload controls passed
264 assertions in both candidate and literal modes, and patch handoff passed.

The historical 006B Water records now localize 98.99–99.09% of the reported
upload-call interval to the inherited publication backend. The image-patch and
content-cache components were each below one millisecond. That backend includes
the full certificate publication call, not merely GPU execution or a texture
transfer. An explicit, default-OFF diagnostic separates payload duplication,
classification, retirement, texture calls, synchronous callbacks and retention.
Its 2,089 literal and 2,089 exact-reuse direct controls passed, as did the original
686 domain and 96 upload adversarial assertions. Callback times are inclusive
and can overlap under reentry; subtracting them cannot infer GPU execution.
The shipped common observer records the outer upload call. It does not yet
retain every new nested diagnostic for every upload; an optional observer
supplement remains separate and unexecuted.

## Regression provenance and scope

Accepted main already contains dual material histories, HDR emission, glow and
two rotating full-image textures. Their removal is not justified as a reversal
of 006C. The default palette cache entered at
`d362153a33058a6b570536745377053df045bd57`; paired opaque storage followed at
`fdcf4f6ae761a148efed41cd722ab8d75d6922cd`. Vapour absence certification entered at
`51e591b1d0e26e8fc6b20f52a06d1d9586268f6e`. The largest observed render cost remains
the inherited direct material evaluation when caching declines its bounds.

006B priority/cadence and optional Step quiescence are not selected defaults.
006C upload/emission retention and 006A duplicate-neighbour elimination are now
integrated behind explicit default-OFF selectors. Their original source guards
remain active, including the reconciled vapour-source hashes. The combined
render source passed 48 opaque full-history cases within the unchanged original
bounds: maximum alpha error 0, RGB error 0.00390625, relative error 0.0019305019,
and one RGBA8 code. These 48 results are within tolerance, not bit-exact. Separate
compact-cache comparisons were exact at their recorded precision. The combined
source also passed 1,081 emission assertions and 114 actual graphical upload
assertions on Linux software rendering. These donor percentages
are never added together. No donor or candidate establishes owner TITAN RTX
results. The optional simpler Step-status view remains a separate source because
its measured tails and original contract differences do not justify promotion.

## Corrected playable Windows delivery

Three corrected portable products are available in the
[product index](WINDOWS-PRODUCT-INDEX.json): accepted main, published B, and selected
007 at `cb372da107f94e37d151ad29543889fec035fc38`. Their source and native runtime
identities are unchanged. Extract the outer Actions artifact, then the inner ZIP
into a new directory. Use `000PLAY.bat` for ordinary play,
`001CONFIGURE.bat` for that arm's profiles, and `002BENCHMARK.bat` for the original
common observer. Water controls and Workbench behavior remain present.

The original failures are retained in sequence: upstream licence URL404,
immutable base64 newline mismatch, unauthenticated LFS timeouts, inherited
PowerShell7 module paths in a PowerShell5 child, then a nested root JSON profile
array in PowerShell5. The final defect occurred before Godot. Direct JSON
assignment preserves the array of profile objects; the old wrapper produced a
single nested array whose Count/Length/Rank members were misread as environment
variables. Only that assignment and the immutable manifests changed in the final
clean repack. No source guard, binary hash, profile-name guard or original test
was weakened.

The causal Windows control `48683840381` demonstrated the old and corrected
array shapes under PowerShell5, then reached the selected Workbench with a natural
zero exit. The clean repack `48686639734` independently verified all 5,436 immutable
files across the three products, complete inner ZIP CRCs, source/runtime pins,
manifest joins and PE64 identities. That repack did not rerun the application.
Accepted-main and B ordinary launches plus all 16 original common benchmark
processes had already passed in `48679567466`.

A separate owner-authorized recovery branch at `e4c86e475757b78f9f54aea0281bfb5290759b2c`
subsequently verified its corrected `003VERIFY.bat` and `000PLAY.bat` for all three
products in run48688080766, candidate/literal/render-union Water observer profiles
in48688432479, and35 Water Lab availability/navigation assertions across all five
tabs in48689815291. The parent independently read its durable receipts. Those
packages have distinct delivery-helper hashes; the application sources and
compiled runtimes remain the same. This UI check did not exercise solver Apply.
The initial helper's hidden-tab failure remains preserved. The exact usable
route is Controls > Tools & settings > Labs > Water Lab.

These are ANGLE/D3D11 WARP functional results. The 47.688-second selected readiness
observation includes first import and startup; it is not sustained FPS or an
original cold90 pass. Actual TITAN RTX gameplay remains unmeasured.

The eight-arm003 comparison kit was sealed and independently read back locally:
15,056 immutable files and ZIP joins passed. The execution host then failed, so
that kit has not been uploaded. It must not be advertised as an accessible
download. The earlier kit001 remains recoverable with its original profile-reader
defect and is superseded for use by the corrected products. A separately named
successor comparison kit is being prepared; its identity will be recorded only
after actual publication.

## Focused correctness and adverse evidence

Original focused source-exact controls passed for the selected source: generation
24, Step268, retirement118 and mechanical lifecycle156 assertions, totaling566.
The ABC comparison at `92a0f370a2bfe0acd7121483c4a8293ee16a0110` also passed those566
using the genuine `02ee99eb...` runtime. Primary canvas/write and separate-process
reopen controls added199+37 assertions. These controls do not prove all threaded
races or the complete campaign.

Two attempts at the unchanged original Mature fixture failed with SIGKILL in the
local host. The first reached growth tick1530; the second reached5587. The second
observed the host OOM counter increase44 to45 at termination, with sampled
engine-tree peak RSS1,421,094,912 bytes. This does not identify the killed process
or attribute the host-wide shared-memory growth to a graphical feature. No
original32768 growth ticks,257 rest steps,1200-second deadline or predicate was
shortened. The [resource addendum](MATURE-LOCAL-RESOURCE-ADDENDUM-007.md) retains
precise limits, overlap and raw-location custody. No third local retry is planned.

A bounded dedicated Windows route stages already authenticated original
dependencies once, then runs original Main60, original Mature and seven focused
render controls. Source checkout remains exact `cb372...`; new adapters live
outside it. The original import/case watchdogs and original result readers remain
authoritative. Aggregate admission refuses to start a case without sufficient
time; it does not shorten an admitted case. Source review is complete; actual
execution results must be recorded separately.

## Acceptance and remaining owner decisions

The original complete109-job/1376-descriptor campaign has not been rerun for this
candidate. Original cold90, applicable additional full-history/domain/lifecycle
controls and physical owner comparison remain separate obligations. The current
focused route does not replace the complete registration. Original numerical
contracts, historical adverse evidence, the ten 006B participation differences
across seven widths, and eleven unticketed Step observations remain unwaived.

The three corrected products contain the original common observer. Extended
botanical/mechanical/ocean/edit/reopen automation and full per-upload nested
diagnostics must be identified by their actual delivered revision; do not infer
them from a newer local tool. Raw post-draw frame intervals are application
presentation observations, not display scanout or GPU execution. Native work,
camera and content-raster differences must accompany comparisons.

Preserve Water controls, Workbench editing, save/reopen,60Hz intent,32,768
rectangles,the8-byte Cell and existing authority/fencing contracts. Retain the
graphical features and default-OFF alternatives pending physical assessment.
The [feature matrix](CYBERSAND-007-FEATURE-DECISION-MATRIX.json),
[regression map](CYBERSAND-007-PERFORMANCE-REGRESSION-MAP.json) and
[recovery index](CYBERSAND-007-Recovery-Index.json) distinguish measured changes,
unknown costs, superseded packages and available recovery. PR#966 remains
Draft/HOLD. Fresh explicit owner approval is required for any admission.
