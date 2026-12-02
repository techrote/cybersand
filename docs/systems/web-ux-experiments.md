---
title: Browser UX experiments and adoption boundary
status: Current
document-kind: guide
scope: Opt-in WEB-UX-EXPERIMENTS-001 presentation, input, file and offline experiments; experimental Draft/HOLD
canonical-for: [web-ux-experiment-boundary, web-ux-lab-controls]
last-reviewed: 2026-12-02
related-documents: [../operations/web-threading.md, ../research/web-ux-experiments-001/README.md, ../research/web-ux-experiments-001/display-input.md, ../research/web-ux-experiments-001/files-recovery.md, ../research/web-ux-experiments-001/offline-share.md]
---

# Browser UX experiments and adoption boundary

**WEB-UX-EXPERIMENTS-001 is experimental / Draft-HOLD.** This is the current
guide to an opt-in laboratory, not a statement of mainline adoption or physical
browser acceptance. WEB-RENAISSANCE-002 owns integration. The laboratory starts
from `83f68cca90dc3b221eed54a39c63d74be24ebdf4` on that integration lineage and
lives on `research/web-ux-experiments-001`, with
[Draft PR #834](https://github.com/techrote/cybersand/pull/834) targeting the
integration branch. Its
[research record](../research/web-ux-experiments-001/README.md) owns dated
evidence and PROMOTE / CANDIDATE / LAB / REJECT dispositions. Promotion remains
a selective integration decision; there is no automatic merge.

The shared Workbench retains its simulation, materials, authoring tools, native
checkpoint identity and atomic persistence. The laboratory owns browser
presentation and transport only. The [Web platform runbook](../operations/web-threading.md)
continues to own the compatibility/threaded build, runtime and storage contracts.

## Activation, ownership and launch

Open the complete matching evaluator with **Open CyberSand UX Lab.cmd** on
Windows or `python3 serve_web.py --open --ux-lab` on Linux/macOS. These optional
launchers verify the same sealed payload and add `?web_ux=1` on the same origin
and port. They refuse an evaluator without the verified LAB receipt. The
packaged `UX-LAB-START.txt` gives first-use, save and return instructions.
For a matching static host or an already running preview, add `?web_ux=1` to
its application URL; save active work before reloading. Without this opt-in, the
laboratory does not mount and Godot retains ordinary adaptive canvas sizing.
The opt-in bootstrap fixes the canvas backing size at **1280 × 800** before
engine startup. This is a presentation surface, not the native World size.
Runtime, PCK, WASM and browser modules still belong to one verified payload.

The toolbar identifies Compatibility or Threaded and reports storage separately
from application readiness. “Ready” requires the existing application observer
to report native availability. Browser-protected storage is an eviction policy,
not proof of a saved checkpoint. The header also shows observed unsaved,
acknowledged, busy, locked, incompatible, unconfirmed-save or recovery state
while Web tools is closed. These labels reuse the files lane's recovery result;
other states retain the storage-capability label, without inferring a save.
On the launcher, the panel names the existing specimen and **Development
workbench** entries. Once a Workbench is observed ready, its guidance explains
the current tool, pause/return shortcuts and portable authored-start download.
Persistent areas instead direct the user to the existing profile status and
**Save & Menu**. Unknown scenes retain general focus instructions. These messages
use the existing observer and never infer a profile save from native readiness.

If initial readiness is still unreported after 30 seconds, one polite notice
points to **Web tools → About** and the original runtime diagnostics. It leaves
the existing loading progress visible, opens no dialog and performs no reload.
The deadline is informational; it neither declares an engine failure nor claims
that loading is continuing. Observed readiness clears only this notice and
preserves a separate download notice. An observed refusal retains its existing
priority and explains the failure. Either observation or destruction cancels
the pending deadline.

Web tools has keyboard-reachable **Display**, **Files**, **Share** and **About**
sections. On a sufficiently wide window it docks beside the canvas. Smaller
windows use an explicitly opened, named dialog; background painting is inactive
until it closes. Escape, the backdrop or Focus canvas returns to the application.
The profile-state button opens Files and recovery advice. About keeps the
original Browser tools diagnostics available. These changes preserve the same
canvas element and its native backing buffer.

| Owner | Source and responsibility |
| --- | --- |
| Packaged bootstrap | [browser_shell.py](../../tools/web/browser_shell.py): opt-in sizing, exact asset identity and startup refusal. |
| Product shell | [ux_lab.mjs](../../tools/web/ux_lab.mjs): launch, profile/storage summary, fullscreen, focus and summonable Web tools. |
| Display/input lane | [ux_display_input.mjs](../../tools/web/ux_display_input.mjs): presentation geometry and bounded input adaptation. |
| Files/recovery lane | [ux_files.mjs](../../tools/web/ux_files.mjs): explicit staged-file choice and read-only recovery advice. |
| Offline/share lane | [ux_offline_share.mjs](../../tools/web/ux_offline_share.mjs): presentation links and honest offline/install status. |
| Existing application owners | [web_platform.gd](../../godot/scripts/web_platform.gd), [web_file_transfer.gd](../../godot/scripts/web_file_transfer.gd) and [web_persistent_storage.gd](../../godot/scripts/web_persistent_storage.gd): capability observation, original importer callbacks and atomic storage. |

Optional DOM subscribers use the existing application publication. They retain
no observer history and change text only when its meaning changes. No new
continuous dashboard, storage writer or simulation owner is introduced.

## Fullscreen, scaling, focus and bounded touch

**Fullscreen** enters or exits through the browser API; unsupported or refused
requests produce an actionable result. Browser Escape keeps its exit meaning.
**Focus canvas** closes the browser panels and returns keyboard focus without
resuming paused simulation. **Web tools** remains available to restore controls.

Choose **fit**, **integer** or **readable** scaling. Fit and integer geometry is uniform, letterboxed and
aligned to device pixels; integer scaling uses whole physical-pixel multiples
when they fit. A window smaller than the reference surface uses an explicit
fractional-fit fallback so controls remain reachable. High DPI changes this
presentation calculation, not native World coordinates. **Readable** keeps the
full 1280 × 800 canvas at one CSS pixel per canvas pixel. A smaller viewport
scrolls instead of shrinking native controls. Browser zoom can then enlarge
those controls. Move viewport focuses a named scrolling region: arrow and
Page Up / Page Down keys move it, and Enter returns to CyberSand. These region
keys do not become native painting or camera commands. Scrolling or clipping a
held gesture cancels input through the existing focus adapter.

The existing Browser
tools crisp/filtered control remains the interpolation owner. Standard, focus
and exhibition modes rearrange browser presentation and keep normal authoring
available; they do not create a separate reduced application.

Pointer capture is paired with cancellation when the pointer leaves the
canvas, capture is lost, focus/visibility changes, a DOM control takes input,
or resize/fullscreen changes geometry. Cancellation goes through the existing
canvas-blur path so the scene cancels a gesture before releasing held input.
Reserved browser navigation, reload, tab and address-bar shortcuts retain
their browser defaults. Ordinary game shortcuts still belong to CyberSand.

Touch starts **off**. The explicit LAB modes map one finger to paint or pan;
zoom buttons operate around the most recent touch point. A second finger
cancels the active gesture, and all fingers must lift before another starts.
The touch anchor is retained in backing-canvas coordinates, so a resized or
docked browser layout does not silently retarget the zoom. Changing from native
touch to LAB ownership while fingers are down is refused.
Only relevant touch controls receive larger targets. This is a bounded
feasibility experiment: cloud PointerEvent emulation establishes neither
physical tablet support nor desktop-equivalent mobile authoring.
See the [display/input experiment](../research/web-ux-experiments-001/display-input.md)
for executed cases and remaining ergonomic gates.

The browser controls expose labels, keyboard tab navigation and a focus border
that stays visible inside the clipped canvas viewport. The styles support
forced colors and reduced motion. The accessibility fixture measures 26 named
normal-theme text/background pairs against the
[WCAG sRGB contrast formula](https://www.w3.org/TR/WCAG22/#dfn-relative-luminance),
using an unrounded 4.5:1 threshold. This is a specified-color check for opaque
DOM surfaces and unselected text. It does not measure native-canvas text,
screen-reader behavior, occlusion, monitor quality or whole-application
accessibility conformance.

## Files, save acknowledgement and reload recovery

The file inbox stages one opaque, nonempty file of at most 64 MiB. It accepts
`.cybersand`, `.cyspbackup`, `.json` or `.png` transport; a suffix is not format
validation. Direct drop prevents browser navigation and reports multiple files,
folders, unsupported types and limit refusals. Staging does not read the file
or choose an importer. Open the intended existing import command, then confirm
the staged file against that command's accepted types and bound. Ambiguous
JSON is never silently routed between Material Audition, Architecture/Strata
or Art. The original application validators decide whether those bytes are
valid, compatible and adoptable.

Cancellation discards ownership of an outstanding read; a late result cannot
reach a replacement import request. Browser file reading itself is not claimed
to be abortable. **Choose another file** opens the ordinary picker for the same
selected importer while retaining the staged inbox file. The transfer status
distinguishes choosing, confirmation, reading, delivery, cancellation and failure.
Delivery is not validation or adoption; expandable current application messages
retain the original owner's wording and explicitly may describe another action.
A **download requested** notice means bytes were handed to the
browser: check its downloads for the completed file. Neither an in-memory save
nor the download attribute proves a durable downloaded copy.

Recovery advice reads the existing profile observer without writing storage:

| Observed condition | User-facing action and limit |
| --- | --- |
| Unsaved or busy | Use the profile's Save / Cancel controls as offered and wait for acknowledgement. |
| Acknowledged | Report the last observed durable generation; keep a portable checkpoint and matching evaluator. |
| Confirmation missing or recovery required | Keep the tab open and use the application's recovery controls; the panel cannot confirm publication. |
| Open in another tab | Switch to the owning tab, use Save & Menu, then retry; ordinary Workbench is a separate safe option. Ownership is never stolen. |
| Incompatible checkpoint/runtime | Read the original refusal and use the matching evaluator; never alter identities to force restore. |
| Storage unavailable | Use a supported HTTPS/localhost origin with storage allowed, or retain files through downloads. |

Compatibility and Threaded have separate profile identities. Origin, including
port, remains part of browser-storage ownership. The existing Web Lock,
generation comparison and atomic IndexedDB transaction completion continue to
own publication and acknowledgement. A reload is not a save acknowledgement.
The loader checks the complete stored checkpoint: a transaction can finish
before its confirmation reaches the page, so an unacknowledged save may still
be recovered after reload. Work outside a complete committed checkpoint is not
promised recovery. A conditional `beforeunload` listener warns only for observed dirty,
busy or recovery states; it performs no write and cannot guarantee crash or
mobile recovery. It is removed after the observed state no longer needs it.
Ordinary authoring controls are not all tracked as persistent-profile changes.
The [files/recovery experiment](../research/web-ux-experiments-001/files-recovery.md)
records exact coverage and this distinction.

## Static/offline delivery, install refusal and sharing

Use the complete verified evaluator with its local server for offline use;
opening an extracted HTML file through `file://` is not a supported launch.
Keep that server running and retain the evaluator beside native checkpoints
that depend on its runtime. A page once loaded from a remote host is not a
verified offline package. The status panel does not independently verify files.

The separate `resident-offline` qualification route tests an already loaded,
source-identified native session under browser-context offline emulation. It
requires a unique uncached HTTP request to fail, then uses the original controls
for a new world, paint, play/pause and an authored download. It attempts online
restoration even after a failure and compares the complete release identity
before the ordinary warm reload. This route does not qualify cold offline
startup, a PWA, unrestricted network isolation or an operating-system
disconnection. Its actual platform results belong to the source-bound lane
record; the existence of the test is not a support claim.

**No PWA or service worker is installed.** The opt-in bootstrap refuses engine
startup when an existing controlling worker is present or worker ownership
cannot be checked. It instructs the user to choose an intact evaluator on a
clean origin or a version URL outside the worker's scope. It never unregisters
a worker, clears caches or deletes site data. Export work before changing
origins. Installability remains deferred until a complete version-bound cache
and invalidation protocol can preserve application/native identity.

The [static deployment auditor](../../tools/web/audit_static_deployment.py)
compares a verified local inventory with every deployed response's bytes and
required headers. Reports belong outside the sealed payload. Threaded hosting
requires HTTPS or localhost and the documented COOP/COEP/CORP isolation headers;
compatibility remains the separate choice where isolation cannot be supplied.
Use the [hosting examples](../../tools/web/hosting/HOSTING.md) and existing
payload verifier. HTTP integrity alone does not qualify browser execution.

Presentation links encode only `web_ux=1`, `ux_link=1`, `ux_view` and `ux_scale`.
Values are whitelisted; unknown, duplicate or incomplete settings apply
nothing. Link creation rebuilds the query and removes credentials and the
fragment. It carries no World, checkpoint, filename, profile name, credentials
or touch setting. A small `cybersand-web-view-v1` download contains the same
view/scale settings. Load view settings accepts one strict UTF-8 document up to
4 KB, rejects unknown and duplicate fields, and previews it before explicit
application. Its settings cannot change the World, profile or touch mode.
Cancellation aborts this small FileReader operation and fences late results.
Share authored starts/scenes through their existing file
exporters and validators; there is no sharing backend. Read the
[offline/share experiment](../research/web-ux-experiments-001/offline-share.md)
for the cache-identity decision and static-host limitations.

## Capabilities, qualification and selective adoption

The panel explains unavailable subprocesses, unrestricted disk access and
private model-service credentials instead of presenting dead browser controls.
Long operations retain the active tool's progress/cancellation ownership; an
indivisible native step must finish before the browser can respond. The shell
does not promise cancellation or recovery beyond those application contracts.

Qualification keeps separate layers:

| Layer | Relevant checks and claim boundary |
| --- | --- |
| Pure contracts | `node --test tools/web/test_ux_lab.mjs tools/web/test_ux_display_input.mjs tools/web/test_ux_files.mjs tools/web/test_ux_offline_share.mjs`; Web Python contracts include shell/payload and static-auditor checks. |
| Real browser fixtures | [generated shell](../../tools/web/test_ux_lab_dom.mjs), [input](../../tools/web/test_ux_display_input_dom.mjs), [files](../../tools/web/test_ux_files_browser.mjs), [offline/share](../../tools/web/test_ux_offline_share_dom.mjs), each separately in Chromium and Firefox. Synthetic application sinks are labelled; these do not execute native validators or qualify the World. |
| Exported application | [browser-ux scenario](../../tools/web/ux_app_scenario.mjs) through [web_browser_smoke.py](../../tools/web_browser_smoke.py), alongside existing importer, persistence and two-tab routes; retain exact PCK/WASM/shell identity and original failed attempts. |
| Static / Windows evaluator | Verify whole-payload identity and actual server headers; exercise extracted Windows preview separately from DOM fixtures. |
| Physical acceptance | Owner Firefox/TITAN RTX and physical tablet evaluation are unavailable in this cloud-only mission. |

Source-bound cloud qualification covers both exported profiles in Chromium and
hosted Windows Firefox, plus Compatibility checkpoint and two-tab recovery.
Read the [dated qualification ledger](../research/web-ux-experiments-001/qualification.md)
for exact sources, original reports, test corrections and remaining limits.
Small-window authoring remains a candidate: native targets are small at 960
pixels and an open panel covers right-hand controls. Physical DPI, browser-chrome
and touch acceptance remain unavailable.

The files lane's [dated Firefox follow-up](../research/web-ux-experiments-001/files-recovery.md#firefox-reload-follow-up-2026-12-01)
records a reproducible reload-apparatus failure, its bounded investigation and
a corrected 36-check local fixture pass with the product module unchanged.
That pass exercises a trusted page-initiated reload and preserves a separate
ordinary automation-reload check; browser chrome, crash and physical-owner
behavior remain separate. The earlier workspace interruption lost the files
lane's `/tmp`-only raw receipts. Source bytes and contemporaneous outcome/hash
records survived, with the [custody gap explicit](../research/web-ux-experiments-001/files-recovery.md#raw-receipt-custody-after-the-workspace-interruption).
Fresh workspace/hosted results require their own retained source and evidence;
they cannot recreate lost receipts or qualify native execution by inference.
The [cloud workflow](../../.github/workflows/web-ux-experiments.yml) defines
campaigns; workflow presence is not execution evidence. WEB-RENAISSANCE-002
may selectively adopt qualified experiments without importing the entire LAB.
