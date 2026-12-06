---
title: Parallel portfolio Workbench and Art source reconciliation
status: Experimental
document-kind: audit
scope: Selected PR 939 and 944 source convergence on frozen P5; focused Linux development evidence, historical evidence boundaries and pending joined qualification
last-reviewed: 2026-12-06
---

# Workbench and Art residual reconciliation — 6 December 2026

**Draft/HOLD.** This lane prepares source against frozen P5. It does not admit
the union, replace the active foundation or five-feature integration, publish a
selected runtime, or qualify a new Windows evaluator. Its three independently
reviewable source commits are `d26789d7c803252e33802f6eeb11bd38e073034a`,
`101526bf3a037a1431ae3cc1d4f3712341654946` and
`c0eb6b554882fed9772de6e57b572527553661a5`. The last source tree is
`9d1e9c66fa70e7965855f6676ca4e844f4b1629f`. Parent integration must preserve
these changes while joining the separately admitted dependencies and building
the final native inputs.

Canonical contract updates accompany the source in
[prepared setup and receipts](../../architecture/liquid-prepared-setup-and-receipts.md),
[creative workflow modes](../../systems/creative-workflow-modes.md) and
[Art providers](../../systems/workbench-art-providers.md).

## Source identities and actual deltas

| Source | Commit | Tree | Base and actual delta |
| --- | --- | --- | --- |
| Provisional P5 | `8a1c235842dc52fdd2929f631d81820d4d37348d` | `ed8032d130a7c902a024cc8951481b1a58e8a364` | Owner-selected provisional base; neither selected donor is its ancestor |
| Selected #939 | `80e6576109731fc978b80e33600b897226ab7a3a` | `bfa7c5cdd66383fbd9aa0733366770a90b8c6167` | Base `44f87dbc6f6e23126842429fd7f2d188ffde4a32`, tree `b3a39de17f6e2395079dfa6077593dc51f68a10b`; six paths: Main, worker, lifecycle test, focused runner/workflow and historical audit |
| Selected #944 | `933871a1381bc0c5283886bacde718dfd77cbed9` | `0c283bd2c3ffaa8391ac7896b23523f0960c2660` | Base `9ff27f77ec79b737e53892b65569188dea961137`, tree `d829c4b321a8d9e6969043f877b95324e580b576`; seven paths: two Art scripts, original extension test, packaging tools, apparatus tests and historical workflow |
| Explicit additional Art correction | `ca3379903fdc181523c099ed7670182b55815b54` | `724e0e9231824136d97f9a93bce031a6568fda01` | Parent `2268eb67ec2f0fff4c37d43e351a9c1c841c7e03`; only `art_provider.gd`, `art_batch_panel.gd`, `test_art_response_preparation.gd`; all three preimages match P5 bytes |
| Separate historical Art qualifier | `1ffe621ed85d798b8f394c233e68acce86b20744` | `75ed792d28adce22e4ac97baf0b23f4d87d5cab1` | Adds its historical focused workflow after the preceding correction; that workflow is not imported by this lane |

Fresh PR metadata still identified the selected #939 and #944 pins as their PR
heads. The newer Art work is a separately named corrective branch, not a silent
moving-head substitution. Actual source comparisons, not ancestry alone,
determined what was missing. The #935 predecessor's narrow queue-admission and
lifecycle corrections were needed for #939: application commit
`856f66c7f1544c63dd0894271e769a1f8108e2b7` was inspected separately. No old
Main or worker file was installed wholesale.

## Requirement and residual ledger

