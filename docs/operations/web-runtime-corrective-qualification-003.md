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

Original compat/threaded Chromium 5/5 each, Firefox compat 4/5, Firefox threaded 3/5. New focused results pending. No new product source or native binary changed; retain sealed producer 49168237528 packages compat artifact 16699068293, threaded 16698932152. Source/build IDs remain b0fb894f... and 234e24da...; distinguish the new harness revision. No new evaluator is needed for a harness-only change.

#1012 reader candidate 48fccfa5875258a7e19b6197c4b7c7745da32c95, tree 33f92e76f5d75db9dd03cedc346a81dedfeb3fee. All four complete reader blobs match application: Setup a5d9f3032502fcee6b0d25029ba9bcce6c4e7318, Generated 4e75d2d1ff698c0ec3d6e85959849d002760257f, Baseline 43e8c847bdc7ad1c6b29f83bf7cd12f16b4df697, Strata 4241f4237f542b634f6c0785d74aae90f6941866. Original Firefox Workbench cases pass ordinary authored-start download, malformed import retains live owner and exact authored bytes, and real chooser restores valid start. This is not a standalone four-reader witness or proof of all browser document formats.

Integration: stack only on #1020. Preserve #1012 separately, no edits on its branch. #1018 and rendering/STRATA branches untouched. Rollback: omit/revert this harness-only increment; retain #1020 original product and failure archives. No storage migration, merge or deployment. Report new case receipts separately.