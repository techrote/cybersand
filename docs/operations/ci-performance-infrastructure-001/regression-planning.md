---
title: Regression planning and bounded recovery increment
status: Current
document-kind: evidence
scope: Source-bound case-preservation and local infrastructure controls for the post-976 CI consolidation; no complete candidate runtime admission
canonical-for: [ci-infrastructure-001-regression-evidence]
last-reviewed: 2026-12-14
related-documents: [../ci-execution-and-performance.md, ../github-development-and-release.md, README.md, performance-report.md]
---

# Regression planning and bounded recovery increment

## Complete-history job pagination correction — 14 December 2026

Recoverable parent `f0b3a7e45ee79617321823670672bbab05fc0487`, branch
`codex/admit-1009`, clean before this local increment. Coverage for run
`49208950901` attempts 2 and 3 failed during custody inventory with HTTP 502;
[job 151496717926](https://github.com/techrote/cybersand/actions/runs/49208950901/job/151496717926)
records the attempt 3 refusal before coverage reduction. These original failures
remain retained. The production selector requests complete-history
`/actions/runs/49208950901/jobs?filter=all`, rather than an attempt-only subset.

Read-only API inspection on Windows/Python3.13 collects all 436 job records in 15
30-row pages with exact total and unique IDs; the attempt 3 endpoint separately
reports 147 records. Smaller pages do not prove producer success. The inventory
also exposes five queued, unassigned attempt 3 shard 48 records:
151484323659, 151484324079, 151484324097, 151484324125 and 151484324227. Each retains
16 steps but lacks a completed clock, conclusion and assigned runner. Actual
job 151484324140 completed with failure on runner 1000220530. Calling the unchanged
latest-job selector after the production client collects all 436 unique IDs
still refuses incomplete_qualification: Missing or ambiguous job. This
increment grants no alias filtering or custody relaxation.

Only job page size and its derived page-count bound change: 30 jobs per page,
100 pages, preserving the original fewer-than-3,000-row limit. Artifact pages
remain 100 rows, 30 pages. The shared HTTP deadline, transient retries, source,
attempt and artifact identities, complete matrix and all application commands,
watchdogs and predicates remain unchanged. No native, Godot, Rapier, workflow
routing, product behavior or user controls change. Canonical acquisition
semantics live in the [execution contract](../ci-execution-and-performance.md#bounded-complete-history-job-pagination--14-december-2026);
architecture/ADRs, roadmap and runtime pins require no semantic revision.

Local `python -X utf8 tools/ci/test_godot_attempt_custody.py -v` passes 27 controls.
Six additions cover complete 436-row job history, exact-page termination,
unchanged artifact paging and collection bounds, missing/changing/duplicate
pages, later-page transport refusal and five unassigned same-attempt records
alongside a real execution. No partial inventory or old success can become
custody success. Request revision 9 renews only `current-main-admission` controls
against unchanged reference `bd060b2c8da15a69c1f00b68fdb26e88c92591c5`.
Adjacent download 24, HTTP/retry 51, coverage-contract 8 and recovery-plan 12 controls
pass. Documentation, historical M11, pointer-aware repository and provider-policy
checks pass; 20 required runtime LFS pointers stay unhydrated. Frozen retrieval
remains 20/33 rank 1 and 31/33 rank 5; additive challenges are 129/172 rank 1 and 166/172
rank 5, with the new pagination question rank 1. These are local source/API checks.
Hosted resulting-source coverage and qualification remain required. This local
checkpoint launches no application, full campaign, push or dispatch.

## Windows timeout retirement correction — 14 December 2026

Run `49194724148`, Windows shard48 attempts1 and2, tested source `5aa04dbb4a7bd264e339e872426dd802ca88afaf`.
Both original logs record `test_megaflora_performance_app` continuing into its
unchanged 1,200-second watchdog, followed by WinError32 while deleting isolated
`logs/godot.log`. Only six of32 assigned cases reached the aggregate receipt;
cleanup raised before the timeout case was appended. Original artifacts
[16713342065](https://github.com/techrote/cybersand/actions/runs/49194724148/artifacts/16713342065)
and [16715380043](https://github.com/techrote/cybersand/actions/runs/49194724148/artifacts/16715380043)
remain failed evidence. The logs do not prove the locking PID.

The local correction starts at recoverable `72ad103e92ac70b96e24a43b6bdd2447efdc4ff7`
on `codex/admit-1009`. It changes runner ownership/receipt handling and focused
controls only; product, native, engine/Rapier pins and all original case inputs
remain unchanged. The [canonical live-tree contract](../ci-execution-and-performance.md#windows-timeout-receipts-and-live-tree-retirement--14-december-2026)
owns the new failure and cleanup behavior. Both platform input inventories now
include the small process adapter and reused campaign Job implementation.
Request revision8 renews only `current-main-admission` controls against unchanged
reference `bd060b2c8da15a69c1f00b68fdb26e88c92591c5`; it requests no full campaign.

Local Windows/Python3.13 qualification runs
`python -X utf8 tools/ci/test_godot_case_retirement.py -v`: eight controls pass,
including three actual disposable Windows process cases. A real descendant
holds a file without delete sharing; the original two-second control watchdog
remains a timeout, current live handles signal before profile removal, an
unrelated process survives and the following case executes. Successful-parent
escape, assignment refusal, cleanup exception, missing-child race, replaced
directory identity, redirected paths and unsafe-retirement stop behavior remain explicit controls.
No Godot, graphical or native runtime executes in this qualification.

Before/after source inspection preserves every command, flag, watchdog, display
requirement, shard assignment and estimate: Linux2,107 cases in67 shards,
SHA-256 `9a0a127018f593398f37acda12a219f3106831f718f02b676cadf8ba88a1ec85`;
Windows2,071 cases in66 shards,
SHA-256 `10140d6f322fa825570c594d349418a8e1c418389994ef929df404f83d425d3e`.
These contract fingerprints establish source preservation, not runtime passes.

The existing122 sharding controls pass with one Linux-only skip; monitor8,
scheduling10 and custody21 controls pass. The existing36 Windows harness controls
pass with child-local `GIT_CONFIG_COUNT=0`: earlier attempts failed six Git-init
fixtures because Windows environment restoration dropped an injected empty
`GIT_CONFIG_VALUE_0`. Those setup failures were investigated, not changed to
passes or repaired in product code. Full hosted exact-source validation and the
separate Megaflora application investigation remain open. No push or dispatch
accompanies this local preparation.

**13 December 2026; experimental, Draft/HOLD.** This specialist increment starts
at admitted main `521cf16d94e16e49811fd4707556b96fcc642c36`. The implementation
checkpoint is `75e1006feb9b586662a5aad918b84cfa40ff4fec`, tree
`964a84f9a0d0556a1c9a0e06a25db260366c6ce9`. Parent integration and its resulting
hosted qualification have separate identities.

This is the retained specialist planning checkpoint. Its local-control counts
and references to pending hosted work describe that checkpoint. The
[final measured qualification report](performance-report.md) records the later
successful source `82bfc9d64d3e001279e6636bce24a844b14c2507` and hosted run
`49071838808`, including actual Linux/Windows execution, original failures and
comparison limits. Those 128 scoped application instances retain that source
binding. The linked preservation mapping is renewed separately at final
infrastructure source `4aafffd8731956f86f09b82b702714821faf2340`, hosted control
run `49079555275`, attempt 1. Its `qualification_status` remains `not_evaluated`: a
complete contract map is not a new complete 4,170-case execution. The later
Linux/Windows original-log transport replay renews no application cases.

## Scheduling change and exact preserved population

[`godot_scheduling.py`](../../../tools/ci/godot_scheduling.py) raises the
source-pinned maximum from 16 to 32 cases per hosted shard. Every case retains
its separate Godot process, private profile, flags, full watchdog, terminal
predicates and original log checks. The source-derived planner still preserves
the registered producer/reopen groups and the complete platform populations.
It reserves enough bins to avoid adding a cheap-case tail behind a longest
indivisible fixture that already exceeds the ordinary 300-second planning target.

| Applicable platform | Original cases | Original shards | Candidate shards | Original critical estimate | Candidate critical estimate |
| --- | ---: | ---: | ---: | ---: | ---: |
| Linux | 2,103 | 132 | 67 | 1,140.75 s | 1,125 s |
| Windows | 2,067 | 130 | 66 | 1,128.75 s | 1,125 s |
| Total | 4,170 | 262 | 133 | Not additive | Not additive |

This removes **129 planned producer jobs, 49.24%**, without removing a case.
The critical figures are scheduling estimates, not observed runtime speedups.
The same case execution work remains; the intended saving is repeated checkout,
runtime acquisition, metadata verification and clean project import. Actual
runner cost and end-to-end latency require the parent mission's matched hosted
measurements. Larger shards also increase the individual renewal population
from at most 16 to at most 32 cases; they do not relax failure accounting.

The original plan came from [Godot run 49055298608](https://github.com/techrote/cybersand/actions/runs/49055298608),
artifact `16653606374`. Its actual PR checkout is
`2098e050f3222287516aea546788e7e70efbaed4`, tree
`d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`; the API head is separately
`5e974afa9631dfd48d84cf657226230af219c56d`. The plan ZIP SHA-256 is
`c0f63f94a5bbb3aa0e2e72b45dbb3a05a668380158b31abb493f60dd5741f7a8`;
the extracted `execution-plan.json` SHA-256 is
`b30dc80bb5b9bb0cf74face46b9fe9c8bad23d017310aecc2bb74288fcfa16bc`.

[The complete preservation mapping](regression-coverage-preservation.json)
records all 4,170 case contracts, original/candidate assignments and source
identities. [`godot_coverage_contract.py`](../../../tools/ci/godot_coverage_contract.py)
compares case names, execution flags, deadlines, display predicates and execution
policy independently of scheduling estimates and shard placement. It rejects
missing, extra, duplicated or changed cases, wrong source identities and split
or reordered producer/reopen units. Its `qualification_status=not_evaluated`
is deliberate: a contract map does not authenticate runtime execution or prove
unchanged test implementation bytes. Independent source review and the original
platform evidence reducers remain necessary.

```sh
python3 tools/ci/godot_job_plan.py --output build/candidate-plan.json
python3 tools/ci/godot_coverage_contract.py \
  --before build/original-execution-plan.json --after build/candidate-plan.json \
  --expected-before-source ORIGINAL_CHECKOUT_SHA \
  --expected-after-source CANDIDATE_CHECKOUT_SHA --reference-976 \
  --output build/coverage-preservation.json
```

## Bounded same-run recovery

[`godot_recovery_plan.py`](../../../tools/ci/godot_recovery_plan.py) reads the
complete captured Actions run/job/artifact inventory and the original, explicitly
hash-pinned execution plan. It preserves the run's conclusion and every failed,
cancelled or timed-out job. It proposes exact job IDs only for observed checkout
failures before any case execution, or successful producers whose original
artifacts are missing/expired. A started or ambiguous case failure remains an
investigation blocker. Earlier harness, runtime identity, ABI or unknown setup
failures are not inferred to be transient acquisition failures. Missing
plan/runtime custody blocks that reuse route.
Wrong source/platform inventories, ambiguous producers and inconsistent artifact
metadata fail closed. The tool is read-only and never dispatches a workflow.

On the original published-head inventory it identifies exactly Linux shard 122
(job `150912624782`) and Windows shard 90 (job `150912422733`): **two producers,
32 cases**, retaining the other 260 successful producer metadata records. It
keeps the original failed aggregate records. This reproduces the scope of the
historical checkout incident; it does not undo the already completed #976
composite admission or request another run of that admitted campaign.

The input contains a `run` object and flattened `jobs` and `artifacts` lists,
with repository identity in the original run or an exact `api_root`/run URL.
Keep every original API page separately. Job collection must use `filter=all`
so retained earlier executions remain distinguishable from new attempt records.
With authenticated `gh` access, this read-only collector uses the existing
pagination and completeness checks; choose a new directory each time:

```sh
python3 - ORIGINAL_RUN_ID build/recovery-capture-01 <<'PY'
import json
from pathlib import Path
import sys
sys.path.insert(0, "tools/ci")
from ci_run_metrics import flatten_pages, gh_json

run_id = int(sys.argv[1])
directory = Path(sys.argv[2])
directory.mkdir(parents=True, exist_ok=False)
base = f"repos/techrote/cybersand/actions/runs/{run_id}"

def save(name, value):
    with (directory / (name + ".json")).open("x", encoding="utf-8") as handle:
        json.dump(value, handle, indent=2)
        handle.write("\n")

run = gh_json(base)
save("run", run)
jobs = gh_json(base + "/jobs?filter=all&per_page=100", True)
save("job-pages", jobs)
artifacts = gh_json(base + "/artifacts?per_page=100", True)
save("artifact-pages", artifacts)
snapshot = {"run": run, "jobs": flatten_pages(jobs, "jobs"),
            "artifacts": flatten_pages(artifacts, "artifacts")}
save("complete-actions-inventory", snapshot)
PY
```

Use the captured `run.run_attempt` as `--attempt` and the original plan's actual
tested checkout as `--source`, preserving its distinction from the API head:

```sh
python3 tools/ci/godot_recovery_plan.py \
  --inventory build/recovery-capture-01/complete-actions-inventory.json \
  --execution-plan build/original-execution-plan.json \
  --plan-sha256 ORIGINAL_EXTRACTED_PLAN_SHA256 \
  --source ORIGINAL_CHECKOUT_SHA --repository techrote/cybersand \
  --run-id ORIGINAL_RUN_ID --attempt CURRENT_ATTEMPT \
  --output build/recovery-plan-01.json
```

Retain the downloaded original plan's provider identity, ZIP digest
and extracted-file digest separately; computing a fresh local hash does not
authenticate its producer. Treat `waiting` and `blocked` results as unresolved.
The suggested `gh run rerun --job` commands
are proposals, not proof of permission or successful execution. GitHub may also
renew dependent aggregate jobs. After any renewal, the unchanged
`godot_attempt_custody.py`, artifact reader and Linux/Windows coverage reducers
must authenticate actual runtime bytes, original logs, source-derived case
contracts and successful natural completion. Metadata success never substitutes
for those predicates. Cross-run source-equivalent composite admission remains
separately reviewed; this helper does not invent a general cross-run waiver.

## Reading the bounded hosted comparison

The separate infrastructure probe executes the same registered 32 cases with
capacity 16 (two clean-import groups) and capacity 32 (one clean-import group).
Each case retains its original process, isolated profile, command, predicate
and watchdog. Both groups in the capacity-16 arm share one job; the two arms
execute on separate genuine hosted runners. This is one paired observation
within a matched hardware cohort, not a controlled same-machine experiment.

After authenticated artifact download, keep each original `probe.json` beside
its `group-*` directories and run:

```sh
python3 tools/ci/compare_godot_schedule_probe.py \
  --before build/observed-16/probe.json \
  --after build/observed-32/probe.json \
  --source ACTUAL_TESTED_SHA --run-id ORIGINAL_RUN_ID --attempt ORIGINAL_ATTEMPT \
  --platform linux --output build/linux-scheduling-comparison.json
```

Use `--platform windows` for the genuine Windows receipts. The reader validates
recorded producer paths on either local platform. It checks the expected source
Git tree, run/attempt/job identity, original runtime producer manifests, relevant
input and policy equality, exact case population, actual engine-launch counts,
and original raw-log terminal predicates. Missing, corrupt, failed or mismatched
evidence produces a blocked result. It will not overwrite a prior output.

The result separates import process time, original case process time and other
probe time. Different CPU/image/platform cohorts preserve the individual
measurements but block a relative performance claim. The comparison does not
measure the additional checkout, runtime acquisition or artifact transfer that
separate production jobs would require. Those savings need the separately
reported campaign baseline and must remain identified as projections. Neither
this paired observation nor matching hashes alone authenticates a GitHub
producer; retain the provider artifact identity and verified archive digest.

## Executed controls and unresolved limits

Local Linux controls executed the exact implementation bytes at the checkpoint:
16 planner, 10 scheduling, 122 runner/sharding, seven preservation, 11 recovery,
17 Linux reducer and 58 Windows reducer tests. Of the 241 controls, **240 passed
and one was platform-inapplicable**: the existing
`SnapshotTests.test_windows_snapshot_has_actual_per_thread_state_without_a_debugger`
requires a real Windows host. The Windows evidence-reader controls executed as
Python tests on Linux; they are not Windows application execution.

After independent review, the preservation controls increased to eight and
recovery controls to 12, all passing. The probe receipt reader has 11 passing
controls and its separate comparator has nine, including a synthetic Windows
path portability control. These reader fixtures are adverse controls, not
application qualification or evidence of Windows execution.

The unchanged reducer controls reject wrong runtime/source identities, missing
cases and manifests, corrupted logs, changed timeouts, false pass footers,
nonzero exits, unjustified skips and replacing rendered predicates with headless
execution. The new controls additionally reject altered execution plans,
dependency-unit splits, incorrect platform substitutions and inappropriate
automatic retries of actual test failures.

No native binaries, product source, fixture predicates, execution-policy values
or historical failures were modified. The source-sensitive runtime checks remain
authoritative. Hosted comparison and independent review were outstanding at
this checkpoint; their later scoped outcome is recorded in the
[final report](performance-report.md). This note does not admit the new full
4,170-case schedule by inspection, and comprehensive admission requirements
remain unchanged.

A separate current orchestration issue remains visible:
`test_megaflora_performance_app.gd` inherits its support from
`test_megaflora002_app.gd`, but direct-text discovery assigns the 1,200-second
graphical outer watchdog while its growth operation permits 1,800 seconds before
cut/recovery/reopen. The published case did pass; that success does not eliminate
the inconsistent parent/child relationship. This increment changes neither
deadline. Any later repair must preserve the original physical operations and
internal predicates and declare its orchestration-contract delta separately.
