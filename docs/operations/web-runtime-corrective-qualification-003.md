# Web runtime corrective qualification 003 — Draft/HOLD

Application (unchanged) b0fb894f6191241d6168b9ce240874632bdc7b5e, tree 234e24da88e1f8ff8a2ca57e9e1c7957c72d126a. Predecessor #1020. Original campaign 49168237528 is terminal; 17/20 passes, with both Chromium profiles 5/5, Firefox compat 4/5 and threaded 3/5. Do not relabel original outcomes.

## Direct artifact diagnosis

- Firefox compat evidence 16700600401, archive SHA-256 af2f402c4c821a63c99689e43b571315e6b1d5c6f2ec501fcde07e2aab36b430.
- Firefox threaded evidence 16699536915, archive SHA-256 18a76a9c430bd04ae16926f6eff5c1d0d0f61e7b372d899f5a4bea0d22392c48.
- Both runtime-resilience reports recorded Firefox 142.0.1, terminal unsupported WebGL2, no startGame invocation, no scene or frames. Both successful Workbench reports used explicit webgl.force-enabled=true, webgl.disabled=false, gfx.webrender.software=true; the resilience harness omitted those options. Align the harness (not the product), retain capability checks, readiness assertions and 180s watchdog.
- Threaded original persistence-adversarial contender terminal snapshot: complete document, no scene, no runtime, no WASM requests, zero worker constructor attempts; 120s launcher wait. This supports but does not establish explicit busy refusal because the original monitor omitted CyberSandStartup. New monitor captures it directly.
- Distinct policy test requires actual busy terminal state, no WASM/worker, unaffected persisted owner and exact checkpoint transfer after Save & Menu, document close and explicit Reload. The original simultaneous two-live-VM case remains failed/HOLD, not replaced or counted as a pass.
- Independent context admission with first request held is not simultaneous two-VM readiness. Existing resilience case additionally requires a fresh independent context fully ready after retirement.

## Support matrix and delivery boundary

Original compat/threaded Chromium 5/5 each, Firefox compat 4/5, Firefox threaded 3/5. The completed focused campaign 49182242931 changes the accumulated qualified case count to 18/20 (Firefox Compatibility 5/5; Firefox Threaded remains 3/5). The distinct guarded refusal/transfer case is not a replacement pass for the original two-VM test. See detailed receipts below. No new product source or native binary changed; retain sealed producer 49168237528 packages compat artifact 16699068293, threaded 16698932152. Source/build IDs remain b0fb894f... and 234e24da...; distinguish the new harness revision. No new evaluator is needed for a harness-only change.

#1012 reader candidate 48fccfa5875258a7e19b6197c4b7c7745da32c95, tree 33f92e76f5d75db9dd03cedc346a81dedfeb3fee. All four complete reader blobs match application: Setup a5d9f3032502fcee6b0d25029ba9bcce6c4e7318, Generated 4e75d2d1ff698c0ec3d6e85959849d002760257f, Baseline 43e8c847bdc7ad1c6b29f83bf7cd12f16b4df697, Strata 4241f4237f542b634f6c0785d74aae90f6941866. Original Firefox Workbench cases pass ordinary authored-start download, malformed import retains live owner and exact authored bytes, and real chooser restores valid start. The separate standalone four-reader witness passed 134/134 assertions (below); the actual browser evidence does not prove all four document formats through the browser UI.

Integration: stack only on #1020. Preserve #1012 separately, no edits on its branch. #1018 and rendering/STRATA branches untouched. Rollback: omit/revert this harness-only increment; retain #1020 original product and failure archives. No storage migration, merge or deployment. Report new case receipts separately.

## Completed corrective campaign, 14 December 2026 UTC