| Requirement | P5/source finding | Candidate disposition and evidence |
| --- | --- | --- |
| Live scenario admission | Main called a void queue and could retain a pending graph after a stopped/mechanically leased owner refused | Live callers use `queue_lab(command, true) -> bool`; refusal closes the staged graph and restores retained mode/pause. Legacy pre-start queueing remains explicit |
| Revision-scoped outcomes | #939 receipt map and generation/publication binding absent | Mutex-owned 32-entry map binds caller serial/admission revision; duplicate/full capacity refuses without eviction. Superseded, refused, stopped and committed remain distinct |
| Successful Apply | P5 had matching scenario serial/hash/native-applied checks and newer physical/presentation custody | All original checks retained. Live adoption additionally requires committed receipt for the exact physics World generation; absent live evidence cannot act as persistent success |
| Commit before adoption | No deterministic donor race witness; later World could overtake pending adoption | Actual native two-generation test holds Main process, commits both and verifies retirement/pause without claiming native rollback |
| Stop | No live receipt disposition; unlatched command could survive | Clear unlatched command at Stop; join before terminalizing outstanding requests; committed remains committed. Stopped-after-commit Main is quarantined |
| Retained failed World | Failed snapshot could clear newer pending recovery | Failed retained-world publication cannot discard pending/committed recovery; original failure-recovery and physical-transaction fixtures pass |
| Pending Tower/Water | Overlapping entry points could discard Main adoption owner | Defer legacy Tower/Water replacement while a scenario owns pending adoption; existing semantic controls retained |
| Physical/persistent custody | P5 already had newer deferred mechanical retirement, prepared identity and persistent handoff | Preserve owners and separate persistent operation acknowledgment; only narrow scenario receipts join them |
| Installed-world readiness | P5 already had requested-generation installed/submitted/returned-frame predicates | Ten protected Main functions are byte-identical to P5, including readiness, render submission and prepared physical advancement/adoption; older generic traces are not substituted |
| #944 finite source drift | Structured human-authoring-busy refusal/immediate stale projection absent | Propagate busy evidence; retire current projection before queued native edit publishes; retain verified historical prefix and separate approval |
| Independent launch cwd | P5 already created a temporary unrelated cwd, newer than selected donor | Retain automatic route; add explicit unrelated `--launch-cwd` and fresh profile/diagnostics/evidence refusals. Three added negative tests; 31 apparatus tests pass |
| Near-limit assistant publication | One owner callback performed response audit, assistant audit and completion | Select separately identified three-file correction: three owner-frame slices, same complete prepared bytes, serial/credential/World guard at each slice; no worker journal or forced redraw |
| Staged cancellation | Selected correction tested Stop at both boundaries | Retain Stop tests; add credential changes and actual pre-dispatch owner retirement at both boundaries. Keep only already durable prefix; no later successful assistant callback |
| UI and authoring | Existing controls/history/notebook/navigation present | No new Art UI; one existing status row reports publication. Displayed extension exercises menu/native readback/notebook/Undo/Redo/compact window paths |
| #939 focused campaign | Historical runner/workflow and several original session/budget dependencies absent P5 | CI lane owns reconciliation. Original six readiness executions plus lifecycle remain separate from this lane's focused tests |
| Other Art residuals | Distinct list/network/sparse-polygon adverse evidence | Preserve original gates and failures. Failed list experiment is not imported; staged publication does not establish their closure |

## Coverage and custody retained

External `source-coverage.json` contains hashes, source-derived populations and
protected-function comparisons. The following registries are byte-identical to
P5 in this lane; each obligation retains its actual executed code route.

