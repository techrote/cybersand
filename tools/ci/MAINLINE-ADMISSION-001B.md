# MAINLINE-ADMISSION-001B — source-matched delivery recipe

**Draft/HOLD.** This is infrastructure only. It does not admit cumulative
gameplay or any new runtime. No automatic merge or production publication.

## Extracted sources and boundaries

- Accepted main: 05e8049054bc3b7ef8c87a809ffd1c57fcba972e.
- #936: a62b63d08aedd97477da48cb04311f14c1cc2212, tree
  4f28d2697b70eb3674844eab5a4f8b6b83759e71. Reuse its exact reconciliation
  of #877 and accepted-main LIFE011 population. Original producer evidence
  remains historical; full exact-candidate qualification is still required.
- #974: 8976cc81968f7ef3cbf41d024580e59879a71f61. Extract the retained original
  Microsoft licence captures and the narrow Art packaging-step correction.
  Original licensed-installation, signature, PE and size/hash checks remain.
  Do not import C2048, Water tests, specific carrier packaging or historical
  branch-bound runtime publication.
- #971: 3cc50017a4dfecfe0920080e79d7a1343117132a. Extract generic isolated
  child/metadata profiles, monotonic timing, shared registered component roots,
  and actual unrelated-cwd launcher smoke. No product-specific receipt pins,
  material tests or gameplay changes.
- #976: 0622eada8ac16ab5d67857ccc27a6a5e482a74b0, original static-gate report
  at docs/audits/cumulative-feature-reconciliation-009/final-static-gates.md.
  Five original holds remain, with both Rapier checks passing in that scope.
  No runtime is relabelled.

## Per-candidate operator sequence (001A and subsequent admissions)

1. Refresh main and freeze the proposed **candidate** SHA/tree, selected
   toolchain and exact applicable accepted-main test inventory. Use an isolated
   clean checkout of the immutable commit, complete required Git history and
   materialized LFS objects. Record the actual Git SHA/tree and original run
   and attempt before the build; a moving branch name is not a source identity.
2. Execute the existing native and GDExtension qualification workflows and
   their original source/runtime/custody reducers. Draft skips are not passes.
   Use an explicit owner-authorized exact-source workflow dispatch or an
   existing documented qualification route if needed. Retain 8/8/6 caps,
   original deadlines, scientific pins, failures and populations.
3. For changed compiled native inputs, build both platform libraries from
   the frozen candidate using the pinned compiler and dependency route. Existing
   producer entry point (after exact prerequisite setup from its workflow):
   `python tools/pubpres_playability_build/build_runtime.py --source-root . --source-sha <SHA> --platform linux --output-dir <new-linux-dir>`
   and the analogous windows build. Retain the complete input hashes,
   actual compiler, Godot dependency, exit and PUBPRES-RUNTIME.json. Require
   original source-artifact verifiers and actual-platform application execution;
   a Windows-target cross-build is not Windows application execution.
4. If SWARM definition inputs differ, rebuild both CLIs with the existing
   tools/swarm45/prepare_build.sh and tools/swarm45/build_runtime.py
   (--platform linux/windows, --output, --evidence), using the pinned
   prerequisites and the native, scientific and real displayed/reopen
   consumers from swarm456-qualification.yml. Stage only genuinely rebuilt
   CLIs, matching manifests and the Workbench definition pin using the original
   reviewed stage/publication-candidate machinery. Historical workflows are
   branch/request scoped. Prepare a new explicit owner-reviewed request;
   do not repoint a historical one or borrow its result.
5. For the native and SWARM producers, retain the original authenticated
   source/run/attempt/producer/artifact/bytes/hash bindings. Publication
   requires separate owner authorization and an exact branch lease. A
   candidate overlay is not a committed accepted runtime. Recheck final
   committed materialized source with
   `python tools/ci/check_repository.py --require-materialized`
   and `python tools/ci/check_swarm_runtime.py --require-materialized`.
   Never edit the provenance hashes or Workbench pin alone to silence failure.
6. On actual Windows, acquire the pinned Godot executable and notices, and run
   `./tools/pubpres_final/prepare_windows_dependencies.ps1 -Output <new-directory>`.
   This uses the exact recovered Microsoft notice bytes. The original
   VS2022 redist guard still enforces licence sizes/hashes, licensed installed
   release location, AMD64 PE and Microsoft Authenticode.
7. Use the applicable existing packager (e.g. Art collaborative build/zip
   in art-session-logging.yml) with verified candidate runtime and qualification
   receipts. Do not use the 008 Water carrier as a generic package. Retain the
   actual ZIP, SHA-256, manifest and original producer run/attempt/artifact.
   Independently download, hash and extract into a new path containing spaces;
   run its actual delivered launcher from a separate directory. Art smoke now
   supports `--launch-cwd <unrelated-existing-directory>` and verifies fresh
   profiles when explicitly supplied. Verify natural exit, readiness, actual
   loaded native/Rapier/SWARM bytes as applicable and final package integrity.
8. Report native, application, package/extraction and physical owner acceptance
   separately. Attach original failures, skips, incomplete runs, artifact IDs
   and SHA-256s. Keep promotion and merge on HOLD.

## Exact five-hold dependency split

- Linux and Windows compiled-source provenance: two genuine pinned native
  builds and corresponding source-matched actual application qualification.
- Workbench definition mismatch plus Linux and Windows SWARM definition-input
  rebuilds: one common definition inventory, two real CLI builds and consumers.
  Update the Workbench pin only in the authenticated rebuilt candidate.
- Selected Rapier: preserve/verify when source inputs match, rebuild if they
  change. The entire 009 product is not a prerequisite for this infrastructure.

## Qualification

Run the retained #936 Documentation/Native/GDExtension/Palette/Art/custody
populations, plus
`python tools/ci/test_retained_windows_licenses.py`,
`python tools/ci/test_godot_regression_sharding.py`,
`python tools/ci/test_windows_godot_regressions.py` and
`python tools/ci/test_art_evaluator_packaging.py`.
The full cumulative benchmark and 008 runtime-publication dispatcher are not
transplanted: those are source- and feature-specific. Reuse their custody
principles without weakening original admission contracts.

001A can use this infrastructure after independent review. Until then maintain
separate candidates, source-matched receipts and an explicit join, never a
silent binary overlay or cross-branch package substitution.
