# Raw Rapier Web Worker capability specimen

Research/Draft-HOLD. This isolated experiment uses the unmodified Rapier 0.36.1
kernel, not Godot's Emscripten side-module ABI, and creates no CyberSand bridge.
Its result cannot change the selected production ownership or Web recipe.

## Question and controls

The original 128-body, 768-tick specimen is reused by path dependency from
`../platform-capability`, including its enhanced-determinism feature, inputs and
per-step bit traces. Its baseline is the exact trace recorded by hosted source
`c19fe8bccb1c69bca792464f5d2d26bcf95c8414`, run `46558576271`. The worker build uses
a distinct nightly/compiler profile and extended dependency graph. Agreement is
an observed finite control, not identical build identity or universal determinism.
The [lockfile comparison](graph-delta.json) finds 73 shared package versions with
identical source/checksum identities; the adapter adds its worker dependencies.
It compares every name/version pair, including multiple versions of the same crate.
Active feature equivalence is deliberately not inferred from that lock comparison.

The upstream `wasm-bindgen-rayon` adapter is pinned to
`4eea1fa55a965ad516ef9f9e9449704c7eac91c5` with its `no-bundler` feature. It starts
actual browser Web Workers with shared Wasm memory, supplies Rayon's spawn handler,
and runs each Rayon worker loop there. The coordinator is itself a dedicated
worker so blocking Rust operations do not execute on the browser UI thread.

A broadcast records logical Rayon indices and unique JavaScript realm identities.
That establishes worker bootstrap only. A separate 2,048-dynamic-body diagnostic
creates 2,048 independent overlapping dynamic/fixed pairs and takes ten steps.
A `PhysicsHooks::filter_contact_pair` callback records atomic counts by
`rayon::current_thread_index()` while returning the default dynamic-body decision.
The same world is run without the hook and its per-step state digest is compared.
Both large diagnostic worlds disable contact recycling: upstream disables that
fast path whenever any active hook is present, so this holds the path constant.
The original 128-body control retains its original default recycling setting.
This observes **narrowphase callback participation**, not the number of threads
executing solver constraints or a speedup. The `unsync-callbacks` feature is absent;
that feature would deliberately route user callbacks onto the calling thread.

Four isolated cases use fresh browser contexts and fresh pools: one and four
workers, each repeated twice. The fifth case serves identical files without COOP
and COEP and attempts actual module/pool initialization. Only an explicit
shared-memory/isolation refusal satisfies that negative control. A timeout is
an apparatus failure, never the expected refusal.

## Hosted execution

Use Ubuntu x64, Python 3.12+, Rustup, and an external work directory with several
GiB free. Install the pinned toolchain and browser driver:

```sh
rustup toolchain install nightly-2026-11-25 --profile minimal --component rust-src --target wasm32-unknown-unknown
python3 -m pip install playwright==1.56.0
python3 -m playwright install --with-deps chromium
python3 research/rapier-backend-forensics-001/wasm-threads/run_threads.py \
  --work-dir "$RUNNER_TEMP/rapier-wasm-threads" \
  --output "$RUNNER_TEMP/rapier-wasm-threads-results.json"
```

The runner verifies the upstream wasm-bindgen CLI 0.2.130 Linux musl archive against
SHA-256 `9687f3bb551b9f66f37ed32a40d7913a00f7962db653054e56857bc306c3227f` before extraction.
Cargo uses the committed generated lock, two compiler jobs, rebuilt `std` and
`panic_abort`, atomics/bulk-memory, imported shared memory and TLS exports from the
adapter's pinned instructions. The explicit profile is opt-level 2, no LTO,
16 codegen units and abort panics. The target's 1 GiB maximum is an artifact setting,
not observed memory use or a product budget. No `RUSTC_BOOTSTRAP` is used.

Allow 25 minutes for cold dependencies, std rebuild and compilation, plus five
minutes for browser cases. Actual command timeouts and runtimes are retained.
The result records source/lock/tool identities, active feature graph, module and
asset hashes, actual Chromium version/binary hash, response headers, memory sharing,
worker realms, narrowphase call counts, trace hashes, errors and command receipts.

Upload the result JSON and these work subdirectories with `if: always()`:

- `commands/` (compiler and tool output);
- `artifacts/` (original browser observations and per-step traces);
- `web/` (the exact generated wrapper, worker snippets and processed Wasm module).

Do not upload compiler target caches. The CLI archive is reproducible from its
recorded source and checksum; retaining it is optional. Do not commit generated
Wasm, browser packages, logs or target output into the repository.

## Source basis

- [Adapter Rust spawn handler and startup](https://github.com/RReverser/wasm-bindgen-rayon/blob/4eea1fa55a965ad516ef9f9e9449704c7eac91c5/src/lib.rs).
- [Adapter actual browser worker code](https://github.com/RReverser/wasm-bindgen-rayon/blob/4eea1fa55a965ad516ef9f9e9449704c7eac91c5/src/workerHelpers.no-bundler.js).
- [Pinned rebuild-std and shared-memory instructions](https://github.com/RReverser/wasm-bindgen-rayon/blob/4eea1fa55a965ad516ef9f9e9449704c7eac91c5/README.md).
- [Rapier broadcast contact processing and unsync callback routing](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/contacts.rs).
- [Rapier hook call and default rigid-pair filtering](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/pair_update.rs).

The adapter recommends a fixed nightly and records an older tested nightly in its
README. This experiment pins a newer nightly compatible with Rapier's current
minimum Rust version; successful build and runtime must be observed, not inferred
from that older adapter test claim.

## Observed hosted result

[Run 46565889638](https://github.com/techrote/cybersand/actions/runs/46565889638),
source `1dc8c449fdd8842bbc40a5545bae8a57db5e02f1`, passed all five cases.
The [artifact review](hosted/review.json) independently passed 51 checks.
Chromium 141.0.7390.37 ran a Rust 1.102.0-nightly build, compiler
`739adecd444342128b4ef32cbbd8352856cb1651`, LLVM 23.1.6.

Both four-worker runs observed actual narrowphase callbacks on all four indices,
with distributions `[4032,5312,4608,6528]` and `[6656,3712,4480,5632]`;
each sums to 20,480. The one-worker runs each observed 20,480 callbacks on index 0.
No callback ran on the coordinator. All hooked/unhooked large diagnostic traces
matched across pool sizes and repeats, final digest `38a4fdb25de8f5f4`.
All four original control traces matched the native/Node witness.

Without isolation, module instantiation succeeded and pool initialization failed
at Worker.postMessage with an explicit DataCloneError requiring
self.crossOriginIsolated for SharedArrayBuffer transfer. The original reporter's
plain-case shared_memory=false field is inconclusive because it depends on an
unavailable SharedArrayBuffer constructor; it must not be read as unshared memory.
The generated wrapper requests shared:true.

The detailed result and provenance remain in [hosted/](hosted/). Artifact
15448655250 has archive SHA-256
`bc3bcc64efa12af0cee369a601b211dbc2623973339c7df09af18e2e1ea64a3f`.
The [review script](review_artifact.py) verifies published Git source, retained
generated assets, raw browser observations, trace receipts and the native control.
This establishes narrowphase participation, not solver-worker count, speedup,
long-lived pool lifecycle, browser snapshot correctness or Godot integration.
