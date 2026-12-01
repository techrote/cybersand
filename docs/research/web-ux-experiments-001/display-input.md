---
title: Browser display and input experiments
status: Current
document-kind: reference
scope: Opt-in WEB-UX-EXPERIMENTS-001 presentation, input translation and cloud qualification boundaries
canonical-for: []
last-reviewed: 2026-12-01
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
`mountDisplayInputLab({win, doc, canvas, host})`. The returned object supplies
`getSettings()`, `applySettings()`, `snapshot()` and `destroy()`. Settings are
strictly limited to:

```json
{"view":"standard","scale":"fit","touch":"off"}
```

Accepted views are `standard`, `focus` and `exhibition`; scales are `fit` and
`integer`; touch modes are `off`, `paint` and `pan`. Invalid settings are refused
as one request. The share lane may carry only view/scale; enabling touch is a
local explicit choice. The adapter reads only the `web_ux=1` opt-in itself and
does not implement a competing URL parser or preference store.

The parent shell owns launch status, fullscreen, file UX and mode presentation.
The display module emits `cybersand-ux-settings-change` and sets
`data-cybersand-ux-view` / `data-cybersand-ux-scale` on the root HTML element.
It reads `--cybersand-ux-top-inset` when calculating available height. There is no
private Godot scene access. The existing full application remains visible in
every view.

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

Cancellation boundaries include leaving the canvas, lost pointer capture,
pointer cancellation, another DOM control, canvas/browser focus loss, tab
visibility loss, page exit, resize and fullscreen transitions. A page lifecycle
boundary retires touch tracking even if the browser never delivers the old
touch end. A new pointer-down is required to start again.

The browser-shortcut listener stops propagation to the engine but does not
prevent the browser's default action. Ctrl/Cmd+S/C/V/Z/Y remain with existing
authoring controls. DOM selects/buttons keep their own keyboard events.

## Cost and accessibility boundaries

There is no animation loop, timer, observer, retained event transcript or
per-frame DOM update in this module. Layout work occurs only on settings,
resize and fullscreen transitions. Input work is proportional to pointer events;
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
It deliberately uses a larger 1920 × 1080 reference to stress generic geometry;
that fixture size is not the packaged Web reference size. The parent-generated
integrated fixture separately exercises the actual 1280 × 800 bootstrap.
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
unchanged strict fixture remains required. The earlier 30-check Firefox lane
pass does not qualify this later composed shell.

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
