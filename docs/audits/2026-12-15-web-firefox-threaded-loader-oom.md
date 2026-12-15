---
title: Firefox Threaded owner-transfer memory exhaustion — loader wrapper batching
status: Current
document-kind: evidence
scope: Diagnosis of the Firefox Threaded transfer-after-owner-document-closed "out of memory" on PR #1044 (codex/recover-web c4fab7d0) and the bounded build-time loader fix; isolated local headless evidence only, Draft/HOLD pending hosted qualification
canonical-for: []
last-reviewed: 2026-12-15
related-documents: [../operations/web-cumulative-qualification-004.md]
---

# Firefox Threaded owner transfer: memory exhaustion (2026-12-15)

This is dated evidence for a separate, reviewable commit on `claude/web-firefox-oom-001`,
based on `codex/recover-web` at `c4fab7d0965cd31fbb77c942e94cbcc1eaa55f65`. It does not
change the harness, the scenario helpers, the workflows,
`web-cumulative-qualification-004.md` or the integration branch.

**HOLD.** The hosted Firefox Threaded runtime-resilience gate has not been rerun.

## Failure being explained

- **Run.** 49626526053, report
  `16923182105/01-runtime-resilience/browser/report.json` (`ac833788`). The same failure
  also appears in artifact 16930125074 (`c4fab7d0`).
- **Passing steps.** The cold ordinary launcher, the lease, the same-origin contender
  refused before the engine (no wasm or worker), the incumbent's progress and the
  independent context's admission all pass.
- **Failing step.** After the probe closes the independent context and the owner tab, it
  clicks "Reload this evaluator" in the refused contender. That reaches `exhausted` /
  `out of memory` about 5.6–6.5 s into initialization, with `engine_invoked` true and no
  frames.
- **Failing stack (in workers).** `convertJsFunctionToWasm < addFunction <
  reportUndefinedSymbols < loadDylibs < receiveInstance < createWasm < handleMessage`.
- **Other profiles.** Every Chromium and Compat runtime-resilience case passes.

## Mechanism (measured, not assumed)

1. **One module per JS import, per context.** The pinned Emscripten 4.0.20 dynamic-linking
   loader wraps every unresolved JS import in its own one-function wasm module. Firefox has
   no `WebAssembly.Function`, so `addFunction` falls back to `convertJsFunctionToWasm`.
   `reportUndefinedSymbols` does this for every `GOT.func` entry, in every context.
2. **The main module has 357 such imports.** Counted from the sealed `index.wasm` import
   section, they are `emscripten_gl*` and other JS library functions. The side module adds
   15 and the native module 2, and those resolve to wasm.
3. **Contexts per document: 1 + 32.** That is the main thread plus the admitted Emscripten
   pool. The admitted Threaded pool has 32 pthread workers: the `emscriptenPoolSize`
   capacity, distinct from Godot's pool of 2 and the native Auto workers. A cold launch
   reports 4 running and 28 unused, with 33 `index.js` contexts. One document therefore
   compiles about 33 × 357 = 11,781 wrapper modules.
4. **Per-process executable budget: about 16,350 wrappers.** In Firefox 142 (Playwright
   build 1495), a content process accepts 16,350 such modules before `InternalError: out of
   memory` (`lab/capacity.html`). That is about 128 KiB each against an executable budget of
   roughly 2 GiB per process.
5. **One live CyberSand document uses about 86% of it.** With an owner document live, a
   same-site tab in the same content process has only **2,277** module slots left on the
   sealed build (`MEASURE_LIVE`).
6. **A successor needs about 14,300 slots and fails.** After the owner tab closes, the
   contender's process has about 13,620 slots left (the same whether the owner was closed or
   navigated away, even 10–30 s later). The successor needs about 11,800 wrapper modules
   plus the engine's own code, so it fails inside some of its workers. With per-context
   counters, 5 of 32 workers failed after 145–321 of their 357 conversions.

**Corrected hypotheses.**
- *Lease released before the runtime retires.* Retiring the pthread pool on a
  non-persisted `pagehide` did run (the pool went from 4/28 to 0/0), but it did **not** fix
  the transfer (2/2 still exhausted). It was reverted, and `browser_startup.js` is
  unchanged.
