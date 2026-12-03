# Frozen-source admission and capture handover

This review binds to cumulative source **20f7486413eae49c62dc81b59a6f006b1daac6d9**, tree **74898038a0b34ea35bcd360a22a75b5c8103fe8f**. It records independently inspected focused execution and source contracts. It does not declare complete application qualification or physical owner acceptance.

## Selected implementation and identity boundaries

The selected addition to the history-preserving #815/#800 union is one-pass, count-verified actual prepared-payload capture. The authoritative World writer, ordered scalar installation, persistent cells and live simulation source remain the union's literal implementation. The two production header changes are documented in [admission.md](admission.md) and [admission-qualified.json](admission-qualified.json); bulk writer extraction remains excluded.

Successful prepared application admission follows microscenario_host.gd through prepare_liquid_world / prepare_liquid_level, PreparedWorldBuilder::prepare, and capture_prepared_native_payload. Actual successful prepared admissions therefore exercise the selected helper.

| Boundary | Preserved evidence and refusal rule |
|---|---|
| Prepared payload | Scan every actual stored cell in the finite domain with the established predicate and byte order. Independently count actual canonical cells, reject a mismatch with immutable setup count, then compare the actual digest with immutable prepared payload identity. |
| Full candidate physical identity | After configuration and masks, unchanged generic capture_native_facts obtains actual metadata and the full physical-state fingerprint. This remains separate from payload SHA-256. |
| Retained World | Preparation records the actual retained fingerprint; a revision or caller hash does not replace it. |
| Final native commit | Recheck healthy boundaries, generation/revision, and the actual retained physical hash before swap. One-use tokens retire on refusal as well as success. |
| Physical/body custody | Body/mask inputs have separate dependency identity because those masks are deliberately excluded from the physical fingerprint. Worker token, serial, epoch, instance, command and body checks remain required. |
| Publication | Accepted receipt and committed actual native physical identity must match prepared publication; diagnostics cannot become authority. |

