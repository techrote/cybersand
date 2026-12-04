# PR #800 × ObjectShard M4 PR #797: provisional convergence analysis

Dated analysis, 30 November 2026. It is read-only. Nothing from #797 was imported
into #800, the #797 branch was not changed, and no application reconciliation was
performed. The textual result comes from a non-destructive `git merge-tree
--write-tree` of the two heads.

## Identities

| | #800 (this PR) | #797 (provisional target) |
|---|---|---|
| Head | `c162fbf143cdab64c2779b9072e6e98a91426ade`, followed by this handover commit | `c1a10a50728e903f9ea595d71d58762308f15709` (acceptance-closure docs) |
| Qualified application | `87fe0b7aa5d79bf5ed9c74c05d07816faf578bf1` (local physical qualification) | `7c247eb927c474c33d4fb7fd9e16697e3b959f67` (CI delivery run 46302121611) |
| Base | `ac17b84c2`; `main` has since gained only `724308666` + merge `2e8d81dd9`, both test-only and touching no #800 file | `main` `2e8d81dd9` |
| Runtime custody | stale; local DLLs only | published `3c62b816b41e9591209ae2b19338832f46955ab4` |
| State | Draft | Draft/HOLD (owner physical acceptance pending; Structures off by default) |

## Overlap

The two PRs share 10 changed files. Lines are counted against each PR's own base:

| File | #800 | #797 | `git merge-tree` |
|---|---:|---:|---|
| `godot/native_extension/cyber_prepared_liquid_world.hpp` | +109/−4 | +10/−0 | **conflict (1 hunk)** |
| `godot/native_extension/cyber_native_cell_world.cpp` | +23/−97 | +306/−18 | clean |
| `godot/native_extension/cyber_native_cell_world.hpp` | +8/−0 | +42/−1 | clean |
| `godot/native_extension/cyber_demo_bridge.hpp` | +87/−12 | +1/−0 | clean |
| `godot/scripts/main.gd` | +13/−1 | +198/−6 | clean |
| `godot/scripts/shared_workbench.gd` | +5/−2 | +865/−10 | clean |
| `godot/scripts/simulation_worker.gd` | +72/−1 | +831/−10 | clean |
| `native/include/cybersand/world.hpp` | +34/−1 | +35/−0 | clean |
| `native/src/world.cpp` (protected) | +83/−12 | +194/−44 | clean (textually) |
| `tools/material_catalogue/compatibility.py` | +57/−0 | +7/−0 | clean (textually), **semantically incompatible** |

**The one textual conflict** is in `commit_liquid_world`, immediately after
`auto pending = std::move(...)`. #797 adds a retained-inventory refusal there; #800
adds `clock.lap("preconditions_duration_usec")`. Resolution: keep both, with #797's
refusal first, so the check is attributed to the preconditions lap. It returns
before any swap, so it changes no #800 timing semantics.

## Semantic interactions to resolve or verify

1. **World replacement and retirement ordering.**
   - **#797:** `retire_shard_for_world_replacement()` retires the borrowed
     `object_shard::Coordinator` while its source World is still alive, before
     `world_.swap`. #797 also adds `PendingLiquidWorld::retains_cells`.
   - **#800:** after the swap it moves the retired `exchange`, `world` and
     `workbench` into locals and releases them in the implicit destructor's order,
     with diagnostic sub-laps.
   - **Compatibility:** the coordinator is retired before the old World is
     destroyed, and `retains_cells` is trivial candidate storage.
   - **Integration task:** keep retirement before the swap and keep #800's release
     block after it. Note that shard retirement then falls inside
     `swap_duration_usec`; an integrator may add a separate
     `shard_retire_duration_usec` lap (diagnostic only).
2. **Borrowed coordinator lifetime.** `shard_owner()` and `shard_retains_inventory()`
   read the coordinator against `*world_`. #800 never touches `world_` before the
   swap, apart from the unchanged guard hash.
   - **Required regression:** a prepared Workbench Place, Reset and Restore with a
     live attached shard. Expected results:
     - commit refuses while the inventory is retained;
     - a successful commit leaves the coordinator retired, with no access to the old
       World;
     - ASan/LSan is clean.
3. **Native and Main ownership.**
   - **#797:** a structural owner thread (`shard_owner_thread_`), worker-exclusive
     `object_shard_*` operations, and `InventoryWorldReplacementPending` while
     `_prepared_physical_publication` is pending.
   - **#800:** only diagnostic marks on the prepared admission and commit path
     (`_admission_host` latch, `_commit_marks`, `prepared_physical_commit_marks()`).
   - **Verify:** the integrated worker loop keeps both, and #800's
     `test_prepared_admission_diagnostics` still passes.
