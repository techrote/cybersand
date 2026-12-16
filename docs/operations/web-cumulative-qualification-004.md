---
title: Cumulative Web qualification and local refinement reconciliation
status: Current
document-kind: guide
scope: Experimental Web source integration, retained donor failures and resulting-source qualification and hosting gates
canonical-for: [web-cumulative-admission]
last-reviewed: 2026-12-16
related-documents: [web-desktop-post976-001.md, web-threading.md, owner-playthrough-refinement-001.md, github-development-and-release.md]
---

# WEB-CUMULATIVE-QUALIFICATION-AND-PUBLICATION-004 — Draft/HOLD

## Browser generator preview scheduling (2026-12-16, Draft/HOLD)

The browser starts with an 8 ms callback budget. Two consecutive gaps of
100 ms through 5 s from callback end to the next start allow 24 ms. A faster
frame, longer suspension or new attempt resets the streak. Existing cell,
step, phase and cancellation limits still apply. Atomic work can overrun.
Desktop scheduling, generated content, ownership and save formats are unchanged.
There is no new user control.

Exploratory Windows headless Chromium 141 SwiftShader Compatibility runs
used a diagnostic package overlay, separate from qualification. With the
original query and 512² preview, reverse-order pairs took 113.12/120.74 s
at 8 ms and 58.43/57.11 s at 24 ms. Adaptive runs took 60.88/59.29 s
before the suspension guard was added. All ten diagnostic reports including
query variants agreed on cells, raster and material counts. Input latency
and the unmodified browser matrix still need independent verification.

Windows Godot 4.7 stable headless, cfe3d46228c9 plus dialog and test
delta, comparison DLL artifact 16995937360, --quit-after 3600 --script
res://tests/test_web_generator_preview_budget.gd passed 73 checks. This
checks proposal equivalence, pacing and cancellation only. Keep the earlier
31/44 result and all original deadlines until a fresh source build runs.

Source integration, not qualified product delivery. No mainline merge, public deployment or hosting PR.

## Local refinement and Web reconciliation — 15 December 2026

The uncommitted `codex/admit-web` preparation preserves refinement parent
`a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726` and merges frozen Web source
`c2eca5ef0889b9ed1eb1d9f0bd1f1d01a919f1f9` with `--no-ff --no-commit`.
The branch HEAD and `MERGE_HEAD`, together with its staged changes, are the
recoverable local checkpoint. No commit, push, runtime publication or hosted
qualification is implied. The parent retains the creative and owner-refinement
lines; existing Tower 84/336 and 85/339 stops and the separate aircraft/Pelican
HOLD remain unchanged. No native solver source or numerical threshold changes.

Conflict resolutions preserve desktop file-location receipts alongside browser
downloads, native material gameplay alongside exact Web WASM identity, and
desktop seven-area expedition selection alongside browser three-area imported
checkpoint and profile isolation. Explicit imported-profile selection cannot
inherit a process-wide expedition flag. The browser launcher explicitly refuses
the seven-area expedition; its three-area checkpoint archive has not been
generalized. Desktop expedition remains available. The profile namespace
regression checks original desktop and both Web defaults, expedition separation
and explicit caller-selected paths; this pure adapter test is not browser
qualification. Browser mechanics/Rapier and external-provider processes remain
unavailable in the cellular evaluator.

The tracked portable class cache gains only the source-declared
`CyberWebPlatform`/`Node` entry. Both original Art jobs refused a modified cache;
the source-custody guard remains unchanged. Pinned headless import exits zero,
reports no script/compile errors and leaves that cache unchanged after this
predictable declaration is added; neither a dirty-cache exemption
nor a broad generated-source exclusion is introduced.

All 21 missing Web matrix capacities receive an explicit `max-parallel: 4` under
the existing 1–8 policy. Every original matrix member, assertion, process budget,
failure and artifact path is retained. The cumulative workflow accepts the exact
`codex/admit-web` ref only on manual dispatch, alongside its original marked
candidate push/manual route. Both build profiles still compile and seal the
actual checkout; source, tree, profile, native and archive identity gates remain.
The existing GEN006, STRATA and Linux/Windows Material apparatus also register
`codex/admit-web` and `codex/admit-wave` as additional exact manual-only refs. Material's evaluator
allowlist matches its workflow guards and retains its donor request and actual
source/ref/run/attempt checks. This enables fresh scoped qualification of the
joined source, without claiming browser acceptance of the new Material gallery
or optional native hierarchy from the original browser scenario population.
The owner-refinement workflow and its shared custody helper register the same
two manual-only refs. The original owner and `codex/admit-refinement` routes keep
their prior support; donor push triggers remain unchanged. Its `mode=build`
requirement, actual workflow/ref/run/attempt and compiled-input checks remain.
The changed helper `tools/development_baseline010/common.py` belongs to that
producer's 241-input custody envelope: a fresh owner producer/source join is
required, even though native C++ and existing runtime bytes are unchanged. The
retained `aca6e7e99` producer is not relabelled to this integration.
After a reviewed commit, qualification uses the existing
`web-cumulative-qualification-004.yml` workflow with `ref=codex/admit-web` and its
exact committed head. This preparation does not dispatch it.

