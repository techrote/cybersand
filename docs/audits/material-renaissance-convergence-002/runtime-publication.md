# Cumulative material runtime publication contract

**MATERIAL-RENAISSANCE-CONVERGENCE-002 — Draft/HOLD. Physical Windows owner acceptance remains pending.**

This document specifies the successor publication apparatus. Its presence, its
unit tests, an exported Windows DLL, and an assembled evaluator do not establish
runtime qualification. Publication is permitted only after the helper has
authenticated the required actual execution evidence for the selected source.
No publication has been executed by adding this apparatus.

## Scope and isolation

[`tools/material_convergence/publication.py`](../../../tools/material_convergence/publication.py)
reuses private copies of the established binary-format, exact source-input,
same-run producer-attempt and four-path LFS validators. The original
MATERIAL-RENAISSANCE-001 publisher retains its original branch and contract.

The successor permits only a GitHub `push` to
`integration/material-renaissance-convergence-002` through
`.github/workflows/megaflora-performance-001.yml`. Checkout HEAD, workflow SHA,
request bytes, source tree and the remote integration branch must agree. The
branch lease is checked before verification and again immediately before any
runtime destination is written.

The helper never commits, pushes, merges, promotes a PR, changes accepted main,
or grants physical acceptance. Its caller owns an ordinary single-parent commit
and a fast-forward publication under the unchanged source-head lease. The only
permitted published paths are the Linux and Windows native runtimes and their
two runtime-provenance manifests under `godot/addons/cybersand_native/`.

## Explicit request

The source commit must contain `.github/material-convergence-publication.json`
with exactly this contract; `request_sequence` must be a positive integer and
`publish_runtimes` must be an actual JSON boolean:

```json
{
  "schema": "cybersand.material-convergence.publication-request.v1",
  "mission": "MATERIAL-RENAISSANCE-CONVERGENCE-002",
  "intent": "publish-qualified-cumulative-development-runtimes",
  "disposition": "Draft/HOLD",
  "physical_owner_acceptance": "PENDING",
  "request_sequence": 1,
  "publish_runtimes": true
}
```

A missing request or `false` opt-in permits continued qualification and evaluator
work but cannot enable publication. A request does not override a failed gate.

## Required evidence

The publisher recomputes the admission register from the original exact-attempt
GitHub snapshots and any additional explicit findings. It requires all mandatory
current-source gates to pass. Selected observations must belong to this workflow
run and an actual producer attempt no later than the publisher attempt. Prior
source results, skipped timing jobs, incomplete largest forests and green
summary booleans cannot substitute for executed requirements. A separately
recorded mandatory AMD rest regression remains a blocker.

The publisher additionally re-reads the following bytes and receipts:

| Evidence | Required checks |
| --- | --- |
| Both candidate native runtimes | Source commit/tree, complete native inputs, pinned toolchain, same-run producer attempt, materialized ELF/PE format, hashes and sizes |
| Linux and Windows Workbench | Original audition contract with all 40 required frames; retained material galleries and RAMCACHE checks; complete 198-slot presentation |
| Botanical application | All 13 newer scenes with original extents, targets and watchdogs, plus the 10 established scene identities in the cumulative audition registry |
| Mature application | Original 32,768-growth-tick fixture, literal rest, cutting, actual wake, bounded response, live editing, authored reopening and natural exit |
| Native material execution | All six Renaissance suites on Linux normal, Linux ASan/UBSan and Windows; original compiler logs, execution receipts, exact test source/binary identities and positive completion markers |
| Ordinary material performance | Original registered raw intervals and reduction, 95% retention threshold, exact tuple/worker parity and unresolved tail review |
| Matched botanical performance | All seven original families, workers 1/2/4/6, original 600-second native budgets, complete windows, ABBA order, native input custody, complete raw work ledgers and intermediate semantic census |
| Mature ordinary rest | Every completed non-wrap rest comparison must retain at least 95% median native throughput; one completed AMD one-worker forest or rested-cut profile is mandatory. CPU models, original throughput samples and every retention remain recorded. Missing AMD coverage, unknown CPU identity and incomplete windows cannot pass. This additional mission screen does not change the original ordinary-material gate. |
| Relocated evaluator | Original inherited application checks and additional complete botanical execution from the delivered ZIP |
| Independent Windows delivery | Downloaded ZIP and every original payload member rehashed after execution; actual shipped launcher and commands; source-bound diagnostics; full quick native comparison; complete botanical and mature application receipts |

