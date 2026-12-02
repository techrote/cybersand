# Exact original-request replays

Status: **Draft/HOLD. No physical owner acceptance.**

This is additive evidence after the complete [42d historical disposition ledger](HISTORICAL-DISPOSITIONS-42D.md).
The original 1,542 executions, including their 200 FAIL, DEGRADED and CONTROL_INVALID
rows, remain unchanged. A related 32-body success did not close the original
two-body cold-input requests. These replays use the recovered original request
settings and match the original repetition as well as the physical scope.

## Linux cold-input requests

On 2 December 2026, application and laboratory source
`19fa9fea7d3d6ad30c380157bdc0a0e5d49ce577` completed all eight Linux requests:

| Adapter | Original case | Requested bodies | Steps | Seed | Repetitions | Fresh result |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| direct | `input_cold_direct_custom_central` | 2 | 8 | 1701 | 0, 1 | 2 PASS |
| direct | `input_cold_direct_custom_offset` | 2 | 8 | 1701 | 0, 1 | 2 PASS |
| direct | `input_cold_direct_custom_force` | 2 | 8 | 1701 | 0, 1 | 2 PASS |
| owned | `input_cold_owned_custom_central` | 2 | 8 | 1701 | 0, 1 | 2 PASS |

All use capacity 4,096, zero warmup, the unchanged fixture and case oracle, and
exact original Linux Godot bytes. The independent reader authenticated both
original #854 cold campaign ZIPs, validated the new campaign custody, and
recomputed **544 motion checks**. All eight original Linux FAIL rows have a
matched fresh PASS. The original FAILs remain present in the immutable prior
ledger and in each additive row. This local result does not qualify Windows.

The selected hosted backend/native build source for both libraries is
`8ff43e35fb03c53ec469dced2e7cd9b66a006e41`. Runtime hashes are:

| Runtime | SHA-256 |
| --- | --- |
| Godot 4.7 Linux | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Production Rapier Linux | `e6649698c9be4d1f137026b83244c7527e9671150fc95c06f8853f3d75724778` |
| Production native Linux | `dec571b820bdb921c879e4936e58df041307b05745d9ce9b3c30f1692ec5103c` |

Raw campaign directories are
`qualification-evidence/original-cold-replay-linux-direct-v1` and
`qualification-evidence/original-cold-replay-linux-owned-v1`.
The independent report is
`qualification-evidence/original-cold-replay-linux-independent-v1.json`.
Each contains exact identities, plans, requests, receipts, sampled state,
process outputs and evaluations. The committed
[`original_cold_replay_linux.json`](original_cold_replay_linux.json) is the
additive independent report; it identifies the previous ledger by hash.

## Reproduction and claim boundary

Use `run_candidate_adversarial.py` with the admitted source-exact backend/native
build manifests and pinned Godot. Common arguments are:

```text
--suite smoke --bodies 2 --capacity 4096 --seed 1701 --steps 8 --repeat 2
```

Direct cases are
`input_cold_direct_custom_central,input_cold_direct_custom_offset,input_cold_direct_custom_force`.
The owned case is `input_cold_owned_custom_central`. Keep separate output paths
and retain every original result, including any failed replay.

`audit_original_replay.py --originals ORIGINAL_ARCHIVES_PARENT --campaign DIRECT
--campaign OWNED --expected-source EXACT_SOURCE --output FRESH_REPORT` reopens
the pinned original archives and appends matched evidence. It refuses altered
original verdicts, receipt hashes, configurations and ambiguous repeated fresh
requests. A different repetition, population, seed, duration, fixture, oracle or
engine cannot close an original execution scope. Its synthetic controls exercise
forged PASS, altered original receipts, altered populations, wrong repetitions
and wrong engine bytes; they are evidence-reader tests, not physical executions.

At this checkpoint the eight Windows cold failures and the remaining higher
population service scopes are still unexecuted at their exact original settings.
The complete prior ledger's other dispositions are preserved. Hosted supplemental
campaigns will be linked separately when their original artifacts are available.
