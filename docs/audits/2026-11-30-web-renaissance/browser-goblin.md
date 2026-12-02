# WEB-RENAISSANCE-001 isolated browser Goblin CONTROL

Disposition: **Draft/HOLD** pending owner browser evaluation. Actual Firefox
142.0.1 on Linux with software llvmpipe and the compatibility native runtime
passed **11/11 browser checks** for the isolated Goblin evaluator. The original
downloaded CONTROL transcript records **16/16 completed actions and 203 passed
assertions, with zero failures**. Its independent repository verifier passed.
This is a bounded CONTROL campaign, not acceptance of all Goblin policies,
long-running gameplay, or the owner's Windows/GPU environment.

## Retained evidence

- [Browser receipt](browser-goblin-firefox-compat.json), including exact runtime
  identities, original report SHA256, source/input digest, browser environment,
  checks and measured scope.
- [Original downloaded transcript](browser-goblin-original-transcript.json) and
  [independent verifier receipt](browser-goblin-transcript-verification.json).
- [Original application input inventory](browser-goblin-application-source.json)
  and [original export checksum seal](browser-goblin-SHA256SUMS).
- Full original logs and report under
  `validation/local/web-renaissance/browser/goblin-firefox-compat/`.

![Completed ordinary Goblin CONTROL campaign](browser-goblin-completed.png)

The tested application input digest was
`2e06ac16344727cdf089737d3c6ff8ea9b37a79685344b22e74c5959150c1719`, with base
`6cd7c9f2a7090bde8a98e82c2bf2a1f682344cdd` plus explicitly identified local
changes. Native WASM SHA256 was
`8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`.
The original transcript SHA256 is
`863ab7a134959f53bbb4f57206ccd9d806159990b48c7ee830cdf743d50abd4e`.

## Actual route and isolation contract

The real browser loaded `goblin.html?web_test=1`, verified the source-matched
disposable-memory bootstrap, clicked Start, waited for `budget_complete`, and
clicked Download current transcript. Seed 13, the Material playground fixture,
CONTROL policy, budget 16, and pacing 150ms were the ordinary defaults.

The completed actions covered pause, camera movement, material selection,
rectangle, brush, region selection, copy/paste, undo/redo, outline, and fill.
The transcript identifies each native-acknowledged game observation and the
original fixture/source lineage. The helper did not apply gameplay mutations
through a hidden JavaScript command interface.

The browser profile was explicitly nonpersistent. The Goblin HTML initializes
Godot without persistent filesystem paths or a service worker. The GDScript
admission guard verifies that scope before launching; the persistent-area
adapter independently refuses it before opening IndexedDB or acquiring a
profile lock. The actual browser's database inventory remained empty during
the campaign. F2 reloaded the normal `index.html` application into a fresh VM;
the disposable scope did not carry over.

The test retained the original browser download, parsed its `browser_web`
evidence identity, then invoked the existing independent transcript verifier.
No runtime exception or application engine console error occurred. Total
browser route duration was 66.31 seconds; cold Goblin startup was 19.23 seconds.
Those are observations from this software environment, not hardware performance
acceptance. The CONTROL route remains paused for its bounded editing tour; it
does not establish a native simulation TPS or actor-progression benchmark.

## Reproduction and maintained regression

Use a source-matched export and a functioning display for headed Linux Firefox:

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario goblin --skip-native-probe --render-quality efficient \
  --output validation/local/goblin-firefox-fresh --timeout-seconds 600
python3 tools/gip014/verify_transcript.py \
  docs/audits/2026-11-30-web-renaissance/browser-goblin-original-transcript.json
```

The maintained Web workflow now runs this exact bounded route for both native
profiles in Linux Chromium and Windows Firefox, retains the original transcript
and source inventory, and rejects unexpected browser/native errors. Results for
those additional environments belong to their own completed receipts.

Extended policies can be qualified independently by selecting their ordinary
UI controls, retaining the original transcript, checking native progression,
and running the same verifier. Keep the isolated bootstrap and no-persistent-
database assertions for every such route; the ordinary durable browser profile
must remain separate from disposable evaluator sessions.
