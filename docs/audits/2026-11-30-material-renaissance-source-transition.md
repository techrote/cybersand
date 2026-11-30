---
title: Material Renaissance append-only source transition and cooling control
status: Current
document-kind: evidence
scope: Issue 807 Draft/HOLD source admission, retained identities, and isolated molten-glass regression evidence
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [../../systems/materials-and-rule-kernels.md, ../../operations/github-development-and-release.md]
---

# Material Renaissance source transition

This is dated evidence for [issue #807](https://github.com/techrote/cybersand/issues/807)
and [Draft/HOLD PR #813](https://github.com/techrote/cybersand/pull/813). It does not
grant merge, Ready, default promotion, or owner acceptance. Source qualification,
native physical execution, graphical evaluation, and extracted Windows execution
remain separate claims.

## Immutable predecessor and successor scope

The accepted predecessor is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
The original compatibility baseline remains
`0fd4af5987e77db4da3e37c757cf2c0917ae9e15`. Its compatibility-lock.json, 27 source
records, all previously reviewed per-file transitions, and original generated
native capability checkpoint are retained without rebasing or replacement.

The new code-pinned `CATALOGUE_SUCCESSOR` in
`tools/material_catalogue/compatibility.py` admits only an append from 132 to 161
material slots. The first 132 authored descriptor rows and native definition
prefix, Invalid10, the Gas alias, the entire 56-pair/19-specialized interaction
record, and existing capability/appearance rows outside the appended IDs remain
unchanged. The new enum assignments are exactly IDs 132 through 160. The native
Material carrier remains uint8, initial descriptor state remains byte-sized,
existing packed storage is unchanged, and no descriptor write radius exceeds 2.
The four additional kernel ordinals append to the existing prefix.

The generated hard-surface and granular-support route remains restricted to
`native/src/material_rules.cpp`. Its current source, compiler, generator and
header are authenticated together, and both four-word masks are checked against
explicit authored capabilities. Shadow imports remain forbidden in production
and native tests. Native parity and physical behavior are not inferred from this
source check.

The source closure now includes 30 material owners, adding
`native/src/material_renaissance_exotic.inc`,
`native/src/world_living_kernels.inc`, and
`native/include/cybersand/material_audition.hpp`. Materials Lab includes these
owners through `compatibility.SOURCE_ROLES`. The exact successor inventory also
includes the four generated-capability inputs, making 34 LF-normalized SHA-256
pins. A changed include law, compiler, generator, generated artifact or policy
identity therefore needs a further explicit checkpoint.

## Source checkpoint pins

**Pending:** the integrated source commit and its 34 pins are not yet admitted.
`CATALOGUE_SUCCESSOR = None` intentionally rejects schema 2 until the integrated
source exists, its commit is retained below HEAD, and this committed record names
the predecessor, source commit, every path, and before/after LF hash. Changing the
old lock or coherently regenerating output cannot satisfy that admission.

## Admission controls

On Linux x86_64, Python 3.12, the following isolated real-Git controls passed on
30 November 2026:

```sh
python3 -m unittest discover -s tools/material_catalogue -p 'test_catalogue_successor.py' -q
```

The 25 controls include a valid source-only successor and LF/CRLF equivalence;
missing/abbreviated checkpoints; substituted predecessor and unretained source
history; incomplete, uncommitted or forged pins/records; source and symlink
substitution; old descriptor and Invalid10 changes; unauthorized appended names;
out-of-bounds radius/state; old capability changes; reordered pair or specialized
records; native enum/descriptor/carrier changes; an extra native capability
consumer; and a stale mask even after coherent source and record repinning.
The complete successor-facts check also passed against the in-progress integrated
161-material source. This latter check did not admit an unpinned source commit.

Initial historical-suite attempts were blocked by absent blobs in the sparse
shared clone, reporting `git show ...: bad object`. Required historical blobs
were then fetched narrowly into the shared object store; the guard was not
relaxed. The unchanged legacy compatibility suite then passed 41 controls in
27.952 seconds, and the retained generated-capability suite passed 12 controls
in 18.558 seconds. These source-only suites preserve their historical schema-1
fixtures independently of the schema-2 successor.

## Isolated molten-glass cooling result

The focused source change in local commit
`bcfca3104a6f3c1478d53eeaa1e48aa770a3b454` adds the missing molten-glass thermal
deadline in `World::schedule_pending_reaction_wake()`. It schedules the existing
period-4, stream-192 update when cold glass still needs a countdown/conversion or
a heated sample has not reached its 180-state fixed point. Hot 180-state samples
can still sleep. The heating predicate is the existing Fire/Lava/MoltenGlass
neighborhood, not the broader `is_hot` predicate that also includes Spark.

The same regression source was compiled separately against accepted-main World
and the isolated candidate World with g++ 14.2.0, C++20, `-O1 -pthread -Wall
-Wextra -Wpedantic -Wconversion -Wshadow`, on Linux x86_64. The test includes
World implementation once and links material_rules.cpp, scheduler_geometry.cpp
and settled_world_discovery.cpp; it must not also link world.cpp. Builds were
sequential. No Windows, sanitizer or graphical result is claimed by this local
control.

| Input or result | Accepted-main baseline | Isolated cooling candidate |
|---|---|---|
| World LF SHA-256 | `9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10` | `8bd47c270ca287b128c75726c328da3ebc19876b80bd66487b9095225629a374` |
| Executable SHA-256 | `4132cb66719669b361d919e4697e1ec3d3e51fdb2b15dc70eddb63cb81d06693` | `6850ddc1a0eb14452b9d5cfda4abc2920e916d35ec083cd8efb5b4f81dc1a163` |
| Compilation | PASS, 22.064 seconds | PASS, 20.693 seconds |
| Cooling regression | FAIL at x=8, y=8, quiet=1, tick=5: lost cooling opportunity | PASS, 1.884 seconds |
| Worker control | Failure occurs before worker control | configured workers 4, observed workers 4 |
| Legacy finite-region fingerprint | `6dff1fec92b95e6b` | `6dff1fec92b95e6b` |

Regression source LF SHA-256:
`8e440bb5bfba497ae819e041f9dd401698e339e8d1c6595f9e3e1539ab0bc916`.
The fingerprint covers material/state-a/state-b/temperature tuples for Paste,
Slush, Brine, Oil, Smoke, Steam, Foam, Plant, Fungus and Mite over 192 ticks; it is
not a cross-catalogue physical-policy hash. Cooling controls cover all four thermal
phases, activity/core/chunk seams and negative coordinates, hot-source removal,
zero-state conversion, region pause/re-entry, solid masks, save/restore
continuation, worker parity, and finite dry Plant/Fungus growth budgets.

The first harness revision failed earlier on the missing-deadline diagnostic;
the refined control reports actual trajectory divergence first. A preliminary
`/usr/bin/time` invocation failed before compilation because that executable was
unavailable; Python subprocess timing was used for the recorded runs. Raw build
logs and executables remain external evidence artifacts, not tracked source.

## Remaining qualification

The integrated source requires the full normal/sanitized native tests, unchanged
default throughput gate and tail review, schema/native/policy parity, actual
Workbench scene observation, and the pinned Windows build plus extracted
portable evaluator execution. The owner evaluation remains Draft/HOLD until
those reports and the physical evaluation guide have been reviewed; this record
does not substitute local source checks for those outcomes.
