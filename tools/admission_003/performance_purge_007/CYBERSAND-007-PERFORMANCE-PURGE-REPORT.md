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
B's cache reduced this component to 54.592 ms. Removing material finishes gave
68.487 ms, slower than keeping the cache. This provides no basis to select that
visual downgrade; preserve the ablation for optional hardware comparison.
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
render source passed the original full-history numerical bounds, 1,081 emission
assertions and 114 actual graphical upload assertions. These donor percentages
are never added together. No donor or candidate establishes owner TITAN RTX
results. The optional simpler Step-status view remains a separate source because
its measured tails and original contract differences do not justify promotion.

## Acceptance and remaining work

The early Windows route packages accepted main, B and the selected source with
original authenticated runtime manifests, simple launchers and an additive
actual-application observer. Native compiled-source identities are preserved.
The observer records complete post-draw frame populations, effective camera and
cache state, native progress, upload boundaries and outside-window screenshots.
An already delivered seven-arm kit also preserves exact 006A/B/C and the earlier
selective rendering union; its genuine 006B DLL remains attributed to compiled
source 02ee99eb882890301af2946c4566ab8b64e587eb. A later packaging run is a separate
execution obligation, not a reason to relabel or rebuild authenticated binaries.

The first hosted attempts failed before application execution: an upstream
Microsoft licence URL returned 404, a captured base64 licence acquired a Windows
checkout newline, then three unauthenticated LFS operations timed out. Original
failures are retained. Exact licensed bytes, a narrow immutable-file attribute,
and pinned original runtime producer artifacts correct those separate defects
without weakening any source, signature or binary hash guard.

Next decisions require the actual Main comparison, hosted extracted-package
execution, applicable original rendering/lifecycle gates and owner physical
gameplay evaluation. Original startup and numerical contracts remain registered.
Historical failures, 006B worker-participation differences and eleven unticketed
Step observations remain unresolved unless separately demonstrated otherwise.

Preserve Water controls, Workbench editing, save/reopen, 60 Hz intent, 32,768
rectangles, the 8-byte Cell and existing authority/fencing contracts. Do not mark
PR #966 Ready or merge any candidate. The final matrix and recovery index will
record exact source, feature decisions, raw populations and artifact hashes.
