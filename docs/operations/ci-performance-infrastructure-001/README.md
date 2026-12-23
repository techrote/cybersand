---
title: CI infrastructure consolidation
status: Current
document-kind: runbook
scope: Candidate CI efficiency, exact coverage preservation and bounded qualification recovery
canonical-for: [ci-infrastructure-consolidation]
last-reviewed: 2026-12-13
related-documents: [../ci-execution-and-performance.md, C-workflow-inventory.md, regression-planning.md, performance-report.md]
---

# CI infrastructure consolidation

**Draft / HOLD. Independent review is required before admission.** This increment
targets the cost of qualifying small product changes after PR #976. It does not
change application behavior, native build inputs, material definitions, case
predicates, required checks or repository protection. It does not declare any
historical failed workflow successful.

The admitted reference is `521cf16d94e16e49811fd4707556b96fcc642c36`, tree
`d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`. The actual published campaign tested
PR merge checkout `2098e050f3222287516aea546788e7e70efbaed4`, with the same tree;
its API head was `5e974afa9631dfd48d84cf657226230af219c56d`. These are separate
identities and must not be substituted for one another.

## Implemented responsibilities

| Responsibility | Canonical implementation | Behavior |
|---|---|---|
| Complete platform plans | `tools/ci/godot_job_plan.py` and `godot_scheduling.py` | Measured per-case estimates, up to 256 cases per hosted producer and one wave of at most 20 jobs per platform where capacity allows; longest indivisible fixtures retain reserved capacity |
| Original execution contracts | `tools/ci/godot_coverage_contract.py` | Exact case/platform/command/watchdog/display/policy/dependency-unit comparison across layouts |
| Original case execution | `tools/ci/run_godot_regressions.py` and `run_windows_godot_regressions.py` | Separate process/profile per case and unchanged terminal/readback predicates |
| Artifact acquisition | `tools/ci/download_godot_custody.py` | Four bounded independent readers, shared collection deadline, immutable provider metadata and archive validation, atomic publication |
| Oversized original raw logs | `tools/ci/artifact_log_chunks.py` | Lossless 64 MiB parts, exact original-byte restoration and unchanged physical/aggregate transport limits |
| Tested source ancestry | `tools/ci/verify_checkout_history.py` | Exact SHA/tree, no shallow history, complete parent graph, no replacement refs or grafts |
| Existing ready-for-review selection | `tools/ci/qualification_scope.py` | One shared policy, unchanged exemptions; unknown or incomplete changes require the broad route |
| Bounded recovery advice | `tools/ci/godot_recovery_plan.py` | Identify missing or witnessed checkout-only producer populations; retain failures and block ambiguous case execution |
| Maintenance inventory | `tools/ci/workflow_inventory.py` | Complete workflow, executable-tool and support-path inventory with explicit uncertainty |

The two production platform reducers remain authoritative for actual qualification.
A preservation map, recovery recommendation, cached file, passed unit test or
advisory scope result is not a substitute for executed application evidence.

## Measured historical baseline

The API inventory includes every page of jobs and artifacts, not only the first
100 results. Times below derive from actual job/step timestamps. They are runner
execution time, not billing invoices. Stored archive bytes are not a measurement
of total network traffic.

| Observation | Published run 49055298608 | Frozen run 49049202788 |
|---|---:|---:|
| Overall created-to-updated elapsed time | 104.45 min | 129.00 min |
| First job start to final job completion | 44.57 min | 126.42 min |
| Aggregate runner execution | 1,030.93 min | 1,055.55 min |
| Linux runner execution | 437.80 min | 454.72 min |
| Windows runner execution | 593.13 min | 600.83 min |
| Jobs listed / executed | 271 / 269 | 271 / 269 |
| Regression producers | 132 Linux + 130 Windows | 132 Linux + 130 Windows |
| Peak observed active jobs | 39 | 17 |
| Artifact archives / stored bytes | 271 / 702,184,502 | 274 / 790,764,424 |

