---
title: CI execution watchdogs and advisory performance
status: Current
document-kind: runbook
scope: Independent scheduling estimates, Godot and native watchdogs, hosted safety boundaries, retained failures and comparable performance history
canonical-for: [ci-execution-watchdogs, advisory-performance-history, ci-scheduling]
last-reviewed: 2026-12-14
related-documents: [github-development-and-release.md, profiling-observability-and-performance.md, testing-validation-and-replay.md, ../audits/2026-10-31-execution-watchdog-modernization.md, ../audits/2026-11-03-linux-display-mesa-utils-removal.md]
---

# CI execution watchdogs and advisory performance

## Owner policy and acceptance boundary

The 2026-10-31 owner decision replaces historical short execution deadlines with
generous watchdogs. A slowdown is an observation to investigate. Assertions,
crashes, invalid simulation, incorrect rendering, unjoined processes and missing
source-bound evidence remain failures. Cold startup time, warmed gameplay
latency, simulation throughput, render submission and physical display cadence
are separate measurements. Larger watchdogs do not qualify poor gameplay feel.

The committed [policy JSON](../../godot/tests/support/ci_execution_policy.json)
is consumed by [GDScript](../../godot/tests/support/ci_execution_policy.gd),
[Python](../../tools/ci/execution_policy.py), native shell wrappers and PLAY
readers. The policy identity records its bytes, schema and effective scale.
`CYBERSAND_CI_WATCHDOG_SCALE` may enlarge local allowances; invalid, nonfinite,
boolean or shrinking values fail. Hosted workflows explicitly select scale 1,
and planners reject configurations above the supported hosted job limit.

| Workload | Initial hard watchdog | Interpretation |
|---|---:|---|
| Cold Main acknowledgement | 600 seconds | Maximum setup allowance, not a target |
| Ordinary or rendered case | 1,200 seconds | Complex fixtures receive the larger allowance below |
| Godot import | 1,200 seconds | Separate preflight on each isolated shard |
| Operation, independent readback, graceful teardown | 300 seconds | Shared operation clock includes dependent provenance reads |
| Complex fixture | 3,600 seconds | Inner fixture can report its own failure before its parent expires |
| Complex fixture process | 3,940 seconds | Fixture plus 300-second unwind, 30-second capture and 10-second forced cleanup |
| Native compile or substantial native command | 3,600 seconds | Command-specific aggregate arithmetic may extend this |
| Dependency preparation | 1,200 seconds | Separate from scientific sampling windows |
| Expensive hosted job starting point | 180 minutes | Derived parents extend when the complete child inventory requires it |

Fixed tick counts, sample windows, input pulses, sanitizer environments, solver
parameters, fixture geometry and adverse-control delays are scientific or
protocol inputs. They do not become watchdogs merely because they contain a
number. In particular, BUSY001's held native phase controls retain their original
protocol bounds and the scene smoke check retains its 180-frame count.

## Scheduling estimates and hosted safety boundaries

[The Godot planner](../../tools/ci/godot_job_plan.py) discovers every current
fixture and derives a deterministic complete matrix from expected execution
cost. The 2026-11-01 scheduling change separates that estimate from each case's
unchanged generous watchdog and from the six-hour hosted-job safety boundary.
The previous sum-of-watchdogs partition multiplied short hosted jobs; its
historical arithmetic remains in the 2026-10-31 audit.

**Current:** every admitted case retains its full process allowance, 300 seconds
for independent readback and 240 seconds for sequential diagnostics/cleanup.
The shared `godot_process_cleanup_seconds()` includes up to three legacy
snapshots, capture-owner retirement and engine-tree retirement. Import retains
its own full allowance. Three metadata operations, 70 minutes for setup/artifact
steps and 10 minutes of headroom remain reserved. A shard admits its next case
only when that case's full allowance fits the remaining execution boundary.
Unstarted cases are explicitly incomplete and fail coverage; an underestimate
never shortens a running case's watchdog or silently counts missing work.

