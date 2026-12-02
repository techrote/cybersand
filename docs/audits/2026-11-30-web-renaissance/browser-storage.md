# WEB-RENAISSANCE-001 browser persistence qualification

Disposition: **Draft/HOLD** for owner browser evaluation. The ordinary persistent
areas route passed **14/14 checks in actual Firefox 142.0.1 on Linux**, with
software llvmpipe rendering and the compatibility native runtime. This establishes
the observed application/storage contract, not the owner's Windows hardware,
GPU, interaction feel, arbitrary quotas, or power-loss behavior.

## Evidence and exact observed identity

The structured [application receipt](browser-persistence-firefox-compat.json)
retains the before/after records for all three areas, native runtime identity,
check outcomes, bounded operation measurements, screenshot hashes, browser
version, and the original report SHA256. The complete original report and logs
are retained at
`validation/local/web-renaissance/browser/persistent-firefox-compat-optimized/`.

The tested export had base source
`6cd7c9f2a7090bde8a98e82c2bf2a1f682344cdd` plus explicitly recorded local changes,
application input digest
`f1b9cc23964a03b2e06c5460660d47088c4f062633743277279cd5fcf960f041`, and native WASM
SHA256 `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`.
Godot was `4.7.stable.official.5b4e0cb0f`, Emscripten `4.0.20`, and Rapier2D
`0.35.2`; the receipt records all additional native/toolchain inputs.

The browser wrapper verified and privately copied the sealed export before
launch, so concurrent exports could not change the running application. This
intermediate run retained `build-info.json` and the complete native input
identity, but its private full application input inventory was removed after
the browser exited. A later export's inventory is **not** substituted for it.
The wrapper now permanently retains `served-application-source.json` and
`served-SHA256SUMS` for all subsequent runs, including maintained CI.

Original visual witnesses show the ordinary 512×512 Industrial fire area,
the complete contemporary Workbench controls, and the painted wood stroke
after browser reload:

![Ordinary persistent area open](persistence-02-persistent-open.png)

![Retained area after fresh browser VM reload](persistence-05-persistent-restored.png)

## Actual application route and authoritative result

The harness used real pointer and keyboard input through the ordinary launcher
and shared application. It opened the three-area profile; paused both Main and
the native owner; painted; played native simulation; awaited a Save generation;
travelled from A to B and back to A; used Save & Menu; reloaded the page into a
fresh WASM VM; and reopened the same browser profile. All three durable native
checkpoint records retained their exact native checksum, physical hash, and
completed tick:

| Area | Completed tick | Native SHA256 before and after | Physical hash before and after |
| --- | ---: | --- | --- |
| A | 104 | `6803573e30786c5643104629108c5ca7485241338fe2cd32fbd408935e82eed5` | `50480e0b85025875` |
| B | 10 | `d28eb95c39ed2ec5343a0fbe2a846186895a2d4a4042e9e2e78730896c9a50dd` | `5d782afe6de76d6b` |
| C | 0 | `90f85b6e124ba7ec9644fbe6b69a63ded90acda3e6b3910eb8db3a89e18dacb9` | `2ac1f2130574c7c9` |

The opened application can resume simulation after those durable checkpoints;
therefore a later playing screenshot is not expected to retain the same current
frame. The native restore path performs its existing envelope, checksum,
runtime-compatibility, and physical-state validation before admitting a loaded
World. The harness does not reconstruct an area from its seed or replace native
payloads with JavaScript simulation.

No browser runtime exception or application engine console error occurred.
Firefox's exact old-document `InvalidStateError: Navigated away from page`
message is retained separately only during intentional reload; it is still a
failure during gameplay. The first unoptimized application attempt remains a
**failed** witness at `/tmp/web-persistent-firefox-compat`: its pause helper
accepted a stale native publication, allowing additional real ticks before the
save. The corrected helper requires a fresh observation with **both** Main and
native paused. The strict checksum assertions were preserved.

## Browser ownership, publication, and bounded optimization

