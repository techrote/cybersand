---
title: Web UX file transport and recovery experiment
status: Current
document-kind: research
scope: Opt-in file inbox, request receipts and observational recovery guidance; Draft/HOLD
last-reviewed: 2026-12-01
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
decide which acknowledged checkpoint can reopen. Unpublished staging is never
labelled as a save.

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
The cause is not proven to be memory exhaustion. Hosted Firefox qualification
remains open; the local failed run is not treated as a product assertion pass.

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
Hosted qualification remains pending at this checkpoint. New runs must retain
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
exported-application and Windows jobs have their own outcomes. At this checkpoint,
native/exported-application qualification remains pending. The local fixture
pass does not establish native import validation, crash or power-loss recovery,
physical Windows Firefox/TITAN RTX acceptance, or physical touch support.

## Disposition and selective adoption

**PROMOTE candidate:** request-only download wording, explicit two-tab guidance,
acknowledgement-aware recovery text and cancelled late-read rejection. Adoption
still requires integration-owner review and source-matched application evidence.

**CANDIDATE:** the staged file inbox and explicit operation confirmation.
Existing native validators remain authoritative; the full owner-visible route
requires exported-application replay and physical desktop evaluation.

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