| Obligation | Actual execution route | Preserved scope |
| --- | --- | --- |
| Ordinary authored setup writer | `workbench_setup.gd::write_named` through `workbench_save_fault_child.gd` / `run_workbench_save_qualification.py` | Real write/reload, platform faults, previous-file preservation/retry |
| Generated setup writer | `workbench_generated_map.gd::write_named`, same child/runner | Complete generated payload and typed readback |
| Architecture project writer | `architectural_generator_dialog.gd::save_project`, same child/runner | Public dialog caller and project compiler readback |
| Worldgen profile writer | `worldgen_workbench.gd::save_profile` through `profile_save_fault_child.gd` / `run_profile_save_qualification.py` | Public caller, native configuration/readback, invalid-input/OS refusal |
| Material Lab profile writer | `material_lab_panel.gd::_file_selected`, same profile child/runner | Actual export-test caller and experiment reader |
| Transport profile writer | `transport_profile_panel.gd::save_copy`, same profile child/runner | Editor/draft preservation, parser readback, no unintended Apply |
| Water policy writer | `CyberTowerPanel` save signal into Main policy save, same profile child/runner | Actual controller/visible status and policy reader, unrelated diagnostic retained |
| Additional authored persistence | `tools/wb_production/qualification.py::PERSISTENCE_REGRESSIONS` | Nine distinct processes, including three reopen members; material-baseline/generator-discovery controls |
| Workbench ergonomics | `tools/wb_ergonomics/qualification_maintenance.py::CASES` | 21 cases; original writer/reader PID, closed-input hash and restart witnesses |
| Creative source/package | `tools/ci/run_creative_workflow_003.py::HEADLESS` / `DISPLAYED` | 32 headless + 11 displayed, exact source/runtime, headless prerequisite, original logs and immutable package |
| Source drift | Original `test_art_workflow_extension.gd` in each creative execution | Seven original checks/execution plus two added assertions; historical six executions account for 42 original checks |
| Art preparation | `run_art_workbench_final.py` / `run_art_workbench_final.gd` | Real loopback, complete bytes, original responsiveness predicate, natural exit, independent post-exit audit |
| Cold portable consumer | `foundation_portable_readback.py::POPULATION` | Three entries: short/spaced Workbench and Physics Workshop; original 90-second cold boundary |
| Independent creative package | `package_creative_workflow_003.py` / `package_art_workbench_final.py` | Before/after immutable inventory, extracted source/tree and actual CMD; historical 240-second helper cannot replace cold90 |

No one registry substitutes for another. Seven public writers have multiple
fault/invalid-input arms; they are not seven invocations. Nine persistence,
21 ergonomics and 32+11 creative populations retain separate identity. This
lane does not claim their full Windows/source/extracted execution. Original
60-second graphical predicates and all supplied P5 populations are unaltered.

## Actual Linux development execution

