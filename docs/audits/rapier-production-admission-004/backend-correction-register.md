# Selected backend correction register

This register preserves Godot 4.7, addon 0.35.2, Rapier2D 0.35.1 and the separate
native/Rapier worker pools. All selected corrections below are already present
in the exact `ec375537` builds from
[46987534903](https://github.com/techrote/cybersand/actions/runs/46987534903).
Admission 004 adds no backend patch. Build, patch and final-file hashes were
independently reopened on both platforms; see
[mechanical-evidence.json](mechanical-evidence.json).

## Selected corrections and actual boundaries

| Correction | Preserved behavior | Qualification boundary |
| --- | --- | --- |
| Cooperative deferred-BVH join | Tasks can assist joined deferred BVH work without starving the selected pool | Original join regression and locked compiled source; no general scheduler redesign |
| Shape replacement ownership | Replacing one shape slot transfers exactly that slot's ownership, including a disabled slot | Original resource and replacement observations |
| Retired object shape owners | Object retirement releases the corresponding registered shape owners | Registered/core ownership evidence; not an RSS reclamation assertion |
| Immediate query view | Admitted geometry edits can be queried before a solver step without mutating captured authoritative state | Original query, snapshot and refusal predicates |
| Fixed-target CCD invalidation | Updated fixed-target CCD data is not left stale | Original cache-invalidating witnesses; not universal moving-target CCD |
| Pending island guard | Pending endpoint state is guarded before island/joint work | Original selected-core boundary observations |
| Pending capture guard | Unsupported pending state is refused before capture can claim a valid snapshot | Original capture/refusal observations |
| Authored mass readiness | A first or changed authored mass/COM/inertia is mechanically effective before an immediate wrench | Actual linear and angular response, rotated COM, sleeping mutation, replacement and reattachment |
| Query-view reuse | An unchanged successful derived view is reused while its parameters match; mutable World access conservatively invalidates it | Repeated hits, retired/old-location absence and exact snapshot bytes; first-refresh cost still scales |
| Solved-contact publication | A current selected solver point with positive impulse survives the post-solve approach filter | Actual contact receipts; neither integration retuning nor an all-substep impulse aggregate |
| Cross-World contact identity | Pair getters reject bodies in different Worlds even when native handles collide | Six lifetimes/platform, local analytical impulses and foreign-pair zero controls |
| Live one-way hook refresh | Late flag changes recompute contact hook/filter state for installed body colliders while preserving sibling flags | 224 World lifetimes and 9,744 steps/platform in the original hosted artifacts |

The production applicability file includes the one-way hook correction. The
previous runtime selector pointed at older bytes whose applicability input did
not match. Correctly selecting the already built matching archives resolves
that provenance refusal; editing an old runtime's manifest would not.

## Not selected

| Candidate | Evidence and decision |
| --- | --- |
| Rapier 0.36.1 migration | Separate #855 experiment; not the production backend |
| Convex translational CCD refinement | Retains 201 required failures in 758 translated observations; does not repair transverse discovery; adverse contact tails remain |
| Initial-overlap CCD alternative | Six legitimate tangential controls are suppressed; rejected |
| Global allowed-error changes | Six-setting study fails to close the original cases; 0.001 breaks tiny-shape successes |
| Complete CCD-substep impulse aggregation | Four current high-speed aggregate failures reproduced; experimental implementation remains separate |
| Final transform batching | Earlier inclusive hosted comparisons regress; not selected. The new owner change instead removes an earlier duplicate capture and retains final scalar authority |

## Admission limits

The four transverse CCD misses and sixteen exploratory clamps are retained as
their original physical observations. Requested motion, positional clamping,
ordinary contact receipts and complete accumulated impulse are distinct claims.
Current geometry lifetime evidence does not establish immediate process memory
return. Native material conservation is exact within the native contract;
approximate mechanical reactions do not establish complete reciprocal energy
or momentum conservation. These limits must remain visible in the evaluator
and downstream contracts.
