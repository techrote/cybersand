---
title: Browser display and input experiments
status: Current
document-kind: reference
scope: Opt-in WEB-UX-EXPERIMENTS-001 presentation, input translation and cloud qualification boundaries
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../operations/web-threading.md]
---

# Browser display and input experiments

**Experimental / Draft-HOLD.** These are selectively adoptable additions to
WEB-RENAISSANCE-002, based on `83f68cca90dc3b221eed54a39c63d74be24ebdf4`.
They do not change simulation laws, application tools, checkpoint identity or
the default Web launch. The [Web platform contract](../../operations/web-threading.md)
continues to own production integration and owner acceptance.

## Implemented experiments

| Experiment | Behavior | Disposition |
|---|---|---|
| Fixed backing canvas / fit | `?web_ux=1` selects a 1280 × 800 backing canvas before engine startup, matching the existing staged Web viewport. CSS fits it uniformly into the remaining window below the browser bar. | CANDIDATE: compare owner readability and GPU cost with ordinary adaptive sizing. |
| Integer device scaling | Choose the largest whole physical-pixel multiple that fits. Both extent and origin align to device pixels. If even 1× will not fit, visibly report fractional fit rather than crop the application. | CANDIDATE: actual screen appearance remains an owner test. |
| Readable size / browser scrolling | Keep the complete backing canvas at 100% CSS size inside a named scroll region. Arrow, Page Up/Down and Home/End navigate the region; Enter returns to the same application canvas. Browser zoom can enlarge its controls. | CANDIDATE: separate scroll navigation is a desktop accessibility experiment; native and physical qualification for the new wrapper must be recorded independently. |
| Focus / exhibition chrome | Set presentation attributes for the parent shell to quiet browser controls while preserving a summon control. The Godot Workbench remains the same application. | LAB: this does not hide application authoring features or replace its UI. |
| Native pointer boundary | Capture an active mouse pointer and cancel through canvas blur when it leaves the canvas, loses capture/focus, or a lifecycle transition occurs. | CANDIDATE: retain the actual engine focus-release route during integration. |
| Browser shortcuts | Preserve browser defaults for address/reload/tab/find/zoom/fullscreen commands while leaving application Save, Copy, Paste, Undo and Redo with the application. Fullscreen Escape does not also become a gameplay shortcut. | PROMOTE for focused integration review; actual app qualification remains separate. |
| One-finger paint / tap | Translate one finger to the existing left mouse input path. The selected Workbench tool remains authoritative; this can paint, select or tap existing controls. | LAB: physical touch usability unqualified. |
| One-finger pan | Translate one finger to the existing middle mouse input path. Explicit zoom buttons use the ordinary wheel path at the last touched canvas position. | LAB: physical touch usability unqualified. |
| Multiple-finger refusal | Cancel the owned gesture and require fingers to lift before starting again. No experimental pinch interpretation. | LAB: bounded, deliberate refusal. |

Integer scaling describes the final application canvas. Native world-cell zoom
and Godot UI scaling are separate. A 320-pixel window necessarily shrinks the
full desktop layout: the browser controls remain reachable, but this experiment
does not establish that all embedded Godot controls are comfortable on a phone.

## Controls and integration seam

[ux_display_input.mjs](../../../tools/web/ux_display_input.mjs) exports
`mountDisplayInputLab({win, doc, canvas, host, viewport})`. The returned object supplies
`getSettings()`, `applySettings()`, `refreshLayout(reason)`, `focusViewport()`,
`snapshot()` and `destroy()`. Settings are
strictly limited to:

```json
{"view":"standard","scale":"fit","touch":"off"}
```

Accepted views are `standard`, `focus` and `exhibition`; scales are `fit`,
`integer` and `readable`; touch modes are `off`, `paint` and `pan`. Invalid settings are refused
as one request. The share lane may carry only view/scale; enabling touch is a
local explicit choice. The adapter reads only the `web_ux=1` opt-in itself and
does not implement a competing URL parser or preference store.

The parent shell owns launch status, fullscreen, file UX and mode presentation.
The display module emits `cybersand-ux-settings-change` and sets
`data-cybersand-ux-view` / `data-cybersand-ux-scale` on the root HTML element.
The parent owns a zero-padding viewport wrapper containing the same canvas
node, including its measured toolbar and dock bounds. It emits
`cybersand-ux-viewport-change` on `window` when those bounds change. The display
module owns only the canvas layout and wrapper overflow. A legacy consumer
without a wrapper uses `--cybersand-ux-top-inset` and refuses `readable`
atomically instead of claiming an unavailable scrolling surface. The module
emits `cybersand-ux-focus-viewport` before moving focus; a parent modal must
remove `inert` synchronously. There is no private Godot scene access. All
application controls remain available; readable mode reaches the full canvas
by scrolling rather than fitting every control into the window at once.

Before constructing `Engine`, the opt-in bootstrap selects
`GODOT_CONFIG.canvasResizePolicy = 0`, sets the backing dimensions and publishes
`CyberSandUXDisplayBootstrap` with schema
`cybersand-web-ux-display-bootstrap-v1`. The module refuses geometry ownership
without that matching marker. CSS resizing and the engine's adaptive canvas
policy must never compete. Ordinary launches keep their existing policy.