`web_persistent_storage.gd` supplies an exclusive per-profile Web Lock and an
atomic IndexedDB generation-CAS transaction. It stages the original opaque
native files and acknowledges durability only from transaction completion.
The existing native/CYPS envelope validators and generation semantics remain
authoritative. A conflicting tab, quota error, stale generation, failed
transaction, unavailable secure browser API, or isolated Goblin evaluator fails
closed. The Goblin scope is rejected before any profile database or Web Lock is
opened. Closing releases the owner and discards unacknowledged staging; normal
Save & Menu awaits the explicit save first.

The optimized bridge retains immutable JavaScript ArrayBuffers, returns a
bounded file inventory on open, and transfers opened bytes directly through
Godot's ArrayBuffer bridge. Writes track changed and removed files, preserving
unchanged immutable buffers. The database still commits the **complete atomic
row** with the same generation-CAS check; this is not a database schema change
or a claim that IndexedDB writes only changed bytes.

Independent real-browser primitive receipts passed **8/8 in Chromium** and
**8/8 in Firefox**:
[Chromium](browser-storage-primitive-chromium.json),
[Firefox](browser-storage-primitive-firefox.json). They exercise exclusive
ownership, second-tab refusal, transaction ACK, delta update/deletion with an
unchanged opaque blob, exact fresh-page ArrayBuffer restore, stale-generation
refusal, retained last durable data, and Goblin isolation. Native staging tests
passed 89 checks; the desktop Store and writeback gates passed 156 and 63 checks
respectively with the original Web adapter in place. These native tests are
separate from the browser acceptance above.

Measured through the A→B→A cycle, 14 IndexedDB commits accounted for
**274,461,610 bytes of complete rows**, while the GDScript→JavaScript bridge sent
**39,254,955 changed bytes**. Bridge submission measured 4.56 seconds and
IndexedDB transactions 7.94 seconds. The fresh VM copied 19,605,118 bytes
directly on open. These measure distinct layers; their difference does not
represent reduced physical device I/O. Native serialization, validation,
digesting, and the shared publication protocol account for additional time.

The full route took 217.10 seconds; observer-only cold launcher startup took
14.89 seconds. First profile creation reported 23.56 seconds in the durability
phase, one subsequent Save 7.50 seconds, and the largest observed opening frame
5.99 seconds. Peak allocated WASM linear capacity was 360,185,856 bytes; the
reopened VM reached 300,154,880 bytes. Linear capacity is neither process RSS
nor live native allocation. Persistence is functional and bounded but still
has visible pauses on this software-rendered environment. No performance
speedup is inferred from the first failed run because its actual tick workload
differed.

## Reproduction, maintained coverage, and focused continuation

With the pinned Playwright dependencies/browsers installed and a valid display
for headed Linux Firefox:

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario persistence --skip-native-probe --render-quality efficient \
  --output validation/local/persistence-firefox-fresh --timeout-seconds 900
node tools/web/storage_probe.mjs --browser firefox --headed true \
  --output validation/local/storage-firefox-fresh.json
python3 -m unittest discover -s tools/web -p 'test_*.py'
```

`--skip-native-probe` separates ordinary startup/storage measurement from the
CPU-heavy private native authority probes. The maintained Web workflow now
runs the full persistent-area route in both profiles on Linux Chromium and
Windows Firefox, with fresh evidence directories and source-matched evaluator
ZIPs. The exact Windows/profile result belongs to those CI receipts and must
not be inferred from this Linux compatibility run.

Further improvements are independently executable:

- **Reduce synchronous native save validation work.** Reproduce the route above,
  inspect operation `capture_ms`/`durable_ms`, storage byte counters and frame
  tails, then isolate repeated immutable envelope/checksum validation in
  `persistent_area_store.gd`. Any optimization must retain mutation/runtime
  fences, corruption refusal, exact restored native identities, and the current
  primitive CAS/ownership gates. Accept only with before/after same-workload
  measurements.
- **Qualify storage interruption and browser quota behavior.** Add controlled
  transaction-abort and quota-refusal cases to `storage_probe.mjs`; then exercise
  ordinary Save failure, explicit close, and reopen in the application. Require
  no false durable ACK, no stale writer, and exact restoration of the last
  completed generation. Do not equate a completed browser transaction with a
  tested physical power-loss guarantee.

Owner acceptance remains open. The local source, maintained gates, receipts,
and narrow continuations contain the knowledge needed for an ordinary Codex
session to continue without the original engineering transcript.
