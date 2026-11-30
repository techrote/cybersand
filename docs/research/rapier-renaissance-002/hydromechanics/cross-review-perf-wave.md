---
title: Reconciliation with the frozen PERF-ENGINE-001 Wave candidate
status: Current
document-kind: reference
canonical-for: [rr002-hydro-perf-wave-cross-review]
scope: Independent source review and external evidence reconciliation; no new performance measurement or production qualification
last-reviewed: 2026-11-30
related-documents: [README.md, continuation-phase-findings.md, native-active-environments.md, requirements-and-opportunities.md]
---

# Exact Wave work elision and retained-mask continuation are different claims

**The RR002 phase result does not refute the frozen PERF-ENGINE-001 Wave v2 exactness claim.** The two investigations change different operations. RR002's retained-mask control suppresses repeated native mask wake/invalidation, allows chunks to become idle, and therefore changes the number of executed Wave rounds. The reviewed performance candidate retains those wake, task and round decisions while avoiding certified no-op calculations inside the selected tasks.

This review pins PERF-ENGINE-001 to `ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19`, against the same accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. It applies the four frozen patch scripts only to temporary source copies and compares relevant source sections. It does not compile or execute the candidate, modify the performance mission's branch, repeat its owner-hardware timings, or certify production safety. [Reproduction script](../../../../tools/rapier_renaissance_002/hydromechanics/review_perf_wave.py) · [Machine-readable source review](evidence/perf-wave-source-review.json)

## What the source review establishes

The frozen handover specifies W1, W2v2, W3 and W4v2 in that order. Its patch scripts are the precise reconstruction input: the handover explicitly says the older reference diff predates W2v2's change to allocate new column arrays only for Wave Worlds. Applying those scripts yields `world_wave.inc` SHA-256 **1730708ea1a50429cc0719024bf67ade959fe0c8974f48339fd27a015df79684** and `world.cpp` **a605e469a39b76511a0180c0e8d404796fe83c6e83cc21cb345d17546a853516**. All source-input identities and 15 review checks are retained. [Frozen handover](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/handover-001D-production-candidates.md)

| Reviewed mechanism | Relationship to accepted source |
|---|---|
| `wake_wave_chunk` and `set_transient_obstacle` | Exact function text is unchanged |
| Mask clearing | Still calls `wake_wave_chunk` for the occupied cells; additional derived column ranges are reset |
| Active-chunk choice, neighbouring solve-set expansion and task construction | Exact preparation section is unchanged |
| Empty-task return, substep round increments, pass dispatch and owner quiet/woken reduction | Exact section is unchanged |
| Legacy Wave hash and versioned physical-hash source | Unchanged; both include the stored Wave round |
| New shortcuts | Skip column/prefix/flux/apply calculations under derived certificates and preserve the declared authoritative writes |

W3's inert-prefix certificate preserves group/task topology and uses a carry check with full fallback if overfill can enter the prefix. W4's all-dry shortcut retains the zero boundary-flow condition. The verify variant executes the original work and checks the claimed no-op effects. W1 invalidates its new `nowet` certificate with the existing dry/reset events. These are distinct proof obligations from choosing to omit a mask transaction altogether. [Frozen W1](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/patches/patch_wave_nowet.py) · [Frozen W3](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/patches/patch_wave_trim.py) · [Frozen W4v2](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/patches/patch_wave_fluxapply_v2.py)

An unchanged control-flow section is not a universal correctness proof: a wrong certificate could still produce a different cell/derived state that changes later activation. The important conclusion is narrower. The exact candidate intends to preserve the very continuation state that the RR002 retained-mask intervention changes, and its stated differential qualification tests that intention. No observed RR002 result contradicts it.

## What the retained external evidence does and does not verify

The frozen `oracle-v2-channels.jsonl` contains **48 reported successful comparisons over 22 fixture cases**, including one-, three-, six- and twelve-worker variants. Every summary reports eight channels, zero process failures and no divergent tick. The inspected runner compares each complete per-tick channel string, rather than comparing only final hashes. Its channels include physical and legacy state hashes, both named liquid projections, Water quantity, body-contact/ballistic response digests, render-dirty output and activity. [Frozen oracle source](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/tools/perf_engine/wave_oracle.py) · [Retained summaries](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/oracle-v2-channels.jsonl)

RR002 independently checks these summaries and their source implementation. The original temporary per-tick channel traces are not replayed here, and the candidate is not run again. The reported owner-machine speedups remain external evidence with their own build/custody limits. They are not new RR002 hosted measurements, and their values must not be substituted for the retained-mask timing pair.

## A separate moving-fixture coverage limitation

Source review identifies an apparatus gap in the frozen `--move-bodies` path. It attempts to vacate a trailing cell with `world->set_transient_obstacle(cx, y, 0)` and discards the return value. Accepted main's setter rejects `body_id == 0` before changing the mask. The candidate leaves that setter unchanged. The path therefore adds its advancing leading edge without removing the trailing edge, until bounds or a separate reconfiguration intervene. It is a growing occupied trail, not the stated one-cell translation of a fixed 16×16 mask. [Frozen harness](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/tools/perf_engine/engine_bench.cpp) · [Accepted setter](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp)

A small source/API-contract calculation makes the consequence concrete: a solitary 16×16 mask has 256 occupied cells initially and 272, 288 and 304 after the first three such update calls, instead of retaining 256. This is a source-derived calculation, not a new native measurement. The review script retains the calculation and the exact source guards that justify it.

This limitation **does not invalidate parity for the workload actually executed**. A growing mask still exercises useful conservative occupancy and activation cases. It does narrow claims about vacated cells and genuine moving-boundary continuation. The separately recorded mask-relocation path calls `configure_transient_obstacles`, which does clear existing occupancy, and the graphical application evidence is a different apparatus. Neither is dismissed by this finding.

The targeted successor is to repair that research fixture in its own future mission, assert actual occupied-cell count and departure/arrival coordinates, then repeat the baseline/candidate/verify comparisons with genuine translation and repeated clear/restamp. It should also include RR002's quiet-prefix reactivation as a new exactness control. There is no need to weaken the existing state/response comparisons or conflate this with a production scheduling redesign.

## Integration decision

Keep the performance candidate in its existing Draft/HOLD engineering qualification lane. Keep RR002 mask retention and phase policy in a distinct architectural research lane. The shared requirement is explicit: reducing work must preserve the selected continuation contract, or declare and qualify a deliberate change. A certificate-based no-op optimization can satisfy that contract without solving the broader question of which clock a future retained-mask architecture should use.
