# 006C exact material upload experiment

Disposition: Experimental / Draft / HOLD. The selector is explicit
`CYBERSAND_EXACT_MATERIAL_UPLOAD=1`; every other value retains literal full
uploads. This is a proposed donor component, not final application admission.

## Resource boundary

The application still consumes the completed immutable native snapshot,
prepares its complete current CPU image, rotates both existing history slots,
binds all existing consumers and follows its original acknowledgement path.
Neither this helper nor the material-domain certificate grants a tick, Step,
generation transition, draw admission or GPU completion.

Only a redundant transfer into the same owned built-in ImageTexture can be
omitted. Its last accepted private complete R8/RG8 bytes must equal the new
private complete payload byte for byte, including every condition byte. The
proof is not a digest, dirty-rectangle claim, material family mask, revision
number, native serial or comparison of the current and previous histories.
Both histories remain separate resources with their actual logical ordering.

The generic helper covers the ordinary two-slot full-upload path, including
explicit material-domain OFF. The existing domain certificate has the same
narrow transfer rule and may also retain its already proved full material
domain and bounded region bytes for that identical input. Neither path changes
shader arithmetic, selected shader, HDR precision, effects or regional defaults.

## Eligibility and synchronous fallback

Eligibility requires the exact inspected Godot source
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, main-thread ownership, one of at most two
known built-in unscripted ImageTextures, identical format/extent/RID, an intact
owned change observer, an unpoisoned previous complete publication and exact
private payload equality. No foreign/deferred `changed` listener is admitted;
only the publisher's observer and the pinned vapour certificate's epoch
observer are known. Any `property_list_changed` listener or blocked signals
forces the literal path before notification. Foreign/nested changes invalidate
the stored proof synchronously. Reentrant publication is rejected and poisons
the outer transaction. Retirement disconnects owned listeners and releases
retained CPU bytes; it does not mutate a backing still referenced by a render
consumer.

The inspected Godot implementation of `ImageTexture::update` enqueues the
image, sends property-list and changed notifications, invalidates its alpha
cache and sets `image_stored`. Owned creation has already set `image_stored`.
Exact same R8/RG8 bytes have the same alpha result, so retaining that cache is
semantically unchanged. The duplicate-input branch sends both original public
notifications in their original order and preserves the one-event certificate
epoch transaction. It makes no RenderingServer write or GPU-completion claim.
Other engine revisions use their own literal update implementation.

