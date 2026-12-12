# Optional unconfigured Water-driver checkpoint correction

## Source and separation

This is an optional corrective increment after the required mechanical foundation and its published companion `c8f5625833b0df2ec3aab7c8024552ab55313642`. It does not delay that delivery. Implementation `137607a1c848e76c6dfcf3225c2e758be2cbeaaa` changes three adapter paths only; each predecessor blob is byte-identical to that companion. Fixture/probe commit: `61b14af162f38c9529c0a5521779f6431cf6545c`.

The native core, pressure laws, native physical formats, selected backend, public command defaults and preceding custody guards are unchanged. Normal Pixelboats scene installation already submits `restart=true`; this finding is specifically an admitted native checkpoint/API continuity case.

## Retained actual negative

On the frozen `665d38e6cd99b3762673879d81f8a44c7ac37b8e64f2c0518311d7eecf3bf5db` runtime, an unconfigured driver was captured at native tick 24 and reopened with the same native hash and Water. After seven stopped ticks, source and restored native hashes still matched, with 25,924,320 Water units each, but driver phase was 0 versus 7. The same first enable command without restart produced delta flux 1024 versus 8192. Native hashes diverged on the first resumed tick and remained different for all four observed ticks; Water stayed conserved.

The unchanged diagnostic probe exited 0 after 199 setup/lifecycle assertions. That exit is not a continuation pass: the parsed observations establish the negative. Immediate first enable, explicitly configured-disabled pause/resume, and delayed first enable with `restart=true` were exact controls. The JSON retains all four cases and their source/runtime/command digests. Raw process output stays in diagnostic scratch.

## Cause and compatible correction

Capture previously omitted whether the driver's generation was current. Prepared commit then assigned every restored driver to the new live generation. A stopped restored driver accumulated phase, whereas the original never-configured driver initialized its origin only on the first accepted command.

New capsules include the boolean `driver_configured`. Private staging preserves it; commit adopts the new generation only for a configured driver. False requires canonical default settings, phase 0, unset last tick, zero counters and a default last result, then restores an unconfigured private state. This prevents a false marker from silently discarding nondefault saved actuator state. Independent wet-hull wake diagnostics retain their separate ownership.

A missing field retains the historical configured interpretation. Existing configured capsules remain readable; an older capsule cannot retrospectively recover an unrecorded never-configured distinction. This compatibility choice does not reset every enable command or alter configured-disabled pause/resume.

## Focused qualification

Fresh clean producer: `137607a1c848e76c6dfcf3225c2e758be2cbeaaa`. Diagnostic build completed in 202.55 seconds with all source inputs unchanged. Native SHA256: `528b33dc323c381ff9b81eb11803b899d431ea0315d04e5492664c708379e9df`. The selected Godot 4.7 and Rapier digests are recorded in the [machine-readable audit](unconfigured-driver-checkpoint.json).

| Executed control | Result |
|---|---|
| Exact unchanged four-case probe | All four source/restored native hashes, Water quantities, driver phases and input deltas agree through four continued ticks per case; 199 setup/lifecycle assertions |
| New focused regression | PASS, 312 assertions; nine malformed marker/settings/phase/last-tick/counter/result capsules refuse with actual live native, driver, generation, mask-capacity and flooding observations unchanged |
| Subsequent ordinary simulation | Exact next native tick after all malformed refusals |
| Legacy capsule without marker | Accepted; original configured phase interpretation retained |
| Original Wave checkpoint | PASS, 501 assertions |
| Original pressure checkpoint | FAIL, 663 assertions and its one inherited B2 format 8 expectation; specimen unchanged |

The new fixture reports actual before/after observations for independent reduction. Source/target allocation capacities are not required to be identical: each live target must preserve its own capacity under refusal. This is GCC 14 diagnostic evidence, not pinned hosted GCC 13, Windows or full vehicle qualification.


Specialist C independently reduced the actual observations: four cases and sixteen
continued steps preserve native state, Water, driver phase and applied input; all
32 original source observations are retained. Nine malformed capsules preserve
their live target, the next native tick remains exact, and the missing-marker
legacy control retains phase 2. Its reducer rejects twenty corrupted-evidence
controls and explicitly rejects the frozen baseline despite its exit 0. C's
separate companion owns that reducer and evidence binding.
