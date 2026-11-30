# Production convergence runtime custody

This prepares a dedicated, **unarmed** publisher for
integration/production-convergence-closeout-001. No publication request is
included. The production commander must first review the combined qualification
and explicitly commit the source-bound request. Publication remains a Draft/HOLD
delivery action and does not authorize merging or represent physical owner
acceptance.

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
rejected before any build. This record deliberately does not create that file.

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

## Evaluator preparation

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
is claimed by this preparation record.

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