The published run waited about 59.87 minutes before its first actual job started.
Its regression checkout steps alone consumed **12,683 seconds / 211.38 runner-minutes**.
Linux and Windows checkout medians were 39 and 47 seconds. Both missing producers
spent 300 seconds in checkout and executed no case. Different available runner
concurrency explains why the two complete runs are not a matched speed comparison.

The retired duplicate Linux upload transferred the same `build/linux-runtime/`
payload as the canonical upload: each archive was 23,827,277 bytes in the published
run. The duplicate upload took four seconds. The archives have different outer
ZIP hashes; semantic duplication is established by the identical producer input
directory and absence of a consumer for the duplicate name. The canonical artifact,
producer outputs and 90-day retention remain unchanged. Historical artifacts remain
available under their original identities.

## Coverage and expected savings

All **2,103 Linux and 2,067 Windows contracts** remain available and mandatory
under their original applicability. The candidate plans use **67 Linux and
66 Windows producers**, compared with 132 and 130. This is **129 fewer producer
jobs, a 49.24% reduction in planned jobs**. It is not a measured 49.24% end-to-end
speedup: case execution, long fixtures, runner availability and build critical
paths remain.

Each case retains its own engine process and private profile. Only common
checkout/runtime acquisition and one project import per hosted producer are
amortized over more cases. Dependency units remain indivisible. The planner
isolates the longest fixtures instead of filling their remaining capacity with
an avoidable tail. Estimated critical work changes from 1,140.75 to 1,125 seconds
on Linux and 1,128.75 to 1,125 seconds on Windows; these are scheduling estimates.

The [complete preservation map](regression-coverage-preservation.json) records
every original identity and its candidate assignment. Its source checkpoint is
the actual successful hosted integration, recorded with run and attempt identity.
The historical source-matched comparison is evidence of contract preservation,
not a declaration that all cases were executed again in this mission.

## Qualification routes

Run these examples from the repository root. Replace uppercase placeholders
with the selected source, artifact paths and plan values; use a fresh output
directory for each attempt. The shell examples use a POSIX shell or Git Bash.

**Fast feedback.** Run the focused Python controls for changed infrastructure,
the provider/scheduling audits and the existing relevant deterministic native
checks. CI documentation/provenance routes continue to execute their substantive
checks. The shared scope helper is conservative and preserves the current policy;
this increment adds no new exemption for product changes.

For this increment's deterministic scope and planning controls, create the
Python 3.12 audit environment once, then reuse it for subsequent checks:

```sh
set -eu
python3 -m venv build/ci-feedback/venv
build/ci-feedback/venv/bin/python -m pip install --require-hashes -r tools/requirements-ci-audit.txt
for suite in test_qualification_scope test_godot_job_plan test_godot_scheduling test_workflow_inventory; do
  build/ci-feedback/venv/bin/python "tools/ci/$suite.py" || exit 1
done
build/ci-feedback/venv/bin/python tools/ci/check_ci_provider_policy.py
build/ci-feedback/venv/bin/python tools/ci/check_ci_scheduling_policy.py --output build/ci-feedback/workflow-policy.json
```

On Windows, use the environment's `Scripts/python.exe` in place of `bin/python`.
Add the controls for the responsibility being changed, such as
`test_download_godot_custody.py` for acquisition or
`test_verify_linux_godot_shards.py` and `test_verify_windows_godot_shards.py`
for evidence reduction. Native or product edits still require their existing
native/application routes; these infrastructure controls do not cover them.

**Scoped qualification.** Execute explicitly identified relevant native or
application populations with original case commands, actual platform execution,
source/runtime custody and retained logs. Explain why the selected population
covers the change. This mission's `CI infrastructure qualification` workflow has
three explicit experiment modes. Every mode runs the shared infrastructure
controls, matched artifact-transfer experiment and complete contract comparison.
The selected mode then runs only its designated workload:

