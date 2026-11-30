# RAPIER-RENAISSANCE-R02 — Linux runtime evidence, 30 November 2026

**Status:** Research / Draft / HOLD.  
**R02 source:** `d652e9c296d2358d4a6b458dca6b59ca28fd09b1`, tree `3571c93296e1b53a47714cffbe096a49f7835f75`.  
**Run:** `46441444800`. **Artifact:** `15389404250` (`rapier-r02-linux-46441444800-1`).  
**Artifact ZIP SHA-256:** `67be1cff00f8b60a51c0f1265230aae60d3e6796f7fe990cbba580c6b84b3f9b`.  
**Godot:** `4.7.stable.official.5b4e0cb0f`.  
**Scope:** isolated Linux x86-64 Godot Rapier StateManager/body-projection research. No production dependency or save-format change.

## Executive result

The campaign establishes four scoped results.

- **Same-build StateManager continuation is bit-exact** for the five registered rigid/contact/articulated cases on both current patched 0.35.2 and isolated source-built 0.36.1: same-process restore, three repeated restores and fresh-process RustBincode restore all reproduce the uninterrupted lossless body trace. JSON/GodotBase64 are also exact wherever they export.
- **The narrow application body projection is not exact continuation** once contacts, sleeping, mutable geometry or articulation matter. Free motion differs only by transform-basis roundoff; contact-bearing cases can diverge strongly.
- **0.35.2 StateManager snapshots are not forward-compatible with 0.36.1.** Every emitted old snapshot was refused. Reverse compatibility is also not general.
- **0.36.1 is bit-identical across requested Rapier worker counts default/1/2/4 for this corpus**, including body traces and emitted snapshot bytes.

This is not migration approval. Separation rays, Windows, Web/Wasm, the full CyberSand native/Rapier host, Water, ObjectShard and soft bodies remain outside this campaign.

## Runtime identity

