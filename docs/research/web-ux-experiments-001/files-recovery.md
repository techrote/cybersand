---
title: Web UX file transport and recovery experiment
status: Current
document-kind: research
scope: Opt-in file inbox, request receipts and observational recovery guidance; Draft/HOLD
last-reviewed: 2026-12-02
related-documents: [README.md, ../../operations/web-threading.md]
---

# Files, persistence and recovery experiment

**Experimental / Draft-HOLD.** WEB-RENAISSANCE-002 remains the integration owner.
The [Web runbook](../../operations/web-threading.md) owns application formats,
atomic persistence and profile identities. This lane adds an optional browser
interface around those contracts, with no second parser or storage backend.

## Implemented behavior

`tools/web/ux_files.mjs::mountFilesLab` mounts through `?web_ux=1`. Its inbox
accepts one `.cybersand`, `.cyspbackup`, `.json` or `.png` file, at most 64 MiB.
It holds a browser `File` reference without reading its contents. File drops
cannot navigate away from the simulation. Unsupported, empty, multiple-file and
folder drops explain their refusal; text/link dragging remains browser-owned.

The user selects the existing import command in CyberSand. Only then does the
inbox offer the staged file for that operation, showing the selected importer's
extensions and byte bound. Explicit confirmation starts the read. A `.json`
extension does not select an importer or establish validity. Authored starts,
Material Audition, Architecture/Strata, supported Art workflows and native
checkpoints retain their existing validators and adoption rules. This interface
does not introduce an Art import workflow where the application has none.

`godot/scripts/web_platform.gd::BRIDGE_SCRIPT` reuses the original `chooseFile`
owner for normal file selection and the optional staged-file offer. One shared
read/finish path delivers original bytes. Cancellation or scene retirement
invalidates that request before another owner can receive its result. An
unfinished browser `arrayBuffer()` read may finish after cancellation; late
bytes are discarded. With no staged file the ordinary chooser opens directly.
A browser without native dialog support gets an explicit inbox refusal and
retains the application's existing chooser.

The 2 December continuation adds **Choose another file…** to the confirmation.
It opens the ordinary picker for the same request, with the original importer's
accept list and capacity. The unused staged file stays in the inbox. Explicit
transport observations distinguish choosing, confirmation, reading, delivery,
cancellation and failure. A non-modal **Cancel file transfer** control can retire
an ordinary chooser's outstanding read; it is separate from persistent-save
cancellation. A late completion or failure cannot replace a newer request's
feedback. The matching request is also retired on `pagehide`; `pageshow` refreshes
the existing recovery observation without reviving a staged file.

Delivery means that original bytes were handed to the chosen application
importer. It does not mean validation or adoption succeeded. Read/picker failure
details remain in an expandable text disclosure. After delivery, a separate
**Current application messages** disclosure copies the existing Workbench and
Persistent areas observations, at most 1,000 characters each. It identifies them
as current application messages that may describe another operation; it does
not infer an import result from an extension, a message change or a native tick.
Those messages are not included in the Files snapshot. No extra observation
timer, native traversal, parser or storage writer is added.

`CyberWebPlatform.download_bytes` reports a request after issuing the existing
Godot download. JavaScriptBridge marshals the filename and bounded byte count as
arguments; neither is interpolated into executable source. The message asks the
user to check browser downloads. It cannot establish acceptance, completion or
durable storage. Native save acknowledgement remains a separate application fact.

## Persistence and recovery meaning

The module reads the existing application observation at its existing cadence.
It creates no polling loop, storage observer, profile catalogue, background save
or unload-time transaction. DOM text changes only with semantic status. Public
diagnostics omit filenames, profile keys and file bytes.

| Observed state | User guidance |
|---|---|
| No persistent profile | Keep an authored-file download; not every authoring control has a dirty-state observation. |
| Busy or dirty | Wait for the operation or use existing Save/Cancel controls. |
| Acknowledged generation | The latest observation reports no unsaved changes; retain a checkpoint and matching evaluator. |
| Missing acknowledgement / retained failed owner | Keep the tab open and use existing recovery controls. |
| Another tab owns the profile | Save & Menu there, then retry here; ordinary Workbench remains separate. |
| Incompatible checkpoint/profile | Read the original refusal and use the matching evaluator; do not rewrite identities. |
| Storage unavailable | Use the supported origin/storage configuration or portable authored-file downloads. |

Dirty, busy or uncertain/recovery observations attach a `beforeunload` warning;
an acknowledged observation removes it. The event reevaluates the latest copy
and performs no saving. Browsers may omit warnings, especially on mobile
termination or a crash. After reload, existing storage loading and validation
decide which complete committed checkpoint can reopen. A completed transaction
may survive even when its acknowledgement never reached the application; the
last displayed acknowledgement can therefore precede the checkpoint recovered
after reopening. Unpublished staging is never labelled as a save.

Compatibility and threaded profiles remain independent. Guidance covers the
same evaluator/origin/port, independent import copies and the existing Continue
imported profile bookmark. There is no automatic deletion or migration.

## Qualification and limits

Base: `83f68cca90dc3b221eed54a39c63d74be24ebdf4`. Commands:

```sh
node --test tools/web/test_ux_files.mjs
node tools/web/test_ux_files_browser.mjs --browser chromium --output ../qualification/files-chromium
node tools/web/test_ux_files_browser.mjs --browser firefox --output ../qualification/files-firefox
```

The browser apparatus serves the actual module/CSS, extracts the exact
`BRIDGE_SCRIPT` from `web_platform.gd`, and executes the unchanged `JAVASCRIPT`
primitive from `web_persistent_storage.gd` on a fresh localhost origin. The
application callback and observer are labelled fixtures. It tests actual file
choosers, downloads, reload dialogs, Web Locks and IndexedDB, with simulated DOM
`DataTransfer` drops. It does **not** establish Godot/native format admission,
physical operating-system dragging, owner Firefox/TITAN RTX quality or power-loss
durability.