| `experiment` value | Additional workload | Qualification boundary |
|---|---|---|
| `schedule-and-transfer` | The same 32 original cases at capacities 16 and 32 on genuine Linux and Windows; 128 case instances | Scoped application and scheduling evidence |
| `artifact-transport` | The two pinned original Linux logs packed and restored on genuine Linux and Windows | Transport evidence; no renewed application case execution or Windows case substitution |
| `windows-signature-diagnostic` | Windows path/handle signature observations and transport adverse controls | Diagnosis only; no application or comprehensive admission |

None satisfies either comprehensive platform gate. Choose one mode for each
deliberate experiment. During this Draft mission, the established request route
is a new commit changing the [request file](../../../.github/ci-infrastructure-request.json)
on `maintenance/ci-performance-infrastructure-001`: set `experiment` explicitly,
increment `revision`, record the purpose and reason, and keep
`full_regression_qualification` false. Push that request with the exact source to
be tested. Source or report edits alone do not trigger this bounded workflow.

When manual dispatch is available, select exactly one value from the table and
pass it explicitly; the manual input overrides the committed request's mode:

```sh
gh workflow run ci-infrastructure.yml --repo techrote/cybersand \
  --ref CANDIDATE_BRANCH -f experiment=EXPERIMENT_MODE
```

Retain the resulting run's actual tested SHA and attempt. A diagnosis or transport
result must retain its stated scope even when every selected job passes.

For a source-matched application shard, first generate the complete plan:

```sh
python3 tools/ci/godot_job_plan.py --output build/scoped-execution-plan.json
```

Select the relevant platform's `shard_count` and zero-based `shards[].index`
from that plan, preserving every dependent case in the selected shard. Stage
the authenticated same-run source-built runtime and matching backend exactly
as the [canonical workflow](../../../.github/workflows/gdextension.yml) does,
with the pinned Godot engine and a complete checkout of the actual tested SHA.
On Linux with the canonical display prerequisites installed:

```sh
xvfb-run --auto-servernum --server-args="-screen 0 1920x1080x24 -nolisten tcp" \
  python3 tools/ci/run_godot_regressions.py --verify-checkout-history \
  --godot PINNED_GODOT_EXECUTABLE --runtime-artifact SAME_RUN_LINUX_RUNTIME_DIRECTORY \
  --shard-count PLAN_SHARD_COUNT --shard-index SELECTED_SHARD_INDEX \
  --keep-going --output build/scoped-linux-attempt-01
```

On a genuine Windows host with the canonical candidate installation complete:

```sh
python tools/ci/run_windows_godot_regressions.py --verify-checkout-history \
  --godot-archive PINNED_WINDOWS_GODOT_ZIP --native-candidate SAME_RUN_WINDOWS_CANDIDATE_DIRECTORY \
  --expected-source-sha ACTUAL_TESTED_SHA \
  --shard-count PLAN_SHARD_COUNT --shard-index SELECTED_SHARD_INDEX \
  --output build/scoped-windows-attempt-01
```

Retain the selection rationale, complete plan, runtime custody and original
outputs. A locally scoped shard has local producer identity; it cannot stand
in for a hosted producer or a mandatory complete platform aggregate.

**Comprehensive qualification.** Use the existing `GDExtension build and current
Godot regression` route. It derives the complete current populations, builds exact
source runtimes and executes the original platform reducers. Shared architectural
changes and cumulative integrations still require their applicable full coverage.
No scientific or expensive case was silently removed from this route.

Use an existing applicable PR/main campaign when one already covers the source.
For a deliberately requested new campaign, freeze the candidate branch and
dispatch the existing Native and Godot routes:

```sh
gh workflow run native.yml --repo techrote/cybersand --ref CANDIDATE_BRANCH
gh workflow run gdextension.yml --repo techrote/cybersand --ref CANDIDATE_BRANCH
```

Record each resulting run's actual tested SHA and attempt. Both complete
platform reducers, the Native aggregate and the other required repository checks
must pass under the existing admission policy; a successful dispatch is only
the start of qualification.