Harness commit `f58697b6c7ce13e99d5bff8f84c275dd1136c1c3`, tree `5a1cbf9bcdf7d9a87cafc3fbc5bfe976941855d0`. [Run 49182242931](https://github.com/techrote/cybersand/actions/runs/49182242931) is terminal (one browser job success, two browser failures, one reader checkout-gate failure). Each browser job checked the exact original producer/artifact identity and ran the unchanged sealed package.

| Case | Result | Evidence |
|---|---|---|
| Firefox Compatibility runtime resilience | PASS 7/7 | [16705002106](https://github.com/techrote/cybersand/actions/runs/49182242931/artifacts/16705002106) |
| Firefox Threaded runtime resilience | FAIL, first 6/7 assertions pass | [16704891961](https://github.com/techrote/cybersand/actions/runs/49182242931/artifacts/16704891961) |
| Firefox Threaded refusal and durable transfer, separate policy | FAIL, first 17/18 assertions pass | [16704547679](https://github.com/techrote/cybersand/actions/runs/49182242931/artifacts/16704547679) |
| Initial independent reader identity gate | FAIL before readers execute | [16704696340](https://github.com/techrote/cybersand/actions/runs/49182242931/artifacts/16704696340) |

Compatibility startup 12.267 s, same-tab reload 10.338 s, actual withheld WASM timeout 180.230 s, stable timeout after release, explicit recovery 9.478 s, fresh context 9.621 s. No page errors. Original Chromium control artifacts [16701191676](https://github.com/techrote/cybersand/actions/runs/49168237528/artifacts/16701191676) and [16700978963](https://github.com/techrote/cybersand/actions/runs/49168237528/artifacts/16700978963) each independently passed all seven corresponding resilience predicates; real watchdog observations 180.207 s and 180.206 s. Product bytes have not changed; no redundant Chromium re-execution.

Threaded ordinary cold readiness 11.637 s, actual Web Lock acquired, contender explicitly busy and pre-engine (no observed WASM or worker), incumbent continued processing, independent context admitted before its held WASM request. After closing independent context and incumbent document, contender explicitly reloads and reacquires lease, then initializes WASM but reports exhausted/out of memory, not ready. Separate persisted-owner policy test (without independent overlapping admission) reproduced the same failure after saving via UI, returning to launcher and closing original document. All 17 preceding assertions passed, including live owner/records unchanged and durable generation 3->4->5, actual owner retirement and explicit retry. New engine never became ready, so exact checkpoint transfer was NOT tested through to completion. Firefox error stacks converge on dynamic loading/worker initialization (convertJsFunctionToWasm, addFunction, reportUndefinedSymbols, loadDylibs). This is not a lock-release failure: the contender is admitted and engine_invoked=true. The original two-live-VM case remains FAIL; watchdog and full recovery on Threaded not reached. No proof of physical-memory exhaustion or root cause within Firefox; do not relabel or suppress this evidence.

## Independent reader witness

Reader-only harness `f9c575ab3fc0430c22996c148a0f76ce76a974c0`, tree `857472f23bbf96deafa0489dade05774db5d699f`. Initial run failed on resolving an absent ancestor in a shallow checkout, so the retry verifies all four pinned blob hashes in the exact #1012 checkout and current qualification checkout. [49182525825](https://github.com/techrote/cybersand/actions/runs/49182525825) terminal success, [artifact 16704394401](https://github.com/techrote/cybersand/actions/runs/49182525825/artifacts/16704394401), digest ecc4e70cdeca44ee85a32a218a9786f388f9d9d243c289bb9e1b66ba5c957816. Godot 4.7.stable.official.5b4e0cb0f; tracked native and Rapier library hashes recorded. Actual named/selected path assertions: Setup 30, Generated 31, Baseline 35, STRATA 35, runtime/fixture/scratch 3; total 134/134. Valid writer documents, malformed/version/oversize/incompatible, original bytes, legacy and missing results, uint16 cells and STRATA layer/play-source identity. Generated fixture has synthetic well-formed provenance, no native generator execution claim. [Published on #1012](https://github.com/techrote/cybersand/pull/1012#issuecomment-7683164124); no subject branch edits.

## Targeted residual diagnosis

The sealed official Godot Engine exposes requestQuit and its actual exit cleanup clears rtenv. The existing product merely closes the document, not an acknowledged engine exit. A separate diagnostic uses the public engine quit request ONLY after ordinary acknowledged save and return to launcher, requires rtenv=null before closing owner, then exercises the same refusal and persisted transfer predicates. It is not a shipped user-facing action, an immediate-close pass, a two-VM pass, or a product change. Diagnostic harness `8eece1cebc28239a48818e28ca160b74c0ea75d3`, tree `9fb3c225d0d17520dd4d969c9148140669456624`, [run 49182917973](https://github.com/techrote/cybersand/actions/runs/49182917973). Separate diagnostic results to be assessed independently. No arbitrary reduction of the 32 prewarmed pthreads: historical 12-worker stall is documented in web-threading.md, and a pool change would require additional source builds and lifecycle/persistence validation.

## Operational disposition

Firefox Compatibility and Chromium are the qualified profiles within the tested scenarios; no all-hardware claim. Firefox Threaded remains experimental/HOLD for repeated lifecycle and persisted ownership transfer, even though pre-engine refusal now has positive evidence. Preserve original packages, owner data and backups. Do not promote #1022 as a fully resolved runtime or deploy it. No application package changed.