The pure boundary/precedence suite passed five tests. Initial Linux x86-64 / Node
24.22.3 / Playwright 1.56.1 attempts recorded a fixture startup error (observing
capabilities before their async query) and browser-process termination. A
sequential Chromium 141.0.7390.37 replay passed all 34 checks, including an actual
dismissed reload warning, second-tab lock refusal, explicit retry after release,
and retention of the original IndexedDB generation after unpublished staging
was reloaded. Initial Firefox attempts terminated after positive prefixes;
stderr included child signal 9 and parent SIGKILL. These are recorded failed
runs, not Firefox passes. Final-source replay and application-route evidence
belong to the mission qualification record; an earlier pass does not certify
later source edits.

The final local Chromium replay passed **35/35** on the module SHA-256
`8c69f3c32145492cbb0c711e84dcbfbc98ee9896403e69b69d6213e350a6dba9` and harness SHA-256
`40bdd6375e3d054ad1b9d1581d9bfe5844155120ed8639ea8b02aadd560bc048`. Its added performance control published
100 unchanged observations and observed zero DOM mutations. The final local
Firefox replay again terminated before any checks, with parent SIGKILL and child
signal 9; available host memory was approximately 1.3 GiB before that attempt.
The cause is not proven to be memory exhaustion. At that initial checkpoint,
hosted Firefox qualification remained open; the local failed run is not treated
as a product assertion pass.

The harness records source SHA-256 values, browser version, individual checks
and original screenshots. The final harness also hashes its own source. Browser
runs are sequential on the shared cloud host. Original failure outcomes remain separate
from any successful replay.

### Raw-receipt custody after the workspace interruption

The cloud workspace became unavailable and was restored on 1 December 2026.
The original files module, stylesheet, browser harness and unchanged storage
primitive survived with their previously recorded SHA-256 values. The files
lane's reports, stdout/stderr, host-memory snapshots, downloaded fixture and
screenshots had been written only under `/tmp`; they did **not** survive the
restoration, and no workspace-backed copies were found. The earlier lightweight
documentation/retrieval reports were also lost and are regenerated separately.

The outcomes and hashes above remain the contemporaneous record in this page
and the session tool history. They are not replacement raw receipts. Both the
Chromium success and every failed/incomplete Firefox attempt keep that custody
limitation; no missing artifact is represented as retained or reconstructed.
Hosted qualification was pending at that custody checkpoint. New runs must retain
their exact source and original evidence in workspace-backed output or hosted
artifacts. They can qualify the restored source independently, but cannot
recreate the original lost reports or turn an incomplete attempt into a pass.

### Firefox reload follow-up (2026-12-01)