- *Closed tab retains its code budget.* Closed and navigated-away owners leave the same
  remaining capacity, so close-specific retention was **not** demonstrated either.
- *What is supported.* The quantity that decides the outcome is the per-document wrapper
  demand against the per-process budget.

## Fix (`tools/build_web.py`, Threaded profile only)

**What it changes.** A fail-closed post-link transform of `index.js` keeps
`reportUndefinedSymbols` semantics exactly:
- the same table-slot sequence (pthreads need identical function-pointer indices in every
  context);
- direct table entries for wasm functions;
- slot reuse when one JS function backs several symbols.

It replaces the one-module-per-import wrapping with **one module per context** that
re-exports all typed JS imports.

**What it does not change.** The toolchain pins, the Emscripten pool of 32, Godot's pool of
2, the native workers, assertions and browser settings are all unchanged.

**Fail-closed and recorded.** An unexpected loader shape fails the build.
`build-info.json` records `loader_transform` with the exported and transformed `index.js`
hashes.

**Regression** (`tools/web/test_loader_wrapper_batch.py`). Run under Node, the pinned and
batched code agree on:
- GOT values;
- table length and slots;
- call results through the table (void, int, a shared function backing two symbols, i64 as
  BigInt, double, a direct wasm function);
- cache contents.

Module compiles drop from 5 to 1. The test also checks the fail-closed refusal. The
existing `test_build_web` still passes (17 tests).

## Real-package evidence (isolated local, headless)

| Item | Value |
|---|---|
| Package | Sealed archive 16926653590 (fresh Threaded, built from `c4fab7d0`; its inlined `browser_startup.js` is byte-identical). `index.js` `878c9ae7fb3c27ce…` → transformed `83895ecc2a270b746dd6abf5528ede5b6d612f34bab426ba18701ece8667f6b6`, byte-identical to applying `build_web.batch_undefined_symbol_wrappers` to the archive file. |
| Browser | Firefox (Playwright build 1495) driven through its built-in WebDriver BiDi endpoint with Node 24's native WebSocket. No Playwright package, no installs, a throwaway profile, the probe's three Firefox prefs, and a local server sending COOP/COEP. |
| Lab scripts | [lab/](2026-12-15-web-firefox-threaded-loader-oom/lab/) |
| Raw server reports | [raw/](2026-12-15-web-firefox-threaded-loader-oom/raw/) |

**Results:**

| Scenario | Sealed loader | Batched loader |
|---|---|---|
| Owner navigated away, contender reload | ready | ready |
| Owner **tab closed**, contender reload (0, 2, 5 or 10 s later) | exhausted 6/6 | — |
| Owner tab closed, contender reload | exhausted | **ready 3/3** |
| Owner tab closed, fresh tab | exhausted | **ready** |
| Probe-shaped sequence: independent user context enters the engine with `index.wasm` withheld then aborted, context removed, owner tab closed, contender reload | exhausted 3/3 (plus 4 control runs) | **ready 3/3** (10.9–11.5 s) |
| Full independent document live, then probe-shaped transfer | exhausted | **ready**, with both documents ready |
| Cold owner launch | ready 11.8–15.1 s | ready 11.3–11.5 s |
| Module slots left beside a live owner | 2,277 | 13,810 |

Every ready result reports 33 `index.js` contexts and a pthread pool of 4 running / 28
unused, so supported capacity is unchanged.

**Withdrawn rows.** An earlier "batched" copy was in fact unbatched, because a module import
failed during the copy, and so behaved as the sealed build. It was discarded, and the copy
re-made and verified by hash. The intermediate batched build that allocated a second slot
for a JS function backing two symbols was caught by the regression and fixed before the
final runs.

## Gaps and HOLD

- **Not run:**
  - the hosted Windows headful Firefox 142 gate;
  - Chromium Threaded with the batched loader (it compiles the same wrappers; semantics
    are unchanged);
  - Workbench, persistence and STRATA scenarios;
  - the original two-VM adversarial timeout.

  The two-VM timeout is a separate failure and was not investigated.
- **No new build.** No new Web build was made from source (no toolchain installs). The
  evidence applies the same transform to the sealed `c4fab7d0` package.
- **Root of the budget.** The per-process executable budget figure is measured, but it
  comes from Firefox's allocator. The "about 2 GiB" is an inference from 16,350 × about
  128 KiB.
