# Articulated repeatability audit — TRACK-LAB-001

This audit preserves a discrepancy between two scoped Linux experiments. It does not establish a Rapier defect, a CPU-specific cause, or cross-host deterministic replay.

## Observations

The isolated working-source experiment ran the articulated flat case in two fresh processes. Both travelled **164.496383666992 cells** over 180 settling steps and 900 commanded steps. Their complete recorded motion traces were exactly equal; the retained trace hash is `ee6b608e9d31d7b5f1b87d957d866803db09831821544139246636de3d61c42f`.

The later hosted Linux campaign at source `95297ec2a4590893af3f6f3d1f19aa16eb0e48bd` travelled **42.631 cells, rounded**, in each of its two articulated flat repeats. Their complete recorded motion traces were also exactly equal. Both experiments classify flat traversal as incomplete. Use the full hosted report for unrounded hosted values.

The earliest retained drive sample has chassis X approximately 79.1495 in the local experiment and 77.68472 in the hosted campaign. That sample follows 180 settling steps **and the first commanded step**. Settling traces were not retained, so the evidence localizes divergence to settling or the first commanded step; it does not prove divergence strictly before the first input.

The local source summary and report hashes are retained in [continuous-articulated-repeat-linux.json](evidence/continuous-articulated-repeat-linux.json). Hosted evidence belongs to [Actions run 46558331392](https://github.com/techrote/cybersand/actions/runs/46558331392), artifact ID 15445670801, named `track-lab-linux-95297ec2a4590893af3f6f3d1f19aa16eb0e48bd`. Its downloaded ZIP SHA256 is `f26fd47fc6026d2a7dd0d500ce06a936007dd05b8b85c169de1c91d3972e8b49`.

## Matched apparatus

The report audit found equal flat scenario configuration, terrain geometry, scripted input, step duration and initial assembly identity. The articulated inventory is 37 bodies and 36 joints. Initial mass is approximately 6.00000006, configured assembly inertia approximately 850.000147, and the assembly centre-of-mass residual is within the common admission tolerance.

The local and hosted manifests match these runtime and generated-project hashes:

| Component | SHA256 |
| --- | --- |
| Pinned Godot 4.7 Linux executable | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Accepted repaired Rapier Linux library | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Generated project.godot | `a12b7cbe596df3cba66fc0fb5f0c589990343dadccd7ca6e4290b6414b802d67` |
| Articulated model | `c0e132ca6d444c5f99a201ce4aa3df61064e5b06ef8ded780070d7fb9bfc6a79` |
| Common fixture | `e053958b2e092431eefef28e20efd0ce5a65ce09625d8de41b3644c2e437e172` |
| Terrain | `91ebf4680f93b2c9fd6fad353bfc861a0f2a8b13b8e5865b4085e0a98070da46` |
| Accepted bridge | `1757daa7dd0038462f720d6c30c0e7d26bd37f943879310f200633139f4ad4b3` |

A further read-only comparison of committed 95297 source against the retained local manifest also matched portable serialization, rigid-body coupling, cell-world and interaction-policy helpers, and the Rapier extension descriptor. No model, geometry, configured load, input or bridge implementation mismatch was found.

## Complete-source boundary

The local stage identified itself as `restored-working-source-not-exact-commit`. It ran `--suite=smoke --case=flat`; the hosted run used the full suite. Flat is the first case in both lists, so earlier campaign cases did not execute before either flat result.

The local runner and scenario files exactly match their versions at commit `40f365aee5ce85a2ddba89dc20c36b1196b93e30`:

| File | Local SHA256 | Hosted 95297 SHA256 |
| --- | --- | --- |
| run_campaign.gd | `f00b648639825cbc75589fb3bb090f3180686d98132d83ee86537e58dbd5f820` | `f246aece4fa464a7a50a3fcb6381a68734a71ba8bd66aadc8386bbc2bce33bee` |
| scenarios.gd | `7e067614c3ff2ee229b9964a70b6c97b68b8d2109f86e1cee54733d730c84f4a` | `1705e2d72a21b850736174604063272e2d4bac1a149ef2ac83f575d76ccd8449` |

The runner changes route the existing disturbance through `Scenarios.event` and serialize an explicit scripted-event list. The scenario changes add the micro-positioning case and that event helper. Flat still has the same 180-step settle loop, 900-step drive schedule and no disturbance or damage. These authored changes do not supply an altered flat force or stepping schedule that explains the discrepancy.

Nevertheless, the entire program and process context were not identical. Host startup state, unsampled solver states and every numerical execution condition were not captured sufficiently to assign a cause. Same trace within each pair is the supported repeatability claim. It does not imply equality between the two contexts.

## Consequence for selection

Use the committed hosted campaign for the comparative ranking and retain the local values as separate evidence. Do not replace the hosted 42.631-cell result with the earlier 164.496-cell value, average them, or describe either as a cross-host invariant.

The articulated production rejection already follows from evidence within the hosted campaign: no standard terrain completion, high body/joint and measured tick cost, micro-control creep, thrown-loop derailment observations and a separate damaged-reference motion-bound failure. The unresolved repeatability discrepancy is an additional qualification limit, not needed as an unproven explanation for those observed failures.

A future physics-owner investigation can replay the exact archived project and executable under both contexts, record the settling interval from construction onward, and compare the first diverging state. This laboratory does not change the accepted physics owner to pursue that investigation.
