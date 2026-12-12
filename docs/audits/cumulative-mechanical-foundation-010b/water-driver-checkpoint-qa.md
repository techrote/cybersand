# Optional Water-driver checkpoint continuity

The three-file correction in `137607a1c848e76c6dfcf3225c2e758be2cbeaaa`
passes independent reduction of the bounded first-enable counterexample and its
affected controls. This optional increment follows the required mechanical
foundation and the separately completed 174-check/26-adverse boat custody gate.
It changes the serialized actuator configuration state; native Water laws,
materials, coherent-body custody and Rapier ownership are unchanged.

## Observed defect and correction

On the frozen native runtime `665d38e6cd99b3762673879d81f8a44c7ac37b8e64f2c0518311d7eecf3bf5db`,
an unconfigured driver was captured at native tick 24. After reopening and seven
stopped native ticks, the original driver's phase remained zero while the
restored driver's phase reached seven. The native hash and Water quantity still
agreed before enable. Submitting the same first enable command without restart
then produced different actual actuator impulses and native trajectories:

| Continued step | Original delta flux | Restored delta flux before correction | Restored delta flux after correction |
| --- | ---: | ---: | ---: |
| 1 | 1,024 | 8,192 | 1,024 |
| 2 | 2,048 | 9,216 | 2,048 |
| 3 | 3,072 | 10,240 | 3,072 |
| 4 | 4,096 | 11,264 | 4,096 |

All four baseline native hashes diverged after enable despite conserved Water
quantity 25,924,320. The original observation probe exited successfully with
199 setup assertions; its successful exit did not qualify those trajectories.
The independent reducer rejects that actual baseline for the phase mismatch.

The correction adds a boolean `driver_configured` to new native capsules,
preserves it in private pending state, and adopts the new live World generation
only for a configured driver. A false marker must retain canonical default
settings, phase zero, no prior driver tick and zero counters/results. Inconsistent
capsules are refused before commit. An absent marker deliberately retains the
historical configured interpretation, so older checkpoints remain readable.
This cannot recover a never-configured distinction that an older capsule did not
record. Wet-hull wake diagnostics keep their independent ownership.

Ordinary Pixelboats installation requests `restart=true`. The reproduced defect
concerns delayed first enable without restart through the supported native
checkpoint API. No ordinary scene launch failure is claimed.

## Actual qualification

Specialist A ran the engine campaign. Specialist C independently read the source,
authenticated the recorded input and runtime hashes, and reduced the actual
observations; C did not rerun the same campaign.

| Evidence | Observed result |
| --- | --- |
| Byte-identical original four-case probe | 199 setup assertions; four actual source/restored cases agree after correction |
| Enabled continuation | 16 exact native hash, Water, phase, driver-counter and input observations |
| Original source preservation | All 32 recorded original-source observations unchanged from the frozen predecessor |
| Immediate enable, configured-disabled delay and explicit restart controls | Existing native and actuator trajectories preserved |
| New focused engine fixture | 312 checks, zero failures |
| Malformed capsule controls | Nine actual transactional refusals with native state, generation, occupancy reservation and compartment state preserved |
| Simulation after refusals | Next ordinary native tick agrees exactly between original and restored Worlds |
| Legacy missing marker | Actual restore accepted; two stopped ticks retain historical phase two |
| Independent corrupt-evidence controls | All 20 rejected, including fabricated equal source/restored hashes and changed live reservation/generation |
| Original Wave checkpoint fixture | 501 checks pass, including 96 resumed native ticks and 33 paused body publications |
| Original pressure checkpoint fixture | Retained 663 checks / one failure at its existing literal B2 format-eight expectation |

The source World reserves 262,144 native mask slots while the reopened Wave
checkpoint reserves its 224 serialized occupied entries. The refusal oracle
requires each live target to preserve its own actual reservation. It does not
replace that ownership predicate with cross-World capacity equality.

The machine-readable record contains the baseline negative, candidate actual
observations, source binding, original control outcomes and the independent
reduction: [water-driver-checkpoint-qa.json](water-driver-checkpoint-qa.json).
There are no raw engine logs in this commit.

## Exact source and reproduction

| Identity | Value |
| --- | --- |
| Native producer | `137607a1c848e76c6dfcf3225c2e758be2cbeaaa` |
| Native producer tree | `af851abe25b3e15af2809403a1c1c692f9a40876` |
| Executed fixture/probe commit | `61b14af162f38c9529c0a5521779f6431cf6545c` |
| Candidate native SHA-256 | `528b33dc323c381ff9b81eb11803b899d431ea0315d04e5492664c708379e9df` |
| Original probe SHA-256 | `3348e2378f8f287a9b0b042eca7f501ca59ec959f55ec9f92ccacaf166122e2f` |
| New focused fixture SHA-256 | `3fd197e9f39e82f813e7b39b97d4bd9947b3519f8dc71b62946f103be8671b3d` |
| Godot 4.7 SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Selected Rapier SHA-256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |

All 1,101 build-recorded input files retain their raw before/after hashes and
match the native producer. Five existing PowerShell files differ from Git blobs
only by checkout CRLF; every compiled source matches byte-for-byte. All six
staged fixture/dependency files match their named source commits. The explicit
diagnostic build uses GCC 14.2 and toolchain drift; this is not a pinned hosted
Windows or release qualification.

The original probe is retained byte-for-byte at
`tools/mechanical_foundation_010b/probes/unconfigured_driver_probe.gd`. The new
fixture is `godot/tests/test_pixelboats_driver_checkpoint_state.gd`, with marker
`PIXELBOATS_DRIVER_CHECKPOINT_STATE`. Run it using the matched native project:

```sh
godot --headless --path godot --script res://tests/test_pixelboats_driver_checkpoint_state.gd
```

The independent reduction can be repeated entirely from the committed typed
observations:

```sh
python3 tools/objectshard_m5/synthesis_qualification/reduce_driver_checkpoint_state.py \
  docs/audits/cumulative-mechanical-foundation-010b/water-driver-checkpoint-qa.json
```

No original fixture or predicate was changed. The retained pressure assertion
discrepancy is not counted as a passing pressure campaign. This evidence does not
qualify full M5, general free-body vessel behavior, or a joint runtime with the
optional M5 contact-accounting increment.

## Published reproduction source

The fixture, original probe and independent reducer are published together in companion [9caf951dd55205d7edc73b92f5d599abc6daf293](https://github.com/techrote/cybersand/commit/9caf951dd55205d7edc73b92f5d599abc6daf293). The reproduction commands above use that joined consumer context; the standalone core donor carries this evidence separately. Its native corrective predecessor is [548b1b373c472589f55d7ceca92ff6e1e54e3388](https://github.com/techrote/cybersand/commit/548b1b373c472589f55d7ceca92ff6e1e54e3388).
