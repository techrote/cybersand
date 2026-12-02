# Ordinary launcher gameplay qualification — WEB-RENAISSANCE-001

**All five launcher routes passed, with 35/35 checks and no engine-console or browser-page errors.** The actual Chromium 141.0.7390.37 run completed in 179.918 seconds on Linux with SwiftShader. Actions entered through visible controls and ordinary keyboard input. Each route exercised native simulation or physical progression, retained a rendered scene witness, and returned through F2. This remains **Draft/HOLD for owner evaluation**; it is neither Windows-owner acceptance nor complete actor/catalogue parity.

## Qualified behavior

| Launcher route | Actual exercised behavior | Bounded evidence |
| --- | --- | --- |
| Wave Flow | Open experimental Wave law, single-step, Run/Pause; select and reset the real Needle; W thrust | Native dam ticks 0→39 with exactly conserved Water quantity; compatibility requests/observes one worker; Needle moves 160.64 cells with 139 accepted physical commands |
| Player playground | Drive the buggy with its documented W control; switch to Undertow and guide real Water | Mechanical ticks 47→120 and physical motion; Water-field ticks 33→136, 271 controlled cells, accepted native field receipt and no rejected render packets |
| Play session | Build the selected shared course, resume the default Acrobat, D movement, pause | Native ticks 6→46; accepted commands 8→48, no rejections; matched physical parts move up to 32.88 cells |
| Actor sandbox | Select articulated Runner in the actual F5 form; return while that popup has focus; reopen, apply, resume, D movement | Both popup-F2 and ordinary F2 retire the scene; native ticks 26→62, accepted commands 28→64 with no rejections; physical parts move up to 15.30 cells |
| Deepworks | Run four 1024×1024 native planes, pause and navigate to D4 | Foreground/rear/atmosphere ticks 0→38/38/35; background remains 0; 62 authored source applications; all four render publishers accept packets without rejection |

No test callback stepped a World or issued an actor lease. Standalone observation uses copied diagnostics or existing read-only snapshots. The maintained scenario is `tools/web/launcher_feature_scenarios.mjs`, invoked by `--scenario launcher-features`. Its screenshot checks sample the actual world region; screenshots were also inspected directly.

## Corrections established through execution

The standalone Wave evaluator previously requested up to four workers even from a compatibility module that explicitly rejects parallel diagnostic ownership. Its compatibility control now admits one worker and explains that limit. Threaded and desktop choices retain their prior behavior.

The real browser F5 form exposed a separate layout/navigation defect: Apply and Close were below the 800-pixel logical viewport, without an outer scrolling surface. The popup also intercepted F2. The Web form now scrolls inside a bounded window and forwards F2 to the existing navigation owner. The shared controls and desktop container remain unchanged. The rerun verified the focused-popup return, ordinary Apply and actual Runner progression. The earlier render-target warning did not recur; no warning was suppressed.

The first run additionally exposed a fixed-size wheel overshoot in the browser driver and the launcher's missing-metadata read. Those were corrected without weakening runtime checks. Both failed runs remain in the evidence archive with their original source identities and terminal failures.

## Source and artifacts

The passing export records source base `a2fff4b7abf64dc78a06dd1822f674e71c8eac6c`, tree `3925288b8a8ec768a4b2cf89616ff60a31a1aa43`, and explicitly inventoried local changes. Its application identity is:

`abcf4d022f9f5c39e073ca668e42583ab705d90fd9128742c12e8b745bf0892b`

The native compatibility WASM is `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`; the Godot runtime is 4.7, Emscripten 4.0.20 and Rapier2D 0.35.2. The [structured receipt](launcher-gameplay-chromium-compat.json), [complete application inventory](launcher-gameplay-chromium-compat-application-source.json) and [export checksum seal](launcher-gameplay-chromium-compat-SHA256SUMS) preserve exact identities. Later source exports must not reuse this application hash.

Representative unmodified witnesses: [Wave Needle](launcher-wave-flow-needle.png), [Water playground](launcher-player-water-swarm.png), [bounded Actor form](launcher-actor-popup.png), [Runner](launcher-actor-runner.png), [Deepworks D4](launcher-deepworks.png).

Full reports, process logs, retained harness sources and all screenshots from all three attempts are outside the repository in `launcher-gameplay-chromium-compat-evidence.zip` (4,486,555 bytes), SHA-256 `7c0c2254db58549e18687ecad43315c78c2bba8f8de9ee511fc5f204792973c6`. The integration evidence pack should include that archive; raw logs and archives are not committed to source.

## Reproduction and limits

After the pinned build and browser prerequisites described in [Web operations](../../operations/web-threading.md):

```sh
python tools/web_browser_smoke.py --directory build/web \
  --output validation/local/web-renaissance/launcher-fresh \
  --browser chromium --scenario launcher-features --skip-native-probe \
  --timeout-seconds 900 \
  --observation-note 'Functional launcher qualification; record actual concurrent host activity here.'
```

Use a fresh output directory. `--skip-native-probe` omits only separately qualified private probe Worlds; all ordinary feature/native assertions still execute. The browser wrapper seals its own export copy before loading it.

Retained WASM linear capacity ranged from 120,586,240 to 250,085,376 bytes across these scene replacements. Capacity is not resident memory and this does not establish a leak bound. The shared host performed other source/CI work; this functional run is not a clean startup/frame-rate benchmark. The visible Runner sandbox is materially slower than the default 512 Workbench on software rendering. Course completion, every catalogue rig, physical-state save/replay, additional gallery entries and owner hardware/browser play remain outside this receipt.
