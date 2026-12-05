# ObjectShard scientific/performance preflight 001 — frozen R5

**Experimental / Draft / HOLD.** Physical execution failure is not evidence-reduction failure. No owner acceptance, mainline merge, backend replacement, capacity relaxation, fitted tolerance or general representation equivalence. This is a reproducible scientific handoff, not an engine correction release.

## Immutable sources and execution custody

- R5 #941: `26dc800174644d561a82a6406b2afe6d83bfba8b`, tree `4557a8b6ec0f9ceaec9282e8a16a40a9e452f9e2`. Historical run [47554499215](https://github.com/techrote/cybersand/actions/runs/47554499215).
- Executed #924: `caee385d5dc09e1f193d3db97b12d32a08be118b`, tree `a710810202326a855600dac39127351d6a0c9d41`. Historical run [47485245231](https://github.com/techrote/cybersand/actions/runs/47485245231). The later audit-only #924 head is NOT the performance reference.
- Provisional E1 #932: `9f5ff7bcc191220c945971708c1643c95df15a2d`, tree `38f1adb2c80023e985863dbd0a6fa44721c101e4`.
- #886 selected owner convergence: `d52688eb2e49079019db66ac81abf7cedc80ed3e`. #937 restricted CCD donor: `ce16c6ae0e93997f1b22e0aa2e53eef04267d9a9`; no angular/compound-occupancy qualification.
- Independent replay verified actual archived native binaries, complete source supplements, source/tree equality, engine and selected Rapier identity. The committed declaration at each source is used: #924 1623 inputs (builder blob `a57cdcb695a3c7b960ec6a263ecef763df2f3f3a`); R5 1757 inputs (builder blob `5762325bb81799fa411f524869ce8ecbc73aa5b4`). Do not blindly use the expanded inventory on #924.
- Full hashes and retained artifact IDs: [evidence-index.json](evidence-index.json). Runtime files are candidate-only; no accepted runtime publication.

## Scientific results and source-specific causality

[Original 405 register](original405-register.json): 405 unique immutable IDs; generator blob `1ccd35a3ed5a2ff2bee67b141a483d47c6504001`. Reconstructed from committed register and frozen derived-input files and verified against both platforms' retained raw execution and the predecessor registry. 127 partial trajectories, 3 additional capacity-only, 275 unobserved, zero exact original matched. Original preparation differences (additional 93-cell retained source, altered birth/incarnation/due and launch state, different native gravity/representation laws) are explicit blockers. The compact census overlaps the native/rest population; do not add it to the denominator. Both platforms: motion 60 identities, 118/120 completed trajectories, 14,301 postlaunch intervals; native/rest 65 IDs, 130 trajectories, 15,600 intervals; compact census 65, fixed 15 pairs, 30 trajectories/3600 intervals; cover followup 2 pairs/480 intervals + 3 capacity refusals. Historical execution status PASS does not imply physical PASS.

