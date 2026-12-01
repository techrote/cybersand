# PixelTanks transient observer restoration transition

This is an implementation review and dated evidence record for
PIXELTANKS-GENESIS-001, epic #817 and Draft PR #818. The owner authorized native
mechanical implementation, persistence and qualification in the mission.
The integrated programme remains Draft/HOLD for physical Windows evaluation.
This record does not approve a mainline merge or replace that evaluation.

## Exact protected-source transition

| Identity | Value |
| --- | --- |
| Protected consumer | `native/src/world_pressure.inc` |
| Previously admitted source | `f66e0949dfd5257bc926adc87988ddd0f4634761` |
| Previously admitted LF SHA-256 | `70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` |
| Retained reviewed source | `6a31959a36bd1ca06c203bd30eac463cc70a929a` |
| Reviewed LF SHA-256 | `ef7a2685ab689b2068b1110eedef2a40bb9a68a8e655368b7202e18bc267c8dc` |
| Reviewed Git blob | `b3ada97d7f7eb4592b2ceb70dd279b22fa89c7e3` |
| Programme / change | #817 / #818 |

The source at the retained commit matches the candidate protected file exactly.
The LF SHA-256 was reported by the compatibility gate on the integration source.
The committed transition authenticates those bytes against Git history using
the existing checker. The immutable compatibility lock, identity inputs,
catalogue values and all earlier transitions remain unchanged. The retained
source commit must remain an ancestor when this change is eventually merged;
squashing or rebasing away that ancestry is not admitted by the checker.

## Defect and bounded implementation

Physical-state restoration creates a fresh native World and restores its saved
nonzero tick. Transient external-body arrival observers are deliberately outside
the CYPS physical codec. PixelTanks uses the existing LA-SELECTIVE granular
response, which requires those observers. Re-enabling the observer after the
saved tick is installed is outside the observer's construction-only admission
window; reopening otherwise silently loses selective arrival measurements.

The reviewed edit adds one optional Boolean parameter,
`transient_granular_arrivals`, to `World::restore_physical_state`. Its declaration
defaults to false. The true route enables existing granular arrival observation
on the unexposed, newly constructed tick-zero candidate, before reading the
saved tick and restoring chunks. It introduces no new material simulator,
serialized state or numerical law.

The GDExtension caller supplies true only for an explicitly constructed
mechanical Workbench World. Ordinary callers retain the two-argument/default
route. Reconstructed observations begin cold; old contact history is not
fabricated or recovered from cells. Rapier handles, constraints and solver
caches remain outside the native physical codec.

## Compatibility review

The protected source diff changes the function signature and adds the
construction-time observer call. It does not change material IDs, descriptor
bytes, catalogue digests, capability digests, policy admission, quantities,
physical-state hashing, existing payload formats, payload integrity validation,
retained chunk parsing, or the default restoration route. Wave Flow continues
to refuse physical serialization/restoration under its existing contract.

The existing observer storage and transient-mask allocation are reused.
No persistent cell is added, removed or replaced to reconstruct an observer.
The companion header adds the defaulted argument, and the mechanical adapter
continues to clear/rebuild only transient masks and physical owner rosters.

## Executed evidence

All results in this section are for retained source
`6a31959a36bd1ca06c203bd30eac463cc70a929a`.

- [Native release and ASan/UBSan job 142233678668](https://github.com/techrote/cybersand/actions/runs/46527883219/job/142233678668)
  passed 4,183 assertions in each build. The cargo/restore witness asserts
  nonzero reconstructed observer storage and identical physical-state hashes.
  The suite also completed 3,600 semantic ticks with exact material custody.
- [Full native regression job 142233679556](https://github.com/techrote/cybersand/actions/runs/46527883324/job/142233679556)
  passed, including the complete retained core suite. Its detailed output is
  retained in [artifact 15431110902](https://github.com/techrote/cybersand/actions/runs/46527883324/artifacts/15431110902),
  archive SHA-256
  `c416a18ce9b3714b0a370fc969a3a2d15871dc020c9d0872668d7c3336be988a`.
  Individual core assertion counts were redirected into that archive and are
  not inferred from the job status.
- Source-matched [Linux job 142233678766](https://github.com/techrote/cybersand/actions/runs/46527883324/job/142233678766)
  and [Windows job 142240173423](https://github.com/techrote/cybersand/actions/runs/46527883324/job/142240173423)
  each passed the terrain binding witness, 53 checks. It saves after an actual
  semantic tick, reloads through the native codec, rebuilds coupling, asserts
  nonzero arrival storage, and checks exact cells and cargo. These broader
  jobs failed other mechanical integration tests; neither is recorded as an
  overall programme pass.

A further native regression accompanies this review. It restores a tick-30
snapshot with the option off and on, asserts identical physical hashes and
identical CYPS bytes, then compares 24 actual continuation ticks without bodies.
That new test must execute on the next integration source; its authorship is
not counted as already executed evidence.

## Retained gates and disposition

Run the unchanged compatibility checker, complete documentation/provenance
gate, native core suite, focused native terrain release and sanitizer targets,
and source-matched Godot/Windows witnesses on the final integrated commit.
The transition table changes only the authenticated admitted source for this
one non-identity consumer. No checker branch, threshold, retained baseline or
runtime assertion is weakened.

Current behavior is described in the
[terrain and cargo contract](../systems/pixeltanks-terrain.md).
Physical Windows owner evaluation and the programme's Draft/HOLD disposition
remain independent requirements.

## Subsequent executed observer regression

The additional regression described above executed successfully on
`d49069896560f245ce54fa89461550f4afffbe5d`, which retains the same protected
`world_pressure.inc` bytes. In
[native job 142252421165](https://github.com/techrote/cybersand/actions/runs/46533249856/job/142252421165),
release and ASan/UBSan each passed 4,328 focused assertions. Both report:

- saved tick 30 and 24 paired continuation ticks;
- identical physical hashes and identical CYPS bytes with the observer off/on;
- 262,144 bytes of reconstructed observer storage in the opted-in World;
- all nine admitted Powder species retaining exact tuples across 27 transfers;
- exact paired Water-gate and sustained 3,600-tick conservation.

The same job passed all 192 retained native core tests. Original output is in
[artifact 15433631403](https://github.com/techrote/cybersand/actions/runs/46533249856/artifacts/15433631403),
archive SHA-256
`1e74c77cb589e901c94ad4e0a6265f8e087b591618c54a09eaecfce6581182aa`.
The [source-specific machine-readable record](../../evidence/pixeltanks/genesis-terrain-population-d490698.json)
keeps those results separate from source2's remaining mechanical integration
failures. No transition hash, retained source or physical-owner acceptance claim
changes as a consequence of these positive scoped gates.
