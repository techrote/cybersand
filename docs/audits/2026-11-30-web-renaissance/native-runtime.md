# WEB-RENAISSANCE-001 native Web runtime qualification

**Disposition: Draft/HOLD for owner browser evaluation.** Both Web native
profiles compile the accepted current C++ source inventory. Actual Chromium
execution passed the bounded authority, worker, continuation and memory
envelope probes below. This audit does not claim ordinary gameplay performance,
complete visual acceptance, or the owner's Windows/GPU acceptance. The main
browser campaign qualifies ordinary interaction separately. The [launcher gameplay receipt](launcher-gameplay.md) additionally qualifies five actual launcher routes with 35 successful checks on Chromium compatibility.

## Source and runtime identity

The accepted starting main was
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. No C++ solver or GDExtension
implementation change was necessary to compile the current native runtime for
Web. The trimmed godot-cpp build profile needed `HashingContext`, which current
persistent-area bindings use. The desktop native binaries were preserved.

The retained browser receipts use base commit
`6cc7d542eafd170e792521dabf18e775b3f7dc3e` with explicit local application
changes. They are not falsely labeled as clean builds of that commit. Their
complete staged application manifests include tracked resource UIDs and texture
import settings, and their native manifests identify all 118 compiler inputs.

| Input | Pinned identity |
|---|---|
| Godot editor and templates | `4.7.stable.official.5b4e0cb0f` |
| Emscripten | `4.0.20`; SDK revision `e4fe26ef59168ff44f4c23c466e497bf60b3411e` |
| SDK toolchain revision | `c387d7a7e9537d0041d2c3ae71b7538cc978104e` |
| godot-cpp | `101ae38034304346a46ea9ea84ae156d3e860496` |
| SCons | `4.10.1` |
| Rapier Web | Original pinned v0.35.2 compatibility/threaded release modules |

The dedicated [Web toolchain lock](../../../third_party/web-toolchain.lock.json)
pins the official editor archive and executable, export-template archive
SHA-512, and all four extracted dlink ZIP SHA-256 values. The bootstrap verifies
the committed pins when admitting a restored cache; a fresh upstream checksum
page is not the authority. It keeps only the independently pinned Web templates
after extracting the large cross-platform release archive.

| Browser probe export | Compatibility | Threaded |
|---|---|---|
| Application input identity | `1583faedda19c89aaa774cee05800aa3f3b6be13a9cd3d87e42fb06a9a8395df` | `f0a914b2fe495a993d7ae65a844cae90d10cd89bcffadc9624f0daa82da3858f` |
| Native module bytes | 5,127,498 | 5,132,824 |
| Native module SHA-256 | `e573cfabfb6141ae802257f8c06d9a3cc251d1c540f51a4af20a1247cdb04268` | `5b8e44c5b3be77bd7988c7ca2bbbe92a7a6c3fe10a6a6c7bcccdaaeec555515a` |
| Full staged source manifest | [Compatibility](native-probe-compat-application-source.json) | [Threaded](native-probe-threaded-application-source.json) |
| Browser receipt | [Compatibility](native-probe-chromium-compat.json) | [Threaded](native-probe-chromium-threaded.json) |

Each receipt retains the original report SHA-256, exact runtime/source identity,
probe results, environment, visible launcher screenshot identity, and original
artifact path. Later integration exports must be qualified under their own
identities; these receipts remain evidence of this particular snapshot.

## Actual browser results

The environment was Chromium **141.0.7390.37**, headless Linux x64, with
SwiftShader explicitly selected. The browser reported nine logical processors.
Cross-origin isolation was true. Both sessions displayed real launcher pixels,
completed with no browser console errors or page exceptions, and closed their
browser processes before the next session began.

| Probe | Compatibility | Threaded |
|---|---|---|
| Native classes, Current/Wave progression and deterministic observations | 22/22 checks | 24/24 checks |
| Private RAMCACHE continuation, cancellation and three resident owners | 28/28 checks, one native worker | 28/28 checks, six requested/observed native capacity |
| Native 512/1024/2048 envelopes, Current and Wave | All six passed | All six passed |
| JavaScript Worker instances created | 0 | 33; 32 existed at the initial launcher observation |
| Whole instrumented probe invocation | 17.47 seconds | 23.95 seconds |

These elapsed times include startup and deliberately expensive private probes;
they are not gameplay FPS, simulation throughput or cold startup measurements.
The harness records `diagnostic-only` because this invocation does not open and
exercise an ordinary Workbench scene.

The [native authority probe](../../../godot/scripts/web_native_probe.gd) uses
successive private Worlds, 24 real ticks per sample, and the production worker
resolution policy. The threaded profile compares requested one and four
workers; actual multiple-worker task participation is observed. Compatibility
repeats the one-worker run. Both compare exact copied Current cell payloads and
canonical native physical hashes on every tick. Wave uses copied material
bytes plus its canonical physical hash, preserving Wave's explicit refusal of
CYSD1 and physical-continuation serialization. Malformed length and invalid
material imports are refused without changing the retained Current World. An
isolated Rapier fixture also verifies manual stepping, active transforms,
impulse and CCD/floor behaviour.

