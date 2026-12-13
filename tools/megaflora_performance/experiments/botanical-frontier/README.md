# Botanical no-op frontier: retained experiments and selected candidate

The three retained patches are independent, default-off experiments against exact
A5+B1 control `85fcad8363c90688d9049eb90000575bf8e6ecbc`. Their explicit cache-on
builds avoid repeated eligible no-op kernel calls without changing the biological
model, activity schedule, persistent cells or physical snapshots. Apply only one
version patch to the control, not the version patches in sequence. The separate
`v3-default-enable.patch` applies after `v3.patch` and records the adoption header
change without modifying a workload or native kernel body.

The subsequent adoption checkpoint `ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff`
enables reviewed v3 consistently from `world.hpp`, with explicit
`CYBERSAND_DISABLE_BOTANICAL_NOOP_CACHE` control opt-out. It rejects conflicting
defines; optional census and verification remain off. It is a fresh qualification
candidate. Hosted gates, Windows application qualification and physical owner
acceptance remain the principal pull request's responsibility.

The complete default is undergoing fresh full qualification at public source
`359ef65a8f754528cda3207ade903454ec6f436c`, Actions run `46850251237`.
Results below remain attributed to their original exact sources; no earlier
qualification result is transferred to that complete application candidate.

## Sources and adverse evidence

| Variant | Mechanism | Development finding |
| --- | --- | --- |
| V1 | Byte certificates and conservative radius-one invalidation | **87.37%** ordinary heavy-growth retention. Rejected in this form. |
| V2, `14917fceee4723c15df41fa75d786d5ac983616b` | Never-populated World/chunk filters; no ordinary flag writes; all-source publication before invalidation | **95.07%** ordinary-liquid sample is borderline and insufficient for selection. |
| V3, `ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7` | Botanical-only write wrapper; essential job boolean; optional census; fail-closed overflow | Fresh independent exact/oracle and ordinary sensitivity observations; separately attributed. |

GCC 14.2/C++20/O2, shared AMD EPYC 9V74 host. All below are full stated ABBA
windows, with one worker on CPU 8 or four workers on CPUs 4–7. Ratio is median control native time divided by
candidate time; ordinary windows have 32 warmup and 128 measured ticks.

| Variant | Ordinary liquid | Ordinary heavy growth | Fungal 512², 8,192 ticks | Forest 512², 32,768 ticks |
| --- | ---: | ---: | ---: | ---: |
| V1 | 1.0206 | **0.8737** | 1.8150 | 1.6380 |
| V2 | **0.9507** | 1.1098 | 1.4850 | 1.4715 |
| V3, w1 | Independent sequence below | Independent sequence below | 1.8155 | 1.5764 |
| V3, w4 | Independent sequence below | Independent sequence below | 1.8273 | 1.5432 |

V3's forest controls took 79.44/57.26 native seconds, versus 46.67/40.05 candidate
seconds. A 2.106-second control tick and candidate tails up to 129.68 ms remain in
the raw data. No exact hardware cause is established. Per-run active/rest p50,
p95, p99, worst and totals are retained; these cloud tails do not establish owner
responsiveness. Every original w1/w4 per-tick semantic field and rich snapshot
field matches except declared memory estimates. Full physical/save equality is
independently tested; the scale content hash alone is not sufficient evidence.

Specialist C's separate v3 ordinary ABBA/BAAB has 48 windows on CPUs 4–7 after its
correctness jobs finished. All six equal-work groups exceed 95%: sparse rest
w1/w4 111.46%/102.05%; active liquids 102.51%/113.56%; heavy growth 96.82%/108.98%.
These are local sensitivity observations, not the registered hosted gate.

## Qualification, costs and limits

V2 and v3 each have their own independent full literal-on-hit oracle pass:
40 source comparisons and 60 worker comparisons. Each has its own ASan/UBSan
quick oracle pass of 16 source and 16 worker comparisons with LeakSanitizer
disabled. Local verified/plain v1/v2/v3 modes pass the 15,924-assertion epoch/edit/
restore fixture and 1,544-assertion species suite. Exact epoch trace SHA-256:
`626ba12797499327efb9442b002b151ead3065ae090dc9f4273413c1f79f6626`.
V3 plain species stdout reports three useful workers versus four in the earlier
oracle run; every other output byte matches. That runtime participation field
is retained. No result is silently transferred between source versions.