The original source now has terminal evidence in
[run 49186113163](https://github.com/techrote/cybersand/actions/runs/49186113163):
contracts, both builds, staging and 24 staged-editor adapters pass. Both Firefox
functional and creative groups, Firefox Compatibility paired ordinary workloads,
and both Threaded STRATA groups pass. Compatibility persistence and STRATA,
Threaded Firefox transfer/adversarial persistence, and further Chromium groups
retain failures. Chromium Compatibility creative stopped before browser install
on an unrelated Microsoft apt repository HTTP403; it is an infrastructure failure,
not an application result. Raw Compatibility persistence shows unfinished
checkpoint publication and a 37,064.78 ms main frame; raw Compatibility STRATA
shows all three decorative owners ready after the original 30-second post-click
frame-progress witness failed, with a 33,717 ms maximum frame. Neither observation
justifies a timeout change, a lost-edit/data-loss conclusion or a product pass.

Both sealed evaluators were independently read without launching: Compatibility
artifact 16705639004 contains portable ZIP SHA256
`70da0d91550a78e2327902e9321b443ae8bc5282965722815ad16d92fde6c3ef`;
Threaded artifact 16706214308 contains ZIP SHA256
`0a19e8b3ad107218ecd0235a4a9472a0ebf020e63ac814ea987550af3715658c`.
All 29 sealed members per profile match their inventories and original
commit/tree/profile. These intact predecessor evaluators do not qualify this
reconciliation. Fresh resulting-source browser, repository/Ready and applicable
scoped gates remain mandatory. Hosted software-renderer observations do not
establish owner GPU performance. Product admission and hosting remain HOLD.

### Local validation and remaining gate — 15 December 2026

Validation uses PowerShell 7.7.0, Python 3.13.16, Node 24.20.0 and official Godot
`4.7.stable.official.5b4e0cb0f` console SHA256
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`.
`APPDATA` and `LOCALAPPDATA` are scoped to the separate local assessment directory;
the engine's retained package is read only. The unchanged executed native DLL is
SHA256 `de381ab130b45c82b7479b7bbf9fa5e21aaa23eb9372943294007d13bad8995f`,
published from native source/build `aca6e7e9927d6b354353634f4ebdf5a278b2ebb6`.
The repository audit validates its inputs against this source; Linux runtime
identity is also checked, without Linux runtime execution. LFS files were already
materialized on entry; no dependency hydration or native/Web build occurs here.

- `python tools/ci/check_docs.py`, `check_repository.py`,
  `check_m11_consistency.py` and `check_ci_provider_policy.py`: pass. M11 remains
  the historical integrity gate, not current runtime acceptance.
- Scheduling-policy and workflow-inventory suites: 16 and 11 pass. Parsed YAML
  comparison retains every workflow value outside the 21 capacity additions and
  exact cumulative entry registration; the two entry guards pass 96 combinations
  of repository, ref, event and marked commit message.
- Three original Node contract files: 15 pass. The Python Web suite has 53 passes
  and one retained local environment error: Windows denies creation of the real
  symlink used by `test_preview_headers_mime_and_path_boundary` (WinError1314).
  Its assertion remains unchanged. An initial shell hash fixture failure used
  Windows locale decoding for UTF-8 HTML/JavaScript; its two reads now explicitly
  use UTF-8 and all five shell tests pass, preserving exact original hash checks.
- Material evaluator/persistence contract suites: 14 pass, including actual
  workflow/manual-source guards and adversarial request/ref/run identity cases.
- Owner qualification suite: 5 pass, including all five actual workflow guards,
  original routes, manual-only Web/Wave routing and mandatory fresh producer
  requests. Baseline custody retains 7/8 passes; the existing Windows ZIP
  backslash fixture fails because Python normalizes that member before the
  extractor sees it. Its original predicate and failure remain unchanged.
- `--headless --editor --path godot --quit` plus eight separate
  `--headless --path godot --script res://tests/<case>.gd` processes: 323 checks,
  zero failures. Cases are `test_persistent_profile_namespaces`,
  `test_web_native_identity`, `test_web_persistent_storage`,
  `test_web_authored_file_transport`, `test_web_profile_archive`,
  `test_web_observer_coordinates`, `test_web_strata_presentation_contract` and
  `test_feature_launcher`. Each retains its fixture inputs/worker controls. No
  external timeout was added to these finite local checks; browser and campaign
  deadlines are unchanged. Logs remain in the separate assessment directory.
- Frozen lexical retrieval: 20/33 canonical hits at rank one, 31/33 within five,
  MRR 0.7333. Additive Web questions: 4/5 at rank one, 5/5 within five, MRR 0.9.
  Original four Web questions remain unchanged; retrieval is not answer or
  application acceptance.

Fresh committed-source native/Web builds where applicable, full Ready execution,
both browser matrices, admitted creative scoped checks and actual owner/hosting
decisions remain separate. Existing failures are not waived by these local checks.

## Download failure custody correction — 15 December 2026

Current local harness-only delta is based on recoverable `codex/admit-web`
checkpoint `4fd4bdab30e05c8d6b640226f5560fb7759e41a9`, tree
`0c812324726d698a38764d5b2566d490a7747ca6`; no runtime, native source,
workflow, package, dependency, presentation or user control changes. The
uncommitted paths are the two scenario modules, new download diagnostic helper
and its Node test, `browser_smoke.mjs` source/failure custody, this guide and its
additive retrieval question/index route. The earlier retrieval questions remain
unchanged.
This is not a new browser result or an application publication.

Exact-source [run 49429646199](https://github.com/techrote/cybersand/actions/runs/49429646199)
completed failure on 2026-12-15 at 02:04:29 UTC, with 11 successful and 10 failed
jobs. Both builds/seals/static staging and contracts pass. Original candidate
cases pass 27/44: Firefox Compatibility 10/11, Firefox Threaded 8/11,
Chromium Compatibility 4/11 and Chromium Threaded 5/11. Both browsers' paired
predecessor/candidate workloads pass all 37 checks per execution; Firefox
Compatibility's separate IDBFS scratch passes 14 checks. These partial results
retain HOLD; no owner-GPU performance, complete profile qualification or hosting
acceptance follows. All 18 browser evidence archives were independently checked
against their GitHub outer SHA256 digests; 49 original report files and raw
case/process logs remain under the external assessment's
`Consolidation-001/1028-web-diagnosis` directory, with `receipt-index.json` and
`final-findings.md`. Earlier failures above remain unchanged.

Both Chromium Materials cases complete 15 checks, including active source-bound
native density on the same World/generation, before their original 30-second
named-profile download event wait expires. Threaded STRATA reaches its restored
four-plane state and 25 checks at 891.691 seconds, then its re-download event
expires with only 8.246 seconds left in the original 900-second route. Exact
canonical restored-byte equality and final capture were not reached there.
The event promise could reject unhandled while the awaited ordinary UI click
was still discovering/scrolling/acknowledging its control. Node terminated before
the outer failure handler, leaving those three original reports `running`;
their nonzero process/case receipts remain failures, not passes.

Current `tools/web/download_click_diagnostics.mjs::downloadWithClick` attaches
handlers immediately to both promises, keeping the same bounded event wait
before the same single real click. It requires both acknowledgements, preserves
the actual first error object/stack and observes later rejection safely. Finite
scenario attempts report the original timeout plus event/click elapsed phases,
completion or pending status and bounded error strings. No browser evaluation,
retry, replacement input, timer extension or byte-validation shortcut occurs in
this helper. Both original scenario call sites retain their exact timeout
options, `saveAs`, envelope/checksum/identity/import assertions and downstream
canonical byte equality. `browser_smoke.mjs` hashes/copies the helper with its
other harness sources and writes the original failed status/error before
fallible snapshot/capture. Later diagnostics cannot convert failure to success;
an in-flight click can remain pending at failure, with any observed settlement
recorded separately.

This corrects evidence custody only. Actual click delivery and the reason the
download was not observed within the original budget remain unproved. Firefox
Compatibility's distinct 60-second rear-edit timing failure, Threaded transfer
exhaustion, original two-live-VM refusal failure and all incomplete Chromium
readiness/capture routes remain open. Preserve every original deadline and
predicate. Native ownership/lifetime, production interfaces, capacity, ADRs,
roadmap and user controls are unaffected; this existing canonical guide and its
retrieval route remain the sole owner of this narrow harness correction.

Local verification uses synthetic deferred event/click promises with
`node --unhandled-rejections=strict --test tools/web/test_download_click_diagnostics.mjs`.
Six controls require unchanged event options/start order, both acknowledgements,
original error identity, safe later rejection in either order, synchronous
page-close refusal and durable failure before fallible browser diagnostics.
These are Node harness controls, not real-browser execution; fresh source-bound
browser qualification and the original product gates remain mandatory.

Validation on Windows with Node 24.20.0 and Python 3.13.16: the six new controls
and 15 existing shell/material-picker/contender Node controls pass under strict
unhandled-rejection handling. `unittest discover -s tools/web` with
`-p test_build_web.py` and `-p test_cumulative_static_staging.py` passes 17 and
one tests respectively. All three changed existing JavaScript modules pass
`node --check`; documentation, repository identity and historical M11 checks
pass, and `git diff --check` is clean. An additional DOM suite cannot load
because Playwright is absent in this checkout; no browser dependency was
installed and no browser was launched. The original frozen retrieval population
remains 20/33 at rank one, 31/33 within five, MRR 0.7333. The six additive Web
questions score 5/6 at rank one, 6/6 within five, MRR 0.9167; new `WEBPOST006`
retrieves this section first and its expected custody/failure facts are present.
These lexical outcomes do not establish application or answer acceptance.

## Recovery apparatus checkpoint — 15 December 2026

Draft PR [#1044](https://github.com/techrote/cybersand/pull/1044), branch
`codex/recover-web`, starts from clean source
`ac8337883f220b21208066b37f82ac8a7aef23a5`, tree
`0c8ff6b886c567b03a7b381e8b01d686bd7af400`. The current delta changes browser
apparatus and its documentation only. Native/Godot implementation, runtime
pins, ownership/lifetime, interfaces, capacities, ADRs, user controls and
production defaults are unaffected. This existing canonical guide, its additive
question set and retrieval index own the changed apparatus claim; the roadmap's
product HOLD and the previous evidence remain applicable.

The original [campaign 49626526053](https://github.com/techrote/cybersand/actions/runs/49626526053)
is adverse evidence, still running at this checkpoint. Both profile builds,
seals, staging and contracts pass. Five inspected browser evidence archives
(artifacts `16924551620`, `16924432914`, `16924226074`, `16923182105`,
`16922868916`) were downloaded into a separate local assessment directory and
independently checked against their GitHub outer SHA256 digests. This is raw
report inspection, not local browser execution or a new application pass.

Chromium Compatibility Materials completes 15 original checks. Its 30-second
download wait fails at 30,002.09 ms, while the ordinary click completes only at
38,704.06 ms after one required scroll moves Save named profile from y=924 to
y=728. The observed median RAF interval is 1,599.94 ms. This establishes that
the event budget can expire during control preparation; it does not establish
that a delivered activation failed to download. Compatibility Workbench also
retains an expired filechooser wait; Catalogue's supervisor terminates with the
last browser report still `running`. STRATA reaches exact canonical authored
byte restoration before final screenshot deadline exhaustion. Persistence and
adversarial opening exceed their existing readiness budgets; backup reaches its
restored record checks before final capture exhaustion. Firefox Threaded
transfer explicitly reports out of memory; its original simultaneous-VM
adversarial launcher predicate also fails. These are separate retained failures.

**Current apparatus correction:** `tools/web/control_click.mjs::prepareControlClick`
extracts the existing bounded ordinary canvas discovery/scroll path and returns
one activation action. At the affected authored-start, Materials, STRATA and
checkpoint file boundaries, preparation finishes before registering the original
30-second event wait (180 seconds for evolved checkpoint download), followed by
that one real click. Preparation remains inside the original 900/1200-second
route; event limits are recomputed from the remaining route budget. This is an
explicit correction to the event timer's scope: preparation is reported separately,
and the event wait covers activation and transport. It is not evidence that the
original pre-preparation event bound passed. No retry, second click, synthetic
application command, increased route deadline, reduced byte/identity predicate
or omitted final capture is introduced. Modern-feature clicks retain their
original subsequent-frame acknowledgement.

`download_click_diagnostics.mjs` applies the same immediate two-promise custody
to filechooser waits. A chooser/download and the click must both acknowledge;
either original error wins without an unhandled later rejection. The supervisor
now writes terminal failed status after its existing process deadline, retaining
the original partial report separately as `report-before-supervisor-timeout.json`.
Partial checks and identities remain unchanged. A killed case cannot remain a
misleading running browser report or become a pass.

Local Node controls require preparation before event registration, one real
activation, remaining-route clipping, the original event options and refusal of
fully clipped controls; earlier six rejection-custody controls remain unchanged.
Python controls preserve partial checks/source identity and the original failure
through supervisor termination, including an absent report. These synthetic
apparatus tests do not qualify actual download delivery, rendering performance,
Firefox transfer or either complete profile. Fresh exact-source hosted
qualification remains required, with original failures and product HOLD retained.

Validation on Windows x86-64, PowerShell 7.7.0, Python 3.13.16 and Node 24.20.0:
`node --unhandled-rejections=strict --test` across the shell, material identity,
contender, download custody and control preparation files passes 25 controls.
The Python Web population runs 56 tests: 55 pass and the unchanged real-symlink
fixture fails locally with Windows privilege error 1314. The two new supervisor
custody controls pass. Changed JavaScript passes `node --check`; Python compiles.
Documentation, current repository identity, historical M11 integrity, CI provider
policy and `git diff --check` pass. The frozen lexical retrieval population
retains 20/33 rank one, 31/33 within five and MRR 0.7333. The seven additive Web
questions score 6/7 rank one, 7/7 within five and MRR 0.9286; the new recovery
question retrieves this section first and its required scope/failure facts are
present. No dependency installation or local browser/native runtime execution
occurred. This local delta is recoverable from the named clean parent plus the
committed apparatus paths; the pushed checkpoint and hosted run are recorded
separately after creation.


### Focused file-admission diagnosis

The clean recovery apparatus checkpoint is
`c4fab7d0965cd31fbb77c942e94cbcc1eaa55f65`, tree
`c2752a9af7a3c25dc6079a382de9f5a22fd388ae`; its fresh full campaign is
[49638464714](https://github.com/techrote/cybersand/actions/runs/49638464714).
Contracts and both builds/seals pass. Both resulting portable archives were
independently read without execution: every one of the 30 sealed members per
profile matches the package manifest. Compatibility artifact `16925403424`
contains package SHA256 `b30bb3368defc75b235732e1488fabc18a22c37a32cd96b1a570cadaac8a0e04`;
Threaded artifact `16926653590` contains package SHA256
`18adb62bd1357d2b5dc08fb7a22ea4a8eb7c228d78987f680de71815d5a120a1`.
Both identities match the exact clean commit/tree and compiled native source.
The 2,250-entry Compatibility application-input comparison against `ac8337883f`
differs only in its two generated native-provenance JSON inputs. This establishes
unchanged Godot application inputs, not equivalent observed runtime outcomes.

The fresh Firefox Compatibility Materials case completes its original download,
runtime identity and reset predicates (18 checks), then its named-profile chooser
wait fails after 30 seconds. Its prepared real click and subsequent-frame
acknowledgement complete after 1,233.23 ms with roughly 749 seconds of route budget
left. The original screenshot confirms the enabled Load named profile control is
visible at the reported coordinates. No page or engine-console exception is
recorded. This failure cannot be attributed to event preparation consuming its
budget; neither a delivered native button signal nor browser chooser admission
is established by the existing read-only observer.

The optional `file_transport_observation` input on the existing retained-package
workflow enables `file_transport_observation.mjs`. Passive capture listeners and
a MutationObserver retain at most 128 records of trusted canvas clicks, file-input
creation, synthetic file-input clicks, change/cancel, browser activation and the
existing platform's pending/sequence/connectivity. They do not read file names,
contents or input values; they issue no chooser, click, application command or
state mutation. Listeners retire at capacity and report drops. The normal
qualification route leaves this instrumentation disabled. Instrumented receipts
identify its scope and source; its scheduling overhead is not ordinary performance
evidence. A DOM input request still does not prove native validator acceptance.

The retained-package workflow additionally accepts the exact cumulative producer
workflow alongside its original exact post976 producer. Repository, full source,
producer path, artifact name/head, sealed package/tree/profile and source-built
editor/native identity checks remain enforced. The two producer families have
distinct artifact prefixes; unknown workflows, wrong repositories/heads and
unsupported profiles refuse. This allows focused original 900-second cases on
already sealed cumulative bytes with a separately identified diagnostic harness.
It does not rebuild, relabel or qualify the full cumulative product. The earlier
full campaigns, original predicates and failures remain independent evidence.

Diagnostic delta validation uses the same Windows/Python/Node identities above:
26 strict Node controls pass, including passive event identity/capacity/privacy
and existing event/click acknowledgement controls. Python Web runs 58 controls:
57 pass and the unchanged real-symlink fixture retains local WinError 1314. Both
supported producer families and forged repository/head/workflow/profile refusals
pass. Both edited workflows parse and all embedded Python steps compile; provider
policy, documentation and historical M11 checks pass. No new local browser or
application runtime result is claimed by these synthetic tests.


### Chooser subscription hypothesis and isolated arm

The passive diagnostic harness `4891e9fbbb6e43afe4299c3ddb0cbf8beaa52d27`
runs the unchanged sealed `c4fab7d096` Materials case in
[campaign 49644262182](https://github.com/techrote/cybersand/actions/runs/49644262182).
Its Firefox Compatibility arm passes 23 checks, including actual native profile
reapplication. The Firefox Threaded arm fails at the original 30-second chooser
wait after 18 checks. In that failed arm, a synthetic file-input click occurs
with browser activation active, platform sequence 1, pending true and the input
connected; the trusted canvas click is also observed. No chooser event or change
arrives. This rules out a missing Godot button/file request for this witness;
it does not establish whether browser interception or native chooser admission
failed. The original one-click acknowledgement finishes in 926.37 ms.

Inspection of the installed pinned Playwright 1.56.1 client shows its first
`filechooser` listener initiates a subscription update without awaiting the
browser interception acknowledgement (`ChannelOwner::_updateSubscription`). A
prepared direct mouse click follows immediately. Interception readiness is a
hypothesis, not an established cause: a separate local blank-page Firefox probe
passes all eight original and eight early-subscription trials. That synthetic
probe uses the existing installation, not an application runtime or new dependency.

An optional `early_file_chooser_subscription` retained-workflow arm installs a
public observer before the first navigation. It never accepts a chooser, clicks
or retries. Every original action still requires its own bounded event wait,
one real click and complete byte/runtime validation. The observer retains bounded
counts and retires on teardown. The ordinary route keeps the arm disabled while
its effect is investigated. Any successful diagnostic must remain separate from
the original negative cases and from complete profile qualification. Source,
manifest, native/runtime identities and all original case budgets remain pinned.


The separately named `compare_file_chooser_subscription` arm runs only the exact
original Materials case, control first and early subscription second, on the
same hosted job/browser installation and same sealed application. Each execution
keeps its original 900-second case budget, native/byte predicates and independent
output/receipt. Any failed arm fails the paired job; no composite pass is created.
Other cases, multiple cases and ambiguous separate early selection refuse this
comparison. Fixed ordering and host/cache effects remain limitations. This is
apparatus-only diagnosis; the original full campaigns remain adverse evidence.


The optional `compatibility_gl_cpu_timing` retained-workflow route reuses the
existing [bounded WebGL CPU diagnostic](web-shader-specialization-strata-003.md)
for exactly one original Compatibility Materials or STRATA case. Other profiles
and cases refuse this arm. It times existing WebGL calls without adding GPU
queries or changing application/shader bytes, effects, resolution, case budgets
or capture predicates. It is separate from ordinary performance/qualification.
The unchanged Materials witnesses show paused native/process callbacks around
1–2 ms and bounded observer inspection around 6–22 ms, while Chromium RAF medians
grow to 2.2–4.1 seconds under hosted SwiftShader. Those sections have different
ages and exclude rendering; they cannot be summed into a causal frame account.
The new routing investigates that gap rather than extending the 900-second case.

## Selected chooser setup and terminal custody — 15 December 2026

**Current apparatus:** the ordinary harness installs the public chooser observer
before navigation. Explicit `CYBERSAND_WEB_EARLY_FILE_CHOOSER_SUBSCRIPTION=0`
retains the control for diagnosis; the retained workflow's setup toggle defaults
on. For the paired comparison, select comparison and explicitly disable separate
early selection. Each action still registers its own original event timeout
immediately before one prepared real click and requires its own chooser and
complete byte/native/runtime checks. No retry, direct input assignment, event
substitution or case-budget change is introduced. Teardown is saved after listener
retirement. This changes test setup, not the shipped application or its defaults.
The earlier default-off descriptions above retain their investigation scope.

In [same-host campaign 49647806027](https://github.com/techrote/cybersand/actions/runs/49647806027),
Compatibility Chromium's control reaches 18 checks then expires its 30-second
chooser wait at 30,002.20 ms, despite click acknowledgement at 8,837.32 ms. The
early arm receives the chooser at 6,351.56 ms and click acknowledgement at
8,469.83 ms, validates the original profile as a private draft (19 checks), then
fails at Apply when its original 900-second route expires. Both Firefox profiles
pass 23 checks in both control and early executions. Both Threaded Chromium arms
fail the initial 60-second screenshot before file work. The overall paired run
therefore remains failed, not a composite pass. Fixed ordering and host/cache
variation limit causal inference; the exact browser internals are not proved.

The selected setup follows the public [filechooser event API](https://playwright.dev/docs/api/class-filechooser)
and addresses the unacknowledged subscription setup visible in the
[pinned 1.56.1 client](https://github.com/microsoft/playwright/blob/v1.56.1/packages/playwright-core/src/client/channelOwner.ts).
A listener does not accept files or bypass the real UI. The failed passive-only
[49644262182](https://github.com/techrote/cybersand/actions/runs/49644262182)
(1/4 cases) and early-only
[49645854867](https://github.com/techrote/cybersand/actions/runs/49645854867)
(2/4 cases) remain separate. Early-only Threaded Chromium receives the chooser in
6,708.96 ms and reaches its private-draft predicate, then exhausts the same route
before Apply; Compatibility Chromium exhausts the route before the file boundary.
These partial observations do not establish a successful Chromium Materials case.

### Complete campaigns and retained failures

All 18 browser evidence archives per full campaign were independently read and
verified against their GitHub outer SHA256 digests. Candidate counts below
exclude the separately retained paired workloads and Compatibility IDBFS scratch.

| Exact application source / campaign | Firefox Compatibility | Firefox Threaded | Chromium Compatibility | Chromium Threaded | Candidate total |
| --- | --- | --- | --- | --- | --- |
| `ac8337883f` / [49626526053](https://github.com/techrote/cybersand/actions/runs/49626526053) | 11/11 | 9/11 | 4/11 | 2/11 | 26/44 |
| `c4fab7d096` / [49638464714](https://github.com/techrote/cybersand/actions/runs/49638464714) | 8/11 | 8/11 | 5/11 | 3/11 | 24/44 |

Both full campaigns fail. Both source-built profile builds/seals and contracts
pass in each. The predecessor full campaign's four paired workload executions
pass 37 checks each. The c4f Firefox pair passes 37 each; its Chromium predecessor
fails after 28, while the candidate exits after 31 with an unhandled filechooser
rejection during original-start restoration. No matched performance win follows.
Its nonzero case receipt remains failed even though the original browser report
was left running. All original reports/logs remain retained.

The workload download/restore boundary now uses the same bounded preparation and
immediate two-promise custody as the authored-start route. The Python supervisor
also records any nonzero browser-process exit as terminal failed status, retaining
the exact previous bytes in `report-before-process-exit.json`. Existing failures,
checks and source identity are preserved. An incomplete JSON report is retained
raw and marked unreadable; no checks or source identity are invented. This is
failure-record correction, not a new workload result or another process budget.

Native/Godot source, runtime pins, lifetime/ownership, capacities, production
controls/defaults and scientific gates are unchanged by this apparatus delta.
Firefox transfer OOM, persistence readiness, STRATA activation and software-renderer
capture/route failures remain separate HOLD gates. The three tracked portable
Godot bootstrap files remain unchanged by this lane; source reconciliation must
preserve them, including the Web platform registration. Fresh joined-source
qualification is required after any later runtime/cache integration.

This selected apparatus delta has recoverable clean parent `4114b13d2fa1fade3b523e59ea238745e47450fa`.
Validation uses Windows x86-64, PowerShell 7.7.0, Python 3.13.16 and Node 24.20.0:
27 strict Node controls pass. Python Web runs 61 tests: 60 pass and the unchanged
real-symlink fixture retains local WinError 1314. The four terminal-report tests
cover process exit, timeout, original error/identity retention and incomplete JSON.
Changed JavaScript parses and Python compiles; workflow YAML/Python, CI provider
and scheduling policy, documentation and historical M11 checks pass. The frozen
retrieval set retains 20/33 rank one and 31/33 within five, MRR 0.7348 (Q15 moves
from rank 5 to 4 after added documentation; questions are unchanged). The additive
Web set is 7/8 rank one and 8/8 within five, MRR 0.9375. Retrieval is not answer or
application acceptance. Local blank-page chooser probes use existing Playwright
1.56.1 / Firefox 142.0.1 revision 1495, executable SHA256
`0c4cd4c75fe248c58e642173d08705604cec8df8df5c0b0296474a986dd87668`;
click and mouse-up probes each pass eight control and eight early trials. They
do not reproduce the application failure. No dependency was installed and no
local native/Godot application runtime was executed in this recovery lane.


### Bounded GL observation outcome

The Compatibility-only [GL diagnostic 49650419208](https://github.com/techrote/cybersand/actions/runs/49650419208)
on harness `4114b13d2f` and the unchanged sealed c4f application completes failure:
Firefox passes 23 checks in 190.309 seconds; Chromium reaches the original native
profile reapplication at 859.405 seconds, then exhausts the original route on
normal launcher return (19 checks). Its actual chooser is observed in 6,271.05 ms.
The complete case remains failed. No final navigation/capture gate is omitted.

Firefox's cold pre-reload observation contains 33,458 ms total synchronous
`getProgramParameter` wall time, maximum 27,056 ms at LINK_STATUS. Chromium's
corresponding program-query total is only 40.07 ms (maximum 5.67 ms), despite a
roughly 2,017 ms median RAF interval later in the Materials panel. Chromium's
largest timed calls are framebuffer-status checks: two later waits of 1,651.76
and 1,839.71 ms; all captured draw submissions total 39.63 ms over 63,159 calls.
This does not measure their GPU execution. Repeated program-link status waiting
does not account for the continuing Chromium multi-second RAF intervals in this
witness. Rendering, compositor/driver and uninstrumented engine work remain
unresolved; no GPU hotspot, owner-hardware performance or lossless rendering
correction is established. The original 900-second case and product HOLD remain.

## Threaded loader batching source join — 15 December 2026

The recovery branch integrates fix
`1e7c781df35dd97cb12a67e0172a704896fedbb0` from Claude's independent
`claude/web-firefox-oom-001` lane, based on the same c4f application. The original
[dated diagnosis and evidence](https://github.com/techrote/cybersand/blob/e0ca7fe8cd38076779ddf6defcb43343e0bd81a8/docs/audits/2026-12-15-web-firefox-threaded-loader-oom.md)
remain bound to `e0ca7fe8cd38076779ddf6defcb43343e0bd81a8`. Raw server logs/lab
records remain on that recoverable evidence branch; they are not copied into
this source checkpoint. No historical record is rewritten.

**Current build behavior:** `tools/build_web.py::batch_undefined_symbol_wrappers`
replaces exactly one pinned `reportUndefinedSymbols` body in the emitted Threaded
`index.js`. An unexpected source shape refuses the build. Instead of compiling
one tiny WebAssembly wrapper module for every unresolved JavaScript import in
every context, it builds one typed import/re-export module per context. It
reserves table slots in the original order, reuses a slot for aliased JavaScript
functions, keeps direct WebAssembly function entries and preserves GOT values.
The build receipt records the transform ID plus exported and transformed loader
SHA256 values; the complete transformed payload is sealed normally. This is a
modified emitted runtime, not an unmodified official `index.js` claim.

The toolchain/template pins, native source, native worker policy, Emscripten pool
of 32, Godot pool of 2, assertions, startup watchdog/admission rules, case budgets
and user controls are unchanged. `browser_startup.js` is unchanged: the earlier
pagehide/worker-retirement hypothesis was measured and rejected in the independent
lane, not shipped. Aircraft source is deliberately excluded from this join;
`.gdignore`, `extension_list.cfg` and `global_script_class_cache.cfg` retain all
three portable bootstrap inputs including `CyberWebPlatform`.

The local diagnosis counts about 357 JavaScript import wrappers across 33 contexts
per Threaded document, near a measured per-content-process Firefox wrapper-module
capacity. The roughly 2 GiB budget explanation is an inference; it is not process
RSS or an accepted platform limit. Exact transformed-package local probes change
owner-close/contender reload from exhaustion to readiness (three retained
probe-shaped successes), with original 4 running/28 unused pthread observations.
These are local headless diagnosis on a modified predecessor package, not a new
source-built evaluator or the hosted original gate. The independent raw evidence
retains corrected/withdrawn hypotheses and failed intermediate alias handling.

Review compared the replacement with the actual pinned loader from the retained
Threaded package. The added two Node-backed Python controls compare exact GOT
values, table slots, alias reuse, direct functions, void/int/double/i64 calls and
cache contents; five wrapper modules become one. Both controls and all 17 existing
build controls pass locally. Complete source-built Firefox and Chromium Threaded
runtime/persistence/STRATA execution remains mandatory. The original two-live-VM
adversarial requirement is not reclassified by an improved memory outcome or by
the existing pre-engine refusal. Product, Ready/merge and hosting remain HOLD.

## Source-built batching checkpoint — 15 December 2026

[Fresh full campaign 49657097978](https://github.com/techrote/cybersand/actions/runs/49657097978)
executes clean source `c6b2c1e616407b3d5d8dfff7bbb7e4d947ec6e57`, tree
`a9594bfaab3424e7d6e7292fb7359b1acebf8a8b`. Both builds and hosted Ubuntu
contracts pass: 63 Python controls and 27 strict Node controls. The earlier local
Windows symlink-creation privilege limitation does not occur on that CI host.
The full campaign completes **failure: 32/44 original candidate cases**. All 18
browser artifact outer digests are independently verified. All 44 candidate
reports match that exact source/tree/profile and are terminal; the four separate
matched workload reports are also terminal. No partial report is counted as a pass.

| Browser | Compatibility | Threaded |
|---|---:|---:|
| Windows Firefox | 10/11 | 9/11 |
| Linux Chromium | 8/11 | 5/11 |

All 12 offline Art, Generator and Materials executions pass. Each Materials
case retains all 23 original checks, including private import, native effective
configuration and final ordinary launcher return/capture. Both predecessor and
candidate ordinary workload executions pass all 37 checks on each browser
(four executions, outside the 44-case census). This closes the retained late
original-start restoration chooser failure in the tested workload execution;
it does not transfer performance acceptance. The earlier 26/44 and 24/44
campaigns and every focused negative remain retained.

The pinned Playwright 1.56.1 apparatus executes Firefox 142.0.1 headed on
Windows and Chromium 141.0.7390.37 headless on Linux, both at 1600 by 1000.
Firefox observes Microsoft Basic Render Driver ANGLE; Chromium requests and
observes hosted SwiftShader. These are software-rendered CI witnesses, not owner
GPU acceptance. The ordinary Workbench worker predicates report one cellular
worker for Compatibility and four for Threaded in both browsers. Original
900/1200-second route budgets, per-operation bounds and frame/capture predicates
remain.

Both portable package downloads were independently checked against GitHub's
outer artifact digest, the archive SHA256, every one of the 29 payload manifest
members and all 29 `SHA256SUMS` entries. The digest-covered archive also contains
`SHA256SUMS` as its thirtieth file. Compatibility artifact `16935895247` seals
archive `362d632ae0b854f80906eba411e4bd8b5da36e78f09aa9911dfc813bfc78820d`
and native `f20af86c93e370ed9c4d068831c202111756313c4fa903977c25dbbc850ec930`.
Threaded artifact `16933929545` seals archive
`39d1cb03e650892edec82f36f3ba6dd18258faaf2f702d76089a808e47e72835`
and native `9bdf3872f49e1ef1008f5b74b970d23e3c97c1be9c92147f3c02c9fb2a82f487`.
Its receipt and actual loader bytes agree on transformed `index.js`
`83895ecc2a270b746dd6abf5528ede5b6d612f34bab426ba18701ece8667f6b6`,
from exported `878c9ae7fb3c27ce886faea8da0670dc1a97fb93930fac4b433a1bb56e662d3a`.
Compatibility records no loader transform. Comparing the 2,250 application
inputs with the retained c4f source finds only the two generated runtime
provenance files changed; no native or Godot application source was imported.

The source-built Windows Firefox Threaded runtime probe in
[artifact 16935614954](https://github.com/techrote/cybersand/actions/runs/49657097978/artifacts/16935614954)
passes all 13 original checks in 290.151 seconds, with no page errors. Immediate
transfer after closing the owner document reaches acknowledged ready in 19.329
seconds; same-tab reload in 19.209 seconds; explicit recovery after the real
withheld-engine watchdog in 19.370 seconds. Each retains the original 180-second
startup watchdog and observes four running plus 28 unused pthread entries.
The earlier exact-source OOM remains a negative historical witness. This new
receipt establishes these startup transitions on this hosted source/profile;
it does not establish simultaneous native profile ownership or hardware parity.

Firefox Threaded's separate original two-live-VM adversarial case still fails:
the contender reaches pre-engine `busy` in eight milliseconds, creates no worker
and never reaches the required launcher within its unchanged 120-second wait.
Both Firefox profiles separately fail ordinary persistence's initial 90-second
open wait. Later ready state in failure diagnostics does not satisfy an expired
gate. Their evolved checkpoint backup cases pass all 29 checks. Startup admission,
persistent storage semantics and all these original gates remain unchanged.

Chromium Compatibility's complete Art, Generator and Materials cases pass;
Materials retains all 23 checks and completes in 591.452 seconds. Its STRATA case
reaches exact native original-envelope integrity, then exhausts the original
900-second route opening Layers. Its catalogue process exceeds the unchanged
960-second supervisor bound after 24 partial checks. The exact raw report is
retained separately as `report-before-supervisor-timeout.json` (status `running`);
the authoritative report is terminal `failed`. No partial report is qualified.
Chromium Threaded's [creative receipt](https://github.com/techrote/cybersand/actions/runs/49657097978/artifacts/16942555519)
likewise passes all three cases; Materials completes in 799.327 seconds. Its
[runtime group](https://github.com/techrote/cybersand/actions/runs/49657097978/artifacts/16939898722)
passes the seven-check startup probe and 21-check Workbench case. Ordinary
persistence expires its 90-second open wait. Evolved backup reaches 27 checks,
then expires the original route returning to the launcher. The contender does
not reach its required launcher within 120 seconds; the bounded terminal
snapshot is unavailable and no runtime error is captured. Its cause remains
unresolved and is not attributed to Firefox's separate admission restriction.
Threaded [catalogue/shell](https://github.com/techrote/cybersand/actions/runs/49657097978/artifacts/16939395605)
and [STRATA](https://github.com/techrote/cybersand/actions/runs/49657097978/artifacts/16939286821)
all fail the initial 60-second Workbench screenshot before their scenario
assertions. Compatibility's separate backup expires the original 30-second
presentation acknowledgement on launcher return, rather than a file wait.
These account for all 12 failed candidate cases. No file event/byte predicate,
watchdog, route or screenshot bound is relaxed, and no failed return/capture is
omitted. Single hosted outcomes are not a renderer or owner-hardware guarantee.

**Disposition:** the emitted-loader correction is supported by the source-built
Firefox startup transitions and all original startup controls. Complete product
qualification remains HOLD for the distinct persistence, admission and hosted
rendering/readiness negatives. No speculative lifecycle or shader change is
selected from these receipts. Aircraft source is absent; all three portable
bootstrap files remain unchanged. No Ready promotion, merge, deployment or
hosting PR follows. This evidence follow-up changes documentation and an
inferential build comment only; the tested runtime remains the exact c6b2 source.

The follow-up documentation, historical M11 integrity, repository identity and
CI-provider checks pass locally. The frozen 33 retrieval questions remain
20/33 rank one and 31/33 within five, MRR 0.7348; the additive Web set now has nine
questions (8/9 rank one, 9/9 within five, MRR 0.9444). The new batching question is
additive and does not alter the frozen population. Retrieval is not answer
correctness or runtime qualification.

## Offscreen frame commit follow-up — 16 December 2026

This retained candidate was subsequently **Rejected for default adoption** by
the [native-identical competing-context investigation](#command-query-retention-and-persistent-first-draw--16-december-2026).
Current source restores the command query. The evidence below remains scoped
to its earlier candidate and does not establish current product qualification.

**Current candidate, not qualified delivery.** The next narrow campaign starts
from `d6ee56320ff7aee03df296d879ee987a8b000100` on `codex/recover-web`.
The c6b2 source-built 32/44 result above remains its own runtime receipt.
No shared-VM prototype, admission/default change, Aircraft join or desktop
application execution belongs to this follow-up. Original cases and bounds remain.

### Chromium stall attribution

The later controlled counterevidence rejects this section's cached-query remedy
for default adoption; command consumption is not guaranteed GPU completion.
See the [current correction](#command-query-retention-and-persistent-first-draw--16-december-2026).

Local headless Chromium 141.0.7390.37, Playwright 1.56.1, Windows x64 and hosted
SwiftShader flags reproduce continuous roughly 1.3-second tasks on the unchanged
sealed c6b2 Compatibility application. CDP CPU sampling locates the dominant wait
in Emscripten's `GL.blitOffscreenFramebuffer` during explicit frame commit:
`getParameter(3089)` queries `SCISSOR_TEST` before the blit. This is outside the
Main tick/observer timings. The earlier bounded GL observer did not wrap
`getParameter`, so its small program-query totals did not locate this stall.

Two control executions reach initial persistence ready in 63.034 and 71.764
seconds. Their CPU profiles attribute 83.242/98.118 and 90.477/109.254 sampled
seconds respectively to `getParameter`; the latter control directly times 185
SCISSOR_TEST queries at 115.396 seconds total over the complete diagnostic.
The prototype between them answers that one query with `isEnabled`, reaches ready
in 37.002 seconds and records 144 equivalent queries at 0.260 ms total. Its CPU
sample is predominantly idle (49.504/67.420 seconds). The first prototype attempt
fails the unchanged 30-second presentation selector before this feature; it is
retained as a negative and does not count as a successful startup observation.

These are instrumented diagnostic observations, not qualification or matched
hardware benchmarks. GPU-bound frame cadence and long screenshot completion
remain: removing the synchronous query does not prove faster GPU execution.
The profile's reported durable operation time also includes await/process-frame
pacing; it cannot be equated to IndexedDB transfer time. No storage acknowledgement
or profile checkpoint work is skipped.

The API values are equivalent boolean capability queries for live WebGL contexts:
[MDN getParameter](https://developer.mozilla.org/en-US/docs/Web/API/WebGLRenderingContext/getParameter)
and [isEnabled](https://developer.mozilla.org/en-US/docs/Web/API/WebGLRenderingContext/isEnabled).
[Chromium 141 source](https://github.com/chromium/chromium/blob/141.0.7390.37/third_party/blink/renderer/modules/webgl/webgl_rendering_context_base.cc)
routes the two queries through distinct underlying API paths. An independent
[Godot/Emscripten diagnosis](https://zenn.dev/wa_rp_studio/articles/godot4-web-getparameter-scissor?locale=en)
reports the same per-frame query location; the measurements above were collected
from this application's pinned payload. No external timing transfers to this app.

### Bounded emitted-loader correction

`tools/build_web.py::transform_web_loader` changes exactly the pinned offscreen
blitter's `getParameter(3089)` call to `isEnabled(3089)` in both profiles. It
refuses missing, duplicate or already changed source shape. It does not wrap
global WebGL methods, cache guessed state, omit a blit, alter scissor restoration,
remove effects, lower resolution, change shader/native source or change pools.
Threaded wrapper batching remains the first stage and is unchanged.

Both profiles now record a `cybersand-pinned-loader-chain-v1` receipt: actual
exported and final UTF-8 loader hashes plus each named stage's input/output
hash. Compatibility has one scissor-query stage; Threaded has batching followed
by that stage. The previous c6b2 single batching receipt remains historical.
No intermediate hash is presented as the final emitted loader.

Two new Python controls verify refusal and continuous byte identity across the
profile-specific chain, including non-ASCII and CRLF input. The separate
`test_frame_commit_scissor_dom.mjs` executes the actual emitted blitter and its
original query form on real WebGL2. It compares all 1,024 pixel bytes, scissor
enablement/box and framebuffer restoration for six state combinations. Local
Chromium 141.0.7390.37 and Firefox 142.0.1 each pass all six. These are independent
GL controls, not Godot case passes. The cumulative workflow runs them after the
original Compatibility functional cases in each browser, including when those
cases fail, and retains their separate receipt without changing the 44-case
population or omitting original gates.

Local diagnostic outputs remain outside Git under `web1044-evidence/followup-20261216`;
the retained driver SHA256 is `58faa11887eaa3a322f94e8e3bb5aff92ce316d638bd2bac88046d2be8626843`. It uses the real
control-preparation/presentation helpers, `Profiler.setSamplingInterval(1000)`,
starts CPU sampling before the feature click, and stops after readiness plus
30 seconds. The original 90-second open result is recorded separately; later
observations cannot satisfy that expired gate. No raw logs/profiles are committed.

Local documentation, historical M11, repository identity, provider/scheduling
policy and YAML/embedded-Python checks pass. The full Python Web suite passes
64/65, retaining the same Windows symlink-privilege error; all 27 strict Node
controls pass. The frozen retrieval population remains 20/33 rank one, 31/33
within five (MRR 0.7348); the separate additive Web set is 9/10 rank one and
10/10 within five (MRR 0.9500). These checks do not supply browser acceptance.

The unchanged original full browser matrix remains mandatory for the candidate.
Product, Ready/merge and hosting remain HOLD. Initial persistent presentation is
a separate source hypothesis under review; no bootstrap, clock, storage or native
constructor shortcut has been selected here.

## Pointer-ready launcher acknowledgement — 16 December 2026

This is a separate harness correction on top of the committed offscreen-query
candidate `b88d5d3df6e0b668a64c8224f57c922244f598a9` (tree
`e1a10508e5ca58bc2c105ebbd3d55cd533a24c33`). Its
[source-built full campaign](https://github.com/techrote/cybersand/actions/runs/49689880642)
is still pending. Both builds and hosted contracts pass. Independent portable
readback verifies the two outer/archive digests and all 29 payload members:
Compatibility artifact `16950791832`, archive
`8bd1227affe05f683cd2736f1e262a4f0e7fd58570a812c846ea3d6f5fe64a1e`,
final loader `8a7f6d47ba70f899036d1a9cff9a65e7d9701dc91cd098dbda136fc5569558c3`;
Threaded artifact `16950911594`, archive
`78f3ffedffe9304d9bdd57507cdbb37088773a131629fffb80422d6e8f2018a8`,
final loader `3033e1beafcbda9e8a9ce31e1a15840feec792172d388f3af31c268719c98639`.
Every transform stage binds continuously to those actual bytes. The source-built
Windows Firefox functional artifact `16951620787` passes both original cases
and the separate six-case real GL control. No complete candidate count is claimed.

A focused local Firefox 142.0.1 headless reproducer observes the original native
launcher scene/frames condition becoming true while startup remains nonterminal
`preparing`. Six fast-RAF trials each send the original single pointer action to
Godot's `status-splash`, not the canvas, then expire the original 30-second
presentation wait. Passive pointer records retain the actual target and startup
phase. Six trials using explicit startup acknowledgement and a canvas hit test
instead select the intended presentation with one pointer activation each.
These reproduce a possible entry race; they are not full application cases.

**Polling limitation:** the fast reproducer is not the production 250 ms wait.
With production polling retained, three original-predicate and three strengthened
trials all succeed locally. That control is non-discriminating. These results do
not establish that this race caused the earlier hosted selector failures, and
no such failures are reclassified. The local renderer reports NVIDIA GTX 980
ANGLE, rather than the hosted Windows Basic Render Driver.

`browser_entry_readiness.mjs::ordinaryBrowserEntryReady` now requires the same
scene and more than four engine frames, the existing startup API's terminal
`ready` acknowledgement when that API is present, and a pointer-reachable canvas.
Legacy packages without that API still require the native scene and reachable
canvas. It neither focuses the canvas programmatically nor retries a click.
Cold entry, actual persistence/warm reloads, imported-profile bookmark reload,
fresh adversarial contenders and the optional render diagnostic share the
predicate. Each retains its original 90, 120 or 180-second bound, original
250 ms polling and any existing outer wrapper. Ordinary scene returns and the
runtime probe's deliberate busy/refusal checks remain unchanged. No product
admission rule, startup watchdog, scenario assertion or byte check changes.

Three Node controls cover early native publication, splash occlusion, ready
acknowledgement, refusal states and legacy/source scene behavior. The helper is
included in harness-source hashes, and render diagnostics record its separate
hash. Cold/warm entry timing now includes the existing UI acknowledgement;
older native-publication timings retain their original scope.

Local verification passes all 30 strict Node controls, documentation, historical
M11, repository identity and provider/scheduling policies. The frozen 33-query
metrics remain 20/33 rank one, 31/33 within five (MRR 0.7348); the additive Web
set has 11 questions, all within the first result. Retrieval is not application
acceptance.

The retained-package workflow can re-execute the unchanged b88 application with
this separately identified committed harness. That neither rebuilds nor relabels
the sealed application. Product qualification remains HOLD; original attempts,
the 32/44 predecessor result and every failed diagnostic remain separate.

## Browser save receipt interception — 16 December 2026

The [focused retained campaign](https://github.com/techrote/cybersand/actions/runs/49693394053)
passes all eight original persistence and persistent-backup cases across Firefox
and Chromium, Compatibility and Threaded. Its application remains sealed source
`b88d5d3df6e0b668a64c8224f57c922244f598a9`, tree
`e1a10508e5ca58bc2c105ebbd3d55cd533a24c33`; its separately identified harness is
`bd30d8c0aa646f0b1ec5e80cb97c0b02174aa829`. This is not the full 44-case matrix.
Original 90/180-second opening bounds, real reload, native checkpoint identities,
checksum refusal, independent imported copy and acknowledged durable saves remain.
All four outer artifact digests were independently read back and verified:

| Browser/profile | Artifact | Outer SHA-256 |
| --- | --- | --- |
| Firefox Compatibility | `16953035037` | `4392e7a987060fe0f9db5e64b4f1a2b426c770221d58d52ed841f36a970c8ac3` |
| Firefox Threaded | `16951553414` | `55076e0a8b0926892ee9df89d319866f244c5e920f422696131b014382f3f3f2` |
| Chromium Compatibility | `16952576453` | `9fe6f3de0b235bbec29f6280ccbf7ddd6081359c9e2f2b7ff3d4ceaae3239b37` |
| Chromium Threaded | `16951564607` | `59a1deb46cc41b8a0fe3769c890d74f526d82cc91c4485e863c37aedb222dcd9` |

The original b88 source-built matrix separately reaches a reproducible Chromium
failure after the authored-start download: native paint and the real download
pass, but the next Play/Pause activation leaves both owners paused until its
unchanged 60-second wait expires. Process frames advance and the native World
remains healthy. Compatibility and Threaded functional cases share that failure;
their source-bound negative reports remain unchanged.

A headless Chromium 141.0.7390.37 SwiftShader control using the sealed b88
Compatibility package reproduces this first-click failure. A later identical
pointer activation succeeds. Browser pointer down/up reach the focused canvas;
there is no intervening browser blur. A separate frame-wait diagnostic succeeds,
but no delay, retry or alternative activation was added to qualification.

To identify the recipient, an explicitly modified local diagnostic PCK adds a
bounded passive Godot input observer. Its builder verifies all 2,102 original PCK
member MD5s and records the base/new SHA-256 plus each remap, class-cache and
observer-source delta. This is not a sealed application or qualification result.
The actual failing down/up at `(154,29)` in engine frame 92 hover
`ExportPathActions/.../OpenContainingFolder`, not Play/Pause. The newly visible
receipt occupies `(20,16,189,52)` before deferred container sorting. After sorting,
it occupies `(20,278,1560,78)` and the same pointer reaches Play/Pause. The folder
control is disabled in Web. This establishes a product layout/input interception,
rather than a missing native progress acknowledgement or browser focus loss.
Initial probe setup failures and a raw-script class-cache binding failure are
retained and excluded from this causal witness.

`shared_workbench.gd::save_setup` now retains the filesystem-location receipt for
desktop saves and omits it for Web authored saves. Web keeps the same authored
file write, success/refusal messages, browser download, bytes and event custody.
The virtual `user://` location is not the user's downloaded host file. No generic
receipt, persistent controller, native owner, shader, startup admission or timeout
changes. The original ordinary download→single Play/Pause→native progress path
remains the regression; an additional check after its acknowledgement requires
the absence of desktop filesystem actions.

The diagnostic candidate retains the same passive observer and routes the exact
working `shared_workbench.gd` source through an explicit additional PCK remap.
Its first Play down/up in frame 90 reach the actual Play button with no receipt
present; both owners resume within 3.5 seconds of the real click. There is no
inserted frame wait, extra click or engine/browser error. These modified-package
results establish the narrow correction, not source-built application acceptance.
The baseline PCK is
`64e53df51ccb0fb4d0d8a321a5392a332f9505c92c0133aa6ba0cd98e7801aae`;
observer control PCK
`4c7c30960c245a0bd6f33fe86b10c2410a8bf22063c0bc2232a45f33f3fc03da`;
observer-plus-candidate PCK
`6ada92afa9d4dbb8bd896d986f76c41ad5ba78a51499fead9afef8c997b52361`.
The tested working script is
`fd1ff8e8fb6f93c85096ff7be9f81ff393f49773022ba1e989c0d53657417012`,
on recoverable checkpoint `bd30d8c0aa646f0b1ec5e80cb97c0b02174aa829`.
Local command is `node download-resume.mjs <output-label> diagnostic-candidate`,
900-second route scope, original 60-second resume observation. Raw receipts and
script copies remain under the owned `web1044-evidence/followup-20261216` directory;
no diagnostic PCK, observer or raw log is a production import.
Local verification passes 30 strict Node controls, browser-harness syntax,
documentation, historical M11, repository and provider/scheduling policies.
Python delivery controls pass 64/65 locally; the existing symlink-boundary case
cannot create a symlink under this Windows account (`WinError 1314`). It remains
unchanged and is required on hosted Linux. Frozen retrieval remains 20/33 rank
one, 31/33 within five, MRR 0.7348; all 12 additive Web questions rank first.
Manual source review retains the application/harness split, diagnostic deltas and
original failure qualifiers. Neither retrieval nor identity checks grant runtime
acceptance. All three tracked portable Godot bootstrap files remain unchanged.
Product acceptance remains HOLD pending fresh complete source-built qualification.

## Command-query retention and persistent first draw — 16 December 2026

Current [source-built eb532 first-draw evidence](#source-built-first-draw-checkpoint--16-december-2026)
passes all four persistence profiles with receipts for ready generation five and
both Chromium profiles' real two-tab runtime gates. The restored command query
still misses extended throughput/capture limits: **31/44, full Web HOLD**. Explicitly
modified local controls using the cached query with an explicit flush or with the
initial-draw guard still fail competing startup with identical tick-zero capsules.
These are separate identities and scopes. Original admission, all 44 cases, deadlines and coverage
remain unchanged; no shared VM, Ready, merge or deployment is selected.

The complete source-built [cd687 campaign](https://github.com/techrote/cybersand/actions/runs/49696954284)
is terminal **39/44**, not qualified: Firefox Compatibility 11/11, Firefox
Threaded 9/11, Chromium Compatibility 9/11 and Chromium Threaded 10/11.
All 18 browser artifact digests were verified and all 48 reports read, including
four separate matched-workload executions (37/37 each). All four STRATA cases
pass. The five ordinary failures remain: Firefox Threaded initial persistent
open at 90 seconds and its two-live-VM adversarial admission at 120 seconds;
both Chromium adversarial contenders at 120 seconds; Chromium Compatibility
Gen007 at 180 seconds. The last case advances private Colour preview to
39,936/262,144 cells while process frames advance; it is not a lost click.
The save-receipt correction passes the original authored-download/resume path
in both Chromium profiles. Both source builds, contracts and adapter witnesses
pass. These results supersede the pending status above without rewriting earlier
29/44, 32/44, focused 8/8 or predecessor failures.

**Rejected for default adoption:** cached `isEnabled(SCISSOR_TEST)` preserves
pixels but regresses competing-context startup. A local Chromium 141.0.7390.37
SwiftShader B/A/B diagnostic changes only the owner's emitted scissor query:
cached owners leave the contender at frame 1 beyond the original 120-second
wait; the command-query owner permits readiness in 50.836 seconds. To remove
native progress as a confound, both arms then use the same explicit diagnostic
`--persistent-start-paused` configuration. Their three native capsule SHA-256
and physical hashes are identical, tick zero, generation five. Cached fails
(196.791 seconds actual overrun, independent real 180-second watchdog);
command-query succeeds in 64.130 seconds. Both pages are visible/focused.
Those modified-package/configuration controls are not ordinary qualification.
Raw reports, CDP samples, harness copies and pinned Chromium source excerpts
remain in the owned `web1044-evidence/followup-20261216` evidence directory.

Pinned Chromium source routes this `getParameter` through GLES2 `GetBooleanv`
and command-consumption waiting; `isEnabled` uses cached client context state.
That is **not a guaranteed GPU-completion fence**. The contender spends wall
time in context creation and shader/program status queries while the owner
continues slowly; shader dispatch itself is short. This does not measure GPU
execution or establish a native-lock or out-of-memory cause. No explicit
application frames-in-flight limit was found in the inspected loader; browser
command-ring/compositor bounds still exist. A new GPU-fence or shared-VM design
is outside this correction.

**Current source:** `tools/build_web.py::transform_web_loader` restores the
original command query and preserves Threaded wrapper batching. Its fail-closed
`offscreen-scissor-command-query-preserved-v1` stage deliberately has identical
input/output bytes, in the continuous actual-export→stage→final SHA-256 chain.
Missing, duplicate or previously changed query shapes refuse. Separate real
WebGL controls compare six exact pixel/scissor/framebuffer cases for both
queries, using the actual emitted blitter; they cannot qualify progress.

Restoring the query also restores costly provisional rendering during persistent
profile construction. `Main::_advance_initial_workbench_presentation` now waits
on a default-false content hook. `PersistentAreasMain` overrides it only on Web
while its controller is absent/busy. Initial seed/restore Worlds still consume
and acknowledge every native installation; the first visible World waits until
the existing controller finishes durable cleanup. Ordinary Main and desktop
retain their old behavior, later operations do not re-arm initial hiding, and
the existing failure UI remains. No native owner, I/O order, IDB acknowledgement,
cleanup, worker capacity, shader/effect, viewport or timeout changes.

A same-command-query control submits provisional generation two while busy;
its held counterpart first submits final generation five after ready. Initial
open is 70.530 versus 15.663 seconds; completed screenshot is 103.547 versus
51.111 seconds. All three native capsules are identical: `a`
`9e44d427fe3af0ab2b5aeba6c57c0ef755ca0e1e45b7144ddb4815178a6b6e55`,
`b` `cd368d67105fe71d38c6d5d87a6c925896c245b879344de45d0a6c1ea9e6c128`,
`c` `ab7c76221e0f189d8590afa0d5d4476a098e6f8f75d430592e259ba249c01026`.
Both use the same 512-square world, 1600×1000 viewport, world rectangle
`[20,353,1560,631]`, glow/vapour, measured experimental ANGLE route and exact
palette/variant sources (`919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396`
and `0bff04c9526366ccb766aea540e8d0211837a0c8903a18a07c6f32a08fb09a3a`).
Control/held diagnostic PCK SHA-256 are
`fc8c84f591b21ca470fbbb178939eb06779fc83391519e5232a52c257b7d8ef4` and
`94a058f1dd218c3041db88f4524fecf4029f6392675fb00a9f248efb14f122f0`.
Actual production-script diagnostic PCK
`774a2ce119109db8e590c6969ef70844530176c5f6fc869b1c73737f75edf595`
opens in 13.213 seconds and captures by 35.540 seconds with the same capsules;
first submission/return are generation five, content pending false, frame 129.
Commands are `node persistent_draw_probe.mjs <variant> chromium <label>`,
original open bound 90 seconds and screenshot bound 60 seconds. These Windows
headless modified-PCK tests use pinned Godot 4.7 and an explicit paused-start
delta; raw remaps, source hashes and unsuccessful diagnostic setup attempts
are retained. They establish the targeted mechanism, not source-built acceptance.

`PersistentAreasController::status` adds Web-only `initial_presentation`, schema
`cybersand-web-initial-presentation-v1`, with a bounded one-shot submitted/returned
generation/frame/time/content-pending receipt. It describes CPU submission and
global post-draw return, **not GPU/display completion**. The ordinary browser
persistence regression, after its unchanged initial capture, additionally requires
both receipts to name the ready native generation with no content pending.
`web_platform.gd` and the STRATA geometry identity remain unchanged.

Checkpoint source is `cd68772651c152fb106fd6e1843cfdabf4eb5be3` plus the named
seven-file product/harness delta and this documentation reconciliation, then the
recoverable commit containing this section. Native C++ source inputs and all three
portable Godot bootstrap files are unchanged. Build provenance also tracks
`tools/build_web.py`, whose expected hash changes with the loader policy; the
source-built readback below distinguishes that builder input from C++ source. Aircraft mainline merge `ffb01837bbdfad9dcc831dac25c786fd5ec13f94`
is not joined; a future reconciliation must union its atmosphere and Web platform
bootstrap classes and run fresh source-matched qualification. No evidence transfers.

The documentation checklist maps this correction to the persistent-area subsystem,
Web threading runbook, status interface, handover, index, roadmap and additive
retrieval questions. ADR-015, native lifetime/storage contracts, configuration and
user controls require no new rule or setting. No admission, shader, shared-VM,
deadline or coverage relaxation is selected. Product remains **Draft/HOLD** pending
a fresh complete unchanged matrix.

Focused verification passes 30 strict Node controls, both pinned-loader identity
tests, browser/Python syntax and six real WebGL pixel/state cases in each browser
using restored loader SHA-256
`631bbecee5e5136b5f29ed7dedb31a5d022d65da4b639b6e52a48d0c5e3d3154`.
Documentation and historical M11 pass. Frozen retrieval remains 20/33 rank one,
31/33 within five, MRR 0.7348; all 14 additive Web questions rank first.
WEBPOST010 expected facts now explicitly distinguish the retained earlier
candidate from its rejection; its question wording and the frozen 33 are unchanged.
Manual review preserves platform, diagnostic/source-built and CPU/GPU qualifiers.
The existing local Python symlink case remains blocked by Windows privilege
(`WinError 1314`), with all other 64 delivery controls passing; hosted Linux must
run the unmodified complete suite. These checks do not grant runtime acceptance.

## Source-built first-draw checkpoint — 16 December 2026

Application `eb532dfc745b8227b4e01b889d4d316147f81e50`, tree
`0d8faf099cd166ceaf070a21be96472046f1d527`, is independently source-built in
[49709803360](https://github.com/techrote/cybersand/actions/runs/49709803360).
Both builds, all hosted delivery contracts (including the local Windows symlink
exception), and source-matched editor adapters pass. The full run is terminal
**FAILURE, 31/44 ordinary cases**. All 18 browser artifact digests and all 48
reports are independently read back. The four separately identified matched
workload executions each pass 37/37 (baseline `a88b7b18062135e12979887fb9cb937e4aab1728`
and candidate eb532, both browsers); no performance win is inferred. Both actual
Compatibility loader WebGL controls separately pass six pixel/state cases each.
No deployment, Ready or merge follows these results.

| Browser/profile | Ordinary cases passed | Retained ordinary failures |
|---|---:|---|
| Firefox Compatibility | 11/11 | None |
| Firefox Threaded | 9/11 | Layered-presentation frame acknowledgement; original two-live-VM admission |
| Chromium Compatibility | 5/11 | Catalogue, shell, Art, Gen007, Materials Lab and STRATA throughput/capture limits |
| Chromium Threaded | 6/11 | Catalogue and STRATA route exhaustion; Art/Gen007/Materials initial screenshot limits |

Runtime cases pass 19/20: every Workbench, persistence and backup case passes,
as do all startup probes and all three runtime-admitted profile exclusion/transfer
cases. The remaining original Firefox Threaded adversarial gate is not replaced
by its separate safe-refusal witness. Extended functional cases pass 5/8, creative
6/12 and STRATA 1/4. These populations sum to the unchanged 44 ordinary gates.

<details>
<summary>Verified browser artifact digests (18 archives)</summary>

The archives retain original reports, attempts, process logs and controls; no raw
runtime log is committed here. Each report names its application and harness inputs.

| Browser / profile / group | Artifact | SHA-256 |
|---|---|---|
| Chromium / compat / creative | `16962686531` | `c530c9d0e8c29056659eacbeec7bc50866f9b7fb726ffdeddb938a3aff1c4a14` |
| Chromium / compat / functional | `16960234732` | `41b33e74659eabd06f17df92536262e6da8a6e1afe87ed5ae59e9846a42c7b93` |
| Chromium / compat / paired-workloads | `16962679232` | `c9c1ec0f54342b1ab1eefd3a4d4837d5dda141c9665b9d155e54d8aab0e6eab9` |
| Chromium / compat / runtime | `16960149951` | `7211fea9dd9e3da98843894e940d62f19f1e570776793a33c2f4eafad3c1c7d5` |
| Chromium / compat / strata | `16960007863` | `165b56f2521431e7441360dd9265fd071a845803e643b2a97ee16ea87ea3f089` |
| Chromium / threaded / creative | `16962754382` | `d4b00ca3b9ca65ac4915a8b93b8725d9ec0a90d69ea85961c82f833c8457d8f5` |
| Chromium / threaded / functional | `16963033286` | `674ffe7cb1afabbf560d0650345a230876f3a4db5747f0b4d0d9cb5e31efbf89` |
| Chromium / threaded / runtime | `16963268582` | `6a9a6518c11ade2efa8c1944cc264fc37de2b8baf499632cc3686d62fca4c94e` |
| Chromium / threaded / strata | `16964145563` | `010817e3425f1804bda38658713ac0967b920d4bf691e358b47dea5767b6e9c3` |
| Firefox / compat / creative | `16960475219` | `9892fd3858e11036f9843a6fa6fffdc33836dd3a52825aab1808b3960c0f0193` |
| Firefox / compat / functional | `16959662119` | `c0826d8fd4c8dc442da176c39bdc570749d8c5563b9e9efd591c8eb4cecbaa0b` |
| Firefox / compat / paired-workloads | `16959723245` | `3c7981e1984e80d217d50d35da196bbefcc07a4abcfe0997bfd04e65bbc9c0e4` |
| Firefox / compat / runtime | `16960812165` | `46c30e7d7f9620879506dd5a1be93602b975525a94f69730f23fc3fa24adc481` |
| Firefox / compat / strata | `16960720250` | `4fee694dfdd34173acd3a1bfd1f3bc294bed11c4d3d5cfc1468617b13cf70a37` |
| Firefox / threaded / creative | `16961152458` | `15eedd0ba510d2ae1912950fbb9ab74c9a1b1cdb1b6fea05c7d203b52b5b1e47` |
| Firefox / threaded / functional | `16959972932` | `ac1e43bfc912276cff2b4bc893a034b2c14dc8c9b22d8909612467b0286fff8d` |
| Firefox / threaded / runtime | `16959914568` | `25d08f064771c282b56ea89fb793f338e0a23730f18096adf1914e5dc1171577` |
| Firefox / threaded / strata | `16961490028` | `0e5864f1fa0616d531afba44f3c7da2259d36c0d2d59b1e9ab61dcc11a9b72c4` |

</details>

| Sealed profile | Artifact | Outer artifact SHA-256 | Inner portable archive SHA-256 |
|---|---|---|---|
| Compatibility | `16959745940` | `59d8ba75915b0dfe75195f5baffb51b8ed8bb8bd56860f36f101d7d6ca41bd4e` | `a149187854964d33d05b7a969fa862c2721e9ef85712b716f62437d153eedc8c` |
| Threaded | `16958544091` | `24cc8e9f9e44fc30d47e824c323c53cd4b496d552a2283e0a81fe83c063c8cf9` | `bb8f3a5a86c155332dd80ece41e2cc6b7524e95040386b306bc8095642d78680` |

Readback verifies every one of 29 payloads and `SHA256SUMS` per archive, clean
source/tree/application identities, and inverse-replays every actual loader stage.
Compatibility final loader SHA-256 is
`631bbecee5e5136b5f29ed7dedb31a5d022d65da4b639b6e52a48d0c5e3d3154`;
Threaded is `83895ecc2a270b746dd6abf5528ede5b6d612f34bab426ba18701ece8667f6b6`.
Both retain the original query; the final preserved-query stage is byte-identical.
Threaded batching remains the preceding stage. Compared with b88, application
inputs differ only in `main.gd`, `persistent_areas_main.gd`,
`persistent_areas_controller.gd`, the retained `shared_workbench.gd` save fix and
two generated native provenance files.

**Identity correction:** an initial readback assertion expected the complete
`native_inputs` map to remain unchanged. That map also tracks `tools/build_web.py`.
The sole changed native-build input is this builder, verified against the exact
eb532 Git blob SHA-256
`8f5484fdac4b1ff6cfc748314be417cb051808fd1437eacd3d3705c484912ade`.
All C++ source inputs remain unchanged. Earlier shorthand about unchanged native
inputs must not erase this builder difference. Raw correction/readback receipts
remain with the verified archives; no source label or gate was substituted.

All four browser/profile combinations pass ordinary initial persistence,
acknowledged reload and independent backup restore. Firefox Threaded
startup/transfer is 13/13, ordinary Workbench
22/22, persistence 17/17 and backup 29/29. Its first-draw submission and return
are final generation five, content pending false, frame 187; the corresponding
Compatibility receipt is frame 215; Chromium Compatibility/Threaded receipts
are frames 133/138 respectively, also final generation five with no content pending.
These are actual source-built receipts,
within the original open/capture limits, rather than the earlier remapped-PCK
mechanism tests. Chromium Compatibility and Threaded each pass all five original runtime
cases, including the real profile exclusion and owner transfer scenario. This
does not replace extended UI, creative, STRATA or paired-workload gates.
The three stored initial capsule SHA-256/physical hashes in all four browser/profile
combinations exactly match the local tick-zero fixtures above.
This compares stored construction capsules, not later evolved live Worlds.

The retained Firefox Threaded adversarial negative is the original two-live-VM
gate: the second document reaches existing policy `busy`, engine invocation false,
zero observed workers. Its separate startup-refusal test cannot replace that gate.
The Threaded STRATA negative is the unchanged 30-second frame acknowledgement
after the real Layered presentation activation. No cause is assigned from that
timeout alone. Chromium Compatibility STRATA passes 25 checks and restores its
original scene at 899.903 seconds, then exhausts the 900-second route before the
later export. Catalogue reaches real native keyboard IDs; shell reaches healthy
F9 refusal. Both extended cases exhaust their original route/supervisor bounds.
Those progressing cases are distinct from a lost pointer event or native failure.

Compatibility creative cases also fail: Art reaches its late return-to-launcher
with the route exhausted; Gen007 verifies and installs the native 512-square map,
then its existing 60-second generated-world screenshot times out; Materials Lab
reaches profile import/reapply before route exhaustion. The Gen007 failure is
therefore distinct from cd687's unfinished private Colour preview. Faster private
packing does not establish a correction for this screenshot failure.
All three Threaded creative cases fail their existing 60-second initial Workbench
screenshot, before creative actions. Threaded catalogue reaches real native ID
132 before route exhaustion; its shell passes all 40 checks. Threaded STRATA
passes 24 checks including independent Play progression before its route expires
while restoring the original scene.

Two additional local controls reject cheap substitutes without a production edit.
Cached-query owner plus explicit nonblocking `gl.flush()` after the unchanged blit
still leaves its contender at frame one: the original 120-second wait fails,
returning at 194.098 seconds, and the existing 180-second startup watchdog expires.
The production first-draw guard, routed through its previously verified explicit
raw-script aliases in the b88 package, also cannot cure cached-query contention:
its owner first draws generation five with no content pending, yet the contender
times out at 195.046 seconds and remains at frame one. The latter is explicitly a
mixed diagnostic PCK, not the eb532 sealed application. Both owners retain exactly
the three tick-zero capsule SHA-256/physical hashes recorded above. Neither result
is a GPU timing, full-matrix result or permission to introduce shared-VM admission.
The frozen drivers/reports are `contender-startup-flush.mjs` and
`contender-startup-final-profile.mjs` under the owned evidence directory.

**Deferred research:** private preview packing remains outside production.
An explicitly modified PCK pair using the ordinary generator UI and native
Gen007 proposal completes within the original 180-second preview bound in
135.884 and 112.853 seconds. Source cells, all material counts and actual RGBA
pixels are identical: cell SHA-256
`5dc2667ec29775ad93c5bf5a90445d565c7fd931599259a89c5b437549be9fd2`,
pixel SHA-256 `4cac73b532f3662bc952cec792bb786a0147b4cdf62574a15c54227e3b4b8d45`.
Colour callbacks fall from 23 to nine; Native-plane callbacks remain 55 versus 54.
Most elapsed time lies between callbacks; measured body wall time is not GPU time.
Both proposals install into a healthy paused native owner, but this observer has
no installed full-state checksum, so full native-state equivalence is not claimed.
PCK SHA-256 are
`3dd1fc969bc1125dff32bad1329dfd3c4198f298d6ae9bdd57cfa67f3a937c8b` and
`d5427ec5b14ee7fee9d3e9e39fe016f43339e6d74f1fa0443952f739e1af8478`.
Both use the same explicit b88/native and cd687 script/remap deltas; their common
SharedWorkbench also contains the already committed save-receipt correction.
No claim of an otherwise untouched b88 application follows.

The helper passes exhaustive valid pair/chunk/odd-span byte controls and 14 actual
WASM microcases, but a rare all-pairs microcase is slower (0.87×). It retains
526,336 bytes of fixed caches and introduces bounded temporary counting arrays;
allocation outcomes and private counters after invalid-prefix refusal need further
coverage. No runtime allocation failure was demonstrated. The end-to-end gain is
useful research evidence, not a universal win or a selected recovery fix. Budgets,
shader/effect bytes, native generation and acceptance coverage remain unchanged.

**Decision: Draft/HOLD.** The initial persistent-draw guard is a verified narrow
presentation correction. Restoring the stock command query passes runtime
exclusion/transfer but does not qualify the cumulative application; it remains a
failed integration checkpoint, not an accepted release policy. Cached querying,
an explicit flush, and the initial-draw guard with cached querying do not supply
a complete competing-context correction either. Further work needs a separately
reviewed GPU dispatch/backpressure design, context-loss/teardown coverage and
source-matched single/two-context tests. None is selected here. Native authority,
file-event custody, admission, pool sizes, original deadlines and shader fidelity
remain fixed. The original Firefox Threaded two-live-VM acceptance conflict also
remains explicit. No shared-VM prototype, Aircraft join, merge, Ready or deployment.

Closure changes after eb532 are documentation and retrieval fixtures only; the
runtime identity remains the clean eb532 application, not the later documentation
commit. Documentation, historical M11 integrity, repository identity and diff
checks pass. Frozen retrieval remains 20/33 rank one, 31/33 within five, MRR 0.7348.
The 15 additive Web questions reach 14/15 rank one and 15/15 within five, MRR 0.9667;
WEBPOST014's first hit is the receipt interface and its canonical lifecycle answer
is second. Manual review verifies platform, native/CPU/GPU, modified-package versus
source-built, and Current versus retained-evidence qualifiers. WEBPOST015 adds the
newly discovered distinction between passing initial draw and failed cumulative
qualification; the frozen 33 questions are unchanged. Retrieval and identity do
not grant runtime or owner-hardware acceptance. Any future Aircraft reconciliation
requires its own source-matched builds and full gates.

## Source authority

These are retained source-join inputs, not a statement of current mainline HEAD.
The newer Aircraft mainline checkpoint is identified above and is not joined here.

- Main: `bd060b2c8da15a69c1f00b68fdb26e88c92591c5` (verified exact).
- #1011: `76de0ad7593b8326c0b4d45f146f2a355fbdd18d`; contains #1012 `48fccfa5875258a7e19b6197c4b7c7745da32c95` as ancestor. Do not duplicate reader changes.
- #1021: `bbea3a3eb822540e161be1e9e4b174b2f3e675dc`; source-built application `80d5c55998736affcb6ccff377518d4c2e5294ae`, tree `fb9df895e411389392870c951caf220de2628c58`. Selected rendering tree base plus two review-only files.
- #1022: `53c9eb7404eb46b0f5cd52efb48321f8ca660c65`; application `b0fb894f6191241d6168b9ce240874632bdc7b5e`. Select runtime shell/watchdog and corrected harness; retain refusal limitations.
- #1018: `699278e3da9cf9ba3798dc0efcd7bb1d3090f920`; preserve original immutable staging and functional evidence. New staging tool verifies explicit current source/tree/profile, sealed package and readback.
- Actual merge ancestry includes rendering, runtime and functional heads. Reader prerequisite is already ancestral. Deltas from #1011 overlap only browser_smoke.mjs: render timing instrumentation and runtime persistence scenario dispatch occupy distinct hunks. Preserve both. No additional native, material or desktop simulation donor.

## Exact predecessor evidence (not cumulative qualification)

Rendering [49181987406](https://github.com/techrote/cybersand/actions/runs/49181987406): both builds pass; Firefox compat Workbench passes, STRATA activation frame-progress fails; Firefox threaded original core passes; Chromium compat core passes (Workbench 360.196s, STRATA 801.657s hosted SwiftShader). Paired [49182307743](https://github.com/techrote/cybersand/actions/runs/49182307743): Firefox threaded later rear native revision predicate fails, Firefox compat fails. Firefox paired ordinary workload candidate passes (278.328s) but predecessor camera hash gate fails; no matched performance win.
Retain [16705113456](https://github.com/techrote/cybersand/actions/runs/49181987406/artifacts/16705113456), [16705220988](https://github.com/techrote/cybersand/actions/runs/49181987406/artifacts/16705220988), [16704343656](https://github.com/techrote/cybersand/actions/runs/49182307743/artifacts/16704343656), [16705151245](https://github.com/techrote/cybersand/actions/runs/49182307743/artifacts/16705151245), [16705710184](https://github.com/techrote/cybersand/actions/runs/49181987406/artifacts/16705710184). Logs inspected; underlying ZIP JSON not independently read in this API-only session.
Runtime [49168237528](https://github.com/techrote/cybersand/actions/runs/49168237528) and [49182242931](https://github.com/techrote/cybersand/actions/runs/49182242931): accumulated 18/20, Firefox compat 5/5, Firefox threaded 3/5, Chromium both 5/5. Orderly retirement [16705386198](https://github.com/techrote/cybersand/actions/runs/49182917973/artifacts/16705386198) fails no-engine-browser-console-errors. Root cause not established. Do not ship a new speculative lifecycle change.
Readers [49182525825](https://github.com/techrote/cybersand/actions/runs/49182525825): exact #1012 134/134. Functional [49167925638](https://github.com/techrote/cybersand/actions/runs/49167925638): Firefox 12/12, Chromium 4/12.

## Targeted apparatus correction and held product boundaries

Paired ordinary workload failure is reproducible from the source hash predicate: it read candidate main.gd for predecessor. New explicitly selected historical source must equal sealed application commit and tree; hash Git blobs for material header, camera and geometry, retaining original manifest/native input predicates, original scenario and timeouts. Same-source cases keep existing working-tree binding. Both executions separately source-bound; no transfer of performance evidence.
No production shader/lifecycle edit in this merge. 71–72-second LINK_STATUS observations are CPU wall time, not GPU timings; intermittent later rear edit failure is distinct from activation. STRATA remains experimental even where a case passes; do not certify repeatability. Firefox Threaded immediate transfer remains HOLD; safe refusal alone does not qualify transfer. Firefox Compatibility is the initial intended route, pending fresh cumulative results. Native mechanical/Rapier and external processes remain unavailable in cellular evaluator. No full Web/Desktop parity.

## Fresh workflow and artifacts

`.github/workflows/web-cumulative-qualification-004.yml` is branch-scoped, read-only, no deploy. Builds both profiles from the same exact clean checkout using pinned toolchain. Uploads portable archives and verified separate static staging; staging failure retains portable archives. Retains source-matched staged-editor adapter gates. Browser jobs retain original runtime five, catalogue/shell, offline Art/Gen007/Materials Lab, full STRATA and matched ordinary workloads on both browser families. Firefox Windows headed, Chromium hosted SwiftShader; per-case original 900/1200-second budgets. Original STRATA predicates unchanged. Source-bound report/attempt artifacts retained even when failing. No results claimed until jobs and evidence are terminal. Check exact commit/tree and package manifest before owner testing.

## Owner evaluation / rollback

Download complete Windows ZIP for selected profile, extract, double-click Open CyberSand.cmd; keep preview process open. No file://. Use Firefox Compatibility first and select Experimental desktop ANGLE contract, recording actual graphics renderer and presentation separately. Ordinary painting, catalogue, Taper Line, Water Lab solver and parameters, step/resume, authored roundtrip, persistent acknowledged save, fresh reload, exported backup, offline Art/Gen007/Materials Lab; STRATA separately marked experimental. Record actual renderer (Firefox about:support, browser details export), startup/RAF/ticks and visible ordinary/layered workloads on hardware. No hosted hardware inference. Preserve acknowledged saves and backups at exact origin/profile. Firefox Threaded: refusal is not transfer; close failed document, preserve backups, fresh process retry, explicit separate Compatibility if necessary, no data deletion.

Previous exact package references: #1011 7120160 [compat 16672568243](https://github.com/techrote/cybersand/actions/runs/49102707135/artifacts/16672568243) and [threaded 16672192382](https://github.com/techrote/cybersand/actions/runs/49102707135/artifacts/16672192382); #1020 [compat 16699068293](https://github.com/techrote/cybersand/actions/runs/49168237528/artifacts/16699068293) / [threaded 16698932152](https://github.com/techrote/cybersand/actions/runs/49168237528/artifacts/16698932152); #1021 [producer](https://github.com/techrote/cybersand/actions/runs/49181987406).
Hosting repo's [pages-preview.yml](https://github.com/techrote/techrote.github.io/blob/main/.github/workflows/pages-preview.yml) explicitly publishes trusted same-repo PR previews using pull_request_target. No hosting PR. Compatibility static staging under immutable cybersand/releases/<source>/compat/; Threaded under separate cybersand-threaded/releases/<source>/threaded/ on verified isolated host. Require actual COOP/COEP and crossOriginIsolated for Threaded, per-file decoded hashes, MIME, cache and browser gates before future publication. Rollback only scoped link to previous immutable version after authorization, never overwrite old payload or user backups. Paths alone do not isolate IndexedDB; preserve exact origin/profile and backup.