A fresh restored-host Firefox 142.0.1 run completed **19 positive checks** and
then timed out after 30 seconds awaiting a `beforeunload` dialog. It exited
cleanly, rather than being killed. The
[original hosted Firefox job](https://github.com/techrote/cybersand/actions/runs/46555003985/job/142327735648)
reproduced the same failure; its [raw artifact](https://github.com/techrote/cybersand/actions/runs/46555003985/artifacts/15443526274)
is retained. This concrete failure is separate from the earlier lost local
SIGKILL receipts. The restored-host run used original harness SHA-256
`40bdd6375e3d054ad1b9d1581d9bfe5844155120ed8639ea8b02aadd560bc048` and bridge
`6f28348fc07269c239ab4359551bf290a0b624e8a9764452a71120d38aaeaf2a`.

A bounded probe isolated the navigation route. Actual sticky user activation
was true in every case; the pinned browser configuration explicitly sets
`dom.disable_beforeunload` to false. No browser preference was overridden.

| Firefox 142.0.1 probe | Observed result |
|---|---|
| `preventDefault()` plus empty `returnValue`, followed by Playwright `page.reload()` | No `beforeunload` event or dialog; `pagehide` ran and the document marker changed. |
| `preventDefault()` plus truthy `returnValue`, followed by `page.reload()` | The same omitted event and completed navigation. |
| Unchanged product module observing dirty state, followed by `page.reload()` | Warning listener attached and activation true; the same omitted event and completed navigation. |
| Trusted page button calling `window.location.reload()` with the empty-value handler | Actual `beforeunload` dialog; dismissing it retained the exact original document marker. |

The pinned [Playwright Firefox Page.reload implementation](https://github.com/microsoft/playwright/blob/v1.56.1/browser_patches/firefox/juggler/protocol/PageHandler.js)
(blob `1dab7d880378202093c7edcfdcaf0fcb04e74cdd`) invokes Firefox's privileged
`Browser:Reload` command. Its [browser preferences](https://github.com/microsoft/playwright/blob/v1.56.1/browser_patches/firefox/preferences/playwright.cfg)
do not disable unload prompting. [MDN's guidance](https://developer.mozilla.org/en-US/docs/Web/API/Window/beforeunload_event)
requires event cancellation and sticky activation, while describing truthy
`returnValue` as legacy support. The probe demonstrates a difference between
the tested navigation routes; it does not establish universal browser-chrome
behavior or change the browser's best-effort warning contract.

Only the [browser fixture](../../../tools/web/test_ux_files_browser.mjs) changed.
It now invokes a trusted fixture reload button for the strict real-dialog gate,
records the trigger and sticky activation, and checks that dismissal retains
both dirty state and the exact page marker. The separate acknowledged-state
normal reload still uses `page.reload()`. A missing dialog remains a failure:
there is no omitted-prompt pass branch, increased timeout or preference override.
The product module and its warning handler remain unchanged at SHA-256
`8c69f3c32145492cbb0c711e84dcbfbc98ee9896403e69b69d6213e350a6dba9`.

The first corrected attempt could not launch because the browser cache under
the restored home directory disappeared; its zero-check failure is retained.
After installing the pinned browser into workspace-backed storage, the complete
corrected fixture passed **36/36 checks** in Firefox 142.0.1 in 3.789 seconds,
with no page errors. It retains all original 35 checks and adds the explicit
sticky-activation check. The real warning/dismissal, ordinary acknowledged
reload, original download bytes, two-tab lock/retry and atomic-generation checks
all completed. Browser-internal diagnostics remain in the debug log; the process
exited cleanly. This elapsed time is fixture duration, not a CyberSand speed claim.

The corrected harness SHA-256 is
`497436e177697ee15e783a1370809f37bb5fad59295e29d632310a78d1fcbd25`.
That replay observed the separately merged integration bridge
`db723ae0bb4ae54b7f6b48f45469b60a910557f162b7453ad2943b34e8fb4402` and unchanged
atomic-storage primitive
`2cb9e57a7312c13c7e70d82c8f79aa23b58511aeb4c0d2b7e391b6d632e352a9`.
The earlier bridge receipt is not relabelled as this later source.

These fresh records are currently retained under `../qualification/`, relative
to the source checkout, with distinct directories for every attempt:

| Workspace record | Custody |
|---|---|
| `files-firefox-restored/` | Original 19-check timeout report, stdout/debug log, failure screenshot and downloaded fixture. |
| `beforeunload-probe/` | Probe source, four-case report, stdout/stderr and source-backed investigation. |
| `files-firefox-reload-control/` | Corrected-source zero-check missing-browser launch failure. |
| `files-firefox-reload-control-r2/` | Complete 36-check report, screenshot, downloaded fixture, install/debug logs and all five exact source inputs. |

Workspace-backed records are distinct from the lost `/tmp` receipts. None of
these later files recreates the original missing evidence. The fresh
[hosted campaign 46557519543](https://github.com/techrote/cybersand/actions/runs/46557519543)
was submitted at source `7be096356e5402d1eadef61c58701fd41aba4553`; its contracts,
exported-application and Windows jobs have their own outcomes. At that local
follow-up, native/exported-application qualification was pending. The local fixture
pass does not establish native import validation, crash or power-loss recovery,
physical Windows Firefox/TITAN RTX acceptance, or physical touch support.

### Hosted Compatibility recovery follow-up (2026-12-01)

[Campaign 46559637847, attempt 1](https://github.com/techrote/cybersand/actions/runs/46559637847)
executed the actual Compatibility application at clean source
`b94f81ea8a15684bce743e16c495b5803b1c144e`, tree
`0263a7fc80e9688ff1b84602e1c8a2c574e4150a`. All four recovery jobs passed.
Chromium 141.0.7390.37 ran headless on hosted Linux; Firefox 142.0.1 ran headed
on hosted Windows. These results exercise the original Godot/WASM persistence
and importer owners with `web_ux=1`, beyond the earlier synthetic-observer fixtures.

| Actual application route | Result | Included recovery UX assertions | Original artifact and archive SHA-256 |
|---|---|---|---|
| Chromium: two-tab ownership and transfer | 35/35 | 11 | [15445761748](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445761748) · `b4c76b405473b9650c7d913a088032c1f77a5e4d9173915b7c7e57eb9fb58c2f` |
| Firefox Windows: two-tab ownership and transfer | 35/35 | 11 | [15445397224](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445397224) · `d2058301b18c409573628f7fdb837d4be599421896ce0bfe4e5a5cfaf6ea73eb` |
| Chromium: portable native checkpoint and reload | 36/36 | 7 | [15445707632](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445707632) · `15f2aa4842ad31f272905a4073147780f3e3d6ead445f6a2d9cece13d91b844b` |
| Firefox Windows: portable native checkpoint and reload | 36/36 | 7 | [15444589366](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15444589366) · `7f9ede2d5f27e5d9bcb74536ba8be7f8ea3f33a1d024fc408ac9730d0991c026` |

The UX counts are included in each route's total. They compare the actual
application observer, the Files snapshot and rendered recovery text, including
leave-warning ownership; they do not inject dirty/save/lock states. Both
two-tab runs showed unsaved and acknowledged transitions, the contender's
readable lock refusal, visible Save & Menu / retry guidance, owner release and
safe adoption. The original native checkpoint SHA-256, physical hash and
completed tick matched across transfer for all three areas. The owning World
also continued progressing and saving while the contender remained refused.

Both backup runs downloaded an original native checkpoint, refused a corrupted
checksum through the ordinary file chooser, imported a separate profile, and
preserved the exact A/B/C native records. The imported copy then evolved and
saved independently. A fresh application VM reopened its imported-profile
bookmark and retained the saved copy records; reopening the default profile
retained the original records. The remounted LAB reported a plain session at
the launcher and then the actual restored profile state. Where resumed native
play had already dirtied that profile, the panel correctly reported unsaved
changes rather than treating restore as a current save acknowledgement.

Each downloaded artifact was checked against its GitHub archive digest. All
four delivery manifests are byte-identical to the published Compatibility
evaluator manifest, SHA-256
`001a1482cb2d13890d249244b97a96086190d49431b66317e7e11e6855d8bc7a`,
and each report's full `build_info` equals that manifest's declaration. Relevant
sealed identities are:

| Payload | SHA-256 |
|---|---|
| `index.pck` | `c880a49eda0b1daf876ea1024b7faff3beafa68439a2bda68792706dc1db51e2` |
| `index.wasm` | `d37e06f7126849a81fa099f1cf89f0d8ccbb87502b8c857492490dff66fad95a` |
| `index.side.wasm` | `85473bead1cf62c408d034189fae423594c45fef403fc0707a72bb8e2b87a6d2` |
| Compatibility native runtime | `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375` |

All four reports have zero page exceptions. Each two-tab report retains two
console error records: the expected `PERSISTENT_AREAS_REFUSED` warning and its
`push_warning` frame. The Firefox backup report additionally retains 26 exact
`InvalidStateError: Navigated away from page` console records, all during the
intentional reload. The existing browser runner classifies only that exact
Firefox message in that phase as teardown; this experiment did not broaden
the rule. All four unexpected-engine-error gates passed. This is not a blanket
claim of an empty browser console.

Original archives, inspected reports and manifests are retained under
`../qualification/hosted/46559637847/<artifact-id>/`, relative to the checkout,
as well as the linked hosted artifacts. The original checkpoint bytes inside
each backup artifact also match its report's byte count and SHA-256. These
source-bound results qualify ordinary acknowledged reload, independent native
checkpoint transport and safe two-tab ownership for this Compatibility
evaluator. They do not qualify abrupt termination before acknowledgement,
power-loss durability, every native importer family, Threaded recovery,
physical owner Firefox/TITAN RTX behavior or physical touch. Earlier failures
and the lost temporary receipts above remain separate historical evidence.

### Fresh-source recovery replay at 4809c59c (2026-12-01)

[Campaign 46562359888, attempt 1](https://github.com/techrote/cybersand/actions/runs/46562359888)
repeated all four Compatibility recovery routes at clean source
`4809c59c1e6f7bfa0307039fe87ed1f4918974b0`, tree
`b3d80c7011f54cc8e80ebf74ee64311503e2e471`. Each job passed with fresh original
artifacts. Browser and platform scopes remain Chromium 141.0.7390.37 on hosted
Linux and headed Firefox 142.0.1 on hosted Windows.

| Actual application route | Result / included UX assertions | Original artifact and archive SHA-256 |
|---|---|---|
| Chromium: two-tab ownership and transfer | 35/35 / 11 | [15447562059](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447562059) · `08b4245fdb13a32b92694bd8daf7cdf6824936d6f5e1f6b060bd361258da151c` |
| Firefox Windows: two-tab ownership and transfer | 35/35 / 11 | [15446213152](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446213152) · `ae6192a07ea9196b244e2c8d25360518617adb5abba2326d041a598eef800c1e` |
| Chromium: portable native checkpoint and reload | 36/36 / 7 | [15446383611](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446383611) · `755e60f2c08b902cf5e202c6d01c8408ed42c1cf7041d985be12676ebb0369ff` |
| Firefox Windows: portable native checkpoint and reload | 36/36 / 7 | [15447482492](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447482492) · `afdb221d1f6866fba1b354d2676b6ae2af026415261ddfec5e1e7f7f7ffc12ae` |

All four delivered manifests match the freshly published Compatibility manifest
byte-for-byte, SHA-256
`3c5c5891e300ff923d0305e31089db8de365062f01fccb6a3093bc8f947d3de0`,
and their full `build_info` values match its declaration. This source's PCK is
`4132bcec9c84d3d0d438ba8767a5494b6bb0db093df247402e105f61269bebe9`;
its application-input digest is
`8aeb14c478f1e4ec722dd466b5fa9f0a03089506d834ee18588e0cd44a62d0e4`.
The newly verified Compatibility native bytes still have SHA-256
`8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`.
The earlier PCK and receipts retain their original source boundary.

The fresh reports again include actual rendered unsaved/acknowledged/session
states, leave-warning attachment/removal, and safe locked-tab guidance. Their
original native comparisons preserve all three area records through transfer,
independent import, saved-copy reload and original-profile reopening. Retained
checkpoint download bytes match their respective report hashes and sizes.

All four have zero page exceptions and pass their unexpected-engine-error
gates. Each two-tab report preserves its two expected lock-refusal console
records; Firefox backup preserves 26 exact intentional-reload teardown
messages under the existing narrow rule. No console diagnostic was removed
to describe this replay as passing.

Fresh archives and inspected reports are under
`../qualification/hosted/46562359888/<artifact-id>/`; the source/identity joins,
per-state UX observations, native gate results and console classifications are
recorded in that run's `recovery-review.json`. The previous section's physical,
Threaded, pre-acknowledgement termination and power-loss limitations still
apply. These results do not reconstruct any earlier lost receipt.

## Continuation: owned transfers and pre-ACK reload (2026-12-02)

This continuation starts from reconciled source
`5dc90558a39c4514208609b3aa848cb004e33301`, following the previously qualified
`4809c59c` application and `291b77ba` documentation checkpoint. The following
local receipts identify a working-tree delta by individual source hashes; they
do not establish a new exported application's runtime identity.

The first expanded transport fixture passed **50/50 checks** separately in
Chromium 141.0.7390.37 and Firefox 142.0.1, both Linux headless cloud browsers.
It retains the original 36 checks and adds same-request alternate selection,
ordinary-picker read cancellation, stale failure rejection, explicit read and
post-read byte-bound failure, literal application-message text, and bounded
semantic rendering. Synthetic persisted `pagehide`/`pageshow` events check
cleanup and warning reattachment; they do not establish real browser bfcache
entry or physical navigation behavior. The strict trusted-page reload prompt
gate remains unchanged and passed in both browsers.

An expanded **54-check** fixture then verified the new test-only ACK probe
against the unchanged browser storage primitive. Its synthetic envelopes contain
fixture strings and deliberately incomplete application metadata. They are never
submitted to Godot or any native validator. The probe observes a real IndexedDB
transaction completion, withholds one callback, independently reads the
committed record in a readonly transaction, checks the exact envelope/payload
hashes, and reloads before that callback is delivered. The reopened fixture
retains the same committed bytes. This qualifies the instrumentation and browser
storage boundary, not native checkpoint acceptance or native recovery.

| Local receipt | Result | Original report SHA-256 |
|---|---|---|
| `files-chromium-02/report.json` | 54/54; 2.375 s; no page exceptions | `75c840eec88f0ac0f62a5cd0215a684a710abef82f85cab94fe152b19b07d0e2` |
| `files-firefox-02/report.json` | 54/54; 5.369 s; no page exceptions | `51ef97041ad951ef477f4102722b244bb75b1a879d43ff383554217dc544d13b` |

These receipts and their stdout/source-custody records are retained under
`qualification/continuation-20261202/` outside the source repository. Their
`execution.json` files record the base commit, dirty paths and source hashes
before/after each run; the observed source bytes were unchanged during both
runs. Earlier 50-check receipts remain alongside them without relabelling.

The 54-check runs observed Files module
`f9a9bfde667add578c5f07ae9b02d53632d75a2f186917dc5d2fd6f9fcdeb488`,
platform bridge source
`6016e47b33afded713791d2c4ea61fad0cff7feaab5db620ef1ea2e1ff51a2a5`,
browser fixture
`621f59dc661c1c6cfd5bb8cef38e7ba0ff1ad63168f211af2c84ffc25ba33786`,
and ACK-probe/scenario source
`8d316d4983ed1941188f537b53deaa75907ceb58a277040f80ebbcc6dde202d5`.
The production storage primitive remains
`2cb9e57a7312c13c7e70d82c8f79aa23b58511aeb4c0d2b7e391b6d632e352a9`.

A subsequent review preserved the original callback receiver explicitly with
`callback.call(this, ...)` in the test-only wrapper. The new forwarding regression
and eight file/recovery contracts passed **9/9 Node tests**, retained in
`files-node-02/`. A final review then added the callback's return value to that
transparent forwarding contract (`return callback.call(this, ...)`) and asserted
a distinct callback return sentinel. The unchanged production reply currently
ignores that return; the test-only wrapper now preserves it nonetheless. The
updated **9/9 Node** receipt is retained in `files-node-03/`. This later helper
source needs the next exact-source hosted browser run; the earlier 54-check
receipts are not reassigned to it.


### Added exported-application qualification routes

The existing `ux_app_scenario.mjs` staged-files section retains its original
malformed-file refusal and valid authored-start adoption assertions. New checks
separately observe readable original refusal text, a transport receipt, actual
native generation adoption, and a mismatched staged PNG followed by the ordinary
authored-start picker under the same request. The Files tab is selected through
ordinary controls. Neither JSON routing nor the native importer is changed.

The existing `persistence_adversarial_scenarios.mjs` route now includes a
separately labelled pre-ACK reload phase. Its test-only wrapper lets preparation
receipts through and holds one original completed-store callback only after
`current.cypm` advances beyond the previous application revision. A separate
readonly IndexedDB transaction records the actual committed manifest and all
three area envelopes, including native-payload hashes. The route checks that the
application still reports its previous acknowledged generation and busy state,
then deliberately navigates into a fresh WASM VM. The original loader must reopen
the complete committed checkpoint; all three native SHA-256/physical-hash/tick
records must match, and the recovered owner must progress and save again.

This phase never writes a database record, changes a validator, fabricates a
success reply, or rewrites an identity. Browser database generation and
application manifest revision are reported separately. Prompt delivery is
recorded while the leave-warning ownership is asserted; prompt presence is not
assumed in this native route. The separate browser fixture retains its strict
real-dialog requirement. Deliberate navigation with a held receipt is not a
process-kill, power-loss or physical-owner experiment.

**At this implementation checkpoint, these new exported-application assertions
are pending a fresh source-matched hosted campaign.** Earlier successful native
campaigns above retain their original coverage. Threaded recovery, additional
staged importer families and physical-device evaluation are not established by
the local transport/probe fixtures.


## 2 December follow-on: additional native file families, awaiting execution

This is a separate follow-on after the transport/recovery checkpoint. It began
as a qualification-only route and then received the narrow Art cancellation UI
correction described below. It does not inherit the earlier hosted passes. The new
[`ux_file_family_scenarios.mjs`](../../../tools/web/ux_file_family_scenarios.mjs)
uses ordinary application controls, browser choosers, explicit staged-file
confirmation and original browser downloads. Browser evaluation reads existing
observations; it does not invoke an importer, validator, controller or World.

| Family | Implemented qualification route | Deliberate limit |
|---|---|---|
| Material Audition | Reuse the complete existing material capability/edit/export/reset/draft/Apply sequence; send a digest-altered copy and then the original export through the staged inbox. Require original refusal to preserve the native profile and draft, then original explicit Apply acknowledgement. | The optional `importFile` seam changes only this test's transport; ordinary feature scenarios keep their original chooser. One admitted property and same-runtime profile only. |
| Architecture | Inspect and approve one original native construction stage; download its session; refuse an altered plan digest; reopen the original through the staged inbox. Preserve actual native result evidence while requiring reopened stages to be unapproved historical records. | One representative stage/session; no automatic promotion of imported execution history and no all-plan claim. |
| Strata | Export the original 128×80 Rear truss bay native-ID module; refuse a changed content digest; inspect the staged original and request the existing zero-write preview. Compare the Play observation and all three static decorative owners before/after. | Stops before placement approval. The inspector's exact file-byte digest and the plan's retained provenance digest are separate identities. PNG, other modules and physical dragging remain outside this route. |
| Art | Perform one ordinary Direct JSON native draw; prepare the original redacted traffic archive; cancel through the original control; prepare again; observe no premature download; explicitly download it and retain its native receipt with no provider request. | Export-only. There is no browser Art file importer in this route; JSONL is not routed into another importer. A download event/file in apparatus custody is not an owner disk-durability guarantee. |

The negative fixtures alter only a named digest in a copy of an actual exported
document. The original downloaded bytes and both hashes are retained. No test
replacement for the original parser or native validation is introduced.

The source review identified a bounded Art UX gap: the existing
`_cancel_traffic_export()` handled a prepared browser archive, but the visible
**Cancel export** control was enabled only while `provider.export_active` was
true. After preparation completed, that control and ordinary Stop could be
disabled. The follow-on changes that one enablement condition so **Cancel
export** remains available for the prepared copy, and adds a clear status in
the existing cancellation branch explaining how to prepare again.

The existing [provider contract](../../systems/workbench-art-providers.md#verified-closed-storage-in-the-mergedown-candidate)
keeps these states separate. `art_provider.gd` validates the original journal,
writes and verifies a separate export, then atomically publishes that export
destination and clears `export_active`. The panel's prepared browser copy is
then owned by the existing `_browser_export_ready` / `_browser_export_path`
pair. Cancelling it removes only that copy and retires those fields; the
original journal, native drawing receipt and provider result remain intact.
Active-provider cancellation still uses the original `cancel_export()` path.
Provider parsing, archive verification, atomic replacement and native model
behavior are unchanged.

The pending application scenario now requires an enabled ordinary Cancel
control, its cancellation status, no browser download and unchanged native
observations, followed by successful fresh preparation and explicit download
with the original native audit receipt. It does not invoke the cancellation
method through browser evaluation. These assertions are implemented, not yet
executed.

Before that Art UI correction, local syntax, module-import and whitespace checks
passed, with the ten referenced production validator/adapter/storage files
byte-identical to the current source HEAD during those checks. Original receipts are under
`qualification/continuation-20261202/file-families-source-01/` and its separately
numbered follow-up outside the source repository. These are source checks only.
The focused route is now wired through the Python/JavaScript dispatcher and four
Compatibility/Threaded × Chromium/Windows Firefox workflow cells. It retains
the ordinary core interaction, console, navigation and warm-reload gates; core
interaction cannot be skipped for this route. Windows uses the original
bundled preview server, and each route has a bounded 1,800-second deadline. A
fresh actual exported-application campaign was still required at that source-only
checkpoint. The separate `63bbcf0a` results below now qualify the bounded route.

The local engine discovery for the Art follow-up found Godot
`4.7.2.stable.official.ed1daf0bf`; this repository pins
`4.7.stable.official.5b4e0cb0f`, and both required Linux extension paths remain
unmaterialized Git LFS pointers in the local checkout. No native test was run
with the wrong engine or missing binaries. The focused existing
`test_art_storage_integrity.gd` control is now wired into the hosted build's
pinned, materialized source project under its existing strict error-log gate to
recheck provider cancellation during closed-file verification and byte-identical
original audit retention. The later `63bbcf0a` Compatibility build's original
[artifact 15567571189](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567571189)
retains `art-storage-integrity.log`, SHA-256
`dbdc923e9c44207e9f0e9d26956501be2b2a630a5b52f934b5e136a93ad08adf`,
with 19 checks and zero failures under the pinned Godot 4.7/Rapier 0.35.2 runtime.
This is one hosted desktop-headless provider regression; the original workflow
deliberately skips that step in the Threaded build. It is separate from the four
actual browser Cancel/prepare/download routes below.


## 2 December 2026 first continuation recovery campaign and harness corrections

The first continuation campaign is
[46798541098, attempt 1](https://github.com/techrote/cybersand/actions/runs/46798541098),
at source `d698dc5d9aca994ac19d88101938ae708d97c9f3`, tree
`f6ba692b982be250424e24f0b30d4ba54e22ac5b`. Its recovery results are separate
from the additional file-family and Art panel follow-on above.

All four **persistent-backup** cells passed 36 checks, including seven recovery
UX assertions per cell. The original downloaded archive hashes, package
`build_info`, all three imported native checkpoint records, and unchanged
default-profile records were independently joined to their sealed packages.
The original artifacts are Chromium Compatibility
[15566041914](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15566041914),
Chromium Threaded
[15565922878](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15565922878),
Windows Firefox Compatibility
[15566146206](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15566146206),
and Windows Firefox Threaded
[15564619329](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15564619329).
Both Chromium reports have no console errors. Each Firefox report retains 26
exact `InvalidStateError: Navigated away from page` messages during intentional
reload; these are narrowly classified teardown messages, not a claim of an
empty console. All four reports have no page exceptions.

The new pre-acknowledgement route exposed an incorrect harness expectation.
Chromium Compatibility
[15566316409](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15566316409)
and Windows Firefox Compatibility
[15564984205](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15564984205)
each recorded 45 positive checks and then failed the 46th: the held committed
manifest was revision 11, but the reopened application reported revision 13.
Both original failure reports retain the same session/runtime identity and all
three exact committed native SHA, physical hash and completed-tick records.
These original runs remain **failed**.

Source tracing explains the precise transition. The existing
`persistent_areas_controller.gd::_open_profile()` calls `_restore_target()`;
startup first publishes the validated candidate, then publishes its active
selection before reporting ready. Those are two actual atomic publications.
The harness correction requires exactly committed revision **plus two**, equal
manifest/status revisions, the same session/runtime/selection, an `open`
operation with no catch-up debt or executed catch-up ticks, and the same native
checkpoint frontier. The three separate exact native-record comparisons remain
unchanged. No production storage, validator or controller behavior is changed.

Windows Firefox Threaded
[15565033887](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15565033887)
recorded nine positive checks, then timed out after 120 seconds waiting for the
second tab's launcher. Its original report has no contender console, page-error
or failed-request evidence, but did not capture that tab's launch state. The
route now explicitly activates the new tab with the documented
[Playwright `bringToFront()` operation](https://playwright.dev/docs/api/class-page#page-bring-to-front)
and records bounded visibility, focus, document readiness, bootstrap refusal and
application-launch observations. The deadline is unchanged. Missing activation
was a source-level harness gap; the original report does not establish that it
was the sole cause of the timeout. Fresh runtime qualification is required.

Original artifact ZIPs, API metadata, digest-checked custody receipts and decoded
failure job logs are retained under
`continuation-20261202/hosted/46798541098/` outside the source repository.
Extracting the Chromium Compatibility backup briefly exhausted local scratch
space; only that incomplete extracted duplicate was removed. Its complete
API-digest-verified ZIP remained intact and was inspected directly. This event
does not replace or erase the earlier lost-`/tmp` custody disclosure. Local
syntax, nine Files unit checks and whitespace checks passed for the corrected
harness; these are source checks, not new exported-application results. The
Threaded Chromium adversarial cell was still pending at this checkpoint.

### Final original `d698dc5d` recovery receipt

The eight-cell recovery matrix subsequently completed: all four backup cells
passed, and all four adversarial cells failed. Threaded Chromium's original
[artifact 15565259911](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15565259911)
also records 45 positive checks followed by the revision 11→13 assertion
failure. Its retained bytes independently confirm the same original session,
runtime and three native checkpoint records, with zero startup catch-up ticks.
This post-run source analysis does not change any failed workflow conclusion.

The three revision failures each reached 15 positive recovery UX assertions;
the Threaded Firefox timeout reached two. Each revision-failure report retains
the two expected profile-lock warning records. Threaded Firefox recorded no
console errors before its launcher timeout. All eight reports have no page
exceptions; the Firefox backup teardown qualification above still applies.

| Original recovery artifact | Exact original ZIP SHA-256 |
|---|---|
| Chromium Compatibility backup · 15566041914 | `09f64f27222bd1f58680d2f688bdd8d8b5d6321722fbb9bf1274edbacbb99f96` |
| Chromium Threaded backup · 15565922878 | `b902af6372b1cb70f3f8d4ab4e842e4dfe142d6c72fb94fb8ae7a27d908fc3e0` |
| Windows Firefox Compatibility backup · 15566146206 | `bda5fe0c10d0597dfe3918ef11e04aa1132276ce7106b888e1244b753ebc9b84` |
| Windows Firefox Threaded backup · 15564619329 | `a2e4a0f7cd864f3c2ff04d345d94e9f769a370641bf79638c637184b60976b15` |
| Chromium Compatibility adversarial · 15566316409 | `0759cee8baf4b7fd91e016be838eabdc08659f66679a597626fd96b96dea511c` |
| Chromium Threaded adversarial · 15565259911 | `a5522b634d56641cb97d67db95b82370d0f501e697e25d0878bd8f3d37a46a7f` |
| Windows Firefox Compatibility adversarial · 15564984205 | `5595fe2881ac5b59aadee24a7171e2e03c7232e4e083c8d190209615e21c7343` |
| Windows Firefox Threaded adversarial · 15565033887 | `614771a7bad61eb1089d145707dad06f3458f988279205d285fa804e3db7e2b7` |

The consolidated `recovery/review.json` in the retained campaign directory joins
all eight original reports to their sealed packages and exact harness sources.
Windows CRLF bytes have their own retained hashes and are explicitly normalized
to LF for Git-source comparison. Compatibility native identity is
`8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`;
Threaded native identity is
`f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4`.
These are separate runtime-bound profiles, not cross-profile checkpoint
translation. The corrected harness's source checks retain SHA-256
`11b1625e81142ccca23ce8efc6d32b3bd30d268041fbd002209a49264cd87df2`;
its new exported-application result belongs to a later source and campaign.

## 2 December 2026 second continuation native file and recovery results

The second continuation campaign is
[46802097684, attempt 1](https://github.com/techrote/cybersand/actions/runs/46802097684),
at source `63bbcf0a77209a2a411672e87089a99714f04415`, tree
`fcbd8dfa6b038815a7df7c7e6232b40434913c11`. All twelve Files/recovery cells
completed: eleven passed, and the Windows Firefox Threaded two-tab route failed.
These results do not imply that the separate Application UX matrix passed.

| Original route | Result | Original artifact | Exact original ZIP SHA-256 |
|---|---|---|---|
| Chromium Compatibility file families | 66/66 passed | [15567379068](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567379068) | `2075181cbdb25ace50757c44ec7e9b7d9bbef66e0274619394e3546114fe0e6f` |
| Chromium Threaded file families | 66/66 passed | [15567348309](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567348309) | `7b26e2700daacce2de9fb2f26b9aa18f0a79d834789a340499f6cf106f2b7ee6` |
| Windows Firefox Compatibility file families | 66/66 passed | [15567307027](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567307027) | `f5c5dbec8eb809268a754d33d266200c5cb76e7d551e564bf2325f94ac60c1e5` |
| Windows Firefox Threaded file families | 66/66 passed | [15567896435](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567896435) | `a6094e1acbf8b5786fc87530ec7bed95ffda3b5d761bd3fa7601f98b3ca57b07` |
| Chromium Compatibility backup | 36/36 passed | [15567281934](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567281934) | `1b412704f4c8dc4b6c0c4208fd472cea2ed71b7090d306383153aed2002b1aeb` |
| Chromium Threaded backup | 36/36 passed | [15567378079](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567378079) | `945158149d9cebe1169b0a7bf1361e11aed13b1631cb4dc4a45f61a47d04db8e` |
| Windows Firefox Compatibility backup | 36/36 passed | [15568030011](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15568030011) | `cc8c26527b6556fbf4ec86f3aa4dd0f594a188f0c7eff256be07b1a9e22ed247` |
| Windows Firefox Threaded backup | 36/36 passed | [15567012853](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567012853) | `de0376e0fe53fc4803226efdc465d38973abc52554f95d252dc3c73997fd6a2a` |
| Chromium Compatibility two-tab/pre-ACK | 57/57 passed | [15567886627](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567886627) | `6f9b59eed382ab8fd1324573b23142f76d46a3cd820f96dedb3107ebb1bec2c6` |
| Chromium Threaded two-tab/pre-ACK | 57/57 passed | [15567492114](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567492114) | `4e72bd9f54bc9043b7d99fdb5f4b534f11892c98efdf7b9a145b6564b743362b` |
| Windows Firefox Compatibility two-tab/pre-ACK | 57/57 passed | [15568041053](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15568041053) | `9d9445cd5aea73c2fecab9a2d1fe203f53ba8da2110f8cbef1e8695ab6e8ff75` |
| Windows Firefox Threaded two-tab/pre-ACK | Failed after 9 positive checks | [15567556896](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567556896) | `c324a12dbd535568c5ab52e207eabf7d4a14d97d6df3dfcee51db78156abe4bf` |

Each file-family cell includes 35 added family checks within its 66 total
checks. It uses the actual exported application, ordinary UI and existing
validators. Material Audition refuses the altered profile digest, imports the
original into a draft, and requires explicit Apply before the native effective
value changes. Architecture stages one native operation, downloads its original
session, refuses an altered plan digest and reopens the valid session as
historical, requiring fresh approval. Strata checks the original Rear truss bay
128×80 native-ID part, refuses the altered digest, inspects the valid bytes and
performs the existing preview without native writes; placement remains
unapproved. This is not coverage of arbitrary parts, PNG conversion or all
authored documents.

Art is **export-only** in this route. An ordinary Direct JSON draw produces an
original native receipt, followed by preparation, cancellation through the
existing Cancel export control, fresh preparation and explicit download. Neither
preparation downloads automatically. The original JSONL retains its completed
native receipt and contains no provider request event. The receipt reports
8,633 checked and changed cells, zero refusals; these are original native
operation counts, not a claim about distinct cells. All four family cells retain
the original core-interaction, ordinary F2 exit and exact-build warm-reload gates.
Downloaded and deliberately altered fixture lengths and SHA-256 values were
verified from the original artifact ZIPs. No validator or automatic format
interpretation was added.

Each backup cell includes seven recovery UX checks within its 36 total checks.
All four retain exact original archive bytes, all three imported native
checkpoint records, and unchanged default-profile records while the imported
copy advances separately. The three passing two-tab cells each include 19
recovery UX checks within 57 total checks. They exercise owner conflict, safe
retry after release, and a separately labelled reload after the real database
transaction completed but before the original callback reached Godot. Their
captures retain database generation 22, committed manifest revision 11, and the
original application acknowledgement at generation 10. The original callback
remains withheld, all three committed native records are restored exactly, and
the normal loader publishes exactly revision 13 with zero startup catch-up ticks.
Each run observed and accepted the browser's beforeunload dialog; this is evidence
for those runs, not a universal warning guarantee or recovery from work that
never committed.

The remaining Windows Firefox Threaded failure is earlier than profile conflict:
the first VM saves correctly, but the second VM never publishes its launcher
observer within the unchanged 120-second gate. Both retained contender snapshots
are visible and focused, with a complete document, no bootstrap refusal, no native
scene and no reported request failure. Explicit activation therefore did not
resolve the original failure. Its zero console/page-error count does not prove
transport or worker startup completed. The failure remains open; bounded loader,
HTTP status/completion and worker diagnostics are a separate later harness change,
not a reinterpretation of this failed artifact.

That diagnostic follow-up has source SHA-256
`720519c2d404dcd6662e445a1f548afb42bd74ae3c1c7c39d02e6672cf31d474`.
It retains at most 64 request/resource/worker rows, bounded strings and two
whitelisted memory samples, and reads the actual loader notice/progress elements.
It does not fetch response bodies, change browser preferences, alter the
32-worker pool, mutate application/storage state or extend the 120-second gate.
Its event listeners detach when the launch attempt ends. Syntax/whitespace checks
and an independent lane review passed; receipts are under
`qualification/continuation-20261202/contender-launch-diagnostic-source-02/`.
No local two-tab replay was run: the existing pinned Firefox 142.0.1 diagnostic
on this same cloud host failed WebGL2 creation before native startup, with zero
native checks. Its original report is
`continuation-20261202/firefox-zoom-diagnosis/attempt1/report.json`, SHA-256
`19191814fc0e99b8ec449857b5073e745a0498b123d700b20896844184a9bec8`.
The new diagnostic still requires a separate Windows-hosted result.

Console classification is precise. Chromium file-family and backup reports have
zero console errors. Each Firefox file-family report retains 228 exact
`InvalidStateError: Navigated away from page` messages during intentional reload;
each Firefox backup retains 26. Each passing adversarial report retains two
expected profile-lock warning records. The failed Threaded Firefox report has no
console errors before its timeout. All twelve reports have zero page exceptions,
and no unclassified console error was found in the passing reports.

The sealed Compatibility package
[15567915521](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567915521)
has application-input SHA-256
`eb82f5cb837dc74b661ec58878692acf9cf083e3d84a1d525aa3e144d71d73fa`,
native SHA-256
`586c9f4a5d36bb744a0ba40088a7544bb0767d147dc428b4958dabe900957a34`,
and PCK SHA-256
`259f98eca24a8b15ab3691aa64973b7960a89cb96732e32160acfb05a01dcf1b`.
The sealed Threaded package
[15565564618](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15565564618)
has application-input SHA-256
`cc5c4300aa07976d5112236a40528bbb31ccef6bf48863be1a0d0118cf992c8c`,
native SHA-256
`c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada`,
and PCK SHA-256
`cafecbf40ab8b6ea95ec2776c428fb58f20783ff163769742d6dd7c4d058fd15`.
These newly built native identities differ from the first continuation campaign;
neither profile's checkpoints are silently translated to the other runtime.

Complete original ZIPs, API size/digest receipts, selected original members,
source-normalized Windows CRLF joins and the consolidated `recovery/review.json`
are retained under `continuation-20261202/hosted/46802097684/` outside the source
repository. The family harness's exact Git SHA-256 is
`9172cc78926a5826e21fe0ee89c54fb8f3b5f84bab571b8ea8012434f48260b9`;
the recovery harness is the corrected `11b1625e…` source identified above. These
are cloud-hosted results, not physical owner-device acceptance, and all earlier
failures and the original lost-`/tmp` custody disclosure remain intact.

## Staged checkpoint follow-up: separate preflight

The ordinary `persistent-backup` route now retains every original chooser,
fresh-VM continuation and default-profile assertion, then adds a bounded
staged-inbox sequence before the final default-profile check. It supplies the
original checksum-corrupted download to the original checkpoint importer,
requires explicit confirmation and observes the original checksum refusal.
It then stages the valid download, uses the real confirmation's Cancel control,
checks that the file and original bytes remain available, and retries through a
new original importer request. The adopted copy must have its own profile and
all three exact native records; the original default profile must still reopen
with its own unchanged records. The extension substitutes no validator, native
operation or storage call.

One local Chromium preflight passed **51/51**, with zero recorded page exceptions
and console errors, against the unchanged sealed `63bbcf0a` Compatibility
application. The extension's source SHA-256 is
`dec1d691f1b8fd5155f35f0ef6dd0cfcff4869ba71d1f5150ba9900425fd666c`.
All 42 sealed files remained byte-identical before and after execution. The
original report is retained at
`continuation-20261202/staged-checkpoint-preflight-chromium-63bb/attempt1/report.json`,
SHA-256 `967cc3bb3bfaba6b113d0da4eb83c7f27abac2df7b1261ce00b569c1bc108a3d`.
This older-application/newer-harness result is a preflight, separate from the
`fe9b8b57` campaign. A new source-matched Compatibility/Threaded and
Chromium/Windows Firefox qualification is required before promoting that
particular staged-checkpoint route.

## Disposition and selective adoption

**PROMOTE candidate:** request-only download wording, explicit two-tab guidance,
acknowledgement-aware recovery text and cancelled late-read rejection. Adoption
remains an integration-owner decision using the source-matched evidence above.

**CANDIDATE:** the staged file inbox and explicit operation confirmation.
Existing native validators remain authoritative. Staged authored starts passed
the [exported-application replay](display-input.md); the separate `63bbcf0a` route
above qualifies the bounded Material Audition, Architecture and Strata examples
and the export-only Art workflow. Other documents, native checkpoint import
through this staged inbox, and physical desktop ergonomics remain separate gaps.

**LAB:** selective leave-page warnings. Browser lifecycle coverage is incomplete
and the observer cannot supply a complete unsaved-state oracle.

**REJECT:** auto-routing ambiguous JSON; saving on close; marking download
requests complete; stealing another tab's lock; rewriting profile identity;
automatically deleting retained import copies.

## Primary API references

- [MDN file drag and drop](https://developer.mozilla.org/en-US/docs/Web/API/HTML_Drag_and_Drop_API/File_drag_and_drop): cancelling file drops prevents navigation; dragover admission and reading are separate.
- [MDN beforeunload](https://developer.mozilla.org/en-US/docs/Web/API/Window/beforeunload_event): warnings require activation, use browser-controlled text, are not reliable termination signals and should attach only when needed.
- [MDN download property](https://developer.mozilla.org/en-US/docs/Web/API/HTMLAnchorElement/download): requesting a download does not establish whether it occurs.
- [WHATWG download behavior](https://html.spec.whatwg.org/multipage/links.html#downloading-resources): user-agent download processing remains separate from page-side request issuance.

References checked on 1 December 2026. API limitations do not weaken CyberSand's
exact native checkpoint or acknowledged storage contracts.