B's additional v2 ASan/UBSan epoch oracle passed 15,924 assertions with exact trace
and empty stderr. Its earlier LeakSanitizer-on run refused under the host ptrace
restriction at shutdown; the incomplete trace is retained. LeakSanitizer remains
unqualified. Windows and physical owner execution are separate requirements.

The [design/publication review](design-review.md) explains eligibility, same-job
veto, phase order, direct edit/mask/Wave hooks, thread ownership and future limits.
Every resident ordinary or halo chunk allocates one disposable byte per cell,
separate from eight-byte cells and absent from saves: 8 MiB for 8,388,608 resident
cells; 32 MiB of flags at the scale fixture's 2,048-chunk cap. Full measured
reservation growth is 33,685,504 bytes including headers and reserved jobs.
These are native estimates, not RSS or presentation memory.

The unchanged independent residency/lifetime fixture also passes 37 assertions
for both control and adopted default. It constructs all 128 admitted chunks,
including optional temperature and arrival arrays, with 1/4/32 workers. An
independent requested-allocation counter remains below the reported reservation;
the candidate's additional 2,109,440 allocated bytes are fully included, with the
same remaining reservation margin as the control. This is an allocation-bound
and lifetime check, not a 32-worker throughput claim or full Workbench acceptance.

The optional cache census records 131,258,437 avoided forest kernel calls, alongside
89,023,679 certifications and 255,338,698 cleared slots. It observed 1.0894 times
plain native time in its retained fungal ABBA and stays outside acceptance.
Native visits still include cache checks; cleared slots include already-zero
slots and are not biological wake counts. Default-off GCC `world.o` for v2/v3
is byte-identical to A5+B1; adoption equivalence has its own receipt.

## Reproduction and original data

The local frozen hashes above identify the original receipts; a public clone
does not need those local Git objects. The principal published these immutable
aliases with **identical complete native Git trees**. Documentation, overall
repository trees and commit IDs differ; only native identity is equated.

| Experiment | Public native alias |
| --- | --- |
| V2 | `26ba0c255afd4d41de4c2cb9d94543e49ad6e3c1` |
| V3 | `fcfc1a3df22c7b8f60a557648a6cac9903fe664b` |
| Adopted default | `6e4b6d7560f1cb7c8ed12b6de5558b8530e08cab` |

`source-identities.json` binds each public alias to its local frozen commit,
complete native Git tree, timing defines and all 102 compiled input SHA-256s.
Fetch a public alias into an isolated checkout, then validate it with
`verify_inputs.py CHECKOUT --variant adopted_default` (or `v2`/`v3`). This checks
actual files and the complete native Git tree. Alternatively, apply a retained
variant patch to the public control; patch hashes are recorded. The separate
default-enabling patch preserves reproduction of the original v3 measurements
with their original explicit cache define.

`docs/operations/megaflora/evidence/performance-native/botanical-frontier-development.json`
binds source, patch, input, binary, observation and raw-container hashes. Adjacent
`botanical-frontier-raw.json.gz` retains original tick CSVs, recipes, summaries,
snapshots, exact cell/physical-save/PPM payloads, traces and commands. Duplicate
payloads are stored by SHA-256 while retaining every original path.

```sh
python tools/megaflora_performance/experiments/botanical-frontier/restore_raw.py \
  docs/operations/megaflora/evidence/performance-native/botanical-frontier-raw.json.gz \
  build/restored-frontier-evidence
```

For developer reproduction, apply one patch to the exact control and compile all
native sources and the unchanged scale driver with `-std=c++20 -O2 -pthread`
and `-DCYBERSAND_BOTANICAL_NOOP_CACHE`. Recorded full commands are in the archive.
`CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE` reruns the literal kernel at every hit;
use it for correctness, never timing. `CYBERSAND_BOTANICAL_NOOP_CENSUS` and the
standalone `cache_census.cpp` are separate diagnostic apparatus. Cache/census/
profile defines affect private layouts and must be consistent across the native
library and callers. These are engineering instructions, not owner launch needs.