The [cross-runtime comparison](native-cross-runtime-parity.json) additionally
compares these actual browser samples with the accepted Linux native runner.
All 24 per-tick copied-state SHA-256 values, native physical hashes, movement
totals and tick counts match for both Current and Wave across Linux native,
compatibility Web, and one/four-worker threaded Web. There are six observed
samples per law. `tools/web/compare_native_probes.py` makes this a repeatable
gate, rejecting missing ticks, changed native source inputs, absent probes,
duplicate reports, and an incomplete requested browser/profile matrix.

The [residency probe](../../../godot/scripts/web_residency_probe.gd) creates a
private synchronous `CyberSimulationWorker` and exercises the real persistent
owner APIs. B is restored and advanced while A continues real native ticks;
B's continuation SHA-256 matches an independently stepped reference. C starts
private preparation, is cancelled after preparation really begins, joins and
retires without adoption, then succeeds on a new request. The three resident
owners retain the original active A handle. The global worker setting is never
modified. This is native RAMCACHE lifecycle evidence, not a browser persistence
or ordinary UI acceptance claim.

The prewarmed Emscripten pool is **not a hard worker limit**: the pinned template
can create a new worker when it has no free prewarmed worker. Continuation
preparation temporarily owns a bootstrap adapter, a validated source World and
a restored World before their swaps and retirement. Counting only final
resident Worlds therefore understates transient pool demand. This browser run
observed one additional worker and successfully completed cancellation,
successor construction and retirement. No speculative prefetch refusal or
larger unconditional prewarm pool was introduced.

A [later mapped-runtime browser run](native-probe-chromium-threaded-finalmapped.json)
repeated all 24 authority checks, 28 residency checks and six memory envelopes
against native module `f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4`.
The actual `PThread` running-worker and pthread-registry counts were four at
the start, 16 with A/B resident, still 16 after cancelling C, 22 with all three
areas HOT, and four after owner retirement. The reusable pool retained 29
unused workers after growing from 32 to 33 total. This distinguishes retained
pool capacity from live owner threads and verifies retirement for this tested
lifecycle. The process closed after 23.25 seconds with no console/page errors;
its [complete staged manifest](native-probe-threaded-finalmapped-application-source.json)
retains base `b136be5dd7267edeb06ff856a41ffa6ffe1134dd` plus explicit local changes.

## Measured memory envelopes and startup findings

The [memory probe](../../../godot/scripts/web_memory_probe.gd) uses the admitted
native prepare/commit API, observes three actual ticks, and requests a complete
two-channel native render packet for each extent. Its fixture is sparse; this
does not measure a densely active 2048 world, GPU rendering, or ordinary user
interaction at that extent.

| Native extent | Resident chunks including halo | Native cell/activity storage | Additional Wave storage in WASM | Complete RG8 packet |
|---|---:|---:|---:|---:|
| 512 × 512 | 36 | 5,907,456 bytes | 7,885,368 bytes | 524,288 bytes |
| 1024 × 1024 | 100 | 16,409,600 bytes | 21,795,384 bytes | 2,097,152 bytes |
| 2048 × 2048 | 324 | 53,167,104 bytes | 70,383,032 bytes | 8,388,608 bytes |

These native counters are scoped observations, not total native allocation:
they exclude other native arrays, allocator metadata, host values and thread
stacks. Godot's release Web template reported zero for its static-memory
counter, so that counter cannot substantiate a memory-use claim here.

| Sequential probe phase | Compatibility WASM linear capacity | Threaded WASM linear capacity |
|---|---:|---:|
| After earlier authority and residency probes | 286.25 MiB | 343.50 MiB |
| After 2048 Current preparation | 364.69 MiB | 412.25 MiB |
| After 2048 Wave preparation | 437.62 MiB | 494.75 MiB |
| Pinned engine linear-memory limit | 2,048 MiB | 2,048 MiB |

The measurements are `engine.rtenv.HEAPU8.buffer.byteLength`, read from the
running browser VM. WebAssembly allocator capacity normally stays at its high
water mark after owners retire; an unchanged large buffer is not proof of a
native owner leak. All six samples completed and retired without an allocation
failure. Fresh ordinary-scene startup and scene-transition memory are measured
by the main browser harness separately.

Source inspection found that `CyberNativeCellWorld` constructs an initial
blank 1024 World, then `reset_demo_world()` builds the authoritative 1024 demo
candidate, and the modern Workbench subsequently installs its selected extent.
There is no existing public constructor API that skips that initial demo.
Avoiding the first blank region reservation is a possible narrow allocation
optimization, but no capacity blocker was demonstrated by these probes. No
C++ change was made, preserving the accepted desktop binary/source disposition.

## Native byte reproducibility

Initial local and hosted builds had identical C++ inputs and godot-cpp static
archive SHA-256 values, but five inline diagnostic `__FILE__` strings embedded
different absolute godot-cpp checkout paths. Web compilation now maps the
repository prefix to `.` and the godot-cpp prefix to `godot-cpp`. These flags
only change compiler diagnostic filenames; desktop build flags are unchanged.
The [machine-readable experiment receipt](native-byte-reproducibility.json)
retains the independent inputs, section comparison and rejected one-core trial.

