# MAINLINE-CONVERGENCE-002 prepared payload verification

Date: 2–3 December 2026. Base: cumulative donor union
`4a2a0c978469ac1dff45cf0b848047ed44cd963f`. Draft/HOLD pending source-matched
platform qualification and physical owner acceptance.

## Selected implementation

The primary candidate retains the original native World and scalar prepared
installation. Its admission improvement is confined to the actual payload
verification step of `PreparedWorldBuilder`.

The immutable `PreparedSetup` supplies the canonical tuple count for the existing
payload header. `capture_prepared_native_payload` still scans **every actual
stored domain cell**, uses the existing canonical predicate, row order and byte
writer, and independently counts actual canonical cells. A count mismatch throws
before returning a digest. The builder then retains its complete comparison of
that actual digest with the immutable prepared payload digest.

There is no arbitrary caller-provided count, expected-coordinate-only readback,
new receipt/schema, skipped identity guard, or trusted substitute for actual
stored state. Generic native facts/payload capture retains its independent
two-pass count/stream path. Retained-World fingerprinting, final application
admission validation and the prepared terrain budget remain required.

The selected delta leaves `native/src/` and `world.hpp` byte-identical to the
frozen union. It adds no World field or persistent cell metadata. The capture
row buffer has the same width and element type as the generic capture; the
improvement removes one traversal without introducing whole-World storage.
This source-level statement does not establish full graphical memory equality.

## Exactness witnesses

The existing receipt test group now checks the one-pass capture against the
independent generic capture and immutable payload identity. Negative witnesses
exercise extra/missing material and extra/missing nonambient Empty thermal cells.
Equal-count controls change state, temperature, material, and coordinates; each
must produce the same actual digest as generic capture and differ from the
prepared expected digest. Empty payloads and stored material/temperature under
transient occupancy remain positive controls. All mutations use public World
setters; no test friendship or private bulk installer is added to the candidate.

The isolated predecessor `470b2399d16759bdce58dbf87c2e6212a941b95e` used the
identical one-pass capture implementation and passed seven scalar/bulk fixture
families with 3,200 paired ticks and 941,059 assertions. Those covered Current,
Wave, Pressure, Inertial, serial non-power-of-two chunks, settled discovery and
explicit whole-cell normalization. They are historical prototype evidence;
the selected source's executed qualification is recorded separately below.

Independent architecture review found the one-pass proof sound: an independently
verified canonical count plus the identical complete actual byte stream retains
the exact original payload identity. Equal-count corruption still reaches the
retained digest guard.

## Isolated bulk investigation and selection

The bulk implementation is excluded from the primary native delta. Its local
research commits are historical evidence labels, rather than required fetchable
refs. The committed [reproduction patch](excluded-bulk-470b2399.patch) applies to
published union `40df42bf1159aad9da480195b61028597c60f153` (tree
`fc9d3043c7424f7cdd9ed8dc4f0f0440152a7fc1`). A clean temporary reconstruction
passed `git apply --check`, and all six resulting native/source/test paths were
byte-identical to the corrected prototype. Patch SHA-256:
`8c41d0ac8ac8062f87a904cda33ed0dd54184a22ee6b60c22553de15bcd45f21`.

The patch includes the tested one-pass capture and excluded bulk changes so the
measured prototype can be reproduced without scratch-only commits. Apply it
only to an isolated review checkout of that union; ordinary protected-source
review and qualification remain required before a future production proposal.

| Checkpoint | Actual disposition |
|---|---|
| `8e7d3cc2bf29d413bc769693767ce90f266d4681` | Ordered row-run installation and unchanged authoritative mutation body passed 3,200 paired ticks/941,034 assertions. GCC 14 `-O3` introduced an additional live-writer helper call; not selected. |
| `470b2399d16759bdce58dbf87c2e6212a941b95e` | Forced inlining removed the helper call and the exactness successor passed. Live-writer assembly remained different, and observed ordinary CPU costs did not establish parity; not selected for the primary candidate. |

The first prototype's one-worker B-C-C-B campaign contained 14 observations per
arm/fixture. Mixed2048 Current builder medians were 82.87 → 82.85 ms, Wave
75.06 → 77.91 ms, and Wave512 16.03 → 15.22 ms. These neutral/adverse results
remain part of the record.

The corrected prototype completed 224 builder observations across four fixtures,
one/six workers, and B-C-C-B ordering. One-worker Mixed2048 Current improved
81.70 → 67.83 ms and Wave 77.47 → 70.84 ms, but one-worker Wave512 increased
16.55 → 18.37 ms, and six-worker Mixed2048 Current increased
85.46 → 114.54 ms. Unchanged setup/ledger phases also showed large swings.

