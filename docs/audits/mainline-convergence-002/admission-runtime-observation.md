# Admission runtime observation and publication custody

## Executed source and scope

This record concerns cumulative application source `20f7486413eae49c62dc81b59a6f006b1daac6d9`, tree `74898038a0b34ea35bcd360a22a75b5c8103fe8f`, and its actual source-matched runtime publication `a21e66ddc63c26546677da8a2476bd41674adccd`. It does not establish physical owner acceptance or a final successor's qualification.

The selected native admission optimization remains the prepared payload's one-pass, independently count-verified full-domain scan. The original scalar World writer and installation order remain unchanged. The bulk-writer prototype, fresh-facts follow-up and release-oracle experiment remain separate research.

## Integration defect: a full build ledger became an ordinary per-admission script promise

The #815 runtime publisher committed its comprehensive build/application ledger under top-level `build_inputs`. The #800 qualified host observer treats that field as a promise to observe current resource-script files. Combining these mechanisms causes ordinary admission to traverse and hash a large script inventory.

The actual a21 manifest contains 119 native source entries and 1,483 other build/qualification entries. Of these, 1,102 are in-project Godot scripts. The observer sorts paths, reads the first 1,024, computes both raw-file and normalized Git-text SHA-256 identities, and truthfully reports `capacity_refused` for the remaining script inventory. The first 1,024 source files total approximately 13.7 MB and include tests as well as runtime scripts.

The host invokes `_prepare_liquid_host_observation` once while preparing the candidate and again during the final physical admission turn. Reusing the native prepared token skips candidate construction; it does not skip the second fresh runtime observation. Both calls remain required in the selected contract. The bridge's ordinary pending-receipt accessor copies its already prepared receipt rather than rescanning the World.

Source attribution:

- `godot/scripts/microscenario_host.gd`: installation and `_prepare_liquid_host_observation`.
- `godot/scripts/liquid_host_evidence.gd`: `collect`, `runtime_observation`, `resource_script_observations` and `_native_only_input_binding`.
- `godot/native_extension/cyber_demo_bridge.hpp`: `prepared_liquid_run_capture`.
- `tools/ci/lcb001_shared_contract_runtime_publication.py`: comprehensive `input_ledgers` and publication `stage`.

## Actual component observations

