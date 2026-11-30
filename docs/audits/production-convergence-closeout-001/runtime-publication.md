# Production convergence runtime custody

The production commander has reviewed the combined source qualification and
committed request sequence 2 for integration/production-convergence-closeout-001.
This arms the source-bound publisher; completion still depends on fresh builds,
target-OS execution, extracted-package qualification and the atomic publication
lease. Publication remains a Draft/HOLD delivery action and does not authorize
merging or represent physical owner acceptance.

## Established mechanism retained

The production_runtime_publication.py profile loads a private instance of the
accepted lcb001_shared_contract_runtime_publication.py custodian. The existing
programme is unchanged. The new profile registers its own branch, workflow,
request identity, evidence, case coverage and build inputs. Its native ledger
automatically includes godot/native_extension/worker_poll_wait.hpp along with
every other committed native source input.

The workflow retains pinned toolchains and Godot/Rapier dependencies, exact
source/tree/input ledgers, real execution on Linux and Windows, independently
read runtime and validation hashes, LFS pointer validation, staged changes
restricted to the two native runtime paths and two provenance manifests, and a
single-parent commit appended only while the source branch still equals the
built source. The atomic branch lease rejects concurrent source changes. No
local development DLL enters this custody chain.

Artifacts are immutable per workflow run and producer attempt. Receipts bind the
workflow run, producer attempt and artifact name before their digests are taken.
A later downstream retry may consume a retained successful producer attempt;
relabelled, foreign-run or legacy attempt-free artifact paths are rejected.
Admission depends on the adversarial publisher and evaluator guards.

The checked-in workflow has no workflow_dispatch shortcut. Changes to its
preparation run lightweight guards; absence of the request reports armed=false
and prevents builds or publication. The request path is
tools/ci/production_runtime_publish_request.json; its exact fixed fields are
declared in engine.REQUEST_VALUE, plus a positive integer request_sequence.
An altered, uncommitted, foreign-programme or otherwise nonconforming request is
rejected before any build. Request sequence 2 is committed with this record.
The branch is held at that exact source while publication is running.

## Target-OS qualification

Each exact library passes import and thirteen existing headless regressions:

- Lockstep semantics and desktop lifecycle.
- Simulation-worker interest ownership and Workbench owner deadlines.
- Physical publication, native rendezvous integration and the pacing witness.
- Failed-owner recovery and replacement.
- Wave native flow, Workbench lifecycle and spill/ballistic integration.
- Persistent-area native bridge and resident World replacement.

The profile keeps each test's registered execution watchdog. Every child gets a
new user-data directory for Windows AppData and Linux XDG paths; preferences
cannot carry across cases. The receipt records distinct directories and their
retirement. Test logs remain individually hashed. Every registered case must
appear once, in order, finish successfully without errors or skips, and emit its
complete success marker. JSON receipts independently require positive assertion
counts, no failures, and all registered Wave helper sections.

This scoped runtime gate does not replace combined differential qualification,
native sanitizers, the full application suite, graphical performance, Windows
timer/handle measurements, or physical owner evaluation. Those results retain
their separate source and run identities. The manifest describes only the
actual scope it passed.

## Windows polling evidence

The validate_worker_poll_evidence.py reader checks the bounded hosted campaign:
24 alternating five-second baseline/precise observations for 100 and 250
microsecond polling, each with idle or 1,000 microseconds of synthetic active
work, plus the independent 2,000-lifetime record. It verifies the raw
Windows CPU tick scale, reconstructed CPU/wall summaries, wakeup counts, handle
counts, actual helper completion, source blobs and executable identities. The
receipt retains every raw-log digest and OS/Python/processor/run identity.

Timer availability is probed after each measured interval, outside its timing
and handle counts. A missing or false high-resolution timer result cannot be
reported as high-resolution qualification: the receipt is explicit and the
validator returns failure. The probe does not instrument every production poll
or claim that a transient platform failure can never invoke the fallback.
Synthetic active work is not a gameplay workload. CPU percentages remain
measurements; the historical under-one-percent Windows result is not encoded as
a pass threshold.

After the poll job has produced its logs and executables, run:

~~~powershell
python tools/ci/validate_worker_poll_evidence.py --directory build/convergence --source-sha $env:GITHUB_SHA
~~~

The output is build/convergence/worker-poll-receipt.json. An optional
worker-poll-toolchain.txt compiler transcript is retained by digest when present.
Use Python 3.12, as in the established Windows application runner.

## Evaluator custody