| Arm | Exact identity |
|---|---|
| Current | selected patched Godot Rapier 0.35.2 / rapier2d 0.35.1; Linux runtime SHA-256 `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Candidate | Godot Rapier v0.36.1 source commit `7bd25b62de20078419f059e6a157df5ded350902`; features `serde-serialize,parallel,register-docs,single-dim2,api-custom`; built runtime SHA-256 `0a4337157a2574adf21a609023bce86b93b5a558213d1dfb006e70b6bbbaace8` |
| Godot | 4.7 stable official `5b4e0cb0f`; archive SHA-256 `0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c` |

The minimal editor import process aborts with exit 134 during shutdown after completing extension registration. The workflow admits that bootstrap quirk only when the expected Rapier version is observed and `.godot/extension_list.cfg` exists. The actual fixture processes execute normally.

## Same-build StateManager continuation

| Scenario | Current 0.35.2 | Candidate 0.36.1 |
|---|---|---|
| Rest | same-process + 3 repeats exact; fresh Bincode/JSON/Base64 exact | same |
| Moving | same-process + 3 repeats exact; fresh Bincode/JSON/Base64 exact | same |
| Dense contacts | same-process + 3 repeats exact; fresh Bincode/JSON/Base64 exact | same |
| Geometry resize before checkpoint | same-process + 3 repeats exact; fresh Bincode exact; JSON/Base64 export unavailable | same |
| Articulated pin-joint chain | same-process + 3 repeats exact; fresh Bincode/JSON/Base64 exact | same |

Every successful exact comparison has maximum recorded body-value delta **0.0**.

The geometry JSON/GodotBase64 absence occurs in both versions and remains unresolved. Do not treat those encodings as a universal mutable-geometry migration format.

## Application projection versus engine continuation

The projection records transform, linear/angular velocity and sleeping, analogous to the narrow CYSD1 body record.

Candidate 0.36.1 observed maxima after projection reconstruction:

| Scenario | Result |
|---|---|
| Moving | positions/velocities equal; transform-basis difference at most `4.17232514e-7` |
| Rest/contact | max y difference `5.08358764648`; max `|vy|` difference `97.2611465454`; sleep differs |
| Dense contacts | max x/y about `0.049/0.051`; `|vx| 0.985213071`; `|vy| 0.307337552`; sleep differs |
| Geometry resize | max x/y `7.26667785645/4.07447814941`; `|vx| 27.0307329893`; `|vy| 83.8441009521`; sleep differs |
| Articulated | max x/y `0.005432129/0.00227356`; `|vx| 0.431006193`; `|vy| 0.644034505`; `|w| 0.03822295`; sleep differs |

Current 0.35.2 is qualitatively the same. Its articulated projection reaches `|vy| 1.55558431149`.

This is direct evidence that pose + velocity + sleeping is not enough for exact continuation of contact/island/constraint/geometry state.

## Cross-version behavior without snapshot migration

Both engines were constructed from the same authored fixture.

- Rest, moving, dense contacts and geometry-resize traces are **bit-exact** across 0.35.2 and 0.36.1 for the registered horizons.
- The articulated chain is not bit-exact after its 75-step warmup. The maximum stable resting-pose differences are x `0.001373291015`, y `0.000152587891`, transform-basis component `1.05798244e-5`. Recorded velocities and sleeping remain equal throughout the 240-step continuation.
- All emitted StateManager snapshot bytes differ across versions even when the visible body trace is bit-exact.

The articulated difference is small and stable in this case, but it is sufficient to reject cross-version bit identity as a general migration requirement.

## Candidate worker-count matrix

Requested internal Rapier worker counts: **default, 1, 2, 4**.

Across all five scenarios:

- checkpoint body bits match;
- complete body traces match;
- RustBincode snapshot bytes match;
- JSON/GodotBase64 snapshot bytes match wherever emitted.

This is direct Linux x86-64 evidence for thread-count invariance of this corpus, not a universal proof for every Rapier path.

## Cross-version StateManager import

### 0.35.2 → 0.36.1

There are 15 scenario/format slots; geometry JSON/Base64 were not emitted, leaving 13 actual snapshots.

**13/13 emitted snapshots were refused.**

Examples include missing new JSON state such as `contacts` / `additional_pgs_iterations` and RustBincode structural length mismatches.

### 0.36.1 → 0.35.2

Of 13 emitted snapshots:

- 11 refused;
- moving JSON and moving GodotBase64 loaded with identical checkpoint bits;
- those two narrow cases also match the source 0.36.1 moving trace exactly for the first 30 post-load steps;
- geometry JSON/Base64 were not emitted.

These two moving successes are accidental/narrow permissive JSON behavior, **not** a compatibility contract. General states fail and upstream explicitly declares prior snapshots unsupported.

RustBincode failed in both directions for every scenario.

## Separation-ray StateManager boundary

A follow-up sixth scenario ran at R02 source `66aa7ccd2eb58a464e99758fac584f8106e8fd09` in Actions run `46444519275`, artifact `15391507484` (ZIP SHA-256 `b1037aa514115b1ea585720649c8a4ba7c0e8bb5a24cabffc56d29ebe9f47004`).

The intended witness was a non-sleeping dynamic `RigidBody2D` supported only by a `SeparationRayShape2D`, so that StateManager restore could test the upstream-documented loss of Godot Rapier's custom persistent query dispatcher.

Both current patched 0.35.2 and source-built 0.36.1 refuse **before import**:

- RustBincode export: `the enum variant TypedShape::Custom cannot be serialized`;
- JSON export: the same `TypedShape::Custom` serialization refusal;
- GodotBase64 fails through the same JSON path.

Thus the direct product-facing result is stronger and earlier than the `world_import` dispatcher caveat: **StateManager cannot currently serialize a world containing a SeparationRayShape2D at all.**

The source-level dispatcher-loss note remains relevant if upstream later adds custom-shape serialization or if an imported snapshot is constructed through another route. Today, however, a separation-ray StateManager checkpoint is simply unsupported and must be refused rather than treated as an exact-runtime capsule.

## Snapshot size change

| Scenario | 0.35.2 Bincode | 0.36.1 Bincode |
|---|---:|---:|
| Rest | 4,007 B | 4,119 B |
| Moving | 3,455 B | 3,563 B |
| Dense | 27,100 B | 27,615 B |
| Geometry | 5,791 B | 5,936 B |
| Articulated | 7,539 B | 7,717 B |

The byte/schema change exists even where body behavior is unchanged.

## Decision impact

- Opaque StateManager snapshots are useful **exact-build checkpoints** for the tested rigid/contact/joint corpus.
- They are not durable migration state.
- Application reconstruction needs a deliberately versioned mechanical contract; the present narrow body projection is too weak for exact continuation.
- Cross-version qualification should be mechanical/numerical, not old/new byte identity.
- Rapier internal worker count is not a blocker for this registered candidate corpus.

## Remaining R02 experiments

1. Source-matched Windows current/candidate execution and Windows/Linux comparison.
2. If upstream adds custom-shape serialization, re-run the separation-ray restore witness to test the still-documented dispatcher-loss path.
3. Real CyberSand native/Rapier checkpoint at the manual-step/publication fence, including Water.
4. ObjectShard M4 live-state projection on its independent Draft branch.
5. Geometry JSON/GodotBase64 export investigation.
6. Soft-body continuation only if deformables become an actual CyberSand requirement.

Primary raw evidence remains in artifact `15389404250`. Separation-ray refusal evidence is retained in artifact `15391507484` from run `46444519275`, ZIP SHA-256 `b1037aa514115b1ea585720649c8a4ba7c0e8bb5a24cabffc56d29ebe9f47004`. No result authorizes dependency replacement, persistence changes, Ready promotion or merge.