The [capture helper](https://github.com/techrote/cybersand/blob/20f7486413eae49c62dc81b59a6f006b1daac6d9/native/include/cybersand/liquid_run_receipt_native_capture.hpp), [builder](https://github.com/techrote/cybersand/blob/20f7486413eae49c62dc81b59a6f006b1daac6d9/native/include/cybersand/prepared_world.hpp), and [native adapter](https://github.com/techrote/cybersand/blob/20f7486413eae49c62dc81b59a6f006b1daac6d9/godot/native_extension/cyber_prepared_liquid_world.hpp) retain these distinct checks. Matching bounded payload alone does not prove full physical identity or authorize commit.

## Actual hosted focused execution

The source-matched [runtime campaign 47003623266](https://github.com/techrote/cybersand/actions/runs/47003623266) completed all eight selected cases on Linux and Windows. Direct logs, positive completion markers and required substantive section summaries were inspected. The source verifier enforces exact source/tree/runtime provenance, ordered inventory, zero exits, log identities and no skipped/refused launches.

| Runtime case | Linux checks/assertions | Windows checks/assertions | Linux job | Windows job |
|---|---:|---:|---:|---:|
| Prepared admission diagnostics | 189 | 194 | 143908974638 | 143910596050 |
| Runtime file observation | 215 | 215 | 143908974656 | 143910595875 |
| SHA-256 paths | 75 | 75 | 143908974590 | 143910595909 |
| Authored rectangle memo | 22 | 22 | 143908974593 | 143910595946 |
| Physical transaction | 119 | 119 | 143908974656 | 143910595875 |
| Hard-surface incremental packet | 477 | 477 | 143908974638 | 143910596050 |
| Inertial adapter | 10,192 | 10,192 | 143908974590 | 143910595909 |
| Pressure reference | 1,934 | 1,934 | 143908974593 | 143910595946 |

SHA logs explicitly report x86_sha_extensions, accelerated_and_portable, and 37 lengths on both OSes. Inertial execution completed all six sections, including CYPS continuation and mixed workers. Pressure execution completed all twelve, including actual physical hash, quantity ledger, save roundtrip and worker parity.

Prepared diagnostic counts vary with frame-by-frame terrain-loop observations. Its injected refusal deliberately stops before native commit; that demonstrates refusal lifecycle, not negative native guard execution. Separate [full-Godot execution](https://github.com/techrote/cybersand/actions/runs/47003623589) establishes the negative guards:

- **liquid_level_preparation: 493 assertions, zero failures on each OS**, all six sections. Actual native commit rejects intervening cell edits, execution-revision changes and a completed tick while preserving the live snapshot. Linux job **143910267331**, Windows **143909397298**.
- **liquid_prepared_host: 72 assertions, zero failures on each OS**. Real preparation/commit/discard/replay/supersession and intervening edited-World preservation. Linux job **143910269214**, Windows **143909398706**.

At the 2026-12-03 01:36 UTC review checkpoint, **14/16 corresponding full-suite focus receipts** were independently complete. Windows SHA shard16/job143909394600 and Linux runtime-observation shard6/job143910265306 were still executing; no complete result is claimed for them. Both already passed independent published-runtime execution above. The aggregate full application gate remains separate.

Desktop forced-portable SHA does not establish browser/WASM qualification. Rectangle memoization alone does not establish supported live Restore; Current pressure/inertial continuation is separate evidence. Wave live physical serialization remains explicitly unsupported. Runtime file observation deliberately retains mapped_module_binding=unverified.

## Preserved interfaces and downstream requirements

Blob comparison against #800 closing **485cb89e7e50bdddb7681abfc6b271ed430cfc84** confirms identical SHA-256, zero-run FNV, receipt schema, native prepared/level adapters, focused Godot tests and authored setup logic. Worker integration changes three qualified polling calls to #815 precise native waits without deleting admission checks. Accepted painting-limit maintenance remains present.

The frozen **128 chunks / 4 ms** prepared-terrain budget remains the pacing contract. Native construction savings do not authorize increasing per-frame terrain work.

- **Rapier and vehicles:** retain the selected mechanical owner and token-bound occupancy/body publication. Retire borrowed owners before replacing their World.
- **ObjectShard:** apply inventory refusals before completing commit preconditions; retire borrowed coordinators before World swap/destruction; keep #800 retired release after swap, token-bound terrain packets and the Structures-disabled path.
- **Material and botanical work:** preserve literal epochs, established fingerprints, activity and complete capture. Any future bulk installer must preserve every material/thermal/activity/quantity side effect; fill-then-wake ordering is not automatically scalar-equivalent.
- **Workbench persistence:** distinguish authored-start Restore from supported exact live continuation; preserve schemas and final identity checks; avoid duplicate capture in the prepared hand-off.
- **Web:** retain portable SHA and explicit capability boundaries. Interface changes require fresh source-matched runtimes and applicable qualification.

## Remaining cost and excluded research

The selected local Linux campaign used matched optimized native construction and **320 complete observations**. One-worker Mixed2048 capture medians changed **21.405→13.066 ms Current** and **21.131→12.760 ms Wave**; complete native-builder medians changed **100.434→93.422 ms** and **107.178→97.029 ms**. Capture improved in all eight fixture/worker groups, but six-worker total observations included **+2.7% MixedWave** and **+1.9% Wave512**. All physical/state hashes and cell counts matched. Existing audit files preserve the complete evidence and [measurement scopes](../../../tools/mainline_convergence/README.md).

These are native builder results on a shared Linux Xeon host. Input preparation, owner sampling, retained fingerprint, commit guard, later facts, terrain, hand-offs, retirement and rendering are outside the benchmark. Subtracting these savings from the owner's historical approximately 414 ms admission would not establish a new owner result. The approximately 250 ms owner objective remains unproven.

The excluded bulk prototype is reproducible from the committed patch and adverse records in admission-prototypes.json; it is not selected. An isolated fresh-facts follow-up, local/unpublished commit **abbf370650a9ce1b5e7971911dd0c4f0b5501154**, retained full actual scan and unchanged metadata/physical tail. A component probe suggested **6.7–7.7 ms** payload work avoided for Mixed2048 and **0.42–0.51 ms** for Wave512. This was not complete new-factory or Godot admission timing. An independent **42-assertion** witness passed, including out-of-domain physical identity changes. The subsequent 267-assertion/full-factory benchmark build was killed before execution. Its unavailable local source is not treated as a published donor; no adoption is claimed.

The separate serial-oracle release-emission experiment is source **c3dfaba15f6687e9f6ddab48124640cd8b7a54e4**, request **0976e19cb2148daeb046b4fa3f982f21b4126f8b**, [run47012863786](https://github.com/techrote/cybersand/actions/runs/47012863786). It is outside frozen20f. It investigates observed release-code differences; no causal or performance benefit is claimed before matched execution.

## Qualification boundary

Original x64 MSVC qualification reported green after **152/197 cases**, with no final oracle trailer. Strict execution reproduced **0xC00000FD** at case153 with the default 1 MiB stack and unchanged production bytes. A test-only heap-ownership correction is under strict x64/x86 retry in [run47012568247](https://github.com/techrote/cybersand/actions/runs/47012568247); this checkpoint does not predeclare its result.

The selected admission implementation has substantive exactness and actual application evidence. Complete aggregate qualification, adverse-performance disposition, independent portable execution and explicit physical owner acceptance remain separate gates. The primary remains Draft/HOLD under the principal's final decision.
