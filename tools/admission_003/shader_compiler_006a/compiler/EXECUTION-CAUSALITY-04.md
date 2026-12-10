# Actual cell-owner work removal and flattened Water count fast path

This review distinguishes two shader-source hypotheses using actual complete
programs emitted by the pinned Godot/ANGLE route. The program reader verifies
provider archives, committed observer inputs, naturally completed producer
processes, raw logs, whole DXBC containers and post-clock disassembly. It does
not substitute for original numerical qualification or steady frame controls.

## Cell-owner hashing moves out of both actual search loops

The cell-owner cohort in [run 48597037356](https://github.com/techrote/cybersand/actions/runs/48597037356)
uses source `65414409617a8613ce717cefe33894cb672570c7`. Provider artifact
`16434617167` has archive SHA256
`6914910e0ffd43267274d0f467d7a49e91c20351d1f0c7d35206974202f2b735`.
Independent custody replay verifies all 585 members and 43 committed inputs.
A separate steady-process join verifies all four scene processes, their 38
committed observer inputs, natural closure and raw logs. Each scene contains
the exact same B and candidate HLSL/whole-DXBC pair as the reviewed preflight.
This join grants no timing or numerical acceptance. Its receipt is
`reviews/cell-owner-steady-program-join.json`.

| Complete program | SHA256 |
| --- | --- |
| Candidate HLSL | `19ea6c1922a91f8bf2d57d4f7afbbafbc75b6d40839ec8184da81be970ec91b2` |
| Candidate whole DXBC | `30054fa76d4b458740d0cfedce5cfafa60dc2a5e7c657e3e0ee2014419392ce1` |
| Candidate assembly | `24b89d7919c0442b302e709d8b73d787a2adc4896d3e8f8f041718c057686d44` |

Published B executes three hash bodies in each inner iteration of the Plant
cell-field search and the shared building cell-field search. No executable
branch surrounds those hash bodies: the owner value is selected after its hash
has already been evaluated. Each search executes the original fixed 3×3 order.

The candidate has two hash bodies in each inner iteration and one owner hash
after the outer loop. The winning argument is carried through the same nearest
and second-nearest comparisons. The actual program therefore removes eight
owner-hash evaluations per executed cell-field search. This is an observed
change in the executable work, not a prediction from the shorter source.

| Actual structure | B | Candidate |
| --- | ---: | ---: |
| Hash `dp3` bodies per affected inner iteration | 3 | 2 |
| Owner-hash bodies after each affected outer loop | 0 | 1 |
| Square roots per affected inner iteration | 1 | 1 |
| Declared temporary registers | 25 | 26 |
| Whole-program static instructions | 19,386 | 19,411 |

The static instruction count rises because the surviving hash appears after
the loop and the winning argument/validity now require additional loop-entry
and loop-exit copies. The extra declared temporary is a material tradeoff to
measure; it does not establish physical register occupancy or an exact latency.
The third, unrelated distance loop already has two hash bodies per iteration
in B and remains unchanged. It is excluded from the claimed saving.

The complete record is `reviews/cell-owner-actual-execution.json`, SHA256
`2eaedd14676fb891a6166c79d2b15cd2094733a315c39728902416f251b3469f`.
It includes the exact loop intervals and post-search arithmetic. Numerical
replay is separate. This cohort uses the initial steady observer whose texture
inventory ran after warmup and drained the graphics queue. Its complete raw
vectors remain evidence, but they do not establish corrected sustained FPS.

## Water byte-shift retains both original divides

The byte-shift preflight in [run 48604079488](https://github.com/techrote/cybersand/actions/runs/48604079488)
uses source `969334abb9337fa6a57eea0b4a2c618217abc068`. Provider artifact
`16435771322` has archive SHA256
`112085359c06691cd4a33d8131e74b3b032a833ecaf798a362d72fe4f216c664`.
Independent custody replay verifies all 201 members and 46 committed inputs.

| Complete program | SHA256 |
| --- | --- |
| Candidate HLSL | `389bed91ec3d8fdfb2700cfee6cb8edba2143f599a4461a31098c878b49993ba` |
| Candidate whole DXBC | `c5cd2235d8df7001b6d8a747aa6160fe58a855f1646e27a0bdc533c4dac7fab5` |
| Candidate assembly | `cbeb28dbc9b910081d124ddacd46c6876350c52f451b0270f8b8d629af1afcaf` |

The exact source fast path computes `1 + (condition_byte >> 6)` for positive
byte inputs and retains the original expression for other signed integers.
Actual FXC lowering computes both expressions and uses `movc` to select the
result. Both original `udiv`-by-255 operations execute in their original
Water count regions, together with the original signed-division corrections.
There is no new branch between decoding the count and those divisions.

Each count region adds an upper-bound comparison, shift, increment and select.
The whole program consequently has 19,394 rather than 19,386 instructions, with
the same 25 declared temporaries. The source's expensive-work bypass is absent
from the actual executable. This is adverse causal evidence for the proposed
execution improvement; numerical equality alone cannot make it a corrective
selection. A later measured vector remains useful and must be reported as
observed, without treating eight extra static instructions as an exact runtime
prediction.

The complete record is `reviews/water-byte-shift-actual-execution.json`, SHA256
`617430637c24b0b55c23c999a3edabfed2ee7568f67088a62124d640e599d84e`.
The exact unbranched count regions are included. Original numerical controls,
natural application startup and corrected sustained timing remain separate
gates for any selected implementation.

The later corrected Water artifact `16434358397` has ZIP SHA256
`4abf6547ffe89f9b6abb3789b540c4811efd02cd3f8bf4d6a99819b02849c071`.
Independent replay verifies all 297 members and joins the actual steady programs
to the same preflight HLSL/whole-DXBC pair. All 512 positive intervals retain
the corrected callback-to-callback boundaries, their original order and all
outliers. The recomputed mean is 858.046 ms for B and 864.697 ms for the candidate
(+0.7751%); the medians are 857.538 and 863.650 ms (+0.7128%). Both candidate
block means exceed both baseline block means. This is a small adverse result
on this software-renderer component workload, consistent with the absent
divide bypass. It gives no basis to select the byte-shift representation.

`reviews/water-byte-shift-steady-48604079488.json`, SHA256
`eb9f4ef707ea0ef457b8307d73eaa0615d616846e9dedddbc8502877c980c02b`,
retains the actual program joins and independent interval/statistic replay.
The offline join tool now requires exact top-level collection names: this
combined artifact contains standalone `baseline`/`candidate` producers beside
`steady-water`. An initial generic top-level selection correctly refused the
standalone process schema; the explicit selection preserves that refusal and
does not infer that every top-level process is a steady observation.