Every engine subprocess used fresh isolated XDG config/data/cache. Original Art
matrix calls additionally isolate APPDATA/LOCALAPPDATA. Exact Godot
`4.7.stable.official.5b4e0cb0f` SHA-256 is
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
Fresh P5 native adapter SHA-256 is
`b579797a38e0f721574766c3d66ec7aa7235130af257484bf05164031e181378`;
selected Rapier is
`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
No native/build input changed in this lane. Parent build custody verifies 162
inputs before/after and records GCC 14.2/binutils 2.44 drift from the pinned
production toolchain: **development only**. No provenance file or selected
runtime was rewritten to accept these bytes.

| Execution | Actual result | Source/boundary |
| --- | --- | --- |
| Isolated import | Exit 0, no parser/script error; 11.34 s | `d26789d7` plus retained local application delta |
| Live receipt custody | 80 checks, zero failures; 2.33 s | Real gated native owner; duplicate/revision/capacity/commit/publication/Stop |
| Initial overtaken Main adoption | 10 checks, zero failures; 3.95 s | Two actual native generations before Main consumes |
| Adoption plus missing-receipt adverse control | 13 checks, zero failures; 3.88 s | Committed `c0eb6b554`, empty script/test delta |
| Displayed microscenario lifecycle | 26 assertions, zero failures; 42.06 s | Original 15 P5 + four predecessor + seven donor assertions |
| Liquid physical transaction | 119 assertions, zero failures; 14.38 s | Original actual transaction controls |
| Prepared admission diagnostics | 198 assertions, zero failures; 16.07 s | Original admission/commit/release marks; `c0eb6b554` |
| Workbench failure recovery | Empty failure list, exit 0; 9.30 s | Original quarantine/recovery fixture; `c0eb6b554` |
| Displayed Art workflow extension | 285 checks, zero failures; 44.33 s | Actual typed Workbench/menu/native readback/history; no model traffic |
| Staged response preparation | Original 67 and expanded 99 checks, zero failures; 4.55 / 6.86 s | Both executions retained; actual HTTP response/Stop/credential/owner boundaries |
| Original Art preparation, headless | 96 checks, three cases, zero failures; 24.09 s | `c0eb6b554`; unchanged 300-second watchdog |
| Original Art preparation, displayed | 94 checks, three cases, zero failures; 63.78 s | `c0eb6b554`; unchanged 900-second watchdog |
| Original request preparation | 69 checks, zero failures; 1.69 s | `c0eb6b554`; immutable dispatch/owner guards |
| Original provider failure lifecycle | 106 checks, zero failures; 2.33 s | `c0eb6b554`; small/error/blackhole/reentrant cancellation/shutdown |
| Original owned transport | 155 checks, zero failures; 1.52 s | `c0eb6b554`; deterministic loopback, zero model calls |
| Creative package apparatus | 31 Python tests, zero failures; 0.414 s | Includes three new independent-launch refusal controls |

Every listed engine execution exited naturally. The displayed near-limit
assistant returned HTTP 200 with 16,773,283 bytes. Maximum observed process-frame
gap was 546,789 us against the unchanged 2,000,000 us predicate. Its three
publication slices totalled 814,312 us callback work, maximum slice 506,475 us,
wall interval 857,375 us. These distinct CPU/process observations are not GPU
timings or physical display completion. Independent post-exit verification
authenticated both complete response bodies outside timed windows.

Displayed tests used owned X11 dummy 1920x1080/llvmpipe; lifecycle explicitly
set its own 1600x1200 viewport. Actual Art framebuffer captures are retained.
Direct graphical audio warnings fell back to Dummy; the original Art runner
explicitly used Dummy. No script error, timeout or forced-exit pass is hidden.
There is no physical Windows/DPI/multi-monitor claim.

Early receipts bind commit/tree plus full local application delta and fixture
hash; they do not pretend then-uncommitted edits were in the committed tree.
Later receipts bind `c0eb6b554` with empty script/test delta. Parent combined
qualification needs a fresh native build after the material lane joins.

## Historical qualification and adverse evidence

Fresh GitHub metadata reports completed attempt-1 successes for
[#939 run 47509634601](https://github.com/techrote/cybersand/actions/runs/47509634601)
at selected `80e65761`,
[#944 run 47510902982](https://github.com/techrote/cybersand/actions/runs/47510902982)
at selected `933871a1`, and separate
[Art run 47551404609](https://github.com/techrote/cybersand/actions/runs/47551404609)
at `1ffe621e`. The PR's older prose still said the latter was running. Completed
metadata is new historical observation, not cumulative qualification.

The historical #944 evaluator claim identifies inner ZIP 97,327,944 bytes,
SHA-256 `884ae1880cdf29839e43ea859fa6efeab67913fda71e3256a0ac579eb355e518`,
artifact 15929189740; its body reports 1,634 immutable files and 129 natural-exit
cases / 18,984 checks. This lane retrieved public claim/run metadata, **not**
the original archive bytes. Counts/digest remain historical reported evidence,
not independent extraction or execution by this session.

Preserve original source-drift run 46972219577 and separate residual run
47526858432 at `8ed97a05b890ebc027ca23ec47bf3f30df163b36`: displayed panel
3/313 failures; sparse polygon 6,275 ms versus original <2,000 ms; network 7/567
failures; preparation 1/94 failure. Older 5,155 ms polygon, five network failures
and 2,459,897 us preparation gap remain adverse. New publication success does
not erase those failures or classify them as infrastructure. The failed list
experiment was not imported.

## Recovery, reproduction and pending admission

Raw logs/captures, commands, source/local-delta identities, runtime hashes,
fixture receipts, complete-response verification and retrieved metadata are in
the delivered `evidence/qualification/workbench-lane/` tree. Its SHA-256
inventory follows the last lane execution. Generated profiles, native payloads
and imports remain outside Git. `source-coverage.json` is the source comparison.

Each direct fixture needs a fresh XDG profile; use the authenticated engine:

```sh
env XDG_CONFIG_HOME="$profile/config" XDG_DATA_HOME="$profile/data" \
  XDG_CACHE_HOME="$profile/cache" "$godot" --headless --path godot \
  --script res://tests/test_live_scenario_receipts.gd
