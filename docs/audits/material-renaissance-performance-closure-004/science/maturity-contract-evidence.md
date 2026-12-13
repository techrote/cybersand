# Retained-species development and the original maturity contract

This is source-linked investigation for MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004
on 3 December 2026. It records evidence and proposed experiments, not owner
approval or a change to any mandatory requirement.

## Exact evidence

The original `rested-cut-recovery-2048x1024` recipe seeds only the six retained
woody species, IDs 167–172, and Meadow Grass, ID 173. It contains **none of the
twelve appended M2 species, IDs 186–197**. The recipe is byte-identical in the
current original/control execution: SHA-256
`e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa`.
Its native author is the retained
[`seed_environment` implementation](https://github.com/techrote/cybersand/blob/867b31fcb3bee9a7b092e74641e30053fe1bb27a/native/bench/megaflora_scale.cpp).

The original M1 and expanded M2 observations are separately authenticated in the
[prior final-source scientific adjudication](https://github.com/techrote/cybersand/blob/b0a3dc0bf041b6fa5aeeda167fcbf8a46e24b4cd/docs/audits/material-renaissance-admission-closure-003/early-cut-scientific-adjudication.md):

| Executed biology | First inactive boundary | First complete zero-work update | Original intervention before 8,192 |
| --- | ---: | ---: | --- |
| M1 `19f98ffb` | 2,773 | 2,774 | Original guard passed at one/four workers |
| Unchanged expanded M2 control `867b31fc` | 8,293 | 8,294 | Original guard refused |
| Final selected optimization `58186571` | 8,293 | 8,294 | Original guard refused |

After update 8,191, the M2 control and optimized candidate have the same 16
active blocks and 61 moved cells. The original `active_blocks_after == 0`
guard correctly refuses a World that is still active. This is a precondition
failure; those refusals are not computational-budget timeouts. All original
outcomes remain failed under their original identities.

M2 deliberately changes developmental rules of retained species as well as
appending new identities. The
[M2 mission contract](https://github.com/techrote/cybersand/blob/867b31fcb3bee9a7b092e74641e30053fe1bb27a/docs/operations/megaflora/botanical-renaissance-mission.md)
describes larger trunks/crowns, the existing high byte of `state_a` as bounded
development, paid local cambium/foliage differentiation, and finite useful-packet
demand. These changes are executable in the
[M2 woody planner](https://github.com/techrote/cybersand/blob/867b31fcb3bee9a7b092e74641e30053fe1bb27a/native/include/cybersand/megaflora_woody.hpp)
and its
[native growth kernel](https://github.com/techrote/cybersand/blob/867b31fcb3bee9a7b092e74641e30053fe1bb27a/native/src/world_megaflora.inc).
The comparable
[M1 woody planner](https://github.com/techrote/cybersand/blob/19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d/native/include/cybersand/megaflora_woody.hpp)
uses the earlier bounded phase construction. Both source identities remain
available; neither is edited for this experiment.

## Inference and its limits

The later rest boundary is consistent with those intentional, protected changes
to the retained species' development. It cannot be attributed merely to twelve
additional species, because this fixture never seeds them. The exact M2 control
and optimized-candidate match also provides evidence against the selected
computational optimization introducing this maturity delay.

This is not an isolated causal attribution to one planner feature. The M1→M2
transition contains several morphology and transport changes. No ablation has
demonstrated that a particular cambium, root or packet rule alone accounts for
the 5,520-update difference in first zero-work rest. Changing biological laws
to force the old deadline would change the protected ecosystem, not correct an
identified optimization defect.

The original fixture's purpose was to damage an already resting landscape and
observe the response. Its chosen time was empirically sufficient for M1. An
expanded ecosystem can preserve that scientific purpose through a separately
adjudicated observed-rest intervention, while the original fixed-time failure
remains part of the record.

## Executable investigation and proposed decision boundary

The independently checked seed population is reproduced from an actual original
receipt, not a reconstructed illustration:

```sh
python3 - ACTUAL_ORIGINAL_RECEIPT/seed-recipe.rects <<'PY'
from collections import Counter
from pathlib import Path
import hashlib, json, sys
raw = Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(raw).hexdigest() == 'e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa'
rows = [list(map(int, line.split())) for line in raw.decode().splitlines()]
assert rows[0] == [2048, 1024, len(rows) - 1]
population = Counter()
for x, y, width, height, material in rows[1:]:
    if 167 <= material <= 197:
        population[material] += width * height
assert set(population) == set(range(167, 174))
print(json.dumps(dict(sorted(population.items())), indent=2))
PY
```

[The new executable protocols](../../../../tools/megaflora_performance/recovery-protocols.md)
retain the historical run unchanged, separately observe 256 consecutive complete
zero-visit/zero-active-block updates with stable stored state, and compare both
the fixed final tick and a full 8,193-update post-damage duration. At the prior
observed cut before 8,550, the latter ends at 16,742 rather than 16,384. This
restores all 358 otherwise missing post-mutation observations.

No successor is authoritative at this registration checkpoint. A concrete owner
adjudication must cite the actual completed A/B/C results, disclose the observed
maturity criterion, exact cut and final tick, and retain the independent ordinary
material, largest-control, source-publication and physical acceptance gates.

## Executed developmental A/B/C observation

The first complete local observation executed unchanged M2 control
`867b31fcb3bee9a7b092e74641e30053fe1bb27a` and candidate
`58186571629d0eba0cd9616b14b04b60921c77a5` with **one native worker** on the
shared Intel Xeon Platinum 8573C host, process affinity 6–8. It is a developmental
subset, not final-source AMD or complete one/four-worker qualification.

The native observer and execution controller were frozen at
`c8e45abc6e55e59b5acc6cc9c191ee47cb5f534c`. The independent reader was strengthened
while those native processes ran; the actual reader is recorded by SHA-256
`f7ad111395afc4b2c987ae5be92b1ee34acae5b079eb4e8c0506d12c7116ed5c`
in the resulting summary. This reader belongs to `5c1f991f`; it is not relabelled
as the original observer. Final hosted qualification must freeze the complete
apparatus and candidate source together and execute workers one and four.

| Protocol | Actual control and candidate outcome | Post-damage updates |
| --- | --- | ---: |
| A: original fixed time | Both original executables naturally exit 1 after 8,191; the original guard refuses before 8,192 and no damage occurs | None |
| B: maturity conditioned, fixed endpoint | Both admit stable stored tuples over quiet updates 8,294–8,549, cut before 8,550 and complete update 16,384 | 7,835 |
| C: maturity conditioned, matched duration | Both make the same cut before 8,550 and complete update 16,742 | 8,193 |

The independent reader verifies **42 decompressed literal `.cells`/`.cyps`
pairs**, complete source-matched work rows, every erased-site transition and
all positional totals. Both C runs reproduce B's complete prefix. Their extra
358 updates are scheduler quiet and leave the stored tuples unchanged. Thus the
missing recovery opportunity is corrected in C without changing the observed
endpoint in this fixture; the shorter B duration is still reported accurately.

Both successors remove 2,670 botanical cells. At both endpoints, 2,010 erased
coordinates are occupied by flora, 1,827 by the same material and tissue role.
There are 2,069 observed arrivals, 59 later departures and 2,069 distinct erased
sites ever occupied. The final native activity is at update 9,241; C then has
7,501 consecutive quiet updates. These are actual positional and scheduler
observations, not organism lineage or complete regeneration.

Independent dense inspection finds 130,711 botanical cells before damage and
58,255 at the endpoint. There are 636 new botanical positions outside the
pre-cut geometry, while 73,092 original botanical positions are empty of flora
at the endpoint. All 58,255 current botanical cells, including the 2,010
reoccupied sites, have an encoded parent chain reaching an Anchor; no current
missing-parent or cycle is found. This does not assert environmental anchor
support or uninterrupted survival of a structure.

The cut removes exactly 10,900 stored nutrient credits. Subsequently the total
credited potential falls by 125,142, with independently read soil potential
unchanged. Those interval balances retain the original finite-resource laws;
they do not establish a reconciled per-birth debit or lineage ledger.

The raw local evidence directory is `science-recovery-004-first`; its
`report.json` is SHA-256
`a53b2325887d12b9b5fd375252ff63111ed18f6aa21e513dc8985783193dac00`
and `summary.json` is SHA-256
`62a9cae97f8c8c828d2c33172d1ec85144cdf89fa4987ba7ed9f2d189a6140ea`.
The summary disposition is `PASS-SUPPLEMENT-ORIGINAL-FAILURES-RETAINED`, with
`required_worker_population_complete: false`. Original mandatory failures are
unchanged. Archive custody and final-source renewal remain outstanding here.

## Proposed owner decision after final-source renewal

The recommended scientific replacement is the **matched post-damage protocol**,
conditional on its complete final-source one/four-worker qualification. It
requires the first admitted sustained-rest state, stable stored geometry,
nutrients and support fields, the unchanged damage rectangle and a complete
8,193-update observation after intervention. For this fixture that means cut
before 8,550 and final update 16,742; actual boundaries must remain measured.

Accepting that proposal would replace the historical fixed cut as a maturity
precondition for this fixture. It would not retroactively pass either historical
failure, loosen a computational allowance, establish full forest recovery, or
waive ordinary-material, largest-control, publication or physical-owner gates.
Rejecting it leaves the original mandatory deadline in force and admission on
HOLD. Any change to protected biological development to meet that deadline would
require a separate explicit decision; the present exact-source evidence does not
identify a computational optimization defect responsible for the later rest.

No owner decision has been requested or granted by these receipts.