The dedicated package helper adapts the existing desktop packager while retaining
its engine, runtime, LFS, notices and VC redistribution checks. It copies the
verified runtime provenance, complete focused receipt and every required log,
then binds the application/native source and full payload in a SHA-256 manifest.
The owner launcher opens the Shared Workbench with owner_acceptance=HOLD.
Import and play use private copies so the delivered source and payload remain
sealed. The existing frozen PUBPRES evaluator remains independent.

Windows execution first validates the exact runtime, then builds and extracts
the evaluator and executes import, Wave flow, Workbench canvas, Workbench Wave
and the delivered launcher. Package execution and retained evidence must pass
before the runtime publisher can proceed. The package remains Draft/HOLD; its
runtime must be matched to the eventual four-path publication commit before it
is presented as the owner delivery. No completed evaluator or runtime publication
is claimed by this arming record; final identities belong in the convergence
closeout after those jobs actually pass.

## Preparation evidence and environment loss

Before the local execution environment became unavailable on 2026-11-30, the
profile passed ten adversarial tests, the Windows polling reader passed five,
and the inherited publisher passed all thirty existing custody tests. The new
six-job workflow parsed, its publication dependencies were intact, CI-provider
policy passed, and the request file was absent.

The environment became unavailable before these preparation files were
committed. Their code was reconstructed from the recorded tool inputs and
uploaded as unreferenced Git blobs for principal review. The principal alone
owns the integration branch and any subsequent arming. Hosted re-execution is
required for the reconstructed preparation; local results are not represented
as a completed hosted run.

After recovery, four producer-attempt regressions and ten evaluator custody
regressions were added. The latter exercise real files and Git ledgers against
the production verifier; they do not simulate or claim Godot execution. These
additions and the revised package workflow require hosted execution before
arming. The unchanged native implementation retains its separately recorded
qualification identities.

## Qualification reviewed before arming

The production source has not changed since `06807a3a484738f612015458c3f61bd2a154814a`.
The commander reviewed the completed [full native campaign](https://github.com/techrote/cybersand/actions/runs/46527830123),
[565 Linux / 533 Windows application cases](https://github.com/techrote/cybersand/actions/runs/46521557117),
and [corrected focused/differential campaign](https://github.com/techrote/cybersand/actions/runs/46527829427).
Optimized ASan/UBSan and TSan each passed 24 cases; the independent full-law
TSan spill control passed all 47 assertions using the same executable that had
exceeded its original 600-second allowance. Both corrected eight-channel
populations passed: 111 comparisons and 37,400 tick observations, plus 30
coordinate/epoch comparisons. Separate persistent-area cases are included.

[Publisher preparation guards](https://github.com/techrote/cybersand/actions/runs/46528788955)
passed 30 inherited custodian tests, 15 profile tests and 10 evaluator tests.
The final lockstep marker was also checked against all 26 actual Windows/Linux
case logs from the source-built application campaign. The last package-helper
change corrects launcher profile reporting, restores runner globals and removes
successful temporary copies only after sealed-payload verification. Hosted
guards execute again at the arming source before any runtime is built.

The [qualified native performance record](../2026-11-30-production-convergence/native-performance-qualified.json)
retains gains, the small confirmed combustion cost, raw observation summaries,
artifact digests and memory qualifications. Graphical physical comparison,
graphical memory attribution and owner acceptance remain explicitly outstanding.
An existing Art workflow timeout while using the previous repository runtime is
under separate causal review; the fresh source-built full application suite passed.

## Corrected companion-workspace admission

The first armed [run 46535816898](https://github.com/techrote/cybersand/actions/runs/46535816898)
at `2bf2edad62f8d2eca96be9c54e81bdfb619f848c` passed both fresh builds,
all thirteen target-OS cases per platform, and all five extracted Windows
package cases. Its final publish job refused the root-only checkout: six
expected-fact sources intentionally resolve into the companion workspace.
Protected-source checks passed, and no branch push occurred. That first
evaluator remains passed but unpublished. The [original failure record](runtime-publication-attempt-001-failure.json)
retains the exact errors and artifact identities.

Request sequence 2 mirrors `.github/workflows/documentation.yml`: immutable
companion revision `6a58311982941b75f46e22109a0829e5acb83c7e` at `workspace`,
the exact candidate at `workspace/source`, and runtime artifacts beneath the
child checkout. The publisher verifies the companion HEAD and performs the
unchanged documentation check before staging. The final repository/protected
checks, four-path allowlist, single-parent check and atomic source lease are
unchanged. No expected-fact fixture is rewritten or fabricated. Fresh builds,
target-OS execution and package qualification must pass again at this corrected
source before publication.

The [permanent derived-state CI record](../2026-11-30-production-convergence/simulation-derived-state-ci.json)
confirms all 105 case executions across five modes and 171 retained evidence
digests independently verified, plus corresponding polling helper checks.
