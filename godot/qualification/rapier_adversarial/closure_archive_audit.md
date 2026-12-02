# Independent closure archive audit — 2026-12-02

Draft/HOLD. Evidence-only supplement to `d1b2bda31d282c2ce10a4fbeadf8ed86d3981830`.
The full campaign at that exact source remains separately identified; this note
does not retroactively change its lab identity.

## Archive recovery

All eight ZIP archives below were actually downloaded and read independently of
the hosted run's console output. SHA-256 of each ZIP matches the Actions API
digest and every member passes ZIP CRC verification. For each core campaign:
completed=true, empty source drift, exact campaign/identity/plan/policy hashes,
result count equals plan and requested count, disposition totals recomputed,
each evaluation JSON equals the corresponding campaign result, each referenced
case file matches its recorded SHA-256. Semantic steps summed from raw receipts.

| Run | Platform/adapter | Artifact ID | ZIP SHA-256 | Cases |
|---|---|---:|---|---:|
| 46575011283 | Linux direct | 15452158570 | `4f33b840c17a78f4f8ebae2abbbf9db6e4d7fac1ce1e29706041d212393b11db` | 151 |
| 46575011283 | Linux owned | 15451727726 | `0743056cb962a2f0720aeac0ec746ea23c90327cda996b83a81457931bb051b2` | 159 |
| 46575011283 | Windows direct | 15451343419 | `567d8ced8083c97ab61192b16caebb5e8069deb450168cb602a150521e557e5c` | 151 |
| 46575011283 | Windows owned | 15452094654 | `db64664e75deb557ef2e7a1d4ece874c496b18ee0c531b11a142100b3b21831c` | 159 |
| 46780028693 | Linux direct | 15556851723 | `e5ce6661ef8caa02337747c407d19b87c1e336d266574338e6d3feb38ba8765c` | 4 |
| 46780028693 | Linux owned | 15555523112 | `0900e1a8ac174d8dbacf54391cf45bf10091d29b78013ec6019d5bec9e04a09f` | 18 |
| 46780028693 | Windows direct | 15556532090 | `22c707093266e02b23431a260b7f9eda625536f3bedbe54c343fe8915a1919db` | 4 |
| 46780028693 | Windows owned | 15556462380 | `fc5f2c3e07948d51059f9b4e37386acfc5302bc0aee5e4819c5986bb5e827d2d` | 18 |

Original: 620 executions, 362040 semantic steps, 4960 referenced per-case file
hashes verified. Second focused: 44 executions, 3960 steps, 352 hashes verified.
This is custody verification, not a second physical execution or independent
recomputation of every physics oracle. Earlier first-focused artifact hashes
remain API-reported only. The original log index now includes raw receipt and
evaluation member paths, plus the corresponding immutable artifact identity.
Original classifications are refined below; no verdict changes.

## Original failure family disposition

| Case | Original | Count | Raw receipt finding / disposition |
|---|---|---:|---|
| buoyancy_wrench | FAIL | 12 | First input discarded when effective custom COM/inertia remain pending; tick 0 error 2.58514285 linear, 0.02058491 angular in original Linux direct example. Backend owner. |
| mass_payload_transitions | FAIL | 4 | Immediate force/impulse properties stale; 160 probes per corpus execution. Backend owner. |
| machinery_projectile_impulse | FAIL | 4 | Every run 16/16 physical transfer, 1/16 point reports; zero measured isolated impulse delta-v error. Backend observation defect, not physical impact failure. |
| thin_wall_ccd_fast | FAIL | 4 | 1.523056 cells penetration, allowed 0.25; backend/capability reduction required. |
| lifecycle_sleeping_world_replacement | FAIL | 2 | Owned-only initial-sleep precondition failure. Synthesis owner. |
| machinery_wheels_no_ground | CONTROL_INVALID | 12 | Ground absent: contact, drive and containment failures; original expectation incomplete, isolated support alternative. |
| machinery_impulse_suppressed | CONTROL_INVALID | 12 | Intended delta-v error 2 plus independently failing point visibility. Isolated impulse alternative. |
| thin_wall_no_ccd_control | CONTROL_INVALID | 12 | Static collision with flag off gives same penetration; expected missing contact/tunnelling/arrest failures absent. Moving-target controls remain separate. |
| lifecycle_omitted_replacement_wake_control | CONTROL_INVALID | 6 | Initial sleep failed before intended omission; separate public explicit wake control now qualified, replacement remains unresolved. |
| machinery_suspension | DEGRADED | 4 | Physical pin/rail maxima 1.04379153251648 / 0.318599849939346 cells, pass limits 0.6 / 0.15; all performance envelopes PASS. Do not misclassify as throughput. |
| contact_crush | DEGRADED | 2 | Windows service budgets at 1000 bodies, minimum instrumented throughput 42.96196 steps/s. |
| freefall | DEGRADED | 1 | Windows owned service budget at 1000 bodies, 56.48412 instrumented steps/s. |

The original standalone specialist receipts in the recovered direct archives
confirm, independently on both hosted operating systems:

- Machinery: 121 treatments per OS, 103 PASS, 12 FAIL, 6 CONTROL_DETECTED.
  The isolated support and isolated impulse positives PASS; corresponding
  ground/impulse omission controls CONTROL_DETECTED. The translated contact
  filter reduction and both-CCD/sleep-policy reductions preserve separate
  physical and observer results.
- Flight: two repeats per OS; 118 probes per repeat, 54 failing treatments,
  10 detected controls, 0 invalid controls. Actual moving-target disabled-CCD
  controls detect the intended omissions; the original static control is
  deliberately not reclassified. Immediate custom-property and force-delta
  findings remain assigned to the backend lane.

The new explicit wake and seven public-command fault controls add independently
qualified apparatus but do not certify replacement initialization or broaden
the selected owner's public API. No runtime or physical policy changed.

Production convergence handoff: [#840](https://github.com/techrote/cybersand/issues/840#issuecomment-7330883380).