The pinned Godot 4.7
[display implementation](https://github.com/godotengine/godot/blob/4.7-stable/platform/web/js/libs/library_godot_display.js)
returns early for resize policy zero, including fullscreen. The
[input implementation](https://github.com/godotengine/godot/blob/4.7-stable/platform/web/js/libs/library_godot_input.js)
converts CSS coordinates using `canvas.width / rect.width` and the corresponding
height ratio. No private coordinate mutation or direct World edit is used.

## Input ownership and cancellation

Godot 4.7 consumes `window.pointermove`, `canvas.mousedown`, `window.mouseup` and
`canvas.wheel`. The touch adapter sends a synthetic mouse-type PointerEvent for
motion and ordinary MouseEvents for buttons through those public browser
channels. It supplies movement deltas, because Godot uses them for middle-button
pan. A mousemove-only adapter would not exercise the pinned engine's motion
path.

While touch LAB is enabled, the original touch PointerEvents and TouchEvents
are consumed before they can also reach Godot. This avoids duplicate engine
touch-to-mouse emulation. Ordinary desktop mouse input is left with the engine;
the adapter owns only capture and cancellation. Native browser touch input is
unchanged when LAB touch is off.

Enabling LAB touch while a native touch is still held refuses with an instruction
to lift all fingers first. Otherwise a late native touch-end could be swallowed
by the newly enabled adapter. Changing an already owned LAB gesture cancels it;
it cannot silently become a different tool mid-stroke.

Cancellation uses actual canvas blur. WEB-RENAISSANCE-002's existing
`CyberWebPlatform` drains buffered input, cancels the current scene gesture and
then releases observed held buttons as cancelled events. The UX module never
substitutes an ordinary mouseup on a cancelled gesture; doing so could commit a
selection or shape. Normal touch release deliberately follows the ordinary
mouse-up commit path.

Cancellation boundaries include leaving the visible canvas/viewport intersection, lost pointer capture,
pointer cancellation, another DOM control, canvas/browser focus loss, tab
visibility loss, page exit, viewport scrolling/docking, resize and fullscreen
transitions. Visual-viewport movement also retires held input. A page lifecycle
boundary retires touch tracking even if the browser never delivers the old
touch end. A new pointer-down is required to start again.

Touch zoom retains its anchor in backing-canvas coordinates and remaps it through
the current bounding rectangle. A scrolled-out anchor refuses visibly. A narrow
inert tools dialog must close before zoom can focus the canvas; no wheel is
forwarded if focus fails. The ordinary native wheel handler remains authoritative.

The browser-shortcut listener stops propagation to the engine but does not
prevent the browser's default action. Ctrl/Cmd+S/C/V/Z/Y remain with existing
authoring controls. F6 and Shift+F6 retain browser defaults; actual browser-chrome
traversal remains a physical acceptance task. DOM selects/buttons keep their own
keyboard events. The parent handles its modal Tab boundary.

## Cost and accessibility boundaries

There is no animation loop, timer, observer, retained event transcript or
per-frame DOM update in this module. Layout work occurs only on settings,
resize, fullscreen and explicit parent geometry changes. Input work is
proportional to pointer, focus and scroll events;
the snapshot contains counters and current presentation state, never a history
of coordinates, pressed keys or simulation data.

The packaged LAB backing buffer is 1,024,000 canvas pixels (1280 × 800), matching
`tools/build_web.py`'s existing staged Web viewport. It can render more pixels
than an ordinary small adaptive window and fewer than a large high-DPI adaptive
window. That is a presentation tradeoff, not a claimed performance improvement.
No native timestep, worker count, world extent, active-region or simulation
schedule changes.

The module uses labelled native selects/buttons, visible keyboard focus,
polite status only on meaningful changes and no animation. Its zoom buttons
have 44-pixel minimum targets; other LAB controls grow for coarse pointers.
This does not globally enlarge desktop Godot UI. A physical tablet, virtual
keyboard, screen reader and owner Firefox/TITAN RTX evaluation remain open.

## Qualification and retained limits

The pure [layout/shortcut tests](../../../tools/web/test_ux_display_input.mjs)
cover fractional DPR, integer fit, fallback, aspect ratio, invalid dimensions
and browser/application shortcut boundaries.

The [real-browser fixture](../../../tools/web/test_ux_display_input_dom.mjs)
uses the actual module and CSS against a synthetic engine-shaped input sink.
Its retained original routes use a larger 1920 × 1080 reference to stress generic
geometry; that fixture size is not the packaged Web reference size. The new
wrapper routes use 1280 × 800 and exercise readable scrolling, clipping and
backing-coordinate touch anchors. The parent-generated integrated fixture
separately exercises the actual 1280 × 800 bootstrap.
It exercises native DOM focus, mouse/capture, resize, fullscreen, downloads-free
touch input and DPR contexts. Chromium drag uses trusted DevTools touch events;
both browsers use Playwright's trusted touchscreen tap. Firefox drag and
multi-touch cancellation use explicitly labelled synthetic PointerEvents.
Those event-contract checks do not certify native World edits or hardware feel.

An initial Chromium 141.0.7390.37 run passed 27 checks on module SHA-256
`8d2dbd2509b49599ab16bce3c4ecb4ade5f8c737d6f1bb84a17b24d393c20bb5` and stylesheet
`64df60f94fbc375272c88f8d6bbbb59dcb1cc97d69d9dc52253d1fcf08b8216a`.
The subsequent explicit fullscreen-Escape guard and additional lifecycle
regressions received a separate final-source run; the initial pass is not relabelled.

The first Firefox 142.0.1 fixture exposed an apparatus issue: Playwright
`hasTouch=true` suppresses mouse PointerEvents even while it supplies ordinary
mouse compatibility events. A minimal browser probe reproduced that difference
and confirmed mouse PointerEvents under `hasTouch=false`. The runner now uses
separate sequential desktop/touch contexts. Its first corrected Firefox replay
terminated at `browserContext.newPage`, before any checks, during shared-host
resource pressure. This is retained as incomplete execution, not a product pass.
The lane's sequential replays passed **30/30 Chromium and 30/30 Firefox** on Linux
x86-64, with no page or console errors. They use module SHA-256
`bfdd08e0effb7eaf46d7619c9d1edd99cd512f61afc914e3df7b708089f3875f`, unchanged stylesheet
`64df60f94fbc375272c88f8d6bbbb59dcb1cc97d69d9dc52253d1fcf08b8216a` and harness
`be2dbd72b5b02196f668a9e4fb98b7699c7be540e8bed173de5fe12a5b24c32d`.
These final passes include the native-touch-to-LAB ownership refusal, missing
touch-end lifecycle recovery and fullscreen Escape propagation guard. Earlier
failed/incomplete attempts remain distinct; the mission's final qualification
ledger records their custody and broader integration outcomes.

The later [generated-shell fixture](../../../tools/web/test_ux_lab_dom.mjs) runs
the actual Python installer, copied modules/styles and extracted platform bridge
together. Its Engine is an explicitly labelled configuration/startup sink. It
tests the ordinary no-LAB route, opt-in 1280 × 800 startup, source hashes, launch
and recovery messages, fullscreen, 1600/1920/360-pixel layouts, focus, panel modes,
staged drops, zero repeated-observation DOM mutations, presentation links and
original settings downloads. A real service worker is created only on a fresh
local test path to verify pre-engine refusal without unregistering it.

That composed route exposed one additional bug: the display section stopped
Escape before the parent panel could close. Letting only Escape bubble to that
owner fixed the actual failure. Chromium then passed **37/37** with no page or
console errors on display module
`216ddd061e42fc882317b104534105c3b367d9fd032d70dbb866d6c5f77cafb6` and integrated
harness `eb8b5ecd85299c390680823ba08c007abe6ed4ae59163732d7acaae762440695`.
The full source/asset inventory is in its original report. The original failed
Escape receipt remains distinct from that correction.

Two integrated Firefox runs completed 28 and 26 positive checks before browser
termination; the retained diagnostic replay records a content process exiting
on signal 9. They remain failed/incomplete aggregate runs. This is not an
assertion failure or a complete Firefox integration pass; neither the cause of
the kill nor the remaining route outcomes is inferred. Hosted replay of the
unchanged strict fixture remained required at that checkpoint; the completed
hosted sections below record later sources separately. The earlier 30-check
Firefox lane pass does not qualify this later composed shell.

Reproduction, using the pinned `tools/web/package-lock.json` installation:

```sh
node --test tools/web/test_ux_display_input.mjs
node tools/web/test_ux_display_input_dom.mjs --browser chromium --output /tmp/ux-display-chromium
node tools/web/test_ux_display_input_dom.mjs --browser firefox --output /tmp/ux-display-firefox
node tools/web/test_ux_lab_dom.mjs --browser chromium --output /tmp/ux-integrated-chromium
node tools/web/test_ux_lab_dom.mjs --browser firefox --output /tmp/ux-integrated-firefox
```

Run browsers sequentially on constrained shared hosts. Each output retains the
module/CSS hashes, browser version, per-check scope and screenshots. Actual
CyberSand WASM execution and physical owner evaluation remain separate gates.


## Hosted native application qualification — 2026-12-01

The completed [hosted campaign 46559637847](https://github.com/techrote/cybersand/actions/runs/46559637847)
qualifies the actual Godot/WASM application at source
`b94f81ea8a15684bce743e16c495b5803b1c144e`, clean tree
`0263a7fc80e9688ff1b84602e1c8a2c574e4150a`. This is later evidence than the
local fixture history above; it leaves those original failures unchanged.
The [application scenario](../../../tools/web/ux_app_scenario.mjs), run by the
[pinned workflow](../../../.github/workflows/web-ux-experiments.yml), used headless
Chromium on Linux and headed Firefox on hosted Windows. Both used ordinary
product controls and native observations with the opt-in LAB. Each full route
passed **41/41 checks**, including **20 browser UX checks**. The job budget was
1,200 seconds per browser command, with the scenario's existing bounded waits.

| Host / browser | Profile | Isolated actual application | Plain static host | Original application artifact |
|---|---|---|---|---|
| Linux x64 / Chromium 141.0.7390.37 | Compatibility | 41/41 PASS | 41/41 PASS, same native UX route without isolation headers | [15446180502](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15446180502) |
| Linux x64 / Chromium 141.0.7390.37 | Threaded | 41/41 PASS | 3/3 PASS, expected pre-application isolation refusal | [15444854197](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15444854197) |
| Windows x64 / Firefox 142.0.1 | Compatibility | 41/41 PASS | 41/41 PASS, same native UX route without isolation headers | [15444469957](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15444469957) |
| Windows x64 / Firefox 142.0.1 | Threaded | 41/41 PASS | 3/3 PASS, expected pre-application isolation refusal | [15445617487](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445617487) |

All four original artifact archives were downloaded and independently matched
to GitHub's SHA-256 digest. Each report's `build_info` exactly equals its retained
`served-build-info.json` and the corresponding delivery manifest. All four
delivery manifests also exactly match the original sealed evaluator manifests
retained from build artifacts `15444733744` (Compatibility) and `15445552019`
(Threaded). Application input manifest hashes are profile-specific:
Compatibility `989da38b98765f61a34eb57cfa903845c342960bfbd84506a4fbb583106455fa`;
Threaded `4a8738ab86e89e6784777947cff984e6d02aa842fc314e14dd4b583cf30a90bd`.

The served display module is
`216ddd061e42fc882317b104534105c3b367d9fd032d70dbb866d6c5f77cafb6`, its CSS is
`64df60f94fbc375272c88f8d6bbbb59dcb1cc97d69d9dc52253d1fcf08b8216a`, and the parent
LAB module is `a1c93162bd3b1d3004495bdc66672edd7e0c66ba3d411daac9420a7cba6de65b`.
The b94 application harness records
`fa017194081b36fa668f8bb7f060f7be2ce14b604cc9425c6b86cce4309d2165` on Linux and
`cb5f5b1e06c6d57fa33cffd78de947d7046b3b540777f01d28d50031a061ab38` on Windows.
The latter is exactly the CRLF form of the same checked-in scenario; both byte
identities were verified, rather than substituting one platform's source hash.

### Native outcomes and limits

The actual application kept its 1280 × 800 backing canvas and paused native
identity through display changes. Browser controls entered and exited
fullscreen. Exhibition controls remained summonable; Escape closed the tools
panel and returned DOM focus to the canvas. Opening tools released an observed
held engine key. Leaving the canvas cancelled an actual native paint gesture
without committing a world mutation. The native scenario also reached the
existing corrupt/valid import validators and round-tripped original authored
start bytes through an actual browser download. Its idle observation check
found no repeated semantic status renders. These are functional results, not
frame-rate, latency or owner GPU acceptance.

The native touch seam painted and released, and ordinary zoom/pan changed the
real camera while preserving native world identity. Chromium used trusted
browser input-protocol touch events. Firefox used explicitly synthetic touch
PointerEvents through the real adapter, Godot input and native application.
Neither establishes physical touchscreen, tablet palm rejection, virtual
keyboard or comfortable touch authoring support. Touch remains **LAB**.

One attribution limit remains in the b94 native integer-layout receipt. The
scenario requests 1920 × 1080, but its wait accepts an already-true `integer`
flag. Chromium therefore recorded the preceding 1600 × 1000 layout
(`left=160`, `top=124`); Firefox recorded the settled 1920 × 1080 layout
(`left=320`, `top=164`). Both receipts establish a 1280 × 800 canvas at 1× device
scale. The Chromium receipt alone does not establish settled native geometry
at the larger requested window. The independent generated-shell resize tests
remain separate evidence.

The subsequent test-only correction waits for the actual 1920 × 1080 browser
viewport, the matching centered layout and the actual canvas bounds. It renames
the gate to `ux-integer-device-presentation-at-1920x1080`, keeps the same 41 gates
and timeouts, and changes no product behavior. Its LF source hash is
`41f5988810e2376ad203a1c86cb3e69dd8e6aaa3cab8d830e2ecc87950d6e966`.
Syntax and focused diff checks passed; hosted native replay was pending at that
checkpoint. The corrected-source replay below closes that gap. The b94 outcomes
are not assigned to the corrected bytes.

All actual application reports contain zero unhandled page exceptions.
Chromium has zero console errors. Each Firefox application route retains 33
exact `InvalidStateError: Navigated away from page` messages during intentional
reload, recognized only by the existing phase-and-text-specific teardown gate
in [browser_smoke.mjs](../../../tools/web/browser_smoke.mjs). These messages were
not deleted or relabelled as zero errors. Each threaded plain-host refusal
retains its expected missing-isolation error, reports no application startup
and records zero created workers.

### Visual review of the real application

The retained `ux-960-layout.png` and `ux-complete.png` were individually reviewed
for all four primary browser/profile lanes, and their bytes matched the
screenshot hashes in their reports. These are actual native application
images, not the generated-shell fixture.

At 960 × 700, the browser bar, readiness message, close control and labelled
inputs are readable and fit within the window. The explicit fallback message
correctly describes a 1280 × 800 backing canvas displayed at 960 × 600 CSS
pixels. The real native toolbar and painted world remain present. However,
native toolbar text and targets are small at this 0.75 fit, and the open
424-pixel tools panel covers much of the right-hand Workbench. At 1600 × 1000,
the native world and authoring controls are clearer; the completion screenshot
intentionally has the panel scrolled to file/share controls. It still overlays
native controls, with its top content above the scroll position. The bar's
Web tools control remains available. The existing lower-right Browser tools
control also overlaps the native Launcher corner.

No inspected image shows a blank native canvas or browser controls escaping
the viewport. Reachability, summonability and the tested native interactions
pass; these images do not prove comfortable full authoring in a small window.
Fixed scaling remains **CANDIDATE** with an explicit ergonomic/physical evaluation
gap; focus/exhibition and touch remain **LAB**. There is no separate retained
fullscreen screenshot; fullscreen acceptance here is the actual browser
transition assertion. Physical Alt-Tab/browser chrome, monitor DPI appearance,
owner Firefox/TITAN RTX and tablet behavior remain unqualified.

### Exact artifact and report custody

Archive hashes below identify the original GitHub evidence ZIPs. Report paths
are relative to their named artifact, so the two host configurations are not
confused.

| Artifact | Original archive SHA-256 |
|---|---|
| `15446180502` | `77e9527c2e1fa890434ca45867fc512321540a9fb2bd8ff845777c1af216e482` |
| `15444854197` | `2c08bce7b18a9a4c75af43f2e1b7616c2023dcf96fce04d1ff5e7ee7cb1be8fa` |
| `15444469957` | `31b39c811c06f0185b1cc21dddc558487beba392c6bc90e317414022e88d3a2e` |
| `15445617487` | `31eda3aca290083ed6faaa6ba94260086b15ee6eb542358d89dfbfd36bcf0c95` |

| Artifact | Report | Original report SHA-256 |
|---|---|---|
| `15446180502` | `browser-ux-chromium-compat/report.json` | `0f2cb9c8a2803c05d04f4ead60a21ce436a8904fdf86d1e9eb5293a55b5481cc` |
| `15446180502` | `plain-host-chromium-compat/report.json` | `bb7a2973f7832f1bbf5a255cec169ff6b6315570d92c297b6293b38b84130f62` |
| `15444854197` | `browser-ux-chromium-threaded/report.json` | `0694b906ff48230d139d1c2d3ef02915f5207334a91647adad4191bda598d6ef` |
| `15444854197` | `plain-host-chromium-threaded/report.json` | `d5bc2d2120fc231f992ae70cfebee88a501691ff3270ea839b937d8ea19350bc` |
| `15444469957` | `browser-ux-firefox-compat/report.json` | `cf426cc66aeb012a8ab7541648359ca84d606591cc500281cd3fe432b7d1637c` |
| `15444469957` | `plain-host-firefox-compat/report.json` | `78d670ea73405397087c91a62cdfa0554fd1e7d09a6fcf0fbb46d7c0bc1b38ff` |
| `15445617487` | `browser-ux-firefox-threaded/report.json` | `6463c8b55243fea63afc7528f3a83acc12c6dd7682ce620c702861f804fe6177` |
| `15445617487` | `plain-host-firefox-threaded/report.json` | `e219366e3fef210f99b170f418aff7cbb4790172a01c8df418d06b4493a15573` |

The reviewed primary-lane screenshot identities are:

| Artifact | Screenshot | SHA-256 |
|---|---|---|
| `15446180502` | `ux-960-layout.png` | `88eb55d70500d397b924cf709247f66fa572bd7446f33a3dcc42daeb543536e9` |
| `15446180502` | `ux-complete.png` | `3aca08cdc931d5b646949cd5240c9a14f082bb64488dd18af44de14d7f3775d2` |
| `15444854197` | `ux-960-layout.png` | `257b104afefd0de781daeb7b8966c2149293d6c0797b780af030ea2e060d55af` |
| `15444854197` | `ux-complete.png` | `5b612f028cb5aacb973527ada541fae8a0ac01039e0113136db2d797267dffb7` |
| `15444469957` | `ux-960-layout.png` | `a246d260dce12159d1359fcc9e25304437c3008adfa01c17ea91fe304c3651c6` |
| `15444469957` | `ux-complete.png` | `c260a38b6cfc294fb08ddacac4606ad131afc4d998430fe094c9446eb733ce5c` |
| `15445617487` | `ux-960-layout.png` | `857ccb35486b47e521e93ec4d1c722b967bc4d08081814c55a123d22cbf3e6e5` |
| `15445617487` | `ux-complete.png` | `9c48452556e4975c52979b6144865799432207173282f6aa5b769d93bcdd04ee` |

These cloud results support selective integration review. They do not promote
the branch, change default launch, or supply owner-device acceptance.


## Corrected native resize replay — 2026-12-01

The four application jobs in [campaign 46562359888](https://github.com/techrote/cybersand/actions/runs/46562359888)
passed on exact source `4809c59c1e6f7bfa0307039fe87ed1f4918974b0`, clean tree
`b3d80c7011f54cc8e80ebf74ee64311503e2e471`. This independently qualifies the
corrected resize synchronization; the earlier b94 attribution limit remains
recorded above. No product or simulation code changed in the correction.

| Browser / host | Profile | Isolated actual application | Plain static host | Original application artifact |
|---|---|---|---|---|
| Chromium 141.0.7390.37, headless Linux x64 | Compatibility | 41/41 PASS | 41/41 PASS | [15446503701](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446503701) |
| Chromium 141.0.7390.37, headless Linux x64 | Threaded | 41/41 PASS | 3/3 PASS, expected isolation refusal | [15447057850](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447057850) |
| Firefox 142.0.1, headed hosted Windows x64 | Compatibility | 41/41 PASS | 41/41 PASS | [15447322418](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447322418) |
| Firefox 142.0.1, headed hosted Windows x64 | Threaded | 41/41 PASS | 3/3 PASS, expected isolation refusal | [15446188645](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446188645) |

Every full application route, including both plain-host Compatibility routes,
now records `ux-integer-device-presentation-at-1920x1080` with target viewport
1920 × 1080, canvas/layout 1280 × 800, left 320, top 164, device scale 1, DPR 1,
integer true and fallback false. The source-bound wait additionally requires
the actual canvas bounding rectangle to match those dimensions and position.
The report stores the layout and target viewport; the bounding rectangle is a
passing wait condition, not a separately retained raw measurement. All 41
previous gates are retained in order, with only the geometry gate renamed;
all 20 UX assertions still pass. The remaining physical-DPI and small-window
ergonomic limits above are unaffected.

The actual scenario hashes are
`41f5988810e2376ad203a1c86cb3e69dd8e6aaa3cab8d830e2ecc87950d6e966` (Linux LF) and
`e6c4ea8c6dff4b95401b4e1a56eb4731cc70b74c8a2137b1963f733f34978928` (Windows CRLF).
Browser modes come from the original reports: Chromium is headless; Firefox
runs headed on the hosted Windows runner. Both are cloud automation, with no
physical owner-device or tablet acceptance. Chromium retains trusted protocol
touch; Firefox retains explicitly synthetic adapter integration.

All four application artifact archives match GitHub's SHA-256 digests. Every
report matches its served build identity and original delivery manifest, and
each delivery manifest matches the original evaluator manifest byte for byte.
Each retained served checksum file also equals the checksum file inside its
original evaluator ZIP; all 38 listed payload hashes join to the manifest
(the checksum file itself is the additional packaged file). The retained
application source manifests match the original payload bytes and their
profile-specific input identities. All twelve recorded UX screenshot hashes
match their retained PNG bytes. These checks do not substitute for the visual
review or physical evaluation limits already stated.

The new evaluator artifacts are `15446507278` (Compatibility) and `15446307394`
(Threaded), with original portable ZIP hashes respectively
`5544e6c66dfb7565f0d57a791ce3ef9921d28a32f27884ffada517cc836ea90a` and
`0b382748c91eb1d725831070d2cf5d5c7e5d5acb09f256a5094d98cd49af98e1`.
Application input manifest hashes are respectively
`8aeb14c478f1e4ec722dd466b5fa9f0a03089506d834ee18588e0cd44a62d0e4` and
`2c8d759b620e526461ab1a0656268382282faecfd431bca46946e99ebaeaad65`.
These fresh identities are not copied from b94.

Runtime error qualification is unchanged: zero unhandled page exceptions in
all reports, zero Chromium application console errors, and 33 retained exact
intentional-reload teardown messages in each Firefox application route under
the existing narrow gate. Each threaded plain-host report retains its expected
startup refusal, with no application start and zero created workers.

| Artifact | Original archive SHA-256 |
|---|---|
| `15446503701` | `b7135d6e06a9eb44bdf320483341c748b9af2511cdc9a8739ae90f1ea370f78e` |
| `15447057850` | `37379df63312ccf20bfaf01563eeea7b1225b453c1f369c0925e51978b431551` |
| `15447322418` | `d501449806e3068f65690e4e9f7c0e3b0a90490cdc0d5266af955bfa917a0d31` |
| `15446188645` | `46d7321544fbedf546678b612bfa33e71cc89bbdda7082050663b8553cb27ebb` |

| Artifact | Report | Original report SHA-256 |
|---|---|---|
| `15446503701` | `browser-ux-chromium-compat/report.json` | `2277010e6b97a0ee0113b38461bdb4aa41a68d1911330cbbd086433c2f8c5527` |
| `15446503701` | `plain-host-chromium-compat/report.json` | `6770bf1ddadcd0be126fa3c6624f20268716c78b3a4bcc4a45e53b52faa578a1` |
| `15447057850` | `browser-ux-chromium-threaded/report.json` | `a4ba66269be6edecebc9e1e38a7580e199eb112f6bad651016f35ed367ad3d4b` |
| `15447057850` | `plain-host-chromium-threaded/report.json` | `483bfe012b2801b8a18c1d499b30a4656d3a1525d21e5887072da880b7b05ab5` |
| `15447322418` | `browser-ux-firefox-compat/report.json` | `83c0c364343e5c5782baceb69d1f40104cbd73810bb32a73c0d2934e43809fcf` |
| `15447322418` | `plain-host-firefox-compat/report.json` | `81af8555481493a824d563164f2d24c24b5cf1cfc419bda5d7e72dc7319068be` |
| `15446188645` | `browser-ux-firefox-threaded/report.json` | `07d5f8fcce32bc8d650d40ebf5b9a57452fd5cf0bc1f0c59fe6686c249eaac52` |
| `15446188645` | `plain-host-firefox-threaded/report.json` | `746cd4caae13d963533185319d97d23849713f924effe81d38c7d7475a81c388` |

The source correction closes the cloud resize-attribution gap. Dispositions
remain unchanged: selective integration review, Draft-HOLD, and the stated
physical/ergonomic evaluation gaps.

## Readable viewport continuation — 2026-12-02

This continuation consumes the reconciled integration owner `e0d87528` and
accepted main `7b991938`; it does not relabel the earlier `4809c59c` native pass
as evidence for the new wrapper. The root shell now owns tabbed tools, wide
docking and a narrow modal. The display slice adds readable 100% CSS sizing,
keyboard scroll navigation, viewport clipping and cancellation, F6 routing,
live backing-buffer ownership checks and stable backing-coordinate touch zoom.
Fit remains the default. Readable does not change the native viewport, world
zoom or simulation law, and it does not hide the application toolbar.

The readable scroll region has an accessible name, instructions and a visible
focus outline. Its unmodified Arrow, Page Up/Down and Home/End keys scroll
immediately, without a delayed animation after focus returns to the canvas.
Enter and a fresh canvas pointer-down preserve the current browser scroll
position. The implementation follows the browser distinction between a
[scroll container's focusability](https://developer.mozilla.org/en-US/docs/Web/CSS/Reference/Properties/overflow#accessibility),
[viewport-relative element bounds](https://developer.mozilla.org/en-US/docs/Web/API/Element/getBoundingClientRect)
and [visual viewport changes](https://developer.mozilla.org/en-US/docs/Web/API/VisualViewport).
No screen reader, physical browser zoom, tablet viewport navigation or virtual
keyboard acceptance is inferred from these APIs.

The pure display suite passes **9/9** contracts. The expanded real-browser
fixture preserves its prior checks and passes **48/48** on Chromium
141.0.7390.37 and Firefox 142.0.1 in separate headless cloud processes, with
zero recorded page exceptions and zero console errors. Both final local
receipts bind exactly:

| Source | SHA-256 |
|---|---|
| `ux_display_input.mjs` | `330bab2c4350317d393e22da52eb61a9d63b20a1a14002f3f6c4d8519d131a27` |
| `ux_display_input.css` | `9382d490cce20355fa7f0e03ded5be232d49bddb441e91a581c3afb275b3f183` |
| `test_ux_display_input_dom.mjs` | `def662ea67c0d52ccc0cc5c054b5a162f732d6f51e69fb67759605c086563584` |

Receipts are under the external qualification directory
`continuation-20261202/display-input/`; they are not generated repository files.
Each browser run records source hashes, browser version, all assertions, error
arrays, current presentation counters and screenshots. The wrapper screenshots
show a synthetic pixel surface and the real DOM controls; they are not native
Workbench readability evidence.

| Retained attempt | Result | Original report SHA-256 |
|---|---|---|
| `chromium-attempt1/report.json` | First 41 checks passed; check 42 failed because the fixture expected a fractional WheelEvent client coordinate to survive browser integer quantization. The preceding PointerEvent's native input anchor was exact. | `f4197352412a937686ca4701b0d85ee4b3dbc0768f9b77898972ccb58e709de5` |
| `chromium-attempt2/report.json` | 48/48 on the initial implementation after the fixture distinguished wheel-coordinate quantization from the exact motion anchor. | `83e15ab4d911ec2c4ab16f6f5c27b1d5871df1feaee78de7d9dd5c8599496dea` |
| `firefox-attempt1/report.json` | First 24 checks passed; check 25 exposed native animated arrow scrolling continuing after canvas focus, so a later gesture cancelled at an unexpected boundary. | `91524dc08b1c7818360b4eee7fdd145e83a9972b30f5e445ea9e5cc8e47dbee0` |
| `firefox-attempt2/report.json` | 48/48 after explicit instant scroll-region navigation fixed the delayed-scroll interaction. | `c72bef18ce580fa635df7303170f292252d174ce220058c2d95c3fe4b7a6703c` |
| `chromium-attempt3/report.json` | 48/48 replay on the same corrected module and fixture as the final Firefox run. | `322acb6a31c00517160f19a9bb28acf91dade984c948d48a14b3f94452544cdf` |

The wheel-coordinate fixture permits at most one CSS pixel of browser event
quantization while requiring the preceding motion anchor within 0.01 backing
pixel. Pinned Godot's wheel callback consumes deltas, while its preceding
pointer callback establishes the cursor position. No native result is inferred
from this synthetic sink.

The actual application scenario now contains separate source-bound assertions
for readable scrolling without changing the paused camera/world, native input
cancellation at scroll and clipping boundaries, real mouse painting after
browser scrolling, restoration of the full fitted application, and preservation
of a world-space touch zoom anchor after opening the wide dock. Those new
native assertions are **pending a fresh hosted application campaign** at this
checkpoint. The existing default launch, file validation and native authority
remain unchanged. Readable/docking remain **CANDIDATE**, and touch remains
**LAB** until the new evidence and subsequent physical ergonomics review exist.

### Accessibility and focus follow-up

The separate [accessibility fixture](../../../tools/web/test_ux_accessibility_dom.mjs)
mounts the actual shell, display, files and share modules with the exact bridge,
but supplies only a labelled synthetic canvas/key sink. It reproduced a real
focus-visibility defect: after scrolling the readable canvas, all four canvas
edges could lie outside the clipped viewport and the viewport had no indicator
while its child canvas held keyboard focus. A first computed-outline correction
still painted below the positioned canvas; visual review and an explicit pixel
audit caught that gap. The shell now uses a noninteractive
`#cybersand-ux-viewport:focus-within::after` border above the canvas, with fixed
insets inherited from the owned viewport. Forced colors use system Highlight
and Canvas colors. This changes no layout dimension, backing buffer or native
input behavior.

The final fixture passes **16/16** in headless Chromium 141.0.7390.37 and Firefox
142.0.1, with zero page exceptions or console errors. It covers the inherited
canvas accessible name, focus visibility while clipped, focused-tab arrow
navigation, a DOM-derived ARIA snapshot of the active pane, a real independent
`<dialog>.showModal()` above narrow Web tools, Tab/close/focus restoration,
forced-colors and reduced-motion media emulation, and readable 1280 × 800 CSS
geometry at emulated DPR 1.25 and 2. Two additional pixel witnesses decode the
owned screenshots through the browser's `createImageBitmap`/canvas API and
require the focus border at all four clipped viewport edges, including forced
colors. Reviewed final images visibly show that border. The external dialog seam passed in both
browsers without changing the root focus handler.

Trusted `Control+=` did **not** change either headless browser's observed DPR,
layout viewport or visual scale. Its zoom action key stayed out of the canvas
key sink; the initial Control modifier remained an ordinary input event.
These results establish shortcut routing, not effective browser zoom. Real
browser zoom, platform screen readers, physical display contrast/DPI and touch
ergonomics remain open. Media and DPR emulation are labelled as such in each
receipt.

Both final receipts bind `ux_lab.mjs` SHA-256
`e2aca092cb9d6cab570df714804abb3741b9009ed39315f675fc9be866a36809`,
`ux_lab.css` SHA-256
`75f557867b98bd215099c35618c40c69c75a477c65915de1fda2a87aff423769`,
the display module `330bab2c…` above, and accessibility fixture SHA-256
`d3bd3cece7dd3608dd742d6b01ed3a094b726d9dcffbffaf0978d2460d989b0f`.
The receipts also hash every mounted module, stylesheet and exact bridge source.

| Retained accessibility attempt | Result | Original report SHA-256 |
|---|---|---|
| `chromium-attempt1/report.json` | Check 2 reproduced the missing clipped-canvas focus indicator. | `2b4d4be4821d82449eb4ca3048b78bcb74ac1b2e9804e7ff3ef63020609a2bf2` |
| `chromium-attempt2/report.json` | Focus correction passed; check 9 exposed a fixture assumption that the initial Control modifier would also be suppressed. | `7c07f6d9e41914e32390db8ad1da88c7b88ad924b953e648183c9371e833e510` |
| `chromium-attempt3/report.json` | 14/14 on computed-style-only focus checks; this did not prove the indicator was painted above the canvas. | `28a0f23cbabe8cb39a4b09cbd23bae8bc52178011b3fc9efee303436a1195308` |
| `firefox-attempt1/report.json` | 14/14 on the same limited focus proof. | `deda71cf0c2d0e3819935bc4d7613e07ca6e1c15e1ca9bedb1229cffec437c73` |
| `chromium-attempt4/report.json` | 14/14 after exact hidden-pane labels and selected-tab counts were strengthened; focus proof was still computed-style only. | `8db1ac7928277ed0492d25fcb44b6dfa8f66639d83e10ccabe84f1bb61fa0837` |
| `firefox-attempt2/report.json` | 14/14 on that same strengthened, pre-overlay fixture. | `e1a296374e098760803c3150b03b458a61fdeb9c0ec0d001de87403a0e44e8d0` |
| `chromium-attempt5/report.json` | Normal border pixels passed; forced-colors pixel check exposed the fixture's opaque-color assumption because Chromium's system Highlight includes alpha. | `d88c14e36133e04fddbdcd79b4705932aaaf8acf1236e3efb95216c30b3c2819` |
| `firefox-attempt3/report.json` | 16/16 on the first overlay/pixel fixture; Firefox's observed Highlight was opaque. | `ef3b365cab2b81845e3444aa9af5e6394d45d96052fe8a73b5ede1b5e895211f` |
| `chromium-attempt6/report.json` | 16/16 with both four-edge screenshot witnesses and explicit alpha compositing over the known fixture background. | `51fd7b2b41a9a102a57bca11081c3f7d5d06427d44aecced88d1765140f25c9b` |
| `firefox-attempt4/report.json` | 16/16 on the same final source and alpha-aware fixture. | `c4b4e3e7d48b517ed4248701b51151c94d9e3a87473f7d9d73225b9846d5ee5f` |

The retained `pre-overlay-focus-pixel-audit.json` has SHA-256
`98fbdb28452c5e6e85a10a003e34c66d3b9e5ce51faa408b0c985859ab40adfd`.
It binds the earlier screenshot and shows that all four expected indicator
samples were instead the unchanged synthetic canvas background. Earlier
computed-style passes are preserved with that explicit qualification limit.

These receipts and screenshots live under
`continuation-20261202/accessibility/`, separately from the display-input
fixture. The new native readable/docking assertions still require their own
fresh application campaign; accessibility fixture passes do not qualify them.

### First continuation native evidence — 2026-12-02, exact `d698dc5d`

The first continuation campaign is
[run 46798541098, attempt 1](https://github.com/techrote/cybersand/actions/runs/46798541098),
at source `d698dc5d9aca994ac19d88101938ae708d97c9f3` and tree
`f6ba692b982be250424e24f0b30d4ba54e22ac5b`. This subsection records the
completed Linux Chromium Threaded cell; the Compatibility cell was still
running at this checkpoint. Both Windows Firefox application cells stopped
at the separate standard-user preview transport check before Godot/application
UX execution. Their original failure remains a campaign qualification gap;
no Firefox native display result is inferred from the passing DOM fixtures.

Job `143180771505` completed **57/57** actual-application checks with headless
Chromium **141.0.7390.37** on Linux x64. Its original
[artifact 15565796909](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15565796909)
has archive SHA-256
`731035749adde91a0ddb3e792cfd22fa2891d6e4573824e594ddd5409956f06a`.
The `browser-ux-chromium-threaded/report.json` hash is
`a18f2615a9a332b70ba8fb471a84d0a56b0e459a78768d17a2b9c0869151ca0f`.
The plain-host Threaded route separately passes **3/3 expected-refusal**
checks; it does not start the application. Its report hash is
`d39c26cd551b19bfd5540d68f56cda7b15a6c994cb37c2bb670c363ad484ee05`.

The served application reports source `d698dc5d`, a clean tree, application
input digest `07d9de4c5a0b5c4b420253cf481e6df43d81b79889a973a510758f3726ca4e3c`,
and native digest `f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4`.
Its delivered evaluator manifest is byte-identical to the original Threaded
evaluator artifact `15564857469`. All eight declared harness hashes match
the exact source commit, including `ux_app_scenario.mjs` SHA-256
`e789f3948f4a9168bd87539d671ed615cd658513c71fb21247bfd20010600b3e`.
All eleven application/plain-host screenshot hashes match their retained PNGs.
The independent derived join is retained at
`continuation-20261202/hosted/46798541098/15565796909/application-source-join.json`,
SHA-256 `bd53c185b4ff82d9873f218d6da40eb023ad9bd8366fd9b97a7543946ffeb4bd`.

The new geometry and input gates establish the following actual application
behavior for this cell:

| Operation | Observed result |
|---|---|
| Closed Web tools, 1920 × 1080 viewport | Settled 1280 × 800 CSS/backing canvas at `(320, 164)`, integer scale 1. |
| Open wide dock, same viewport | Available viewport 1552 × 1032 below the 48-pixel bar; unchanged 1280 × 800 canvas at `(136, 164)`, clear of the dock. |
| Readable mode, 960 × 700 viewport | 1280 × 800 CSS/backing canvas retained inside a 960 × 652 scroll region; no native buffer resize. |
| Arrow navigation then Enter | Browser region scroll reached `(40, 40)` while the fresh observed paused world and camera remained unchanged. |
| Scroll or pointer clipping while native paint is held | Existing input cancellation released the gesture without committing that stroke. |
| Fresh mouse stroke after scrolling | Trusted browser mouse on the visible, aspect-fitted World changed native revision and completed with input released. |
| Restore Fit | Entire native application fits again; readable scrolling does not remove native controls. |
| Fullscreen and focus | User controls enter and exit fullscreen; Escape from Web tools returns focus; opening tools releases an actual held engine key. |
| Touch paint, pan and zoom | Chromium's trusted browser input protocol reaches the real native world/camera; the docked zoom anchor stays within the asserted one-world-cell tolerance. |

The touch-anchor calculation explicitly converts backing coordinates through
the observed logical viewport and the camera's aspect-fitted content rectangle.
The recorded anchor differs by approximately 0.20 horizontal and 0.06 vertical
world cells after zoom, within the declared tolerance. Browser input protocol
injection is not physical touch, and these checks do not qualify a tablet,
multitouch interaction, Alt-Tab, or a fullscreen transition with a held gesture.

Visual review covered the original `ux-960-layout.png`, `ux-readable-960.png`
and `ux-complete.png`. Readable mode makes the native text visibly larger and
retains the complete authoring canvas behind deliberate scrolling. The four
viewport focus edges are visibly painted above the actual native canvas. The
960-pixel Fit capture still has small native text; opening Web tools visibly
dims the application and uses a named modal panel. The readable capture is
intentionally scrolled, so controls outside the crop require viewport scrolling.
The existing Browser tools button still overlays a small native-canvas area.
The principal review also identified stale launch guidance: the Display pane
still offers to open Development workbench while that Workbench is already
open. This is an observed copy defect in `d698dc5d`; a context-aware guidance
change and its next-source assertions remain separate from this passing input
and rendering receipt.
These are useful presentation improvements, with no observed rendering blocker
in the reviewed captures; they are not proof of comfortable small-window
authoring, physical contrast or display scaling. The independent four-edge
pixel assertions remain the explicitly synthetic accessibility-fixture proof.

The application report contains **10 console records, all type `log`**, and
**zero observed console errors**, **zero page exceptions**, **zero request
failures**, and **zero browser process events**. These are distinct recorded
observations, not a claim that every fixture observes all error channels.
The Files fixture, for example, records page exceptions but does not independently
observe console errors. Performance, real browser zoom, platform screen readers
and physical keyboard/touch ergonomics remain unqualified. Readable/docking
remain **CANDIDATE**, touch remains **LAB**, and the programme remains Draft-HOLD.

### Completed `d698dc5d` Compatibility routes — 2026-12-02

The Linux Compatibility job `143180771544` subsequently completed successfully
in the same run and attempt. Original
[artifact 15566177859](https://github.com/techrote/cybersand/actions/runs/46798541098/artifacts/15566177859)
has archive SHA-256
`063b89006ce1131f114db5d2148d2d1c6cbda6468fd6ae8688096be45fa06e6f`.
Both the isolated and plain-host routes pass **57/57** actual-application
checks with Chromium **141.0.7390.37**. The plain host supplied no isolation
response headers and the browser observed `crossOriginIsolated: false`.
This is useful Compatibility-mode evidence on that static transport; it does
not establish a general offline or request-isolation boundary.

| Route | Original report SHA-256 |
|---|---|
| `browser-ux-chromium-compat/report.json` | `11071db975e7d213693ccc6951b15c1a53f7741554639fdbf187434926049261` |
| `plain-host-chromium-compat/report.json` | `9df121c1135d61ea1531f67a32c4a12c2e43c874345db4f14d000c02c446c3e8` |

Both routes retain the settled 1280 × 800 canvas at `(320, 164)` when tools
are closed and `(136, 164)` with the wide dock open. Readable scrolling,
native painting/cancellation, keyboard and fullscreen checks, and the trusted
Chromium-protocol touch-anchor check all pass. Each report records exactly
10 console messages, all `log`, with zero observed console errors, zero page
exceptions, zero request failures and zero browser process events.

The served input identity is
`6b8df28a7e9312f21e1f92d3dcee195ced0b2e4970601ade0b8001c98befec25` and
the native identity is
`8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`.
The delivered manifest equals the original Compatibility evaluator artifact
`15565457360` byte for byte. All eight harness hashes match the exact `d698dc5d`
commit, and all twenty retained screenshot hashes match. The independent join
is `continuation-20261202/hosted/46798541098/15566177859/application-source-join.json`,
SHA-256 `a34423f9ad52bd8e5c7e22c1d81c76081c8df6a560056e81fb441052f9a38504`.

Visual review of both routes' `ux-readable-960.png` and the isolated route's
`ux-960-layout.png` confirms the same full-size text, deliberate scrolling and
visible focus border seen in Threaded mode. The same small-Fit text, bottom
Browser tools overlay and stale Workbench launch-copy caveats remain. The two
Windows Firefox application cells did not run their native UX scenarios after
the preview transport failure, so the completed first campaign is not an
all-browser pass. New source `63bbcf0a` and run `46802097684` are a separate
qualification attempt; none of these `d698dc5d` reports qualifies changed bytes.

### Second continuation native evidence and Zoom correction — 2026-12-02

[Run 46802097684, attempt 1](https://github.com/techrote/cybersand/actions/runs/46802097684)
executed source `63bbcf0a77209a2a411672e87089a99714f04415`, tree
`fcbd8dfa6b038815a7df7c7e6232b40434913c11`. The corrected Windows preview
transport reached the actual Firefox application in both profiles. This
campaign still does **not** pass the complete application matrix:

| Application job | Original artifact | Actual result |
|---|---|---|
| Chromium Linux Compatibility, `143192780091` | [15568135774](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15568135774) | 58/58 isolated and 58/58 plain-host application checks. |
| Chromium Linux Threaded, `143192780129` | [15567441486](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567441486) | 58/58 isolated application checks; 3/3 expected startup refusals on the plain host. |
| Firefox Windows Compatibility, `143192780095` | [15567004115](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567004115) | 37 checks passed, then the native Zoom+ camera wait timed out after 30 seconds. Plain-host route skipped. |
| Firefox Windows Threaded, `143192780110` | [15567386222](https://github.com/techrote/cybersand/actions/runs/46802097684/artifacts/15567386222) | The same 37 checks passed, followed by the same Zoom+ timeout. Plain-host route skipped. |

The Chromium browser version is **141.0.7390.37**; Firefox is **142.0.1**.
Each cell's delivered evaluator manifest matches its original sealed package:
Compatibility artifact `15567915521` and Threaded artifact `15565564618`.
Compatibility application/native digests are
`eb82f5cb837dc74b661ec58878692acf9cf083e3d84a1d525aa3e144d71d73fa` /
`586c9f4a5d36bb744a0ba40088a7544bb0767d147dc428b4958dabe900957a34`;
Threaded digests are
`cc5c4300aa07976d5112236a40528bbb31ccef6bf48863be1a0d0118cf992c8c` /
`c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada`.
All nine declared harness files in each report join to this exact Git source.
Windows checkout hashes equal the Git LF bytes converted to CRLF; the retained
Windows `served-build-info.json` has that same newline-only difference from the
original package. These transformations are explicit in the derived joins;
the reports and original package bytes are unchanged. All **49** referenced
application/plain-host screenshot hashes were verified.

| Retained original report | SHA-256 |
|---|---|
| Chromium Compatibility, isolated | `4e79d6caaee769f073dd6c35f04b8fb6c83db1169b4c473f5b4629905a90763e` |
| Chromium Compatibility, plain | `23d403184b9971a4731812795e0ce6d1de9d79f85eee9a53983cc8d18ef5729a` |
| Chromium Threaded, isolated | `7621183e27e3f3f550eccf223904e30a51cb2c5fcebbd7dede08289d695913d6` |
| Chromium Threaded, plain refusal | `fc25d376fd59c3533dee74ddbdcd726ae02657bb4ebcb89543ebb23529154913` |
| Firefox Compatibility, incomplete | `96f46a1351c60251f820a71d15ebeeef6388217d1bf7011aed38efde965d6468` |
| Firefox Threaded, incomplete | `5211ec25fd242d9504dc206d3aad61725573f66a8a44c64b3bd0c3116b6a9805` |

Each artifact directory under `continuation-20261202/hosted/46802097684/`
contains its original ZIP, custody receipt and `application-source-join.json`.
Those joins retain source, browser, host, geometry, input provenance, original
report hashes and error-channel counts. Each successful Chromium native route
records ten console messages, all `log`, no console errors or page exceptions,
and **one** `index.pck` request failure with `net::ERR_ABORTED`. The request
record has no phase, so this ledger does not assign it to reload. The Threaded
plain-host refusal has its expected console error. Firefox Compatibility records
five logs and three warnings; Threaded records five logs and 67 warnings, from
WASM exception-instruction and renderer-info deprecation notices. Both Firefox
reports contain zero console errors, page exceptions, request failures and
browser process events. Their application timeout remains a failure despite
those empty error arrays.

The passing Chromium routes again establish settled 1280 × 800 canvas geometry
at `(320, 164)` with tools closed and `(136, 164)` beside the 352-pixel dock.
The Firefox routes reach those same geometry, readable scrolling, native paint
cancellation, focus/keyboard and fullscreen gates before the Zoom failure.
Visual review of the original Compatibility `ux-960-layout.png`, Threaded
`ux-readable-960.png` and Firefox failure capture confirms context-aware
**Workbench is ready** guidance, the visible clipped-viewport focus border,
and preserved native controls behind deliberate readable scrolling. Small Fit
text and the bottom Browser tools overlay remain ergonomic limits. Chromium
uses trusted browser-protocol touch; Firefox's touch paint is explicitly
synthetic adapter integration. Neither establishes physical touch or comfortable
small-window authoring.

#### Native cause and retained diagnostic attempts

The pinned [Godot Web display source](https://github.com/godotengine/godot/blob/4.7-stable/platform/web/display_server_web.cpp)
ignores unpressed pointer motion while its canvas hover flag is false and
builds wheel events from the previously cached native mouse position. Its
[input implementation](https://github.com/godotengine/godot/blob/4.7-stable/core/input/input.cpp)
buffers accepted motion until a frame flush. The original adapter focused the
canvas, sent motion, and immediately sent wheel from an external DOM button;
neither hover admission nor processing of that motion was ensured.

A bounded local diagnostic served the **unchanged sealed `63bbcf0a`
Compatibility evaluator**. Its separately retained harness used ordinary
native controls and trusted mouse motion, with explicitly synthetic touch only
to establish the last-touch anchor. Moving the real mouse across native controls
before clicking Zoom+ reproduced the unchanged camera. Synchronous borrowed
hover plus motion/wheel still failed. Borrowed hover, motion, **two browser
animation frames**, wheel, and restored hover succeeded: camera size decreased,
the world anchor differed by less than 0.00001 cell, generation/revision stayed
unchanged, and left/middle input remained released. The six diagnostic checks
passed with zero page exceptions or console errors; all served file hashes
remained unchanged. This is native diagnosis using an injected DOM sequence,
not acceptance of the subsequently edited application module.

The original attempts under `continuation-20261202/firefox-zoom-diagnosis/`
are preserved with the exact harness used for each:

| Attempt | Outcome and limit |
|---|---|
| `attempt1` | Linux Firefox could not create WebGL2; no native startup or checks. Host-limit report SHA `19191814fc0e99b8ec449857b5073e745a0498b123d700b20896844184a9bec8`. |
| `chromium-attempt1` | Diagnostic launcher click preceded the owner's stable startup guard; it stayed in Launcher. No application defect inferred. |
| `chromium-attempt2` | Diagnostic reached paused Workbench, then used the obsolete browser-panel selector. Harness setup failure retained. |
| `chromium-attempt3` | Simplified original Zoom succeeded because the prior touch could leave the cached point at the wanted anchor; the assumed no-effect assertion failed. This attempt did not reproduce the Firefox boundary. |
| `chromium-attempt4` | Trusted motion across native controls reproduced the no-effect boundary, but synchronous borrowed hover/motion/wheel still timed out. |
| `chromium-attempt5` | Two-frame handoff confirmed the cause and passed all six checks. Report SHA `ede135c779cc6d534c1ed350a8a61ad660c1e637c339a142a69245deb86932e1`; harness SHA `5d55c7133e05fc1612308e1ab13f6f724a1b132a283da3de73246019669d12d5`. |

#### Bounded adapter correction; fresh native qualification pending

The adapter now borrows hover only when the real mouse is outside the canvas,
forwards the translated pointer motion, yields one complete browser frame, then
delivers wheel and retires the borrowed hover. It preserves genuine canvas
hover. Existing blur, visibility, page exit, fullscreen, resize, viewport scroll,
settings and destroy paths retire pending delivery; new pointer/key input does
so too. Before delivery it rechecks focus, visibility, owned buffer and unchanged
geometry. There is no continuous timer, native input hook, UA branch, synthetic
paint press, camera command or simulation change.

The real-browser display fixture now includes an explicitly synthetic model of
the engine's hover guard and buffered pointer cache. The original 48 checks
remain, and six additional checks exercise correct cached anchor delivery,
outside-hover restoration, keyboard activation with genuine hover, and pending
zoom cancellation on blur, geometry change and destruction. Chromium and
Firefox both pass **54/54**, with zero recorded page exceptions or console
errors; the pure display contracts pass **9/9**. Exact local receipts are
`continuation-20261202/zoom-handoff-display/chromium-01/report.json` (SHA
`7bfc4182d32ce52d9d6b100333f822616931f57683167c067ec410901cbe0346`) and
`firefox-01/report.json` (SHA
`180f6354421212e3763aa7550537df550f19ffd2fd5c5bf9499051896e3a1c2d`).
Both bind module SHA
`2ccc5248053e47779adb35ceef91aabd0452955941368228d84ac91673819a20`
and fixture SHA
`0a042d37a08e399ed33f008a9c801acd6e03a9be4a7768398c02b0ef52a0f2e0`.

The native scenario keeps its 58 gates and strengthens the existing Zoom gate:
it obtains a fresh post-dock observation and moves the trusted desktop pointer
across the observed native controls before the DOM button. Chromium touch
emulation is disabled for that mouse boundary and restored for the subsequent
trusted touch-pan sequence. Harness SHA is
`9ebd62132c171a62b1523a7b17f37c307aea7de740dfc96a1e4858864dd84c43`.
Those changed product/harness bytes require their own hosted native campaign.
The local diagnostic, synthetic model and earlier `63bbcf0a` reports do not
convert the original Firefox failures into passes. Touch remains **LAB**;
readable/docking remains **CANDIDATE**, with physical ergonomics, real browser
zoom, Alt-Tab, platform screen readers and performance acceptance still open.