The read-only probe ran in [47017393402](https://github.com/techrote/cybersand/actions/runs/47017393402). Linux job 143950206884 and Windows job 143950206416 each completed 25 assertions and all 30 observations: ten phases, three samples. The probe uses a real installed owner's exact normalized claims and native receipt; isolated component results must equal the actual collector, and the World/receipt remain unchanged.

| Component | Linux median | Windows median |
|---|---:|---:|
| Actual full host collection | 264.437 ms | 408.538 ms |
| Actual script observations | 243.808 ms | 389.288 ms |
| Fresh native path-file SHA-256 | 5.228 ms | 7.136 ms |
| Manifest read, parse and SHA-256 | 3.832 ms | 5.967 ms |
| Canonical JSON and UTF-8 | 6.684 ms | 6.629 ms |
| Canonical record SHA-256 | 2.127 ms | 2.332 ms |
| Recursive immutable record freeze | 1.746 ms | 2.476 ms |

These are warm headless component observations on hosted machines. Components are independently timed and are not a disjoint accounting identity for the full collector. They are not the owner's Mixed2048 Place/Reset/Restore latency. The separate published Workbench campaign observed larger host-observation intervals: approximately 432–484 ms per call on Linux and 794–1,237 ms on Windows. Those application scopes remain separately identified.

The historical native-only manifest data control cost 0.646 ms on Linux and 0.779 ms on Windows for the script-scope function alone. It does not measure a newly published manifest, an entire host collection, or a fresh final runtime.

Actual native bytes:

- Linux: `99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f`, 5,703,728 bytes.
- Windows: `9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf`, 6,995,968 bytes.

## Exact observation contract and qualification correction

`capacity_refused` is an explicit partial script-observation status. It is not itself a failure of the complete native setup. The collector retains the status in immutable evidence; full host eligibility stays false, and mapped native-code/executed-script binding remains unverified. The native receipt, fresh native path-file observation, retained World identity and final commit guard retain their independent contracts.

The architecture document `docs/architecture/liquid-prepared-setup-and-receipts.md`, under “Qualified host observation foundation”, already distinguishes bounded current-file script observations from the valid native-only publication schema. A native-only record makes no current-script observation promise and reports `not_declared_native_only`; this does not claim executed-script identity.

The former host-evidence test incorrectly required every script-promising manifest to fit the bound and used the current Linux manifest as a presumed native-only fixture. The latter becomes invalid when #815 provenance replaces #800's native-only record. B correction `28ae53dc73950dd9559ac2ce6cf394ae13ad8d85` changes only the test and adds the exact historical #800 fixture blob `d826897c9067d8ae5e38477af73715b2e06cab56`. It checks the actual sorted prefix, exact per-file identities and honest overflow status; it does not increase or remove the cap.

[Corrective run 47016678220](https://github.com/techrote/cybersand/actions/runs/47016678220), execution source `ca88fd10af322a8e5ea2b65d8a059841c8025c63`, completed both original affected sixteen-case inventories, with 1,082 host-evidence assertions on each OS. Native/runtime bytes remained a21's. The original unfinished attempts are not relabelled.

## Narrow publication correction under qualification

The existing observer already recognizes a valid native-only runtime publication schema. A fresh final source build can preserve that contract without changing production GDScript, native hashing, World validation, terrain budgets or commit guards.

The view is constructed only after the original runtime bundle passes its existing complete source/input and build-stage checks. An executed publication additionally requires the unchanged target-OS and receipt gates. The helper preserves the complete original manifest inside an explicit `full_build_custody` object and binds the exact canonical original bytes by SHA-256 and size. The published view omits only the top-level script-observation promise. Its complete native binding includes every native source entry and every non-GDScript entry from the original ledger. The entire application/script ledger remains present in embedded custody and is independently verified.

The helper `tools/ci/mainline_native_publication_view.py` at `ab2bb3bf17e242324f39126064f2c6922fec98fc` uses the existing `pubpres-native-identical-input-reuse-v1` schema for compatibility. Its scope explicitly states this is a fresh same-source build view. Application and original build identities both name the actual fresh build. No predecessor DLL, receipt or claimed build identity is substituted.

The original full bundle and its verifier remain unchanged. Publication and package readers recover the original full manifest and compare every original application/build input. Owner packages retain its exact bytes separately as `source-built-runtime-provenance.json` as well as the embedded copy. Both admission-time native path-file checks remain fresh.

[Helper run 47017992219](https://github.com/techrote/cybersand/actions/runs/47017992219), job 143952249869, passed eight adversarial unit tests and exact projections of both actual committed full manifests. Tests include altered source/tree/binary/receipt/input maps, missing maps, script leakage, unsafe/conflicting paths, noncanonical or duplicate-key JSON, the existing 1,024-entry bound, and preservation of more than 1,102 script entries inside full custody. An earlier apparatus run used the wrong Windows manifest filename; its failure remains recorded, and the helper/test bytes did not change.

The principal integrated these mechanisms at `2e28653e893e73c151935ca02db7a24084f5fada`. Independent B review confirms stage, shard, package and fresh-checkout aliases preserve complete original custody. The pure tests and source review do not establish final runtime execution or latency benefit. A separate same-host ABBA experiment and fresh final-source publication qualification remain necessary.

## Excluded release-oracle experiment

[Research run 47012863786](https://github.com/techrote/cybersand/actions/runs/47012863786) completed three matched native release arms on each OS: qualified #815, cumulative20f and isolated `c3dfaba15f6687e9f6ddab48124640cd8b7a54e4`. The research successor excludes the serial hash-oracle declaration/definition from non-oracle release builds only. Macro-enabled test bodies and production ZeroRunFnv1a behavior remain exact.

Each OS completed all 252 planned native observations, six exact eight-channel trace fixtures, 3,702 oracle comparisons with zero differences, 426 direct World comparisons and both one-/six-worker prepared-state witnesses. Balanced execution used all six permutations of three controls. Complete measured rows and exact source/runtime identities are retained in the adjacent JSON.

The smaller binary did not establish a broad performance benefit. On Linux, all fourteen guarded candidate p50 medians were higher than cumulative20f. Island p50 rose approximately 1.5–4.2%; one-worker combustion and blast process CPU rose approximately 5.2% and 6.1%. On hosted Windows, p50 differences were mostly small and mixed (approximately -0.9% to +1.4%), with noisy process-CPU observations including +13.3% lava/water and +5.4% one-island4096. These Windows values do not erase the Linux adverse observations.

Release executable sizes fell by 25,032 bytes on Linux and 21,504 bytes on Windows; exactness witnesses passed. Nevertheless, this experiment is **excluded from the production candidate**. Its source-level and code-size hypothesis is not evidence that serial-oracle emission caused the previously observed #815-versus-cumulative timing changes.

## Remaining admission limits

The owner's approximately 250 ms Mixed2048 objective remains unproven. The original approximately 414 ms physical observation used #800 source-matched locally built DLLs; hosted results use different hardware and application scopes.

The selected one-pass payload scan reduces a real native-only builder cost but cannot by itself establish end-to-end owner latency. Remaining costs include candidate construction, facts/physical-state capture, retained fingerprint and final guard, main terrain installation, snapshot hand-offs and retired-resource release. All required validation stays present.

The next comparison measures complete ordinary admission after installing the truthful native-only publication view, with the same source/runtime custody, native worker settings, world fixtures and complete observation windows. Native state, physical hashes and receipt identities must remain exact. The changed host record must truthfully declare its different observation scope.
