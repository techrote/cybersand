# Production evaluator independent extracted registry replay — Draft/HOLD

Independent delivery qualification for #863, without changing or rebuilding its backend, native runtime, application, or owner ZIP. Keep this branch separate from the integration authority while it is active.

The F delivery (application source 48f476d0adb7baa91cbc65baed684f116df9f436, tree 0ba436bb11b2c1f6940ace755794cebe5954d153, run 46861192456) already passed hosted application and independent graphical/default launcher review. The existing archive review executes only a subset of the application registry from the downloaded package; the present gate exercises **all 38 original cases plus import** from the actual extracted package, including both legacy and owned Workbench/actor routes, transactional retirement, native publication, structural reconstruction and actual wrench delivery.

The original Actions ZIP, inner evaluator, delivery receipt, sealed manifest, complete application plan, engine and native/backend DLLs are pinned in input.json. Strictly verify the entire archive before any execution; retain the original source and archive hashes, all independent process logs and receipts, and verify every sealed file after execution. All tests use the packaged engine and scripts in a fresh path with spaces and an unrelated CWD. Set a separate user-data environment. The official Windows console wrapper owns its engine through a kill-on-close Job Object. Never run a different checkout's scripts or substitute a new runtime. No fresh graphical FPS or owner-machine claim; existing graphical receipts retain their original scope.

A source-bound verification-only invocation can run on Linux, but must report execution NOT-RUN:
```sh
python tools/rapier_production_extracted/replay.py --outer /path/to/original-actions.zip --work /path/to/new-extraction --output /path/to/new-receipts --verify-only
```

The actual Windows workflow is independent of #863's ongoing post-publication campaign. Any future evaluator must use a newly verified pinned identity and case manifest, never relabel these F results as a later package. No production merge, runtime publication, or Ready transition.

## Successor exact delivery

The F pin is preserved as `input-F.json` and the original F campaign remains independently scoped at `01d2bc845bd00d782b4e7303136d12c7d51d6d14` / run 46965623316. Default `input.json` now binds the newer completed packaging job from source `86499bdab5bb281b8eae8b338675f9d3fcb87b26`, tree `addabd20237401dba4802dd509dbb89e65f9ec54`, application run 46963575174, evaluator artifact 15650631437. Both original archive CRCs and every one of 2,369 sealed payload SHA-256 values were independently checked before pinning. The original 39-case (40-row including import) Windows application receipt is affirmative. The extracted registry re-execution remains pending. The native and Rapier library hashes are unchanged from F. No inheritance of application qualification across sources. Use `--input tools/rapier_production_extracted/input-F.json` to replay F explicitly.
