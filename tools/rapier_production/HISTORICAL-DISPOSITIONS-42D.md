# Per-original-execution production dispositions

[The additive ledger](original_dispositions_42d.json) retains **200 original
nonpassing executions**, keyed by exact source, target source, platform, adapter,
case, seed, repetition, population, duration, original artifact and case member.
Actual seeds/configurations were recovered from the original ZIPs; none were
inferred from case names or console output.

All **1,542 original executions** were independently reread from 12 original
archives. ZIP hashes match the frozen #835 anchors or source-bound #854 Actions
metadata. CRC, original source/plan hashes, plan/result bindings, duplicated
evaluations, request and receipt hashes, and complete original counts were checked.
The frozen historical index remains unchanged.

| Preserved campaign | Exact laboratory source | Executions | Original nonpassing rows |
| --- | --- | ---: | ---: |
| [#835 original](https://github.com/techrote/cybersand/actions/runs/46575011283) | `2527391887398b44346f02ca399ce6850a69c232` | 620 | 75 |
| [#854 full closure](https://github.com/techrote/cybersand/actions/runs/46780619623) | `d1b2bda31d282c2ce10a4fbeadf8ed86d3981830` | 790 | 109 |
| [#854 cold-input successor](https://github.com/techrote/cybersand/actions/runs/46784262807) | `c6c5a7c50bf7ec787e2fbf28c8facc0e4809e16e` | 132 | 16 |

Their target was `98e8bd06eca11b4ef47d6bad99cc9492c37f1d15`. Original #835 counts
remain 383 PASS, 26 FAIL, seven DEGRADED, 162 CONTROL_DETECTED and
42 CONTROL_INVALID. Full #854 remains 477 PASS, 42 FAIL, 25 DEGRADED,
204 CONTROL_DETECTED and 42 CONTROL_INVALID. The cold successor remains 72 PASS,
16 FAIL and 44 CONTROL_DETECTED. The retained 84-registration successor and later
106-registration catalogue are not narrowed or rewritten.

## Current counterpart scope

Current evidence is the complete Linux/Windows direct/owned corpus from source
`42d238f01da84b87838061343f34aecb57c8c981`,
[run 46849176823](https://github.com/techrote/cybersand/actions/runs/46849176823).
Its original custody, all 336 current rows and 48,896 motion checks were audited
separately; see the [desktop report](HOSTED-DESKTOP-46849176823.md).

A matched original scope requires the same case fixture bytes, case oracle,
engine bytes, seed, population, duration and remaining physical execution settings.
Only output paths, labels and descriptive metadata are excluded. Application and
backend source changes are the intended treatment. A changed fixture, relaxed
oracle, lower population, shorter duration or different seed cannot close an
original scope. The ledger includes the precise mismatching fields.

| Current scoped disposition | #835 | Full #854 | Cold #854 | Total |
| --- | ---: | ---: | ---: | ---: |
| Correction freshly qualified in matched failure scope | 22 | 22 | 0 | 44 |
| Current control now detects its registered signature | 18 | 18 | 0 | 36 |
| Reproduced physical failure | 4 | 4 | 0 | 8 |
| Unresolved degradation | 4 | 4 | 0 | 8 |
| Retained apparatus limitation | 24 | 24 | 0 | 48 |
| Original scope not reexecuted | 3 | 37 | 16 | 56 |

These are additive current dispositions, not replacement historical verdicts.
All original FAIL/DEGRADED/CONTROL_INVALID fields remain intact.

Matched corrections cover first-input buoyancy, mass/payload transitions,
projectile contact publication and initial sleeping-body replacement. The
previously invalid suppressed-impulse and omitted-replacement-wake controls now
detect their intended current signatures. Original thin-wall CCD failures remain
reproduced on the adopted production runtime; suspension degradation remains.
Missing-ground and flag-off fixed-wall controls retain their documented apparatus
limitations and are not used as successful admission witnesses.

The 56 unexecuted original scopes include Windows 1,000-body service points,
64/128/256-body #854 service specimens, and the 16 cold failures originally
requested at population two. Current cold cases pass at requested population 32,
but that is not an identical request; the ledger links those positives without
claiming exact original-scope replay. This does not relabel a retained failure or
invent an unsupported universal body limit.

## Reproduction and claim controls

`historical_campaign_anchors.json` pins all 12 original IDs, source identities,
archive hashes and declared counts. Place the original ZIPs and matching API
metadata in `original-835-46575011283`, `original-854-46780619623` and
`original-854-46784262807` under one directory. Run
`build_disposition_ledger.py --originals <parent>` with all four current
`--campaign` directories, the full `--expected-source` above and a fresh
`--output`. The generator refuses changed original counts or archive identity.

Seven synthetic test methods include 12 individual claim-boundary scenarios:
matched correction without original mutation; population, duration, seed, oracle,
fixture and engine mismatches; missing counterpart; reproduced failure; missed
negative control; Boolean/numeric substitution; and changed output labels.
They pass and are explicitly not engine executions.

Disposition remains **Draft/HOLD**, with physical owner acceptance false. The
isolated translated-CCD experiment is excluded from this production ledger.