Two full compatibility builds with independently copied source/header trees at
different absolute paths produced identical 5,127,242-byte modules, SHA-256
`8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`.
The threaded comparison initially still differed in 54 code bytes: one
legacy-exception `try`/`delegate` arrangement. Every other section, including
imports, exports, globals and data, matched exactly.

A bounded follow-up repeated the full threaded compilation in both locations
with `BINARYEN_CORES=1`. That pair produced the same 5,132,520-byte module,
SHA-256 `c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada`.
However, the next complete builder run with the same setting produced the
other observed encoding, SHA-256
`f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4`.
Therefore one optimizer worker does **not** establish deterministic threaded
bytes, and that unproven setting was removed. The diagnostic path maps remain;
threaded artifacts continue to carry their actual hashes instead of a claimed
reproducible digest. All experiments used one Linux host and the same pinned
compiler/runtime cache. Earlier qualified artifacts retain their original
hashes. This bounded toolchain investigation ended with the residual encoding
variance documented, without changing C++ semantics or desktop runtimes.

The later clean hosted checkpoint `f09e7edf186b6b7a7f23ab85dc3cc97602043b44`
([run 46414017347](https://github.com/techrote/cybersand/actions/runs/46414017347))
produced the exact current local compatibility `8c504d09…` and threaded
`f8d75e90…` module hashes. Both browser profiles and the four-browser authority
comparison passed. This is a positive hosted/local comparison; the retained
independent-path threaded counterexample still prevents a universal deterministic
byte claim. See [the hosted receipt](checkpoint6-browser-summary.json).

The [checkpoint 028 runtime-delivery ledger](runtime-delivery-028.json)
independently verifies both successful hosted build artifacts from
[run 46425586718](https://github.com/techrote/cybersand/actions/runs/46425586718).
Both native modules, engine modules and Rapier modules exactly match the clean
local exports; all 118 native compiler inputs also match. Of 1,574 staged
application inputs, 1,573 match exactly. The sole difference is the generated
native provenance document: the hosted build records a fresh compile at
`028f378c4bad681da10eee1bc22a1b1c4dfaa200`, while the local export truthfully
retains its verified compile at `6cd7c9f2a7090bde8a98e82c2bf2a1f682344cdd`
and explicit snapshot identity kind. Both source inventories are clean and
identify the same commit and tree. Their distinct application digests remain
separate; no browser receipt is relabeled. The ledger records downloaded
outer-archive and evaluator hashes, package-integrity checks, checksum seals
and the retained full source inventories.

The [focused desktop regression receipt](desktop-focused-f09.md) adds 14 passing
existing cases with 1,381 successful checks under the canonical runner. The
[subsequent profile namespace receipt](desktop-profile-namespaces.json) records
another 265-check ordinary persistence run and six platform/override checks.
The [startup phase inspection](startup-inspection.json) found script/dependency
loading dominated its native diagnostic and did not establish a material safe
browser saving from changing constructor/publication behavior; no speculative
startup rewrite was admitted.

## Reproduction and remaining bounded work

After a normal pinned Web export and browser installation, run the profiles
**sequentially**, with fresh output directories:

```sh
python tools/web_browser_smoke.py --directory build/web --browser chromium \
  --observe-only --residency-probe --memory-probe \
  --output validation/local/web-compat-native-probes --timeout-seconds 900
python tools/web_browser_smoke.py --directory build/web-threaded --browser chromium \
  --observe-only --residency-probe --memory-probe \
  --output validation/local/web-threaded-native-probes --timeout-seconds 900
```

The wrapper seals and verifies a private export copy, serves cross-origin
isolation headers on loopback, launches an actual browser and retains its
reports. `--observe-only` must not be relabeled as an ordinary Workbench pass.
Use the standard Workbench/tools/persistence scenarios for user-facing coverage.

The native prerequisite runners are `test_web_native_probe.gd`,
`test_web_residency_probe.gd` and `test_web_memory_probe.gd` under `godot/tests`.
They are useful to isolate a regression, but a native pass does not replace the
browser runs above.

Narrow follow-up work identified during this audit:

- **Threaded byte reproducibility:** capture the pinned compiler's pre-Binaryen
  intermediate output and repeat the optimization to localize the remaining
  54-byte legacy-exception encoding variance. `BINARYEN_CORES=1` was insufficient
  across three complete builds. Any future correction must reproduce bytes
  across repeated independent paths and hosted Linux builds while retaining
  actual browser authority/refusal probes. Compatibility path comparisons pass;
  neither profile's artifact hash may be replaced by an assumption of equality.
- **Startup allocation:** compare fresh ordinary startup and 2048 transitions
  before changing C++ construction. A proposed optimization must preserve
  default-demo/physical hashes, render packet behaviour and all desktop runtime
  provenance gates. Do not substitute a small placeholder World silently.
- **Pool occupancy:** distinguish reusable JavaScript Worker count from live
  native pool ownership. Retain actual `PThread` running/unused counts around
  cancellation and retirement before selecting a different prewarm size.
