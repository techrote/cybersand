# Reactive/living coupling experiment

Research/Draft-HOLD; no production bridge, material kernel, vehicle or native ownership changes. This executable links the real native World and exercises storage, masks, copied readback, material mutation and a separate native fire-tick witness. Body motion, heat capacity, weakening, springs and damage are laboratory proxies. No Rapier solver executes in this lane.

## Information required by experiments

| Experiment | Cellular information | Rigid information | Acknowledgement/accounting |
|---|---|---|---|
| Heat exchange | Stored temperature, material, occupancy witness | Declared body heat capacity and energy | Equal/opposite integer energy; masked sources skipped |
| Corrosion | Acid class and finite native strength | Identity, transform, point velocity, remaining units | Strength debit; pending debris; shape rebuild required |
| Attachment | Sparse native cell anchors and owner epoch | Body generation, shape revision, local anchor and velocity | Wrench and opposite support impulse; torn/orphan outcomes |
| Growth | Three local candidates and finite state_a budget | Native transient occupancy | One new cell, two writes; blocked growth spends budget |
| Heavy contact | Finite foliage contacts | Impact-dose proxy | Configured write limit; explicit deferred work |
| Gel bridge | Gel/feed carrier and opposing hard anchors | Local transient occupancy | Two-cell conversion; no Water consumption |

An acknowledged edit outcome is necessary. Attempting nonempty World::set beneath a transient mask does not commit a conversion.

## Source evidence

Current-main baseline: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.

- [World interface](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/include/cybersand/world.hpp): stored/visible thermal distinction, transient occupancy and acknowledged cell-state mutation.
- [World implementation](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp): temperature() returns ambient beneath occupancy; stored_temperature() retains the underlying field. write_cell refuses nonempty writes beneath a mask. Current Acid spends strength in decrements of 24.
- [Renaissance living kernels](https://github.com/techrote/cybersand/blob/41da04299612101cebc5df9787a697329177d653/native/src/world_living_kernels.inc): finite budgets, three local growth candidates, mask-visible Empty admission and no plant entities.
- [Renaissance exotic kernels](https://github.com/techrote/cybersand/blob/41da04299612101cebc5df9787a697329177d653/native/src/material_renaissance_exotic.inc): MorphGel needs Feed and multiple hard anchors; RepairGel needs opposing anchors. Feed is spent. This sibling source is evidence, not imported production code.

Current-main carriers are explicit: Plant carries the growth prototype; Paste/Sand/Cement/Dust carry gel/Feed/scar/waste. Those tests do not claim to execute unmerged Renaissance materials or alter native rules.

## Bounds and limits

Heat/corrosion/crush accept at most 32 distinct contact witnesses. Attachments are limited to eight per body. Release is at most eight parcels per operation and 64 pending parcels per body. Growth tries three candidates and writes two cells at most. Contacts carry a caller-owned epoch and copied material/state/temperature/mask values. The exclusive caller must advance epoch on owner transitions; tuple equality alone cannot detect ABA replacement.

The caller reserves material/thermal storage and serializes mutations between native ticks. These functions are isolated experiments, not a thread-safe production transaction layer. Allocation, scheduling, exception recovery and native-to-Rapier admission remain synthesis-owned.

Temperature values are native integer units. The experiment assigns each sampled cell abstract heat capacity 1 and declares body capacity per owned unit. These coefficients are not calibrated thermodynamics. Heat quantum is per update and must be scaled by a caller's chosen timestep; this lane promises its declared fixed schedule only. Ignition/weakening thresholds are likewise explicit proxies.

Pending debris preserves body/generation/ordinal identity, rotated location, rigid point velocity and energy. Native solid deposition has no general velocity lane: velocity remains provenance until deposition and requires a separately selected native carrier afterward. Deposit reports thermal quantization residue. Shape damage marks the body dirty; the rigid owner must rebuild or reject it before another step.

Static cell anchors acquire no hidden rigid state. Their opposite reaction is an explicit support-impulse ledger. No elastic-plant, biological-realism or calibrated-friction claim is made.

## Retained development outcomes

- Attempt 1 failed a global monotone-temperature assertion. Sequential equal/opposite finite-reservoir exchange can cool a body after earlier sources cooled. The corrected criterion is exact total energy and preservation of the initial temperature envelope. Cooling transients remain reported.
- Attempt 2 passed heat, refusal, corrosion/debris and attachment families, then failed the foliage quantity oracle. The prototype had counted attempted void World::set calls beneath a mask as conversions; native source refused those writes. Correction uses acknowledged set_cell_state and explicitly defers masked contacts. The specimen recaptures after occupancy removal before bounded writes.
- Attempt 3 launched after correction; the cloud executor disconnected before its result could be retrieved. No result or benchmark from that attempt is asserted. Fresh hosted execution must qualify the recovered source.

Observed attempt-2 values: 16 finite source cells at temperature 2000 plus body capacity 32 settled at 800 with zero energy residual; maximum intermediate cooling step was 15.1875 native temperature units. Corrosion transferred 10 of 20 body units into native debris with zero material/energy ledger residual. These are attempt-2 observations, not an implied pass for recovered final source.

## Running

From repository root:

```sh
python3 native/experiments/physics_coupling_lab/run.py --lanes reactive --out build/reactive-receipt --repeat 2
```

JSON lines contain cases, negatives, specimen paths, same-host replay and benchmarks. The exact growth path and obstacle rectangle support plotting. Benchmarks time capture, validation and application for 64 bodies, separately from eight-link wrench evaluation. Fixture resets, native ticks and Rapier are excluded.

Megaflora relevance covers local obstacle/growth/tearing/crushing/fire workloads. Trunk stability, branch topology, structural load distribution and actual rigid stepping remain future work. No plant entities or production architecture are introduced.

