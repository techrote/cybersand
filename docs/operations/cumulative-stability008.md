---
title: Cumulative stability and merge preparation 008
status: Current
document-kind: guide
scope: Exact PressureFlow capacity correction, independent benchmark recovery, cumulative feature preservation and source-matched Windows evaluation; Draft/HOLD
canonical-for: [cumulative-stability008]
last-reviewed: 2026-12-11
related-documents: [performance-purge-007.md, workbench-water-lab.md, ../reference/configuration-reference.md, ../reference/status-and-roadmap.md, current-and-historical-validation.md]
---

# Cumulative stability and merge preparation 008

The 11 December owner mandate concludes the extended optimisation programme and
prioritises a stable cumulative product. Work continues on
`integration/cumulative-stability-and-merge-closure-008` in
[Draft PR #974](https://github.com/techrote/cybersand/pull/974), stacked on
[principal PR #966](https://github.com/techrote/cybersand/pull/966).
**Draft/HOLD remains in force. No Ready transition, main update or merge is
authorised.** Physical owner acceptance remains independent of hosted execution.

## The demonstrated native failure

The owner's 2048 by 1024 exact-gas Water fixture is reproducible. C1024 completes
91 ticks and fails closed at attempted tick 92. With the identical construction
and C2048, the unchanged native implementation needs 1,040 simultaneous gas
compartments at tick 92, peaks at 1,082 at tick 141, and ends at 102 after
900 ticks. This is a supported construction-capacity correction; no gas law,
Water law, capacity implementation or global default was changed.

The [native stability report](../../tools/admission_003/stability008/README.md)
and [machine-readable results](../../tools/admission_003/stability008/native-results.json)
retain exact source identities and the failed C1024 control. They include
900-tick C2048 runs at one, four and six workers, 180-tick literal/cached
physical equivalence, ordinary mixed-material runs, and the unchanged
85-assertion construction/persistence regression.
The [independent review](../../tools/admission_003/stability008/independent-native-review.json)
checks 10,722 conditions across the original raw traces. The later
[independent hosted review](../../tools/admission_003/stability008/hosted-native-independent-review.json)
re-reads the authenticated hosted artifact, checks 10,810 conditions and binds
actual case filenames, workers, source and trace hashes.

The six authored rectangles, 893,792 Water cells and 227,916,960 Water units are
unchanged. Actual Workbench construction includes its full thermal halo and
configured Baseline transport table; the older generic native benchmark omitted
these details and is explicitly excluded as an inexact reproduction. All three
Water ledger quantities at completed tick 91 match the owner's Windows evidence.
Warm-up resets the world, so attempted tick 92 is in the fresh timed population.

## Capacity selection and actual readback

Ordinary global capacity remains C1024. An explicit fresh Workbench may select
`--workbench-pressure-gas-capacity=1024` or
`--workbench-pressure-gas-capacity=2048`. The existing **PF gas capacity 2048**
checkbox stages the same supported construction choice. Its adjacent
**native 1024 / native 2048** label reports the completed native snapshot,
not the staged checkbox. Changing capacity needs a fresh World; same-world
Apply continues to refuse an incompatible construction. Recovery and explicit
caller settings retain their authority.

The Windows evaluator's named **candidate** and **literal** profiles explicitly
construct C2048; **capacity-c1024** retains the historical control. This package
choice does not silently change the repository's ordinary default. Solver
selection, capacity, native optimisation choices and optional graphics remain
distinct. Water Lab still exposes PressureFlow and Wave Flow, exact gas, bulk
transport, inertia, ballistic settings, Pause, Play and Step.

## Benchmark execution and evidence

The new [008 apparatus](../../tools/admission_003/stability008/Launch.ps1) runs
each fixture in a fresh process. It owns the process handle, drains stdout and
stderr independently, records the actual exit code, and keeps subsequent
fixtures independent of an earlier failure. Windows PowerShell 5.1 no longer
converts native stderr into the campaign's terminating exception.

On native failure the observer first copies the authoritative published failure
snapshot and writes `native-fault.json`, including `failed_tick_index`,
`tick_failure_count` and `last_tick_error`. It also writes partial `gameplay.json`
before pause acknowledgements or screenshots. Native quarantine stays intact.
Each fixture retains process status, requested/effective workers, actual solver
and capacity, rendering driver and adapter, completed frame intervals, tick
progression, host measurements and separate logs.

The [independent reader](../../tools/admission_003/stability008/read_campaign.py)
binds the result to the delivered package and an external expected workload
contract. It checks the full exact-gas/bulk/inertia/pour/ballistic settings and
the unchanged owner Water geometry. Measured frame intervals must cover the
requested period; a partial observation cannot become a PASS. Expected native
and runner failures qualify diagnostic handling only. The benchmark campaign
retains its failure flag and nonzero exit code.

| Workload class | Available fixtures |
| --- | --- |
| Static presentation controls | Empty, settled and catalogue |
| Representative gameplay and interactions | Smaller Water and mixed Sand/Water, mechanical, editing, camera and save/reopen |
| Large-world stress | Original Water, Sand/Water, ocean and botanical workloads |
| Capacity and diagnostic boundaries | Exact C1024 Water control; explicit runner-failure sentinel followed by fresh Empty |

Rendering FPS, native ticks/s and shader startup remain separate measurements.
The owner's approximately 12.44 native ticks/s in the exceptional Water fixture
is not an admission blocker by itself. Hosted software rendering establishes
functional and delivery evidence, not TITAN RTX performance.

## Cumulative source preservation

The selected foundation is `fbe7076f729cc8ab3582ae4a2c520adc106e2c36`. Its native
and Godot production files exactly match the physically evaluated
`311da0ce40a1f18a0913cead9e554f1f259e0502`. Its native/GDExtension input tree is
identical to the genuine `7e7eb82e0294cef0bb77d38a621ee171d1de5427` producer.
The [intake](../../tools/admission_003/stability008/source-intake.json) and
[cumulative donor manifest](../../tools/admission_003/stability008/cumulative-donor-manifest.json)
record actual branch heads, trees, feature files and deliberate exclusions.

The candidate retains accepted PF Renaissance #920, the cumulative #966
foundation, native vapour scanning, bounded padded copying, constructor and
Water-owner/pause corrections, material/mechanical Workbench functionality and
optional 006A/006C/compact-cache graphics with their reference paths. The
eight-byte Cell and 32,768 rectangle limit remain unchanged. The separate 006B
priority/quiescence runtime is not silently promoted into the primary product;
its prior authenticated comparison remains recoverable.

## Delivery and admission scope

The [owner guide](../../tools/admission_003/stability008/README-OWNER.md) begins
with `000PLAY.bat`, `001CONFIGURE.bat`, `002BENCHMARK.bat` and `003VERIFY.bat`.
The package contains the selected cumulative application, authenticated native
and Rapier runtimes, retained Godot executable and Windows dependencies, complete
payload, integrity manifest and independent benchmark apparatus. Hosted
qualification must execute its freshly extracted bytes and retain all original
packaging failures; successful assembly alone does not qualify the product.

The source-matched Windows overlay and committed repository runtime publication
are separate obligations. The existing cumulative delivery, selection,
application qualification and publication tools remain the route to a reliable
fresh clone. Do not relabel a retained binary as a new build or replace the
original publication guards with a metadata-only assertion.

The [benchmark qualification history](../../tools/admission_003/stability008/BENCHMARK-QUALIFICATION.md)
records actual extracted-package execution, retained failed attempts and the
qualified successor when available. Its [machine-readable history](../../tools/admission_003/stability008/delivery-history.json)
keeps failed and completed populations separate. The [independent Windows review](../../tools/admission_003/stability008/independent-windows51ba-review.json)
retains the intermediate source-specific result without converting its two
ordinary-fixture failures into a complete pass. The later
[qualified Windows review](../../tools/admission_003/stability008/independent-windows5418-review.json)
checks the successful 5418 portable and its actual source, controls, fixture
completion, preserved failures and immutable inputs. Final publication receipts and
the live [Draft PR #974](https://github.com/techrote/cybersand/pull/974) record
subsequent gate outcomes without changing the application after qualification.

The runtime delivery adapter invokes the unchanged original fresh-build,
selected-runtime and committed-checkout workflows. Its selected-only publisher
requires the original seven application gates, exact artifact custody, the
unchanged material compatibility guard, a single authorized repository push
target and an atomic assigned-branch lease. It stages only the original eight
runtime/provenance paths and uploads the actual LFS objects. No main update,
Ready transition, physical acceptance or merge is implied.

The [post-merge Claude handoff](../../tools/admission_003/stability008/POST-MERGE-CLAUDE-HANDOFF.md)
binds the reproducible native evidence and separates deferred measurement work
from correctness and delivery obligations. The final handoff records actual
portable qualification, remaining substantive or delivery blockers, required
qualification and owner acceptance separately.
Deferred tuning of exact gas topology, repeated derived index work, worker
scaling, bulk transport and presentation/native concurrency does not become a
new admission requirement without a demonstrated correctness or usability issue.
