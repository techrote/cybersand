# Reviewed transport cache shutdown lifetime

Date: 2 December 2026. Mission: PIXELTANKS-MECHANOGENESIS-001, issue #841,
[Draft PR #860](https://github.com/techrote/cybersand/pull/860). This engineering
record grants no physical acceptance or merge authority.

## Exact protected consumer

Retained source `909d9b5f02d72c92b919bc8e93b076de7d1cf076` changes
`godot/scripts/transport_profiles.gd` from LF SHA-256
`ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21`
to `d2f4ccf6efa2901466d59a3d1e10a64ae81168eba0a5df9a730861efc59d2141`.
The former bytes are the existing admitted transition target and the exact
preflight consumer at `182035d6b43b223b7824e23790f9999cfe5f4a95`.
The changed consumer is retained unchanged in frozen evaluator source
`0da9c864a8b51aef532a738d501648b9a62cd65e`.

The ledger appends one transition. It preserves the immutable baseline lock,
all previous transitions, identity inputs, ancestry and source authentication,
native catalogue route and negative admission controls. This protected consumer
is not an identity input. At the frozen source it is the only mismatch among
27 protected sources after authentication of all 63 existing transitions.

## Behavior and ownership review

The existing one-entry cache moves from script static variables to metadata
owned by the active `MainLoop`. It still contains only one deeply owned,
immutable input profile, compiled array, digest and mutex. Only the main thread
installs an absent slot. A worker arriving before installation compiles through
the existing compiler without retaining a second cache. Published value lookup
and replacement remain mutex protected. Returned profiles and packed arrays
remain independent copies. Unusual mutable Object keys still bypass caching.

All public constants are byte-identical to preflight. The complete source from
`static func preset(index: int) -> Dictionary:` through the end of `parse` is
byte-identical, with SHA-256
`0cf15d6632039cf920c239a571306f40c25ef019c48e885659550af0d30b948e`.
That section contains preset construction, family membership, IDs and ranges,
field ownership and precedence, directed carrying restrictions, public schema
validation, the 39,529-integer compiler, digest and JSON parsing. This transition
changes no material identity, coefficient, quantity, state, temperature, native
ownership or save encoding. Cache availability affects compilation cost and
shutdown lifetime; it does not change the compiled result or own a World.

## Executable evidence and retained negatives

The original static cache let the ordinary Workshop finish all 39 assertions
but fail the unchanged shutdown diagnostic gate on both platforms. Those
failures remain in [campaign 46795454334](https://github.com/techrote/cybersand/actions/runs/46795454334)
and the [retained shutdown record](../research/pixeltanks-mechanogenesis-001/shutdown-cache-negative.json).
The runtime fix removes that leaked script/Mutex lifetime without suppressing
diagnostics or weakening the Workshop fixture.

The exact changed consumer passed `test_transport_profile_reuse.gd` on Linux
and Windows in [campaign 46802688807](https://github.com/techrote/cybersand/actions/runs/46802688807),
source `ba30caa8ef3dabe0792f20afed63d0058f63e6b2`: 22 checks, no failed
assertions per process. All three independent complete 39,529-integer packet
hashes remain required:

- `1b27b4e934dc7560e6901eb09e634ed604c0111dcf26d5dac6b10885a3e5e268`
- `a4593c9c8632463d5b9100233809b530ef7043502bcd66444fa7930a422816e7`
- `57d8ed905b2ad52c6f1372560c4fafb9dad5a03135ca987dee05f6167428e079`

The fixture also exercises cold/warm reuse, returned-value and nested caller
mutation, changed inputs, metadata-only changes, invalid carrying direction,
ranges and schema, unusual Object-key lifetime, a worker before first cache
publication and concurrent isolated callers. That campaign had other failed
cases; this record does not represent the whole campaign as passing.

Documentation/provenance [run 46810621818](https://github.com/techrote/cybersand/actions/runs/46810621818)
correctly rejected the missing transition at job `143219611296`. Its failure
and subsequent skipped steps remain historical facts. This follow-up does not
relabel that run or change the frozen evaluator's source identity. The original
compatibility checker, compiler checks and applicable catalogue tests must pass
on the committed follow-up. Product physics, platform qualification, extraction
and physical owner acceptance remain separate evidence and gates.