```

The original Art group sets its own isolated profile and original deadlines:

```sh
python3 tools/ci/run_art_workbench_final.py --godot "$godot" --project godot \
  --output "$fresh_output" --group preparation
python3 tools/ci/run_art_workbench_final.py --godot "$godot" --project godot \
  --output "$fresh_displayed_output" --group preparation --graphical
python3 tools/ci/test_creative_workflow_003.py
git diff --check
```

Parent owns final cumulative branch/build provenance, full docs/M11/retrieval/
repository gates and approved hosted Windows. This sparse lane excludes only
unchanged historical audit/history/image/research directories to bound disk
use; whole-repository checks use the parent's complete checkout, rather than
interpreting intentional sparse absence as source deletion.

Admission still requires the completed foundation and relevant five-feature
join, every product/build/docs input frozen, combined native/default-off/on and
application controls, full original session/creative/persistence/scientific
populations, fresh Windows evaluator build and independent extraction, separate
artifact-wrapper/inner-archive authentication, original cold90/graphical60
boundaries at fresh short/spaced paths/profiles, and bounded physical owner
evaluation of actual viewport/DPI/monitor/drawn-frame behavior. Old archives or
successful historical launches cannot qualify that source.

Narrow #939/#944 application/packaging corrections become source-superseded after
parent integration. Historical evidence, unclosed broader gates and remaining
Art residuals remain substantive. No PR/branch is closed, deleted, promoted
Ready or merged by this lane.

## Follow-up: source-derived prepared-admission coverage

Final-source readback exposed an apparatus assumption: the earlier observed
198 assertions were treated as a fixed acceptance count. The unchanged fixture
also produced 200 and 201, with natural exit zero and no assertion failures.
Its five terrain preparations deliberately check the frozen physical owner
after **every** sampled physics frame, stopping when ready within the original
60-frame bound. Their assertion count depends on actual progress. Eleven
admission observations also retain their original conditional native-lap checks.
Those successful process results do not erase the strict reader rejections.

The fixture now adds `PREPARED_ADMISSION_COVERAGE` beside its unchanged legacy
footer. It records actual counter deltas for 15 uniquely named phases, five
ordered request-serial/frame-count rows, and eleven native-lap presence rows.
No original assertion, predicate, workload, deadline or early-exit rule is
removed. The independent CI reader checks each phase's exact fixed count,
the original one-through-60 terrain sample bounds, and all eleven native-lap
checks present for complete qualification. The fixture retains its original
conditional checks; an absent observation prevents a complete reader pass. The
reader also verifies the equation:

`total assertions = 163 fixed assertions + sampled terrain frames + observed native-lap checks`.

This preserves the scientific and lifecycle checks while permitting their
actual bounded repetition. Accepting an arbitrary total range was rejected
because it could hide a missing fixed phase or a duplicate successful phase.
The additive fixture instrumentation and its reader can be removed together;
they change no production owner or simulation behavior.

Focused Linux development execution retained all 163 fixed assertions,
11 native-lap checks and 28 terrain samples (serials 11, 14, 15, 16 and 17:
6, 5, 6, 5 and 6). It reported **202 assertions, zero failures**, natural
exit zero in 20.10 seconds under the unchanged 3,940-second canonical outer
allowance. Exact fixture SHA-256 was
`2bb93b44cd8fb09b6b088bbf7313b8145a4c9b600af11c2a4a6f605bdce0b91e`.
The execution receipt binds lane `b5980731` plus its recorded local patch,
the same authenticated P5 development native and selected Rapier described
above, and fresh XDG directories. This is focused fixture validation, not
joined-native or Windows qualification. Its separate evidence directory is
`test_prepared_admission_diagnostics-headless-coverage-1`; the prior frozen
public evidence index and SHA-256 manifest remain unchanged.

The same final-source audit found that a local Art invocation omitted both
capture-directory environment variables, yielding 278 checks and no frames.
Seven original capture assertions therefore did not execute. Keep the required
285-check displayed population, supply a fresh capture directory, and rerun;
do not classify the missing graphical evidence as a legitimate count variant.