Fresh [focused run 47574037990](https://github.com/techrote/cybersand/actions/runs/47574037990) used exact frozen R5 and authenticated Linux runtime. The independent frozen readers re-reduced the selected actual full/compact/native observations:
- 0010 compact: interval 66, translation 1.1043780104 cells, rotation 0.2916332483 rad > 0.25, combined 1.9292414005 cells. 65/65 completed prefix samples exactly equal to full.
- 0307 compact: interval 77, translation 2.0193447565 cells, rotation 0.0607677437 rad, combined 4.0393680914 > 4 cells. 76/76 completed prefix samples exactly equal to full.
- Both identical initial full/compact effective mass, COM, inertia, shape readback and recorded prefix exported motion. Actual failed mechanical segment consumed; native tick/effects not committed; quarantine and pending frontier preserved. R5 `native/src/object_shard_microfragment.inc` applies per-step translation/rotation/combined bounds; `godot/scripts/object_shard_owned_session.gd` and `godot/scripts/mechanical_interval_session.gd` own completed/partial semantics. Actual contact categories known; individual impulses not exported, so no impulse-causality claim.
- 0291: native/full rest granular, 16 segments, full gravity 60 vs native q256 126.5625 cells/s². Completed native trajectory yet 25 protected-cell observations FAIL at (64,87), material 43, mask 4081, revoked claim. First interval 92; same observations on Linux, Windows, fresh focused and fresh shard. Independent Shapely clipping and the separate standard-library clipping reader both found actual positive-area intersection for all 25 masks, no positive area when the cell is observed unmasked. Interval91 gap ~8.44e-7 cells, interval92 area ~3.18e-11 cell²; max area 6.9144519519e-10 cell². Geometry is consistent with conservative positive-area occupancy. This is a physical ownership conflict at a contact boundary, not bulk mass loss and not evidence to fit an epsilon. No causally proven product correction for this conflict; resolve native claim revocation/material retention and next geometry projection together.

### Separate intervention and original-population shards

Fresh [run 47574506718](https://github.com/techrote/cybersand/actions/runs/47574506718) completed original focused replay, fixed 2/4/8-segment counterfactuals and two 48-way shards (indexes 2 and 12). Same source, native and engine bytes. Only probe continuation segment count changed (derived input hash changes, original fixture hash retained, original status NOT_RUN). Case0010: 2 segments still refuses at 66 with .2906720638 rad and 65 equal samples; 4 and 8 complete both 120-interval trajectories with 120 equal exported motion samples each. Case0307: 2,4,8 all complete both trajectories with 120 equal samples each. All original bounds unchanged. The exact existing owner default is 4 segments; **preserve it as a narrow scheduling mitigation**. There is no reason to add a redundant product patch or silently override explicit one-segment scientific requests. This is not a universal CCD, angular-motion or representation-equivalence correction.

Shards selected 18 of the 405 identities, 8 identities with admitted partial/capacity apparatus, 12 lane processes, 16 actual trajectories, compact admission/refusals and cover followup (0339 trajectory and 0397 capacity refusal). Other selected identities remain explicitly NOT_RUN without an applicable apparatus. Resume is implemented via runtime/derived input/apparatus/log digest checking, previous failed-attempt preservation, and explicit --resume. Separate resume-only execution has not been performed. Complete original-state preparation is still not implemented; this runner is executable for the registered partial/refusal lanes, not a false 405-case exact solver.

## Matched performance

Independent raw readback of 336 processes: 168/platform, 84 pairs/platform, 28 strata/platform, three repeats, workers 1/2/4/6, exact sampled traces in all pairs. No original results overwritten. Dense loaded-owner p50 Linux 27.53–28.43% and Windows 24.96–26.08% better; mixed p50 Linux 41.53–41.94%, Windows 38.76–42.86%; mixed p99 Linux 40.29–41.63%, Windows 35.42–40.24%. Whole admission max 51.764→19.475 ms Linux, 109.738→43.123 ms Windows. Maximum measured bridge call 5.995→1.639 ms Linux and 12.700→3.622 ms Windows. 13 Linux and 3 Windows median-repeat native-p99 strata regress; individual repeat adverse tails retained. Worst native-p99 Windows same_parent w2 repeat0 ratio 2.0468024294. Actual engine RSS measured Linux; Windows launcher peak only. Real frame gaps and full scheduling latency not isolated. Separate owner/native/bridge/admission/geometry/motion/publication/status/last-mechanical-segment measurements; last segment timing is not whole mechanical work.

Fresh targeted [run 47574938002](https://github.com/techrote/cybersand/actions/runs/47574938002) reran only Linux same_parent w2, original worst Linux median native-p99 ratio 1.089376. Six processes, all original exact reference/candidate checks and sampled semantic traces pass. Independently read raw repeat ratios: native p99 0.912545, 0.831615, 0.579724 (median 0.831615); loaded owner p50 median 0.653490; loaded owner p99 median 0.613766. The historical regression was not reproduced in this fresh cohort; retain it as adverse evidence, not a resolved population-wide gate. No full fresh historical matrix repeated.

## Executable entry points

All source checkouts must be detached exact commits, with clean immutable input inventories. Use disposable source trees, not adoption working branches. Extract platform engine artifact with its native-candidate.json and m5-source-inputs.json; materialize committed LFS runtime, pin Godot archive; see hosted workflows for exact commands.

Focused original counterexample reproduction (Linux demonstrated):

```sh
python apparatus/tools/preflight/objectshard_science.py \
  --root r5 --archive r5-evidence --godot-archive godot.zip \
  --platform linux --mode focus --output out/focus
```

Sharded original-population partial/refusal campaign (48-way, indexes 2 and 12 demonstrated):

```sh
python apparatus/tools/preflight/objectshard_science.py \
  --root r5 --archive r5-evidence --godot-archive godot.zip \
  --platform linux --mode shard --shard-count 48 --shard-index 2 --output out/shard-02
```

Use indexes 0..47 with separate outputs; `--resume` only for the same exact output and inputs. `--mode plan` writes the complete 405 population before runtime work. Separate `--mode probe --probe-segments 4` on the two moving witnesses is NOT the original schedule.

Original matched runner (exact full 168 processes/platform, historical demonstrated; same_parent w2 fresh demonstrated):

```sh
python r5/tools/objectshard_m5/synthesis_qualification/matched_performance.py \
  --baseline-root reference --candidate-root r5 \
  --baseline-native-manifest reference-evidence/linux-native/native-candidate.json \
  --candidate-native-manifest r5-evidence/linux-native/native-candidate.json \
  --godot-archive godot.zip --platform linux --workers 1,2,4,6 --repeats 3 \
  --output out/matched
```

For the targeted replay add `--profiles same_parent --workers 2` (not full matrix). For cumulative adoption select the candidate checkout and its exact new candidate manifest; verify that each source's committed builder declares its complete actual scopes (including new paths where required), exact supplement/tree equality, identical benchmark apparatus overlay and selected runtime. The frozen reference remains fixed. Do NOT use R5 native binary on a cumulative checkout.

Independent retained-artifact reader (byte-exact code executed locally on both platforms; Python standard library, optional orjson acceleration):

```sh
python apparatus/tools/preflight/objectshard_replay.py linux r5-linux.zip ref-linux.zip linux-replay.json
python apparatus/tools/preflight/objectshard_replay.py windows r5-windows.zip ref-windows.zip windows-replay.json
python apparatus/tools/preflight/objectshard_0291_geometry.py r5-linux.zip linux linux-0291.json
python apparatus/tools/preflight/objectshard_0291_geometry.py focused.zip linux fresh-0291.json --fresh
```

The independent raw reader is an additional readback of population, source, clocks, custody, trace equality and statistics; it does not replace the original full acceptance reducers. Four executed adverse controls rejected changed raw log byte, changed reference supplement byte, altered original fixture hash, and omitted sample even with updated enclosing log SHA. Original frozen readers preserve their own full adverse controls. Fresh focused CI initially failed twice before engine execution on overly strict JSON serialization comparisons; after normalizing numeric dictionary keys against the exact committed fixture, both subsequent exact-source campaigns passed execution. Failed runs 47573341873 and 47573656652 remain retained.

## Astra adoption handoff

Read-only crosscheck at #956 head `139fac3c74f1c525033710e6b4ded1cc06c46e6d`: R5 microfragment native implementation, destination helper, mechanical interval session and source inventory declaration are present with exact R5 blobs; owned-session source differs but retains default 4 segments. E1 has older advance_segment() signature without full_evidence, and lacks the R5 microfragment implementation. This is a source-interface check only, not a cumulative build/physics result. Preserve `advance_segment(full_evidence: bool = true)`, generation/revision-fenced installation, completed-segment observations, exactly-once native semantic completion, held/partial/recovery and no replay of consumed mechanics. Treat the two moving single-segment refusals as explicit adverse controls, and 0291 as open ownership/projection defect; reproduce on exact cumulative bytes before attributing new behavior to R5. No product engine changes on this branch; the causal intervention uses existing public owner segmentation. Adoption principal notified in #956; all other branches untouched.

Remaining: exact original initialization for all 405, broad equivalence and representation-law reconciliation, impulse/contact causal readback, generalized geometry/revision and material closure, 0291 correction and matched reruns, cumulative source/native/portable Windows qualification and actual owner frame-gap/RSS evidence. Draft/HOLD.