Its six reactive workloads completed three process runs per arm at six workers,
60 warm-up plus 150 measured ticks per run, with equal final physical hashes and
complete semantic tick counts. Combustion process CPU increased approximately
3.9% and blast CPU approximately 5.9%. Other workloads improved or were close;
these adverse observations must not be hidden by an aggregate. Host variability
prevents a blanket regression claim and also prevents a parity claim. The
principal therefore selected the smaller capture-only change, preserving the
original live writer and its original core build inputs.

The [prototype measurement record](admission-prototypes.json) retains all reduced
phase distributions, ordinary workload comparisons, executable identities and
measurement scopes. These observations are specific to the shared Linux Intel
Xeon Platinum 8573C environment, not the owner's AMD Windows machine.

## Measurement scope and owner objective

The [benchmark README](../../../tools/mainline_convergence/README.md) documents
exact phase scopes and matched reproduction. `install_us` includes fresh World
construction and halo reservation, rather than only cell writes. `total_us`
measures the native builder. Input preparation, owner sampling, retained World
fingerprinting, terrain pacing, final application commit guard, snapshots,
retirement, drawing and callbacks are outside this harness.

The #800 [handover](../wb800-admission-2026-11-30/delivery-handover.md) and
[physical record](../2026-11-30-wb800-06c-physical-qualification.md) retain their
original locally built DLL and owner-machine scope. The approximately 414 ms
historical admission and 250 ms objective are not established by these native
builder measurements. No hosted native result should be substituted for fresh
complete physical owner measurements.

## Selected-source qualification

Implementation `0fc8029ba0b0b3def5fd0e0316d7cdba0761b2a6` passed **91 receipt
assertions**, retaining the prior frozen receipt vectors and new adversarial
capture guards. The test/harness used GCC 14 `-O0` and linked the original
optimized `-O3` native core. Dependency-graph and SHA-256 comparisons verified
all **50 transitive inputs** of the four benchmark core translation units
against the union before those exact object bytes were reused. The selected
optimization therefore does not replace the native live writer.

The selected campaign used five short B-C-C-B cycles at one and six workers,
two samples per fixture/process: **320 completed observations**, or 20 per
arm/fixture/worker setting. Every initial state/physical hash and fixture count
matched. First samples remain included; this process/allocation pattern differs
from the seven-sample prototype campaign, so their timing magnitudes are not one
matched series.

| Fixture | Workers | Payload capture median, baseline → selected | Complete native builder median, baseline → selected |
|---|---:|---:|---:|
| Mixed2048 Current | 1 | 21.405 → 13.066 ms | 100.434 → 93.422 ms |
| Mixed2048 Wave | 1 | 21.131 → 12.760 ms | 107.178 → 97.029 ms |
| Wave512 | 1 | 2.432 → 1.903 ms | 17.661 → 16.417 ms |
| Dense2048 Wave | 1 | 44.976 → 38.106 ms | 290.080 → 277.447 ms |
| Mixed2048 Current | 6 | 21.305 → 12.735 ms | 102.890 → 92.114 ms |
| Mixed2048 Wave | 6 | 20.720 → 13.944 ms | 101.928 → 104.691 ms |
| Wave512 | 6 | 2.434 → 1.965 ms | 16.631 → 16.947 ms |
| Dense2048 Wave | 6 | 44.588 → 38.208 ms | 293.188 → 292.705 ms |

Payload capture improved in every observed fixture/worker group. Complete
builder time was adverse for six-worker Mixed2048 Wave (+2.7%) and Wave512
(+1.9%), while dense Wave was effectively unchanged. Unmodified installation
phases also varied; no blanket end-to-end improvement is established. The
[source-bound measurement record](admission-qualified.json) retains all phase
p50/p95/p99/worst observations, exact native dependencies, object/executable
hashes and raw-observation checksums.

Fresh source-matched Linux/Windows extensions, complete native/application
inventories, MSVC and applicable sanitizer/32-bit qualification, runtime custody,
portable execution and physical owner acceptance remain separate principal
gates. The targeted local receipt execution does not substitute for them.

## Downstream interface

The count-bound helper takes an immutable prepared setup and a healthy completed
World boundary. It always scans actual stored cells. Retained or modified Worlds
continue generic capture unless the prepared canonical count is independently
proved applicable. Transient occupancy does not replace stored material or
temperature identity. Derived botanical/physics state and epochs remain governed
by the actual full physical fingerprint and existing final guard. The helper
introduces no ISA dependency and retains portable SHA-256 dispatch/fallback.
