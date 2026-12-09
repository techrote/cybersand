# Historical spill and default-off fingerprints: causal decision at P

**The two historical spill fingerprint failures and the 24 dated default-off comparisons are caused by a changed global liquid-policy identity. The original tests remain failed, and no acceptance contract has been changed.** Independent historical-source replay found no other difference in the complete physical-hash byte stream, state or content at any of the 5,296 paired states in the sixteen spill configurations. A separate replay of all 48 original default-off processes establishes the same cause at all 72 original paired checkpoints.

This record binds candidate P, commit `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. It does not grant admission to a later source. The authoritative machine-readable decision is `evidence/native-science/scientific-spill-decision.json` in the COMPLETION-004 recovery archive. Raw observations, source manifests, build commands and independently retained witnesses are under `evidence/native-science/trajectory/`.

## Original assertions and their source domains

The unchanged [original spill fixture at P](https://github.com/techrote/cybersand/blob/4ef3b80abec9ffb29186467ba11258abb538ef3b/native/tests/test_wave_spill.cpp) contains two failing test functions:

| Original assertion | Source that established its expected identity | Complete replay |
|---|---|---|
| `disabled_spill_reproduces_the_base_law` | `c7386cfb33721e9294d0ec82bbeed9b97bd12414`, tree `21c32fc8af29df910669851def0f560a3caf61c4` | Three 300×300 Water/Wall scenes; substeps 1 and 3; workers 1 and 4; ticks 0–400; 12 configurations and 4,812 states |
| `stream_draw_zero_is_the_earlier_spill_world` | `68e0db19531b1b699e99a7fd564d0dc632c0e6c8`, tree `45fd55c334593d00ecb403bf0151c1ada0f9e8d6` | 384×320 Water/Wall scene; ballistic off/on; stream share 0/64; four workers; ticks 0–120; four configurations and 484 states |

The first pins were introduced by `751c1a951a8f76c397dd3f903f378208119d29f1`; the second by `d07f24c89b88a95803602d4187bd71e7f8933ec6`. Their source comments explicitly name the historical native implementations. All sixteen exact expected physical identities and observed terminal state/content identities are retained in the machine-readable decision. The original fixture SHA256 remains `d354b7430d9cf492b02443f467cee3cbb2e5fc2b656f73855a09e168d8c32deb`.

The original generating executable and compiler digest were not recovered. These are native `World` fingerprints; no Godot renderer or display driver participates. Fresh exact-source builds under GCC 14.2.0 reproduce all sixteen historical physical pins. Their executable hashes and complete commands are recorded independently. That reproduction is additional causal evidence, not a retroactive assertion about the unrecovered original binary.

## Why catalogue growth changes this fingerprint

The [immutable policy implementation](https://github.com/techrote/cybersand/blob/4ef3b80abec9ffb29186467ba11258abb538ef3b/native/include/cybersand/liquid_solver_policy.hpp) hashes a canonical domain, version, catalogue digest, capability-matrix digest, every default liquid assignment, variant and parameter block. The same header SHA256, `c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e`, is present at both historical sources and every source below. The encoding algorithm did not change.

The catalogue is generated from the material definitions, interaction definitions and capability matrix. The following intentional material and botanical additions changed those inputs. Independent Python encoding of each exact Git header reproduces the resulting policy identities:

| Source | Material descriptors | Default liquid assignments | Policy SHA256 |
|---|---:|---:|---|
| Historical sources and accepted predecessor `2e8d81dd9510657e537e52a6e9e493e9576bf89c` | 132 | 11 | `4b7922ad7badb443556d82ea0c624c259da7b75e85f92f87cdab216f95cab53a` |
| MATERIAL-RENAISSANCE-001 `9c7a8743b9ac33cd1b11d2c5e83f9da49954ad55` | 161 | 15 | `0c2542a6f3544a6a1edd4874eeccabb6978e80ab136b6791d65e4c8f54a21a31` |
| MATERIAL-RENAISSANCE-002 `c402baed7b7dabb1f0d249ac7105fac22932b623` | 167 | 16 | `c5bf97621f02818a380f04cf87bfe124a6a8387bcdccbcfedd0216e7dcee1fa2` |
| MEGAFLORA-001 `672338a4fdf7f39b66c08c00cff796dc06759fa8` | 186 | 16 | `4ebc54334df76278f2080004b76db7e11f99f6aae5c4eee832168645c637d09a` |
| Botanical families `7c5b8a51a68f9f61a3cac3057ac9f7a9df1233e5` and P | 198 | 16 | `a278664c10302a61f6b564344ef36e085a8ccdc77e4907e40629d9af4e9cccb8` |

`reconstruct_policy_identity.py` reproduces this table directly from Git. The evidence file `trajectory/policy-source-ancestry.json` preserves every canonical byte, input digest, assignment, source and tree.

The policy digest belongs in the full physical identity because it binds the solver contract and catalogue under which future evolution is interpreted. It is also the authority used to reject stale policy envelopes. A Water-only scene can have identical physical evolution while its complete source-domain fingerprint differs because the binary contains additional material and policy capabilities. Removing that digest or substituting an older catalogue identity in production would misdescribe the running world. The [physical hash implementation](https://github.com/techrote/cybersand/blob/4ef3b80abec9ffb29186467ba11258abb538ef3b/native/src/world_pressure.inc) explicitly includes `config_.liquid_solver_policy.policy_hash()`.

## Discriminating replay and first divergence

The additive observer exports exact native sources for P and both historical implementations. Instrumentation in those private exports observes only the existing serial hash byte writer and the start/end of the explicit policy field. Repository production files, live policy objects, simulation calls, golden hashes and original predicates remain unchanged.

At every tick, the observer requires the ordinary production physical hash, the serial per-byte oracle and an independently reconstructed FNV over the captured byte stream to agree. This also checks the current optimized hash evaluator against its serial oracle. It records SHA256 for the complete stream and both segments surrounding the policy field. A separate copied byte vector then substitutes the historical policy digest solely to diagnose causality. No live `World` is mutated.

All 5,296 historical/current pairs match outside the explicit policy field, including the complete per-tick state and content identities. All sixteen historical builds reproduce the original physical pins. P reproduces **zero of sixteen actual physical pins**, while the diagnostic copied-byte projection reconstructs **sixteen of sixteen**. The distinction is preserved in every terminal row.

The first differing field is the global policy digest at tick zero, before simulation. All 32 bytes differ for these two digests. Its byte position is marked from the actual writer and varies with preceding optional region and ballistic fields: the retained witnesses use half-open ranges `[5958,5990)`, `[5966,5998)`, `[5990,6022)` and `[6022,6054)`. No comparison assumes one global fixed offset.

Thirty-two initial/final historical/current pairs are retained as 64 complete raw byte streams. Independent Python reconstruction verifies their full FNV values; direct comparison proves that every byte outside the marked policy field is identical. Thirty-two deliberately changed bytes immediately before or after that field are rejected. Separate custody adversaries reject changed executables, changed source headers, extraneous compilation headers, reused export destinations, wrong historical families, rehashed but unregistered case names and altered raw witnesses.

The complete physical-hash stream covers its existing tick/epoch/region prelude, physics and transport configuration, occupied masks, cells and liquid side fields, scheduling/activity state, Wave wake/quiet/clean/dry metadata, flux/weights/meta, Wave round and spill configuration, plus ballistic parcels and ledgers when enabled. Independent outputs also include Water quantities, moved units and body contact/impulse counters. These sixteen Water/Wall scenes do not establish new body-collision coverage, and this result does not claim that every private implementation field belongs to the original physical hash.

The qualification specialist independently joined 261 exported source files to exact Git blobs, reviewed both instrumentation frontiers, authenticated three build identities and four run identities, and independently compared all 5,296 ordered pairs and 64 raw files. Their report is `evidence/qualification/reviews/scientific-independent-review-P.json`. The first historical-base run preceded a subsequently added prelaunch seal; its unchanged executable and complete source/observer inputs were independently joined afterward without changing its original receipt. The other three runs have explicit prelaunch seals.

## Separate dated default-off comparison

The original [default-off driver](https://github.com/techrote/cybersand/blob/4ef3b80abec9ffb29186467ba11258abb538ef3b/native/bench/wave_default_off_pair.cpp) compares accepted historical source `018bd09503d7f079ddac52e225c2f7daf8d678bf`, tree `dd4eed8f95cfe21197a98fdc7ef663bee873dc94`, against P. Its [original reader](https://github.com/techrote/cybersand/blob/4ef3b80abec9ffb29186467ba11258abb538ef3b/tools/wave_mt/run_default_off_pair.py) first compares `policy_hash`, then compares the protected `start`, `warm` and `final` checkpoint fields. The retained run [48196970945, attempt 1](https://github.com/techrote/cybersand/actions/runs/48196970945), job `147939192408`, artifact `16234827446`, reports 24 failed pairs because the first policy comparison fails. That early rejection alone did not establish whether later fields matched.

The complete unchanged population is:

| Scene | Size | Workers | Warm ticks | Measured ticks | Repeats | Paired processes |
|---|---:|---|---:|---:|---:|---:|
| Dam | 256×256 | 1 and 4 | 30 | 180 | 3 | 12 |
| Dam | 1024×1024 | 1 and 4 | 30 | 180 | 3 | 12 |
| Sparse | 2048×2048 | 1 and 4 | 30 | 180 | 3 | 12 |
| Idle | 2048×2048 | 1 and 4 | 240 | 180 | 3 | 12 |

Independent custody review authenticates the original archive SHA256 `7089a4592d4d4b926f1612a60a541a289773cc022cd12b065364aa499149cbeb`, all 161 extracted members, both GCC 13.3 executables, all 48 natural zero-exit process records, the complete alternating arm order and all 8,640 recorded timing samples. Both arms' source inputs are unchanged before and after execution. Direct recursive comparison finds exactly four differing fields per pair: the policy digest and the physical hash at each of the three checkpoints. All remaining protected fields, complete nested quantity ledgers, visited/moved/scheduled work totals, state identities, chunk counts and resident-cell bytes are identical.

The additional diagnostic exports both exact native sources and injects read-only byte capture immediately after the original physical-hash checkpoint call. The original driver, scene construction, complete warm/measured tick windows and alternating population are preserved. It captures the original serial writer, checks production hash equals serial hash equals independently reconstructed FNV, and performs policy substitution only in a copied byte vector. Every one of the 48 new GCC 14.2 process results reproduces the retained GCC 13.3 protected fields, including the actual physical hashes of its own source arm.

All 72 paired checkpoint streams are identical outside the explicitly marked 32-byte policy field. The complete copied-policy stream matches the historical stream. Repeat zero retains all 24 paired checkpoints as 48 raw files totaling 817,758,260 bytes. The rendering specialist independently reconstructed every source export and bounded instrumentation change, checked the original registration/order, then used a separate source-free FNV reader to verify every raw physical fingerprint. Direct byte comparison confirms equality outside the policy field in every retained pair. This population's marked interval is `[5958,5990)`; the spill population above retains its other valid intervals.

This proves the cause at **all three checkpoints registered by this separate original comparison**. It does not claim intervening per-tick physical streams, which the original driver does not record. Repeats one and two retain complete stream digests and all original protected fields; repeat zero additionally retains every raw byte. Diagnostic capture occurs outside the original measured tick loops, but its time and memory still confer no production-performance credit. Compiler binaries were hashed in an explicitly post-build receipt; that does not retroactively assert a prebuild binary seal.

The existing workflow scopes this dated accepted-main comparison to explicit dispatch or non-Draft PR 618/631. It is not an automatically registered PR 966 job. The current owner mandate explicitly requires causal closure, so this record addresses the complete population without waiving it. Original status remains **24/24 paired comparisons FAIL**. The exact affected equalities are 24 policy comparisons plus 72 checkpoint physical-hash comparisons; the original early-exit reader reported 24 failures, not 96. Every baseline/current identity is enumerated in `scientific-spill-decision.json`. Evidence and independent reviews are retained under `default-off-pair/` and `independent-reviews/` in the scientific packet.

## Original failures remain retained

The six original D/E controls are preserved at run [48102245819, attempt 1](https://github.com/techrote/cybersand/actions/runs/48102245819). P's additional original population is preserved at run [48197430635, attempt 1](https://github.com/techrote/cybersand/actions/runs/48197430635). Each executed all 47 registered tests naturally under pinned GCC 13.3 and returned the same two failures. They remain **45/47 FAIL**, and the failed original aggregate remains failed.

| Source | Mode | Original artifact | Natural execution seconds | Result |
|---|---|---:|---:|---|
| D `36edf675dbf1bc40699ca1bad50b011d1daefaab` | Normal | 16187871099 | 91.571 | 45/47 FAIL |
| D | ASan/UBSan | 16186228897 | 416.483 | 45/47 FAIL |
| D | TSan | 16188151982 | 658.861 | 45/47 FAIL |
| E `c877383205797aab4408250f6c942867d93e702b` | Normal | 16188160339 | 95.988 | 45/47 FAIL |
| E | ASan/UBSan | 16188462966 | 540.546 | 45/47 FAIL |
| E | TSan | 16186848922 | 663.832 | 45/47 FAIL |
| P | Normal | 16236240135 | 121.077 | 45/47 FAIL |
| P | ASan/UBSan | 16235663425 | 513.410 | 45/47 FAIL |
| P | TSan | 16235762340 | 662.348 | 45/47 FAIL |

The original D/E receipts and independent readback are in `evidence/native-science/original-six-spill/`; the original P readback is in `evidence/native-science/current-P-records/`. Their source trees, job IDs, attempt, compiler, hashes and failed assertions are retained, including all nine original archives and raw compiler/test logs. New GCC 14.2 diagnostic runs are separate populations. Their observer-heavy timings establish no production-performance improvement and do not replace any GCC 13 acceptance run. The separate dated default-off original archive, binaries, records and 24 failed comparisons are retained without alteration.

## Concrete owner decision, not implemented

There is no demonstrated simulation defect to correct in the sixteen complete spill trajectories or at the 72 registered default-off checkpoints. The historical expected fingerprints remain valid for their original catalogue domains. Treating those complete hashes as unconditional identities after catalogue expansion creates the mismatch.

The smallest proposed acceptance change is an explicit owner authorization to qualify exactly these source-domain comparisons:

- `disabled_spill_reproduces_the_base_law`: its twelve original terminal physical pins, with all twelve complete tick trajectories independently replayed.
- `stream_draw_zero_is_the_earlier_spill_world`: its four original terminal physical pins, with all four complete tick trajectories independently replayed.
- The dated `compare_pair` policy equality in each of its 24 original configurations, and each configuration's three `checkpoints.{start,warm,final}.physical_hash` equalities: all 96 identities are explicitly enumerated, with complete physical-byte causality at the original 72 checkpoints.

The proposal preserves every historical golden, original process and failed result. It requires exact historical-source reproduction, full causal proof at the original recorded resolution and continued equality of every other original protected field. The P assertions would remain recorded as causally explained source-identity failures, while the owner could explicitly accept this evidence as closure of this bounded historical-domain obligation. All other current-source scientific and application checks remain required. This is a deliberate applicability decision, not a literal 47/47 pass, a successful dated pair, a successful original aggregate or a waiver for other scenes, fields or future sources.

No such authorization is assumed or applied here. No golden was replaced, no tolerance widened, no physical field removed, no production policy normalized, and no original failure converted to success. Under the current mandate, the scientific acceptance gate remains on HOLD until the owner explicitly decides this narrow contract question. Independent rendering, application, publication and physical-owner obligations continue in parallel.

## Reproduction

Run the following from a repository containing the three pinned source commits. Use a fresh evidence destination. The source export is bounded to native source/header inputs; each build and each trajectory runs sequentially.

```bash
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py export --repo . --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py build --arm base --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py build --arm stream --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py build --arm P --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py run --arm base --family base --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py run --arm P --family base --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py run --arm stream --family stream --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py run --arm P --family stream --output /absolute/evidence
python3 tools/admission_003/completion_004/science/run_spill_policy_trajectory.py compare --output /absolute/evidence
python3 tools/admission_003/completion_004/science/verify_observer_custody.py --evidence /absolute/evidence --output /absolute/evidence/custody-adversaries.json
python3 tools/admission_003/completion_004/science/reconstruct_policy_identity.py --repo . --output /absolute/evidence/policy-source-ancestry.json
```

For the separate default-off replay, preserve the extracted authenticated original artifact at `/absolute/original-default-off`, then use a fresh diagnostic destination:

```bash
python3 tools/admission_003/completion_004/science/run_default_off_causal.py prepare --repo . --output /absolute/default-off
python3 tools/admission_003/completion_004/science/run_default_off_causal.py build --arm baseline --output /absolute/default-off
python3 tools/admission_003/completion_004/science/run_default_off_causal.py build --arm candidate --output /absolute/default-off
python3 tools/admission_003/completion_004/science/run_default_off_causal.py run --output /absolute/default-off --original /absolute/original-default-off
python3 tools/admission_003/completion_004/science/run_default_off_causal.py compare --output /absolute/default-off --original /absolute/original-default-off
```

The diagnostics use their own bounded execution guard. They do not change any original test deadline, compilation pin, fixture population or admission predicate.