The 2026-12-02 accepted-main intake at `7b991938a2b6` contains 565 Linux and 533
applicable Windows cases in 36 and 34 shards. These are a dated observation,
not hard-coded coverage totals; machine discovery remains authoritative as the
game expands. The earlier [scheduling qualification](../audits/2026-11-01-ci-scheduling-qualification.md)
records estimator inputs, selected counts, original results and limitations.
The [hosted job limit](https://docs.github.com/en/actions/reference/limits) remains
six hours; an individual case that cannot fit or an oversized matrix is rejected.

The 24-shard observation was not a safety limit. The source-derived matrix may
grow to the hosted 256-job matrix limit. The admitted #976 foundation has 2,103
Linux and 2,067 applicable Windows cases, originally planned in 132 and 130
shards with a 16-case capacity. The Draft/HOLD
[CI infrastructure increment](ci-performance-infrastructure-001/README.md)
raised capacity to 32 while preserving every original execution contract and
reserving capacity around the longest indivisible fixtures. Its plan then
used 67 Linux and 66 Windows shards. These counts are source-derived observations,
not hard-coded qualification totals or measured campaign speedups. The two
canonical matrices retain their already-authorized limit of 20 concurrent jobs
per platform. A failed execution plan must leave both required coverage
aggregates failed with an explicit missing-plan diagnostic; it cannot become a
successful skipped gate.

### Overlapping cases, warm caches and cheap reruns — 24 December 2026

**Current:** `main` run 51418312341 took 61 minutes and 1,001 runner minutes. A 32-case cap
made 141 jobs wait for 40 shared runners, each four-core runner ran one case at a time,
hosted Windows compiled the same shaders again for nearly every graphical case, and
every shard waited for a pinned library to be rebuilt.

- **Shards.** [`godot_case_seconds.json`](../../tools/ci/godot_case_seconds.json) holds measured
  seconds, evidence size and busy cores per case. The planner prefers one wave of jobs: 17
  Linux and 22 Windows, the workflow's `max-parallel`. It keeps a shard's expected evidence
  below 750 MiB, because the unchanged artifact transport refuses more than 1 GiB.
- **Overlap.** Headless single-process cases share up to three cores. Graphical, linked and
  listed `alone` cases run alone. Overlap never decides a failure: such a case runs again
  alone, that run is its result, and the job summary names it. Add it to `alone` by
  refreshing the estimates.
- **Split cases.** `SPLIT_CASES` deals the independent items of a long fixture to several
  cases by position (`godot/tests/support/case_part.gd`), so a new item always runs once.
  The coast voyage runs as three overlapping legs; `full-coast-voyage.yml` keeps the
  uninterrupted voyage on every push to `main`, where nobody waits for it.
- **Caches.** SCons reuses `godot-cpp` objects only for identical source, headers and command;
  the CyberSand extension is always compiled fresh. Each shard keeps the shaders it compiled.
  Godot reuses one only for its exact source, options and driver.
- **Reruns.** *Re-run failed jobs* repeats only what did not pass.
  [`godot_shard_resume.py`](../../tools/ci/godot_shard_resume.py) reuses a case only from the same
  run, source, runtime and assignment, and keeps the original receipt beside it. Both coverage
  readers check every reused row against that receipt. *Re-run all jobs* repeats everything.
- **Failures** are annotated as soon as they are decided and listed in the job summary.
- **Desktop.** Hosted Windows cases share one desktop, so the runner returns the mouse
  pointer to its starting position after each case that runs alone.
- **Documentation.** The material catalogue tests run in two jobs through
  [`run_unittests_parallel.py`](../../tools/ci/run_unittests_parallel.py), which fails unless every
  assigned test ran exactly once.

Refresh the estimates from the unopened shard artifact zips of a complete passing run:

```sh
python3 tools/ci/refresh_godot_case_seconds.py --root <run-zips>
```

### Complete tested-source ancestry and bounded recovery

The Draft/HOLD infrastructure increment checks out the exact tested SHA with
`fetch-depth: 2147483647` and `fetch-tags: false`. The pinned checkout action
selects the tested commit; Git's infinite-depth request retains its full parent
graph without fetching unrelated branch/tag histories. The independent
[`verify_checkout_history.py`](../../tools/ci/verify_checkout_history.py) reader
rejects shallow/incomplete graphs, a different tested SHA, grafts and replacement
refs. The canonical runners execute it inside their existing shared metadata
budget. Original material compatibility ancestry and historical-blob checks
still run. A PR API head is not interchangeable with its tested merge checkout.

The [recovery guide](ci-performance-infrastructure-001/regression-planning.md)
identifies the exact original populations needing attention. A witnessed checkout
failure before any case starts can justify a bounded producer renewal. Failed
case, runtime or provenance checks remain investigation blockers. This planner
is advisory: authenticated custody and the original full platform reducers
remain required, and previous failed executions retain their original status.

### Bounded complete-history job pagination — 14 December 2026

[`godot_attempt_custody.inventory`](../../tools/ci/godot_attempt_custody.py)
reads the run's complete job history with `filter=all`, using 30 jobs per API
page after repeated 100-job requests returned HTTP 502. Artifact inventory keeps
its existing 100-row pages. Both inventories retain the original fewer-than-3,000
row bound, exact final total and unique-ID checks. Every page and transient
retry shares the same HTTP client's absolute deadline; no collection allowance
or original execution watchdog restarts.

Smaller pages change acquisition only. Queued/unassigned same-attempt records
are not silently discarded as aliases: multiple records for one required job
in the same attempt remain an ambiguous custody refusal. A failed newer
execution cannot be replaced by an older success. Source/run/attempt clocks,
complete source-derived shard coverage, immutable artifact identity and all
platform qualification predicates remain required. The
[dated recovery record](ci-performance-infrastructure-001/regression-planning.md#complete-history-job-pagination-correction--14-december-2026)
separates successful API collection from final admission.

### Exact runtime acquisition in large campaigns

Required Godot shard and Art-smoke consumers use
[the direct artifact reader](../../tools/ci/download_godot_custody.py) with the
successful prerequisite's immutable artifact ID, upload SHA-256, actual
producer attempt and checkout source. The reader authenticates the current run,
artifact name, provider digest and byte count before bounded atomic extraction.
The Draft/HOLD infrastructure increment overlaps up to four independent artifact
transfers under the same absolute collection deadline. It retains deterministic
receipts and publishes the whole extraction set only after every member passes;
a failed member discards the unpublished set. Singleton runtime and plan reads
remain serial. The library's serial mode is retained for matched comparison.
It keeps the API head distinct from a tested PR merge checkout. A retained
successful producer may belong to an earlier attempt of the same run; its source,
name and digest must still match. Original native and Rapier installation guards
then verify the extracted source and payload. Missing or inconsistent identity
does not trigger a name-based fallback or a different producer selection.

This extends the existing aggregate reader to the four direct runtime consumer
steps. In source9 run48005118943, Windows shard41's pinned download action saw
only the first100 of111 artifacts and rejected native artifact16142304258,
which remained present on page2. The original failed shard and rejected Windows
aggregate remain failures. Synthetic controls cover that pagination boundary,
retained attempts, changed run/source/digest, corrupt ZIPs and atomic refusal;
actual resulting-source shard execution and aggregate qualification remain
required. All original case populations and watchdogs are unchanged.

**2026-11-25 Ready qualification repair (candidate, hosted validation pending):**
the official Godot 4.7 Linux release asset is used for the GDExtension and
Palette acquisition routes after the download redirector returned HTTP 403.
GitHub release asset 451175419 declares 75,664,355 bytes and SHA-256
`0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c`,
matching the existing editor lock. The engine version, digest, ZIP verification,
runtime custody and historical lock are unchanged. This is an acquisition
route correction, not a new engine or permission to omit any case. Original
failed campaigns remain failed; actual resulting-source runs are required.

The original Native families retain the same 20 command obligations and scientific
inputs. **Current (24 December 2026):** the sanitized world-generation command runs in
its own `worldgen-sanitize` job, the three registry binaries compile one object per source
with four jobs, and [`run_native_cases.py`](../../tools/ci/run_native_cases.py) runs their 215
registered cases side by side. It reports them in source order with a serial run's totals, so
the independent reader is unchanged. A control removes only this scheduling and requires the
original command and budget fingerprint. The paragraphs below describe the joined family.
[Their planner](../../tools/ci/native_execution_policy.py) derives
180/350/180/333/284/223-minute parents for TSan, normal, ASan, worldgen,
soliding-normal and soliding-ASan respectively. The physics CLI inventory still
contains all 154 original invocations, each with a 300-second operation budget;
a bounded eight-process dispatch preserves arguments and output identity while
all assertions run in their original order on the main test thread. The source
inventory and family receipts remain required by the stable `native` gate.

All independent matrices use `fail-fast: false`. New PR commits cancel superseded
automatic checks for that PR; manual qualification and main push runs have unique
run groups and retain their original attempts. Required aggregate jobs run after an admitted matrix or scope
classifier failure. A skipped job is not accepted as a successful behavioral gate.
The retired optional four-shard serial-migration job is replaced by mandatory
[Linux coverage verification](../../tools/ci/verify_linux_godot_shards.py) on every
admitted run. It checks the complete original inventory, source/tree, runtime,
policy, run/attempt, real rendered commands, natural completion, unchanged raw
logs and required independent PLAY readbacks. The existing Windows coverage
reader derives its complete plan from the same source.

## Early Documentation admission

### Completion005 Windows checkout and palette evidence repair

The palette backend, Gentek2048 and desktop packet Windows jobs enable
`core.longpaths` before their first checkout. The desktop preparation explicitly
uses the existing `${{ github.workspace }}` directory, before `workspace/source`
exists. Palette checkout retains its exact LF-byte configuration. Original refs,
full history, LFS materialization, pinned actions, evidence paths, permissions,
populations and deadlines remain unchanged. The five Q Windows failures stopped
at checkout and establish no application result. The
[9 December corrective record](../audits/cumulative-foundation-definitive-admission-003/2026-12-09-completion-005-apparatus.md)
retains those failures and the independent bounded review.

The palette reader binds the actual cumulative producer source hashes: all
27 original compiler/custody assertions plus seven retained additions, exactly
one 198-slot material completion marker and the complete 198-slot image.
Missing, duplicated, stale, foreign or incomplete evidence remains rejected.
Native framebuffer byte equality and all backend populations remain separate
requirements; successful process exit or corrected evidence parsing grants no
atlas or startup pass. The committed-runtime publication gate still requires
exact final application provenance even when these apparatus changes leave the
163 native build inputs and four runtime pointers unchanged.

### Cumulative candidate checkout and scheduling repair

The 2026-12-04 cumulative admission candidate declares the previously implicit
matrix bounds without changing their populations: one job for each strict
mature-biology platform, three botanical comparison scenes, four AMD renewal
allocations and two extended forest controls. The original
[Documentation failure](https://github.com/techrote/cybersand/actions/runs/47272344481/job/144837731290)
retains all five missing-`max-parallel` violations. The scheduling checker,
independent-matrix behavior, watchdogs and scientific requirements are unchanged.

The signed-copy Windows job now configures `core.longpaths=true` and exact LF
checkout before `actions/checkout` executes, matching the cumulative application
and production-native jobs. The original
[MSVC checkout failure](https://github.com/techrote/cybersand/actions/runs/47272344499/job/144837731745)
contains sixteen filename-length failures in retained Megaflora evidence and
does not establish an MSVC semantic result. No evidence paths are removed.
Successful checkout, compilation and complete execution are separate successor
requirements. [Successor run 47303881589](https://github.com/techrote/cybersand/actions/runs/47303881589)
checked out `efc882ce1faed9b895fedb2ca80ede8d6d1f8ca3`, compiled with actual
Windows MSVC and passed all seventeen original signed-copy/C ABI cases. Its
Linux candidate ASan and UBSan jobs also passed. These results close that
checkout defect and its signed-copy execution requirement; the broader native
families and runtime builds retain their separate gates.

[Draft documentation run 47304049473](https://github.com/techrote/cybersand/actions/runs/47304049473)
passed the complete 193-workflow inventory, thirteen scheduling controls,
actionlint and documentation checks. Its later bounded-builder control exposed
a stale synthetic project: it omitted the three integrated ObjectShard
translation units, so the real build helper refused missing inputs before the
intended compiler failure and produced no compilation receipt. The corrected
fixture supplies all nineteen translation units and checks twenty ordered
compile/link records, the injected compiler diagnostic, retained old runtime
on failure, atomic successful replacement and executable output. The full
fourteen-test compiler/process suite and ten capacity controls pass locally.
The original documentation run remains failed; all stages skipped after that
failure still require a complete successor run.

The cumulative application workflow now assembles the Windows evaluator in a
fresh dependent job. It downloads the immutable artifact ID produced by this
attempt's Windows qualification job, reauthenticates the complete application
receipt, source custody, engine and both runtime manifests, and repeats every
original package/launcher check. The producer must pass its process-memory,
complete application, donor, ordinary comparison/readback, interval, cold-input
and graphical steps before packaging is admitted. Both independent Windows
consumers depend on the resulting package; no original population is removed.

Fresh default delivery and explicit committed-selection execution retain
different native identities. The default cold reader requires its native build
at the delivered source and tree. The selected route authenticates the committed
artifact IDs and digests, reacquires the original native and Rapier archives,
compares their records and libraries to the sealed evaluator, and reruns complete
original native/build and backend input custody
before launching. It records selected reuse, never fresh build qualification.
The [publication contract](../../tools/rapier_production/PUBLICATION.md) keeps
the eight-path frontier unchanged. Both routes retain all three 90-second
launcher populations and use seven isolated profile variables; those profiles
do not establish cold driver caches.

The former 90-minute Linux and 120-minute combined Windows parents were shorter
than their five explicit child wall allowances alone (60 + 30 + 40 + 60 + 20 =
210 minutes). The corrected application parents allow 300 minutes: 210 for
those unchanged campaigns, 30 for the two catalogues/eight original cold-input
processes and retirement, 45 for acquisition/readback/artifacts, and 15 headroom.
The separate 300-minute package parent allows 220 for the seventeen ten-minute
smokes and five ten-minute launchers, 20 for import/retained archive controls,
45 for acquisition/dependencies/assembly/artifacts, and 15 headroom. The
independent graphical review allows 150 minutes for its retained 110-minute
process/consumer population plus 30 acquisition/artifact minutes and 10
headroom. The independent registry retains its existing 100-minute parent and
70-minute internal wall allowance. Every job remains within the six-hour hosted
limit. These are containment budgets, not measured startup or performance
acceptance. All child watchdogs, the cumulative witness's 60-second startup
predicate and scientific limits remain unchanged.

CI-OPT-002 moves the existing documentation and published-runtime identity checks
ahead of native-compiling LCB and material-catalogue checks in the
[Documentation workflow](../../.github/workflows/documentation.yml). Cheap
provider, syntax and scheduling-policy checks still run first. Every original
step, command, timeout, artifact rule and required `consistency` context remains.
The full `check_repository.py --require-materialized` gate keeps its existing
non-Draft condition; Drafts continue to run their ordinary documentation checks.
Invalid documentation or stale runtime inputs fail sooner, while a successful
candidate still executes the complete original inventory. This ordering change
targets time to actionable failure, not a claimed reduction in successful-run
wall time. It changes neither publication ownership nor runtime provenance.

## Parallel worldgen showcase execution

The normal and ASan/UBSan worldgen targets each require 32 compiler/link
commands, 14 objects, 18 executables and 18 test executions. GEN Places
adds one object to each of the ordinary and threaded object sets. The
non-threaded Places suite runs after the planes suite. The STRATA
district plan is an independent prerequisite of the ordered main recipes.
Its executable must be linked and run exactly once in each graph. The clean
target removes both district binaries.

On 2026-12-14 the creative integration at 6b2baecedc failed Native run
49364829905 because the previous inventory rejected the district binary.
With the inventory and clean rules updated locally, all 24 tests passed under
Ubuntu 24.04 WSL using `python3 tools/ci/test_worldgen_build_inventory.py` in
an isolated fixture copy. These tests cover scheduling and command identity.
Hosted Native execution establishes the scientific results separately.

Seven
independent showcase executables are individual required Make targets. Hosted
execution uses the existing two-job Make limit for both compilation and tests;
it adds no worker pool or extra family. Each ordinary showcase invocation uses
its original deterministic fixtures and no shared output files. Optional export
and benchmark modes remain outside these invocations.

All seven showcases must succeed before the ten principal test recipes run in
their original order. The showcase completion order is intentionally independent.
`--output-sync=target` keeps each target's diagnostic output together. Before
replaying output to Make, each showcase writes its combined raw stdout/stderr to
`build/worldgen-showcase-logs/<binary>.log`. This preserves flushed diagnostics
when a watchdog or cancellation terminates Make before its grouped buffer is
printed. Native artifacts retain these files on success and failure. Each file
has a source/run/attempt/binary header; the reducer requires all fourteen normal
and sanitized logs with the current context and original hashes. Missing, stale,
unexpected or header-only logs cannot qualify. Local executions without GitHub
identity are explicitly marked unqualified.

A failed prerequisite prevents successful aggregate completion; an already-running
peer may finish while Make unwinds. The original outer watchdog and descendant
cleanup remain responsible for a hung or cancelled peer. The original test exit
takes precedence over an output replay failure, and incomplete work cannot pass
the Native evidence reducer.

The [worldgen build inventory](../../tools/ci/check_worldgen_build_inventory.py)
records the seven mandatory showcase executions and ten ordered principal
executions separately. [Actual Make regressions](../../tools/ci/test_worldgen_build_inventory.py)
check coverage, the two-job limit and failure behavior. The two worldgen outer
commands gain only the output-grouping option; compiler flags, sanitizer
environments, assertions, inputs and command watchdogs remain unchanged.
Exact-source hosted comparisons and final required checks determine admission;
the source-level concurrency change alone is not a measured CI speedup.

## Soliding compilation reuse

The six core-linked soliding test executables use one local object set per
compiler configuration. Normal and ASan/UBSan objects have separate directories;
the original flags, source order at link time, eight executables and eight test
invocations remain unchanged. A cold complete target compiles 14 translation
units instead of 44. The lifecycle and settled-region standalone compilations
remain separate, and the memory-intensive sanitizer build remains serial.

[`native_build_configuration.py`](../../tools/ci/native_build_configuration.py)
binds reuse to compiler and compiler-component bytes, compiler identity, flags,
relevant environment, core source/header contents and the Makefile. A changed
identity invalidates the local objects; an unavailable identity fails the build.
Objects are published by atomic replacement only after successful compilation.
The helper executes in a Make recipe, so inventory dry-runs execute no compiler.
No CI job restores compiled objects or previous test outcomes from an artifact
or shared cache.

The [expanded build inventory](../../tools/ci/check_soliding_build_inventory.py)
checks the original per-executable source/flag contract and ordered tests.
[Actual Make/compiler regressions](../../tools/ci/test_soliding_build_reuse.py)
exercise invalidation, profile isolation and interrupted builds. Documentation
runs these after its original early documentation/provenance admission. The six
Native families, their 20 outer commands and final source/run/attempt reducer
remain the behavioral acceptance route. The CI-OPT-003 PR evidence records exact
hosted source identities and measured costs; eliminated compilations alone do
not establish an end-to-end turnaround percentage.

## Shared capacity and concurrency

The GDExtension Linux and Windows regression matrices use `max-parallel` 17
and 22, divided by measured work and following the owner's admission-013 instruction to prioritize
elapsed completion of the complete population with 40 standard hosted slots.
These two matrices can request 40 slots; Native's six families and auxiliary
jobs compete for the same account capacity. Matrix limits do not create an
account-wide reservation: multiple PRs and other repositories add demand.
The scheduling policy permits this larger literal bound only for these two
named matrices. Every other matrix retains its existing 1..8 policy limit.
Physical stress has its own smaller matrix budgets. Launch exceptional campaigns
deliberately and use the [workflow audit](../audits/2026-11-01-ci-workflow-audit.md)
and machine inventory when changing independent fan-out.

Automatic GDExtension, Native and Documentation PR runs group by PR identity and
cancel superseded checks. Main pushes and manual qualification use run identity,
so a same-ref experiment cannot block or cancel a newer explicit qualification.
No broad repository lock is introduced. Cancelled checks are not successful
qualification, and original completed or failed artifacts retain their status.
GitHub's default concurrency queue replaces an older pending member even when
`cancel-in-progress` is false; run-unique manual groups avoid that hidden loss.
See [GitHub concurrency semantics](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency).

## Original failures and process ownership

[The native command owner](../../tools/ci/run_timed_command.py) writes an initial
incomplete receipt before launch, retains file-backed output and records the
original final exit. Linux child-subreaper ownership and process creation
identities include rapidly detached descendants. A zero root exit with a live
child is a teardown failure. Forced cleanup is scoped to owned identities;
namespace mismatch fails closed instead of treating unrelated host PIDs as ours.
Windows diagnostic fixtures use their separate strict Job owner.

Godot process diagnostics retain partial logs, actual exit codes, the last real
application/worker/physics marker, process/thread activity and available stack or
dump evidence. Early capture after prolonged inactivity is diagnostic; the
complex fixture's generous failure clock is independent. Diagnostic failure or a
process exiting during capture cannot convert an expired case into a pass.
Original failed artifacts remain unchanged when a later corrected source runs.

### Windows timeout receipts and live-tree retirement — 14 December 2026

The #1009 candidate retains the official console wrapper, all case commands,
rendering choices, watchdogs and diagnostics. `godot_case_process.py` reuses the
existing campaign Job implementation to assign a suspended Windows process
before resume. At cleanup it retains current live-process handles, terminates
the non-breakaway Job, and waits for those handles and an empty Job within ten
seconds. This is live-tree retirement; it does not claim complete historical
custody for descendants that already exited during the case. A successful root
with live descendants remains a failed case even when forced cleanup succeeds.

`run_godot_regressions.py` writes `<case>.process.json` with the original timeout,
command, PID and process outcome before profile deletion. Profile removal is
separately bounded to ten seconds within the existing engine-cleanup reserve.
Only the generated profile beneath the resolved system temporary directory is
eligible: its original directory identity must match and redirected paths refuse.
Sharing violations and missing-child races are retried within that bound; a
remaining refusal is recorded in the case result and retains the profile.
It cannot mask a timeout or change it into success. If process retirement is
unproven, the recorded case remains failed and both canonical runners stop
before admitting another case. After proven retirement, a failed case still
follows the caller's existing keep-going policy and coverage remains strict.

### Liquid comparison refusal publication — 14 December 2026

At source `1406bedb5e8c76bf7046d43fdb878d9b6f6df92c`, the retained Windows
shard-40 log `Consolidation-001/1009-r9fresh40.log` records the original UI
refusal assertion, followed by missing `kind` access at fixture line 124 and
the 3940-second process watchdog. The script abort prevented its normal failed
terminal receipt; that timeout is not evidence of a native constructor hang.

Main can read the worker's completed refusal outcome and retire its pending
request before consuming the later immutable snapshot containing the native
construction-attempt readback. `test_liquid_comparison_ui.gd` now captures that
request's serial and uses its one existing operation wait for both the closed
pending request and matching published refusal/attempt fields. The original
policy hash, generation, empty applied-constructor receipt, normalization refusal
and exact `construction_attempt` checks remain. Missing readback produces a
diagnostic and natural failed terminal receipt instead of invalid dictionary
access. No extra wait, timeout, native construction rule, UI or success predicate
is introduced. The [MicroScenarios capture and limits](microscenarios.md#capture-provenance-and-limits)
remain separate from this fixture synchronization.

An isolated Windows source stage at `1406bedb5` was imported with official
Godot 4.7, then executed using `--headless --path <stage>/godot --script
res://tests/test_liquid_comparison_ui.gd`. The original fixture passes all 146
assertions in three local processes; its non-reproduction does not replace the
hosted failure. The same stage with only the corrected fixture also passes all
146 assertions in three independent processes. Native DLL SHA-256 remains
`d05d5a0793cfa1d44f8ceca34830d2792e9fdcfcf599193a135bee481a0822a1` and
Rapier remains `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
Corrected fixture SHA-256:
`637f5edab17efbc835b54323115307cfa4a83f23ba6ad46f6d37db7d46e50f68`.
Retained local logs are `Consolidation-001/liquid-check/before-{1,2,3}.log` and
`after-{1,2,3}.log`. Import used `--headless --editor --quit`. These are scoped
headless caller results, not rendered UI, source-matched platform aggregate or
owner acceptance. The bounded infrastructure request advances to revision 10;
its full-regression flag remains false, and no campaign was dispatched here.

The [dated infrastructure record](ci-performance-infrastructure-001/regression-planning.md#windows-timeout-retirement-correction--14-december-2026)
retains both original shard48 failures and the scoped local controls. These
controls do not resolve Megaflora's original 1,200-second application timeout.

The adverse controls include correct fast execution, actual 16-second success
beyond the former operation limit, an actual assertion after 16 seconds, nonzero
subprocess exits, no-progress hangs, successful parent exit with surviving
children, rapid detached children and preservation of the first attempt.
Dedicated Windows controls separately exercise actual 20-second success and a
20-second delayed exit 19. These are harness controls, not game qualification.

## Hosted Linux display setup

GDExtension Linux shards run [`prepare_linux_display.sh`](../../tools/ci/prepare_linux_display.sh)
before rendered regressions. It requires only `xvfb`, `xauth` and `libgl1-mesa-dri`,
all preinstalled on the hosted `ubuntu-24.04` image, so routine shards make no
package-mirror request. Missing packages use bounded retries, 30-second HTTP/HTTPS
timeouts and fail on any index error instead of continuing with stale indexes.
The unused `mesa-utils` diagnostics were removed on 2026-11-03 after an exact-head
run showed unchanged `opengl3`/llvmpipe identity and byte-identical deterministic
pixels; see the [qualification record](../audits/2026-11-03-linux-display-mesa-utils-removal.md).

## Timing records and comparable history

[Execution telemetry](../../tools/ci/execution_telemetry.py) writes
`execution-performance-v1` JSONL alongside original evidence. Records identify
commit/tree, tracked delta, fixture and source definition, policy, runner and
CPU characteristics, OS, material inventory, solver/world definition and result.
Existing structured Godot/native markers retain construction, stepping, worker,
Rapier, input, snapshot, pause/reset/recovery and shutdown metrics where those
fixtures expose them. Whole-process elapsed time is distinct from nested phase
fields. Completed hosted-job wall times come from GitHub job timestamps and are
bound to original observations by a hashed runner identity. Queue delay is
excluded; unfinished collector jobs have no invented final duration. CPU seconds and peak RSS are explicitly direct-process observations;
unavailable process counters remain unavailable. No direct GPU or physical
presentation timing is inferred from elapsed time.

Renderer, driver, selected shader and cache state are retained when actually
reported. Missing compiler/cache details remain `unknown`; headless/native work
uses explicit `not-applicable` renderer fields. Shader-specific cold/warm runs
must supply their actual provenance before any comparable shader baseline exists.
Raw logs remain the complete record, including information a compact reduction
does not expose.

[The history collector](../../tools/ci/performance_history.py) reads current
JSONL and up to ten eligible completed default-branch artifact bundles. Each
workflow publishes one consolidated `execution-performance-*` artifact for
90 days and a compact Actions summary. Authenticated run/source/attempt custody,
bounded archive reads and safe signed redirects protect history attribution.
Unavailable or expired history is recorded, not replaced with invented values.

A baseline requires at least three distinct comparable successful runs. Failed,
watchdog and incomplete rows remain in the retained current dataset but are not
successful baseline samples. Like-for-like cohorts include platform, hosted
runner/CPU, fixture/configuration, renderer/compiler and cache state. Historical
Avrea measurements remain a separate hardware cohort. Missing required identity
makes a row incomparable.

The rolling median produces advisory warnings at 1.5 times baseline, prominent
warnings at 2 times, and cumulative-drift advice after five successive increases
reaching 1.2 times the starting value. These ratios never fail correctness.
Source, fixture and shader changes are reported separately; a possible introducing
commit is named only when direct-parent evidence supports that inference. A
small artifact window may contain fewer than three distinct runs, so the first
qualified runs intentionally report insufficient history.

## Reproducing the apparatus checks

### Workbench restoration and retirement observations — 14 December 2026

At f889dd5fb6a161ad6bca904b5a8e0a4614ffda9a, Windows
[shard 10](https://github.com/techrote/cybersand/actions/runs/49274686482/job/151604211305)
missed the running actor rollback. The observer later recorded a different,
paused refusal. Main can reconcile a refusal outside snapshot consumption.
The fixture now captures the live state immediately after the synchronous
restoration returns. Its original settlement wait also requires a copied
refusal for the same serial. Pose, momentum, energy, session, body IDs,
running state and renewed producer authority remain required.

[Shard 3](https://github.com/techrote/cybersand/actions/runs/49274686482/job/151604211285)
failed the single nonblocking retirement read. The old result omitted the
returned status, so lock contention is a hypothesis. The worker can return
a contention marker without reading authority. The fixture records up to
four observations separated by at most three process frames. Only an empty
contention response permits another probe. The first observation of authority
must be exactly retired without a snapshot. Active, transitional, malformed,
payload-bearing and exhausted probes fail. Six fixture controls exercise
those distinctions. The immediate blocking null checks remain in force.

Local diagnostic runs use the same isolated Windows Godot 4.7 and runtime
pair as the liquid comparison above. Run each script with
`--headless --path <stage>/godot --script res://tests/test_workbench_<name>.gd`
for `actor_composition` and `native_rendezvous_integration`. Retain
`Consolidation-001/liquid-check/{before,after}-<name>-{1,2,3}.log`.
All three runs per version passed. Actor composition recorded 199 checks
per run. Rendezvous recorded 143 before and 149 after, with immediate
retirement on all three revised live reads. The local runtime delta from f889dd5fb is confined to those two fixtures. Hosted
case deadlines remain 3940 and 1200 seconds respectively. No runtime or
physical acceptance follows from these local controls.

### Gallery settlement across a long frame — 14 December 2026

At a6dd8c577c894351c886701296921792c0bfdb79,
[Windows shard 56](https://github.com/techrote/cybersand/actions/runs/49283872534/job/151636376286)
failed the internal 60-second wait at Gradient terraces, despite a message
reporting 1,912 cells recorded. This message alone cannot qualify the edit.
The old observer only checked on process frames. The fixture now records
the monotonic time of settlement before drawing if the same native receipt
is complete with the exact cells and both editor and worker are idle.
A later frame may report that earlier observation only if still settled,
with a healthy worker. Without timely proof, a late result fails. The
original receipt, independent material readback, uploaded generation,
framebuffer, history, save and fresh reopen checks remain required.
The Windows author and reopen deadlines remain 600 seconds each.

Local diagnostics used the preceding Windows runtime pair with Godot 4.7
Compatibility, ANGLE D3D11 and TITAN RTX. Run the Gallery author script
with the ordinary graphical command and isolated profiles. In separate
instrumented copies, record release-to-settlement wall time, certificate
state and paint phase timings with CYBERSAND_PAINT_PHASE_PROFILE=1.
Retained logs in Consolidation-001/liquid-check in observation order:

| Log | Selection | Gradient terraces | Active program mask |
|---|---|---:|---|
| measured1.log | default | 33.420 s | 31 to literal |
| conservative1.log | baseline010-conservative | 0.138 s | 30 to 30 |
| conservative3.log | baseline010-conservative | 0.102 s | 30 to 30 |
| measured3.log | default | 34.736 s | 31 to literal |

Exclude the second pair with a changed observer. The first slow sample
spent 6.103 ms inside native edit steps. The shader transition coincides
with a long frame. No compiler stack or general speedup is established.
The changed fixture on default settings passed 238 author and 46 reopen
checks (settlement0.log and settlement1.log), with timely settlement at
105 ms for this specimen and a 137 ms return. This fast sample does not
qualify a late presentation or fix the visible stall. No application,
shader selection, runtime or renderer default changed.

### Gallery observer correction and compiler exit evidence — 14 December 2026

**Correction to the preceding record.** The first observer at dd1026c52
connected a foreign pre-draw callback. Main checks all such connections
before authorizing a specialized palette. This revoked the certificate,
even though the environment setting was unchanged. The fast measurement
above does not represent the original shader path.
[Windows shard 56](https://github.com/techrote/cybersand/actions/runs/49295400965/job/151678095361)
refused specimen 0 after 62,335 ms, still planning with no early receipt.

The corrected observer uses a one-shot idle timer after node processing.
It neither connects to RenderingServer nor changes the shader selection.
The identical graphical commands on the same isolated Windows setup with
this script delta passed 238 author checks and 46 fresh reopen checks.
In Consolidation-001/liquid-check/idle10.log, Gradient terraces starts at
mask 31, falls back to the literal shader with material_domain_policy_refused,
records exact settlement at 72 ms and returns on the next process frame
at 32,051 ms. See idle11.log for fresh reopen. The visible delay remains.

In [Docs attempt 1](https://github.com/techrote/cybersand/actions/runs/49295400843/job/151673327593)
both compiler drivers logged exit 19 but the wrapper returned 1. A driver
can exit between the initial poll and detection of an adopted descendant.
This interleaving is consistent with the log. The proposed pre-cleanup
poll correction changes a native build input and requires its own runtime
publication. It is excluded from this revision. Either exit fails the
build. The original exact-code regression and all cleanup controls remain
mandatory.

### Complete attempt-history cost accounting

The accounting readers capture each bounded input once, then parse and hash
those same bytes. Duplicate JSON keys, nonfinite numeric values and inputs above
32 MiB are refused. This includes API snapshots, source plans, consolidated
telemetry and original coverage receipts; changing a file during reduction
cannot attach replacement bytes to previously parsed evidence.

Job execution cost and step timing have separate completeness fields. Step
timestamps outside their enclosing job, missing clocks or reversed clocks make
the affected step metrics unavailable with explicit limitations. They do not
erase a valid job duration. A skipped job containing an executed step is a
contradictory inventory and is refused. If any original failed step has an
invalid clock envelope, the first-failure interval is unavailable; a later valid
failure is not silently substituted for the unknown first one.

[`ci_run_metrics.py`](../../tools/ci/ci_run_metrics.py) binds both run metadata and
complete paginated job inventories to the selected attempt. It recognizes the
current and historical Windows shard names and leaves total cost unknown when
execution clocks are missing. Its result describes an API representation, not
necessarily work newly executed in that attempt. GitHub may assign new job IDs,
creation clocks and attempt numbers to retained jobs whose execution clocks,
runner and steps are unchanged.

Use [`ci_retry_metrics.py`](../../tools/ci/ci_retry_metrics.py) for retry costs.
Supply consecutive complete attempt records starting with attempt 1, explicit
attempt-endpoint metadata, every original job page and the exact required job
names to observe. The input schema is `github-actions-attempt-history-v1`, with
`repository`, `required_jobs` and `attempts`; each attempt has `run` and
`job_pages`. The tool hashes the input bytes, applies the accepted rerun execution
identity, counts actual executions once and retains every original non-success.
Contradictory retained metadata, incomplete pagination, unresolved old execution
clocks and changing source identity are rejected.

```sh
python3 tools/ci/test_ci_run_metrics.py
python3 tools/ci/test_ci_retry_metrics.py
python3 tools/ci/ci_retry_metrics.py \
  --history build/complete-attempt-history.json \
  --output build/retry-cost.json
```

The report separates new and retained runner time, workflow-only peak occupancy,
first observed failed step and time to explicitly registered required metadata.
Runner-seconds are unweighted API-clock observations, not billing charges. Queue
timestamps cannot distinguish matrix admission, dispatch, provisioning and shared
account contention. A successful metadata report never establishes runtime,
source-tree, case, package or physical-owner qualification; original independent
reducers remain authoritative. Missing requirements or an unsuccessful final
workflow cannot produce a reported-success requirements observation.

### Execution and evidence controls

```sh
python3 tools/ci/test_execution_policy.py
python3 tools/ci/test_execution_telemetry.py
python3 tools/ci/test_godot_job_plan.py
python3 tools/ci/test_refresh_godot_case_seconds.py
python3 tools/ci/test_godot_shard_execution.py
python3 tools/ci/test_run_unittests_parallel.py
python3 tools/ci/test_verify_linux_godot_shards.py
python3 tools/ci/test_performance_history.py
python3 tools/ci/test_native_watchdogs.py
python3 tools/ci/test_native_shards.py
python3 tools/ci/godot_job_plan.py --output build/execution-plan.json
python3 tools/ci/performance_history.py --current build --output build/performance-summary --no-history
```

Process-ownership controls require a consistent Linux PID namespace. The shared
sandbox's host `/proc` may not match its visible PIDs; that environment is an
explicit unsupported ownership observation, not permission to weaken cleanup.
Full original Native and Windows/Linux Godot CI, source-matched independent
review, guarded merge and post-merge evidence remain required for acceptance.

The [2026-11-29 stock submission reader correction](../audits/2026-11-29-stock-submission-shard-reader.md)
retains full source-derived command equality for the official-engine held-limb
fixture, including its exact target-OS/shard receipt path. Original failed
aggregate evidence and the supplemental complete Windows replay remain distinct.


## CI renaissance candidate resource admission

The independent Draft/HOLD CI-QUALIFICATION-RENAISSANCE-001 candidate retains
literal Linux/Windows regression caps 8/8, Native cap 6 and `fail-fast: false`.
Its named GDExtension producers opt into two fresh extension compiler drivers;
standalone builders retain their serial default. All source/flag/link/runtime
identities and original process outcomes remain required. The Windows output
basename stays canonical inside its private atomic-publication directory.

The Linux dependency producer permits a maximum of four SCons workers only after
`tools/ci/native_build_capacity.py` authenticates clean workflow source and complete
hosted CPU, memory and inherited cgroup observations. Four usable CPUs and 4 GiB
available memory are required; unknown or constrained environments retain two.
The Windows dependency producer remains maximum two. A pre-build resource snapshot
is not a peak-memory guarantee. Native/sanitizer parallelism does not change.

The audit's [admission plan](../audits/ci-qualification-renaissance-001/admission-and-rollback.md)
records paired component benefits, measured CPU increases, provisional scheduling
estimates and unresolved whole-workflow qualification. Neither the resource
selector nor an advisory status/model report can grant behavioural success.

## Matched shader diagnostic budget

The admission-closure diagnostic retains its four original 600-second child
process ceilings and adds two independent 600-second complete-finish capture
probes, one for each sealed shader overlay. The six-child worst-case sum is
60 minutes. Its 75-minute Windows parent job reserves another 15 minutes for
checkout, download, extraction, exact custody verification, readback and artifact
upload. This parent accounting preserves every child ceiling and the original
60-second graphical application predicate. Each overlay remains explicitly
diagnostic; success does not qualify a complete source-matched application.
