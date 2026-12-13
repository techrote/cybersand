# WEB-RENDERING-AND-STRATA-CLOSURE-002 — candidate handoff

Disposition: experimental / Draft / HOLD. No merge or public deployment.
Parent review: 76de0ad7593b8326c0b4d45f146f2a355fbdd18d (tree 2656d3d25346ec0dbed7b6464b9261ff05856f5a). Delivered predecessor application: 7120160bed54bf41e5716b2df268cd0517e1c162 / 62c73458cf7658f56535520aa137ed5512c324c4.
Predecessor: #1011. Portfolio: #997.

## Diagnosis and bounded correction

The retained original Firefox STRATA cases both fail after 12 checks at the original 30-second process-frame-progress predicate following layered activation. Their healthy static owners and unchanged paused Play are necessary but insufficient to establish presentation progress. Predecessor measured a 230.72196-second maximum RAF gap in an earlier full-crossfade Firefox attempt on Microsoft Basic Render Driver / ANGLE; Main's completed CPU observation of 205.1 ms was not a GPU fence. The exact cause of the remaining failure has not been established. Treat first-draw material/private Play shader compilation and graphics synchronization as strong hypotheses, not confirmed diagnoses.

Source review: the three decorative layers are already static one-shot SubViewports, not continuously running Worlds. Each accepted full RG8 publication nevertheless builds an intermediate patch, blits the full atlas, duplicates it, uploads it and requests a bake, even when the atlas contents match. The three layers already share the selected all-family shader resource; the private Play and glow programs are separately prepared and bound on activation. The existing browser observer omitted the already collected admission phase timings and had no activation-to-render-callback timing.

This candidate adds a browser-Workbench-only full-plane transport path after the existing identity, extent, serial and payload checks. It compares every RG8 byte, including the condition channel. Changed tight full planes are constructed directly from the supplied payload, retain an independent upload snapshot, and request a bake. Exact duplicates do not submit another texture upload or redundant bake. First publication always requests a bake, and hidden-to-visible transitions retain their original bake semantics. Generic/partial/padded/desktop packet handling is unchanged. No shader, resolution, material law, ownership or capacity is changed. No claim is made that this fixes initial shader compilation or the original STRATA failure.

The browser STRATA observer now reports existing admission CPU phases, presentation-change CPU time, exact transport submissions/avoidance, and first global RenderingServer.frame_post_draw callback timing. This callback is not a per-plane draw completion, GPU fence or display measurement. A missing callback or later process-frame progress remains a negative result.

## Evidence and reproduction

Original failures remain immutable: [Compatibility 16672874039](https://github.com/techrote/cybersand/actions/runs/49102707135/artifacts/16672874039), [Threaded 16673348233](https://github.com/techrote/cybersand/actions/runs/49102707135/artifacts/16673348233). Original case source and all timeouts/predicates remain untouched. No new browser execution or speedup has yet been verified.

The existing test_web_strata_presentation_contract host fixture adds initial zero-atlas reuse, exact condition-only edits, material edits, duplicate serial advancement, stale refusal, generation transition, clear, and generic/default-path witnesses. Headless witnesses establish CPU transport behavior only, not pixel equivalence or browser qualification.

The dedicated branch workflow `.github/workflows/web-rendering-strata-closure-002.yml` source-builds both profiles, runs the original STRATA and Workbench cases in both browser families and both profiles, and runs paired predecessor/candidate visible workloads on the same hosted machine for each compatibility browser. Baseline runs first in fresh browser execution. The order is fixed, so warm host/cache effects remain a limitation; all software-renderer identities and negative outcomes must be reported. The workflow has not yet been executed or qualified. Keep the original failures and new raw reports/screenshots even on failure. Owner evaluator: use the sealed compatibility/threaded ZIPs and bundled Windows localhost preview, test at the same viewport/world/camera and actual graphics identity; do not use historical shared-runner RAF as a hardware prediction.

## Continuation

1. Compare admission timings, CPU submission timing, global post-draw callback and browser RAF/process progress in the successor reports. If the new transport is beneficial but first draw still stalls, investigate private Play shader/Glow compilation separately from decorative bakes using explicit diagnostic arms on identical package bytes; do not turn off any layer in the original qualification case.
2. Run matched cold/warm paused/active and single/full-layer diagnostic arms, then both browser families and both profiles with the original cases. Retain both original and new negative receipts. Obtain real hardware timing from the owner or another identified accelerated system.
3. Preserve the ordinary Workbench and persistence contracts. Integrate only the rendering/STRATA source delta; the runtime and parity missions own their separate branches. Do not merge this branch into main. Do not infer qualification from the predecessor.

No local Godot/browser checkout or direct GitHub network access was available in the originating session. Hosted results and pixel equivalence are therefore required before accepting this candidate.