4. **Prepared transaction identity.** #800 changes no receipt, hash or readiness
   input. #797's new refusals are additive. Re-run the transaction suites and the
   WB800 digest witness on the integrated runtime. The witness runs with Structures
   off, so its digests must equal `digest-witness-06c.txt` unless #797 intentionally
   changes the default stream.
   - **Hash-stream caution:** #797 does not touch `world_pressure.inc`, the physical
     hash. But it changes `temporal_lane_phase` to
     `material_lifecycle::lane_phase` and adds transient-composition masks; masks are
     inputs to the physical hash.
   - **Requirement:** run the `CYBERSAND_PHYSICAL_HASH_ORACLE` native builds on the
     integrated tree.
5. **Terrain collider extraction and publication.**
   - **#800:** builds prepared collider tiles from `copy_hard_surface_bits` with bit
     scans. It installs prepared Workbench terrain with the 128-chunk / 4 ms frozen
     budget, and observes admission marks before install.
   - **#797:** when `object_shard_m4_runtime.owns_terrain()`,
     `_workbench_terrain_installed` returns from the ObjectShard held state and
     `sync_hard_surface_colliders` returns early. The bridge also gains a
     `terrain_cells` batch path.
   - **Default path (Structures off):** #800's path is the only one.
   - **Required regression:** prepared admission with Structures on. The diagnostics
     must stay token-bound with no stale `terrain_packet`. Also run
     `test_hard_surface_incremental_packet`, `test_workbench_canvas` and the
     ObjectShard terrain suites together.
6. **Distinct actor, manual and structural clocks.** #800 adds no clock. Its
   diagnostics use `Time.get_ticks_usec` marks and native `steady_clock` laps only.
   The commit marks cap of 40 and the session cap of 48 must still hold if #797 adds
   rows; there is no current evidence that it does.
7. **Protected-source transitions.** Both PRs add `REVIEWED_TRANSITIONS` for
   `native/src/world.cpp` starting from the same `9cdc78a8…`:
   - **#800:** `9cdc78a8 → bb3a7c70 → 95d04091 → ff834290 → d1652272 → ef692307`.
   - **#797:** `9cdc78a8 → cac855c7` (source `ba1c448a`), plus
     `material_palette.gdshader`.

   The checker admits one linear chain per path, and each step's commit must descend
   from the previous step. So the integration must keep the chain of whichever PR
   lands first. It then adds **one merge transition** from that chain's tip to the
   merged `world.cpp` LF hash, with the merge commit as `source_commit` and a new
   `docs/audits/` record citing both chains. Entries for files only one side
   touches stay as they are: `world_pressure.inc` and `world_quantity.inc` (#800
   only), `material_palette.gdshader` (#797 only). Historical records are never
   rewritten.
8. **Runtime publication and source provenance.** #797's published runtime
   `3c62b816…` binds #797's native inputs, and #800 changes native inputs. Any
   integrated head therefore needs one new source-matched publication of the
   integrated native sources through the existing Codex pipeline. After that comes
   full CI and the extracted Windows evaluator on that exact runtime. Neither PR's
   runtime may be reused for the integrated head, and #800's local DLLs are never
   publication inputs.

## Integrated regression set (minimum)

- **Native** `make build/tests build/tests_sanitized build/tests_tsan` with the
  oracle on, plus the Wave and ObjectShard structural binaries. The oracle-checked
  count must be greater than 0 with 0 differences, and the World cases must be
  #800's + #797's.
- **MSVC** `pf-gas-exact-windows-native.yml` on the integrated head. Its source list
  must contain `test_physical_hash_oracle.cpp`, and any new ObjectShard test units
  too.
- **Godot (#800):**
  - `test_prepared_admission_diagnostics`, `test_native_runtime_file_observation`,
    `test_liquid_host_evidence`, `test_liquid_physical_transaction`;
  - `test_workbench_rectangles_memo`, `test_hard_surface_incremental_packet`,
    `test_lcb_pressure_reference`, `test_native_sha256_paths`.
- **Godot (#797):** the M4 suites, both OSes.
- **New integrated cases:** items 2 and 5 above.
- **Cross-runtime digest witness** (`tools/wb800_admission/run_digest_witness.ps1`).
  Run it with #800's measured C DLL as baseline and the integrated published runtime
  as candidate. Expected `IDENTICAL` with Structures off. Any difference must be
  explained by an intentional #797 stream change, or it is a defect.
- **Physical spawn B-C-C-B**, if owner-visible performance must be re-confirmed on
  the integrated head (`tools/wb800_admission/run_bccb.sh`).