The exact frame registry remains
[`audition_contract.py`](../../../tools/material_renaissance_002/audition_contract.py).
Missing, duplicate, changed or unlisted captures remain refused. Godot may create
cache files in a disposable executed extraction; that does not permit changes to
the original archive or weaken its complete payload inventory.

Independent execution must use `Open Workbench.cmd`, the shipped verification,
diagnostic, native-comparison and mature-forest commands, and the bundled Python
for botanical qualification. The recorded extraction path contains spaces; all
diagnostic outputs are outside that extraction. A direct engine invocation or an
unrelated command with exit code zero does not satisfy the shipped-launcher gate.

## Workflow interface

The integration workflow should download artifacts by exact source, run and
producer-attempt names, preserving the original accepted artifact-custody rules.
It must collect all pages of the exact-attempt jobs and artifacts snapshots before
building the admission register. Do not scrape the workflow's visible green
summary or borrow a predecessor artifact under a new name.

`publication.py request-enabled --source-sha FULL_SHA` reports the committed
opt-in. `check-source` authenticates the branch and lease. `stage` requires:

| Argument | Expected artifact layout |
| --- | --- |
| `--linux-bundle` | Linux artifact root containing `build/renaissance-linux/` and `evidence/` |
| `--source-bundle` | Source artifact root containing both retained native builds and `evidence/native/`, `evidence/sanitized/` |
| `--windows-candidate` | Exact Windows build artifact root |
| `--windows-evidence` | Windows application evidence root, containing `windows/`, `windows-botanical/`, native and mature application receipts |
| `--windows-archive` | Actual hosted portable evaluator ZIP, without repacking |
| `--relocated-evidence` | Assembly evidence's `relocated-package/` directory |
| `--independent-evidence` | Independent job's `independent-windows/` directory |
| `--performance` | Original registered ordinary-material evidence directory |
| `--admission` | Recomputed current-source admission register |
| `--snapshot` | Repeat for the exact-attempt snapshots that produced the register |
| `--findings` | Optional original findings JSON used by the admission reducer |
| `--matched` | Repeat for the seven complete source-bound matched `report.json` files |

An initially empty index and unchanged runtime destinations are required. After
`stage`, the caller stages only the four runtime paths and runs `check-index`
against the same source. The existing engine checks regular stage-zero files,
materialized runtime formats and exact staged LFS OID/size/provenance agreement.
Fresh materialized checkout validation remains a separate final delivery gate.

The generated provenance retains source/build inputs, platform/toolchain and
engine identities, application receipt hashes, admission snapshot hashes, raw
performance report hashes and the exact evaluator archive identity. Runtime
publication, if eventually qualified, remains a development-runtime publication
on the Draft integration branch. The portable evaluator retains its historical
experimental-gallery dispositions; this helper does not rewrite them.

## Verification and limitations

The focused regression suite is:

```sh
python3 -m unittest discover -s tools/material_convergence -p 'test_*.py' -v
```

Controls cover wrong branches/workflows, stale leases, absent or mistyped opt-in,
forged admission booleans, failed/skipped/prior-source work, wrong runs/attempts,
additional required failures, altered logs and natural-exit receipts, omitted
second-Renaissance native tests, reduced matched workloads, substituted shipped
commands, foreign output paths and absent post-execution archive revalidation.
These are apparatus tests and do not claim fresh Windows, graphical or physical
owner execution.

The 2 December implementation checkpoint executed 12 publisher controls and the
91 retained botanical-performance apparatus tests successfully on Linux. The CI
provider-policy check passed. Full documentation, repository, historical M11 and
retrieval checks were attempted in the deliberately sparse engineering checkout;
they could not qualify its omitted historical and corpus files. Those outcomes
remain unqualified and require the materialized integration/hosted source gates.

The owner must still assess the final delivered candidate on Windows 11, Ryzen 5
5600X, TITAN RTX, 1920×1080 and the Compatibility renderer. Hosted timings are
native semantic tick observations on the recorded host, not graphical FPS or an
owner-machine guarantee. Authored-start reopening and preserved stored material
tuples do not establish exact live Wave Flow continuation.
