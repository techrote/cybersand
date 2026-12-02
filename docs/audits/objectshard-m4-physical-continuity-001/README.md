# OBJECTSHARD-M4-PHYSICAL-CONTINUITY-REVIEW-001

**Independent partial review; Draft/HOLD.** Principal [#851](https://github.com/techrote/cybersand/pull/851), exact reviewed application `7d8dee034ef3411e3a45638b2c6488ed09273e9b`, tree `699eca028ee4bd90d5650088af9664f47eacd9c2`. Donors #797 (5b24b77d59fc), #850 (58fd48665d9a), #852 (9698891ebf90), #859 (27aac9964845). No merge/Ready, production publication, catalogue or thermal-law change. Structures default and 32,768 rectangle cap unchanged.

## Actual independent replay and evidence custody

Original [hosted artifact 15584281066](https://github.com/techrote/cybersand/actions/runs/46835976224/artifacts/15584281066), application 30757148f417b980800f2e5015972afe88c5c2fc, was downloaded directly. 13,086,406 bytes; 370 entries; ZIP CRC all passed; SHA-256 e91ed36ba8fe8ff4834413c9ec9fee480e307df224a9fa77dce84f13887ee836, matches the original first-hosted review. The original parent campaign remains FAIL (output custody). Its individual semantic receipts are usable as historical witnesses, not as full campaign admission.

`review_trace.py` replays the original 1,215,738-byte repeated-corrosion log, SHA-256 46e833a21f04cd61b5a51a03932b99f0308bb51cd74d21538b4dc65d4266b25a. 448 consecutive completed samples, original 3,280 assertions and no semantic failures. Every frame checks exact installed identity, unique RIDs, positive shape count, finite pose. At first observed damage, join the prior/current samples on World generation, native ID, generation and body generation; require same RID, increasing collider revision, lower structural count, aggregate non-authored Wood debit. Observe the *same body* in the next 48 samples, never substituting another body or a later reused RID.

| Round | RID | Revision | Structural | Contact samples | Same initial revision contacts | Max translation cells | Max wrapped angle delta rad | Sleeping samples |
|---|---:|---|---|---:|---:|---:|---:|---:|
| 1 at 258 | 20432 | 1→2 | 186→185 | 30/48 | 30 | 0.000184 | 0.00002462 | 18 |
| 2 at 357 | 20432 | 2→3 | 185→184 | 48/48 | 0 | 5.687205 | 0.591443 | 0 |
| 3 at 407 | 20635 | 4→5 | 72→71 | 48/48 | 4 | 0.617070 | 0.020638 | 0 |

Round 2 changes again before the next observation: contact is established for the continuing body, not revision 3 alone. All 144 subsequent same-owner observations retain RID and monotonically nondecreasing geometry. No per-cell parent/child lineage or impulse conservation claimed. Contact is a reported actual direct-state observation, not a new force/impulse reconstruction; translation is maximum displacement from first changed sample, not accumulated path length.

Six controls executed: actual original positive; counterfactual stripped damaged-body contact with original aggregate flag and unrelated contact intact; RID substitution; missing tick; wrong source; held sample. All expected results obtained. The changed receipts are deliberately synthetic negative controls, not actual backend outcomes. Local Python script SHA-256 bb035784d3265e54a228c4fb7e54f1a351bb9354708216ec1c362a56d5bd9a0c; remote Git blob 287e6d813a15dbccd6a92462e5aeb0f82c3c97d3 matches locally executed bytes. [Receipt](review-receipt.json).

## Chemistry, mechanical and lifecycle audit

* Grounded cut and promotion: native Acid kernel selects legal opportunities, source debit and exact structural target validation precede target mutation; World debit remains native. Prepared child reserves physics before material commit; parent geometry pending is installed before child activation. Attached post-tick path services Lava, Acid, ingress, chemistry and products, rebuilds geometry and pauses for ACK. Native point-velocity update (coordinator 350–360) and fragment COM inheritance (850–906) are consistent with rigid point velocity v + ω×r, not conservation of the removed material's momentum.
* Detached Lava (native/src/object_shard_lava.inc): one-shot pre-movement opportunity, original eligible roster validated, exact mask/pose/geometry/material fence, Wood-only ignition to at least 64, non-consuming Lava. This adapter transfers no heat energy; #859 numerical thermal discontinuities remain separate. Original hosted Lava log reports 1,386 assertions; ignition and subsequent combustion are historical observations.
* Original rendered obstruction-release log d93538770b066e4b54a368a6770317c01c189508749858ea0b751b35d8f21f14: 1,400 checks, zero failures, four specimens. Water 1, Sand 1, mixed 1, Water 3; six bodies each travel 48.6802215576172 cells after release. Cumulative recoveries unchanged through post-release window when correctly using mixed `obstructed_after_mutation` as anchor; mixed initial obstruction sample precedes eight further blocked ticks/32 recoveries. Do not confuse these with post-release recoveries.
* Reconstruction-refusal original log e3c7d9f76fbce76ab177829aca62b692fc9ef876666b6c5531cd7642ce441e4d: 230 checks, zero failures, actual refused child and subsequent resource retirement. Dynamics original log a2d68425fc92adf6d5a2dcf826da0f7252271966b5110a48d4f37a1944b51adf: 3,288 checks, zero failures, 335 trace observations. Same-world physical chain (49 checks), small-fragment chain (8,471) and sparse parent motion (6,223) also have successful historical semantic receipts; these latter receipts omit a self-reported source commit, so source binding is the original archive/campaign, not an invented per-log field.
* Reabsorption: freeze exact source pose and geometry, native commit credits World, then removal and installed terrain receipt retire owner. Previously found sparse-scratch placement defect was corrected in cumulative code (DYNAMICS.md / REABSORPTION-SCRATCH.md); exact quantities alone could miss relocated payload placement. Historical Windows reabsorption fixture failed before native request; new campaign is separate. No new reabsorption execution.
* Material laws: protected true Wall, Water/Oil exclusion and native fluid tuple displacement already have explicit fixed controls in MATERIAL-BOUNDARIES.md. No general buoyancy, force-at-point fluid coupling, energy conservation or arbitrary reaction contract assumed. No new claim for unsupported general thermal transport.

## Findings and corrective donor

**PC-01 P1 evidence gap, not a P1 production defect.** Baseline repeated-corrosion lines 14–81 test aggregate Wood loss, any roster revision, any contact. Minimal counterexample: remove only the damaged body's subsequent contact observations. Producer's aggregate flag can still be true. Historical actual data withstands stricter per-identity replay in all three rounds; retain independent oracle rather than weaken test. Further lineage-specific evidence still needed for fully retired parents and distinct child IDs.

**PC-02 P2 source-confirmed failure-protocol gap, conditional backend failure, not a reproduced ordinary failure.** Baseline bridge activate() sets body.active and emits BodyActivated before checking post-mode-change mass and velocity. If that readback fails and later succeeds, exact duplicate activation can return success without testing initial velocity. Ordinary Main already holds on the first failed activation, so this is a defense-in-depth correction, not evidence that owner play caused this path. Donor commit 48b3b0304e19e97d864b6b230be3b70887e6e215 gates active/event on actual mode, space, collision layer/mask, shape, mass and velocities; failure marks bridge held and quarantined, retains the RID for explicit shutdown, prevents duplicate success and further bridge steps. No rollback, native credit, retry or backend mutation after failed verification. New test injects only a failed final readback while real Rapier is allocated; old implementation would violate the logical active/hold/duplicate checks. Fresh normal activation is a control. **GDScript and engine execution NOT-RUN**, including baseline negative; no CI credit and no merge recommendation.

**PC-04 P2 observation gap.** Geometry installer has existing shape/mass readback and correct COM point-velocity expression; no immediate explicit kinematic post-write check at receipt site. Existing physics-only test already covers one asymmetric update. Extend signs, angles, cargo and sleeping/awake configurations; no new production kinematic correction without a demonstrated mismatch.

**PC-06 P2 coverage gap.** Existing repeated-corrosion loop admits one fresh Acid source before each interval batch. The new ordinary Workbench multi-source specimen attempts two distinct ordinary exact-cell source admissions at one paused tick, then 48 actual completed intervals with aggregate accounting and separate changed-owner contact observations. Owner selection is a placement hint, not native kernel attribution; two selected opportunities in the same native tick remain to be shown. Exit 2 = coverage not established. No injected poses or direct payload writes. **NOT-RUN**.

No newly reproduced P0 or ordinary P1 production failure; this does not certify their absence.

## Performance and recovery

Historical recovery rate 345/181 = 1.906 events/tick. Full exhaustion 100/25 = 4 and 300/25 = 12 events/tick total; four/body/tick. The observed repeated tiny corrections can be expensive; no cost inference from displacement magnitude. Original matched sparse scratch ABBA occupancy median improves 14/15 population/window comparisons, but 0 and 1 body throughput declines; 12-body post-mutation rate 41.872→39.826; settled native p99 6.715→10.526 ms. Original 528.275ms callback gap not causally attributed (skipped snapshots); avoid calling it native/Rapier step time. See DYNAMICS.md.

Original separate 20-case development matrix (dc56c827ff3b application, a7285e8a594f native build) settled semantic ticks/s:

| Bodies | Dry | Water | Sand | Lava |
|---:|---:|---:|---:|---:|
| 0 | 50.47 | 59.19 | 58.92 | 57.86 |
| 1 | 56.95 | 52.49 | 57.64 | 58.25 |
| 3 | 57.68 | 54.40 | 56.90 | 55.99 |
| 6 | 36.19 | 51.62 | 50.72 | 54.65 |
| 12 | 33.98 | 38.15 | 40.40 | 38.39 |

Retained separate distant-Acid ABBA application comparison at 12 sleeping bodies (headless copied native-tick samples; not complete per-tick trace):

| Run | ticks/s | Native p50 / p95 / p99 / worst ms | Callback p50 / p95 / p99 / worst ms |
|---|---:|---|---|
| A1 full | 31.97 | 5.447 / 7.655 / 17.792 / 17.792 | 15.514 / 26.486 / 62.866 / 309.932 |
| B1 bounded | 39.29 | 3.535 / 5.411 / 8.485 / 8.904 | 21.263 / 35.687 / 91.636 / 300.099 |
| B2 bounded | 35.00 | 4.703 / 9.349 / 18.686 / 22.148 | 18.579 / 29.963 / 68.451 / 283.927 |
| A2 full | 41.65 | 4.337 / 6.186 / 9.966 / 53.958 | 17.799 / 29.339 / 153.962 / 264.792 |

Source: cumulative ACID-SCAN-PERFORMANCE.md and evidence/acid-coupled-abba.json. All runs sampled 3–5 fewer distinct native snapshots than semantic ticks; no new pooled percentile. PC-03: isolate recovery service cost, matched obstruction/release and always-observe stage counters before tuning. PC-05: bounded Acid scan still uses one enclosing rectangle, which can span almost whole World if compact bodies are widely separated (derived geometry bound only). A sparse row-ordered union may improve this, but native competing-source row-major order must remain exact; no speculative patch. No graphical FPS or current owner-machine measurement.

## Reproduction and disposition

```sh
python3 docs/audits/objectshard-m4-physical-continuity-001/review_trace.py original.zip --source 30757148f417b980800f2e5015972afe88c5c2fc --sha256 e91ed36ba8fe8ff4834413c9ec9fee480e307df224a9fa77dce84f13887ee836 --controls
# Exact source-bound project/runtime/engine required; do not use stale committed binaries.
godot --headless --path godot --render-thread safe --audio-driver Dummy --script res://tests/test_object_shard_m4_activation_readback_failure.gd
godot --headless --path godot --render-thread safe --audio-driver Dummy --script res://tests/test_object_shard_m4_multi_source_continuity.gd
```

For remaining physical families the executable existing source corpus is indexed in [register.json](register.json), including repeated corrosion, narrow Lava, asymmetric bridge test, obstruction/release, refused child, reabsorption, long-lived populations, pending lifecycle and the native chemistry controls. Do not treat an existing historical execution as a new one; preserve explicit limits. New experiments require fresh pinned runtime, source-bound Godot import, natural exit and retained receipts; compare the activation negative on baseline and donor without weakening any production invariant. Owner-specific Windows test remains pending.

Current environment had Python and original provider evidence, but no local pinned Godot/Rapier/native checkout/runtime or Windows evaluation. New local execution was strictly offline receipt replay and altered-receipt controls. No fresh coupled/compiled/hosted qualification, no new timing measurements, no attempt to repeat the parallel admission packaging campaign. Review branch remains independent; no main or principal-branch modifications. **HOLD.**