**Scientific and pathological stress qualification.** Existing specialised
campaigns remain available with their original predicates. Their workload and
timing requirements must be declared separately from ordinary gameplay checks.
This increment does not redefine a previously mandatory case as optional. A future
tier/admission-policy change requires an explicit coverage and policy review.

## Failure recovery

Preserve the original run, attempts, logs and failed producer identities. First
determine whether any case actually started. The new recovery planner accepts the
authenticated original plan and a complete current job/artifact snapshot; it
produces advice, never dispatches or qualifies a run. Automatic checkout-renewal
advice is restricted to the witnessed checkout step names. Failed provenance,
native validation, case execution and unknown setup steps remain investigation
blockers.

For the published #976 snapshot, the bounded advice selects exactly Linux shard
122 and Windows shard 90: **32 cases across two producers**, while retaining the
260 successful producer metadata records. This is not permission to mix arbitrary
runs. Use the existing custody producer and original platform reducers after a
bounded renewal. Their source/runtime/attempt/case/log/terminal validation remains
required. The original #976 independently authenticated cross-run composite
decision remains a separate historical admission record.

See [regression planning and recovery](regression-planning.md) for executable
commands, exact contracts and source-bound examples.

## Review and remaining limits

The complete [workflow review](C-workflow-inventory.md) and
[retirement register](workflow-retirement-register.json) distinguish active
specialised infrastructure from obsolete machinery. Unknown applicability is
retained. This increment retires duplicated scope-selection implementations and
the unused duplicate Linux upload; it does not delete historical test populations.

The new four-worker acquisition keeps archive size/member protections. The
post-merge campaign confirmed that original ObjectShard logs of 619,221,862 and
720,699,647 bytes exceeded the 256 MiB physical-member limit. The explicit
`artifact_log_chunks.py` transport preserves those original logs, stages 64 MiB
parts, and restores exact original paths and whole-log hashes before the unchanged
coverage readers execute. Physical and reconstructed totals remain capped at
1 GiB. Packaging failure remains failed and retains the original evidence.
Oversized non-log files and oversized hidden logs fail closed for explicit review.

Packaging and upload retain the original combined five-minute Windows and
ten-minute Linux allowances. Engine acquisition was typically about two seconds
per baseline producer; a new cache for that operation would add more policy than
the observed saving currently justifies.

No general native binary cache or arbitrary cross-run composite qualification
system is introduced. The scoped benchmark reuses only the admitted native and
backend runtime bytes after complete compiled/build/definition and original
producer-provenance checks. It does not independently renew the original package
mapped-module witness; those comprehensive predicates remain in place.

The inherited Megaflora growth/parent budget inconsistency is recorded in the
planning note and unchanged here. The published case passed, so it is not treated
as a current product failure. Neither Gallery nor any material, Water, rendering,
mechanical or Workbench behavior was changed for this infrastructure mission.

The [measured qualification report](performance-report.md) records successful
hosted source `82bfc9d64d3e001279e6636bce24a844b14c2507`, all 128 scoped case
executions, 481 passed control methods and one existing platform-inapplicable
skip. It includes the actual matched artifact saving, the limited Windows paired
result, the rejected Linux CPU comparison, and reproducible original evidence.
The original application receipts remain bound to that source. The complete case
map is renewed at final infrastructure source
`4aafffd8731956f86f09b82b702714821faf2340`, whose
[transport run 49079555275](https://github.com/techrote/cybersand/actions/runs/49079555275)
passed the 515-method shared control population (514 passed, one existing
platform-inapplicable skip) plus genuine Linux/Windows original-size transport.
The Windows host separately passed 24 chunk and nine original-receipt controls.
Transport replay renews no application case. The final documentation publication
contains only documentation/evidence changes; its required live checks remain
separate from these source-bound receipts. Draft/HOLD and the original
comprehensive admission requirements remain in force.