Source inspection: Godot 4.7 stable
[`scene/resources/image_texture.cpp`](https://github.com/godotengine/godot/blob/4.7-stable/scene/resources/image_texture.cpp),
SHA-256 `81a90ad55473805b3d72785aa602070a6ce4ff858cc3a40f999705801d6fa80e`.
The recovered inspected source is retained with the mission recovery inputs.

Raw RenderingServer writes to privately owned RIDs, removing the owner observer
to conceal a write, and blocking change signals around foreign mutations are
outside the existing sole-owner resource interface. There is no claim to detect
arbitrary unsignalled external GPU mutation without readback. Publicly visible
unknown observers are conservatively refused.

## Dependency accounting

| Dependency | Consequence |
| --- | --- |
| Current material and condition bytes | Complete new payload compared to that exact destination's private accepted bytes. |
| Previous material and condition bytes | Independent slot retained; logical swap remains in Main. |
| Ballistic overlay | Its actual projected bytes remain part of the input; separate render overlays still execute. |
| Palette/program LUT and authored parameters | Continue through all original live consumers; no final result is cached by this change. |
| Body coverage and live movement | Continue through existing composition; no body geometry or pose is reused here. |
| Shader time, camera and sampling | All original per-frame shader/viewport work remains active. |
| Native snapshot serial and world generation | Main consumes/acknowledges the new identity through its unchanged transaction even when input bytes equal an older resource. |
| Texture/backing identity | Exact resource, RID, extent, format and observed epoch required. No replacement backing or third slot. |
| Render consumers | Existing consumer retirement/binding rules remain; a live unknown texture observer forces literal upload. |
| World/target replacement | Main retires/recreates the publisher pair; no old proof can own a new resource. |
| Capture, cancellation and shutdown | Existing frame/capture/lifetime flows unchanged; they receive the exact same two inputs. |

This distinction matters: identical material bytes are sufficient to suppress
an identical input transfer, but do not prove that the final image is unchanged.
Any consumer of the separate content-identity API must independently validate
all of its rendering dependencies.

## Exact content identity API

`pair_content_identity(current, previous)` on the material-domain certificate
returns a fresh dictionary of scalar `current`, `previous` and `generation`
values, or `{}` on refusal. Both records must still pass the existing live
domain validity checks and retain private complete bytes. Per-certificate
content revisions increase monotonically. Two records share a revision only
after full byte equality; retirement advances the generation. No byte array is
exposed. With the selector off or an unsupported engine the API returns `{}`.

Resource identities remain independent of these byte identities. A consumer
must still guard its actual sampler/backing pair and every other source. This
API alone is not permission to retain emission, glow or palette outputs.

## Capacity and cost

The proof budget matches the existing material certificate: 4,194,304 pixels,
8,388,608 bytes per plane and two texture records. At most 16 MiB of logical
private full-plane byte retention is added; Godot's copy-on-write storage may
share those bytes with existing immutable Images. No world-size limit changes.
Unchanged source comparisons scan complete bytes; changed payloads short-circuit
on mismatch, and supported exact equality can avoid the domain/region scans.
The generic path adds no native classification. CPU comparison, memory and
adverse tails require measurement; the selector remains off until selection.

## Qualification methods

`test_exact_material_upload_006c.gd` checks actual R8/RG8 texture readbacks,
condition-only changes, source mutation after publication, independent history,
foreign and property-list listeners, removed/blocked observers, reentrancy,
nested resource mutation, unsupported-engine fallback, companion epochs,
shared exact identities and retirement. Graphical execution is necessary for
its actual-texture checks; headless execution is labelled separately.

`probe_exact_material_upload_006c.gd` runs 64 literal and 64 reuse measurements
in an ABBA sequence after equal per-block warmup. Both slots, shader resource,
HDR target, time, camera, effects and full source bytes are identical. Both
material textures are read back and all four returned raw HDR frames must
match. The original recovered Mature plane is
`5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c` (4,194,304
bytes); without that input the probe labels its synthetic source explicitly.
The measurements are CPU publication and process-frame intervals. They are
neither GPU durations nor a Mature/Megaflora natural-completion result.

The first original generic tape retains an adverse 25.961 ms publication
maximum and a worse process-frame mean despite lower publication median.
The initial domain tape improves publication mean/median and frame mean but
retains a worse frame p99. These component results do not independently select
the donor. Original complete work, hosted Windows and application qualification
remain required.

## Real Main fixed-work replay

The additive `probe_main_publication_replay_006c.gd` installs the original
2048x1024 seed recipe through ordinary Workbench Apply, leaves that native
World paused and replays the recovered complete Mature projection through
Main's actual `upload_texture` path. It does not interpret RG8 projection bytes
as eight-byte native Cells or call the native snapshot-acknowledgement path.
It restores the genuine seed presentation before shutdown. All original
render passes, effects, camera and Main processing remain active.

Each arm proves equal native tick, generation, revision, acknowledgement serial
and the complete native material census. Both real GPU material histories are
read back after each block. Raw final Main and emission images are retained;
the animated/UI Main frames differ, whereas the observed emission bytes match.
This is an application presentation replay with zero native work, not the
original grown-forest, damaged-forest or natural-completion population.

The initial two-arm run executed 256 measured publications and 682 checks with
no failures. Combined exact upload and the parent's native vapour-source scan
reduced mean Main publication from 12.148 to 5.830 ms and mean frame interval
from 86.209 to 76.873 ms. Those matched observations are useful but do not
attribute the gain between mechanisms.

The discriminating run initializes all four paths and readback resources
before its balanced sixteen-block Williams order. It retains 128 measured
publications per arm, all 1,788 assertions, equal native work and exact input
readbacks. Its observed means were:

| Arm | Main publication | Process-frame interval | Mean static memory |
| --- | ---: | ---: | ---: |
| Literal | 9.457 ms | 53.295 ms | 270.476 MB |
| Native scan only | 5.726 ms | 53.999 ms | 270.480 MB |
| Exact transfer only | 9.203 ms | 56.893 ms | 270.480 MB |
| Both | 4.791 ms | 51.078 ms | 270.480 MB |

The scan reduces measured publication cost substantially. The exact transfer
alone has weak publication gain and worse mean frame time in this run. The
combined mean frame interval improves by approximately 4.16%, while its frame
p99/worst worsen to 125.474/208.057 ms from the literal 114.857/157.470 ms.
Retain all of these outcomes; an avoided transfer is not sufficient reason to
promote this option by itself. This native-GL software-rendered result does not
establish hosted Windows Mature completion or physical NVIDIA performance.

`read_replay.py` independently checks the archived executed observer and four
modified source files against their in-run hashes, the complete input, unique
equal populations, monotonically progressing actual frames, native identities,
actual selected transfer/scanner paths and raw image hashes. Its p95/p99 use
nearest rank; the earlier component summary used lower-order empirical ranks.
Four deliberately damaged tapes (missing sample, changed native tick, wrong
scanner route and corrupted raw digest) were rejected. A separate reviewer
should run the reader before using the archive as qualification evidence.

Per-arm process CPU consumption was unavailable in the executed four-arm tape:
Godot's whole-file helper reads the zero reported length of procfs. The retained
result reports this absence. The observer now uses a separately checked streamed
first-line read for later runs and retains raw kernel ticks/pages; the external
reader requires explicitly recorded host clock/page units. No CPU improvement
is inferred from elapsed-call timing.

The unchanged authoritative Step population is a separate causal control. The
original Step fixture requires unchanged native Steps to retain their existing
uploaded serial, so these Steps already avoid new material uploads. The
read-only `probe_step_publication_counts_006c.gd` adds helper hit counts to the
original fixture's existing boundaries without changing any Step or assertion.

## Source-separated combined candidate

The later `probe_main_source_replay_006c.gd` runs identical additive observer
bytes against untouched B production and the frozen combined five-file
candidate. It does not change any production selector during execution. Four
fresh processes/profiles execute B/C/C/B, each with 192 measured publications
and 729 passing checks. Both sources use explicit material-domain OFF and the
original full palette shader. Candidate launch alone enables native source
scan, exact material upload and exact emission reuse. This comparison includes
the candidate's additional proof-owner construction and sustained proof cost.

The 768 measurements and all 2,916 checks passed. Both candidate process means
were below both baseline process means. Pooled observed results were:

| Measure | Original B | Combined candidate |
| --- | ---: | ---: |
| Main publication mean | 10.262 ms | 5.481 ms |
| Frame mean | 58.804 ms | 41.116 ms |
| Frame p50 | 53.726 ms | 38.206 ms |
| Frame p95 | 88.198 ms | 60.647 ms |
| Frame p99 | 147.434 ms | 95.552 ms |
| Worst measured frame | 214.933 ms | 126.698 ms |
| Process CPU per 72-publication block | 23.415 s | 14.530 s |
| Static memory mean | 331.154 MB | 334.217 MB |
| Observed boundary resident memory mean | 1,393.974 MB | 1,394.115 MB |

The process CPU measurements include all process threads from actual procfs
ticks, with independently recorded host units. They cover each block's eight
warmup and 64 measured publications; material/final readbacks follow the CPU
boundary. Software rendering therefore contributes CPU time across many
threads. These values are not GPU execution durations. Absolute memory figures
include the same retained capture-priming images in both observer arms; the
approximately 3.063 MB static-memory difference is the measured comparison.

All 24 complete current/previous GPU material readbacks equal the authentic
input, all 12 raw RGBAF emission images match across sources, and the actual
camera, sampling extent, full shader code, glow setting, native tick,
generation, revision, ACK identities and census remain equal. Final Main
images remain time/UI dependent. The native seed World executes zero ticks;
this remains projected-input replay rather than Mature natural completion.

`read_source_replay.py` independently checks the common observer digest,
hardcoded exact B/candidate production digests, launch-only flags, all source
and work populations, full raw images, conserved native and visual boundaries,
actual transfer/scan/emission reuse paths, CPU accounting and source-separated
statistics. There are two process observations per source, not 384 independent
host observations. The earlier adverse transfer-only and combined two-factor
tapes remain retained; this stronger result supports the integrated correction
without attributing its whole benefit to upload suppression alone.
