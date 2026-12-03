# Application fixture correction and actual host-observation phases

## Complete affected application shards

The test-only host-evidence correction at `28ae53dc73950dd9559ac2ce6cf394ae13ad8d85` was combined with the actual published runtime source in normal merge `ca88fd10af322a8e5ea2b65d8a059841c8025c63` (tree `4174ebe41b9e86e844fd85fff8c036b2dce8b4f0`). Relative to publication `a21e66ddc63c26546677da8a2476bd41674adccd`, only two qualification files changed: the host-evidence test and an authenticated historical native-only manifest fixture. Production native and GDScript were unchanged.

[Supplemental run 47016678220](https://github.com/techrote/cybersand/actions/runs/47016678220), orchestration request `7e95c888a487a9237ea98cb10c81ac2d6a0b22d2`, passed both complete affected inventories:

| Platform | Actual job | Complete original inventory | Host-evidence result | Immutable artifact |
| --- | ---: | --- | --- | --- |
| Linux | 143947760914 | Original shard 6: 16/16, from 569 cases /36 shards | 1,082 assertions, 0 failures | [15676667595](https://github.com/techrote/cybersand/actions/runs/47016678220/artifacts/15676667595) |
| Windows | 143947761278 | Original shard 16: 16/16, from 537 cases /34 shards | 1,082 assertions, 0 failures | [15677207026](https://github.com/techrote/cybersand/actions/runs/47016678220/artifacts/15677207026) |

Linux artifact: 528,817 bytes, SHA-256 `f04b7742556dc3a5f1317c0f5d5c4346b5986a216413f3447be952f3f7cfb8d1`. Windows artifact: 242,851 bytes, SHA-256 `e283a67151bf50c54643cf2411297140930777c31ab7c86d18cec8be21adac2e`.

The independent helper authenticated the immutable original plan artifact 15671920120 and its original successful job, reproduced each complete ordered inventory, retained all original case and aggregate budgets, and checked actual source, native/Rapier bytes, process completion, log digests and the nonvacuous host-evidence footer. Actual runtimes were the published Linux `99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f` and Windows `9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf`.

The Windows published DLL remains distinct from the original full-suite candidate `c54343507a4fa21ec7dc35f2f1541f4e584d8ad793fa47d2bad3365622d2de12`. Its fourteen-byte non-code identity difference is documented in the independent runtime-delivery record; these results do not relabel either binary.

Original [run 47003623589](https://github.com/techrote/cybersand/actions/runs/47003623589) remains failed. Its Linux shard 6 log confirms the invalid `native_input_binding` dictionary access followed by the unchanged 3,940-second case deadline. The complete original sixteen cases still executed. Windows shard 16 subsequently failed as well. Both original attempts remain preserved; the correction changes the test's invalid assumptions about provenance shape and accepts the exact sorted bounded prefix with truthful `capacity_refused` status. It does not enlarge the 1,024-script bound, remove current-file checks or upgrade executed-code authority.

The first supplemental orchestration (47016350814) failed before application execution because its helper asked the working-input verifier to bind the corrected test checkout to the earlier 20f input ledger. The follow-up binds the actual corrective source and independently compares its unchanged native ledger with the published manifests. That failed bootstrap remains visible.

## Bounded actual component attribution

[Run 47017393402](https://github.com/techrote/cybersand/actions/runs/47017393402) executed the isolated source-bound probe on actual Linux and Windows. Probe source `801d84528a5ceebe5b03b32d87ccc618feec6034` adds only `bench_mainline_host_observation.gd` to the corrected test merge; it does not add an automatic `test_` case or modify production code.

Each platform completed **25 equality/invariant checks and all 30 observations: ten phases × three samples**. Actual component values matched the original production collector, actual owner records remained byte-exact when recollected, and the native World/receipt were unchanged. The original runtime files and complete source ledgers were checked before and after execution.

| Platform | Job | Probe artifact | Outer SHA-256 |
| --- | ---: | --- | --- |
| Linux | 143950206884 | [15678236866](https://github.com/techrote/cybersand/actions/runs/47017393402/artifacts/15678236866), 88,529 bytes | `a0cc25c9e07cff7e4b586e25001af38e7b051f4f8c05a0814a5f5cf4c69b880f` |
| Windows | 143950206416 | [15678381346](https://github.com/techrote/cybersand/actions/runs/47017393402/artifacts/15678381346), 89,032 bytes | `06fbee7cdb573c05e0357d0271b92aca864d9f3f41cb4c7c2d4bfce8edbc4228` |

The following values are **milliseconds**, in original sample order. These are three warm headless component observations after owner construction. They are not graphical admission measurements or owner hardware acceptance.

| Component | Linux samples | Linux median | Windows samples | Windows median |
| --- | ---: | ---: | ---: | ---: |
| fresh_native_path_file | 5.228 / 5.698 / 5.220 | 5.228 | 7.020 / 7.136 / 7.150 | 7.136 |
| extension_config_and_hash | 0.110 / 0.114 / 0.113 | 0.113 | 0.374 / 0.361 / 0.340 | 0.361 |
| manifest_read_parse_and_hash | 3.721 / 3.832 / 3.843 | 3.832 | 5.927 / 5.967 / 6.023 | 5.967 |
| actual_resource_script_observations | 243.808 / 244.525 / 242.227 | 243.808 | 379.684 / 389.288 / 392.856 | 389.288 |
| historical_native_only_script_scope | 0.549 / 0.661 / 0.646 | 0.646 | 0.779 / 0.765 / 0.800 | 0.779 |
| actual_full_collect | 264.437 / 268.416 / 263.796 | 264.437 | 408.538 / 405.112 / 410.767 | 408.538 |
| actual_record_snapshot_copy | 0.838 / 1.111 / 1.198 | 1.111 | 1.101 / 1.304 / 1.326 | 1.304 |
| canonical_json_and_utf8 | 6.528 / 6.684 / 7.197 | 6.684 | 6.593 / 6.721 / 6.629 | 6.629 |
| canonical_record_sha256 | 2.170 / 2.127 / 2.124 | 2.127 | 2.319 / 2.347 / 2.332 | 2.332 |
| recursive_freeze | 1.637 / 1.746 / 1.750 | 1.746 | 2.476 / 2.506 / 2.465 | 2.476 |

The actual published manifests declared 1,102 in-project scripts and returned exactly 1,024 observed entries with `capacity_refused`. The resulting canonical host records were 397,206 bytes on Linux and 397,189 bytes on Windows. Current script observation was the dominant measured component. The full collection includes those components; do not add its duration to them.

The historical native-only control is a separate authenticated data fixture. Its approximately 0.6–0.8 ms script-scope result is not a full-collection or admission result and is not evidence that a new publication view has passed. A balanced same-host fresh-process comparison and fresh final-source publication remain separate evidence.

## Independent publication-view review

Specialist C independently reviewed pure helper `ab2bb3bf17e242324f39126064f2c6922fec98fc` and integrated adapters `2e28653e893e73c151935ca02db7a24084f5fada` / `4b25f9fc658693e0b3f16c042876ecb97215a8e0`. No blocking source-custody defect was found in that read-only review.

The full original bundle verifier still runs before projection. Runtime shards stage and bind the exact built view; consolidation checks its digest. The package retains the original full-manifest bytes and validation logs, emits the view, reseals the file inventory and verifies the view against those original bytes and actual native identity. Fresh-checkout readers unwrap and compare the complete build/application ledger. The deterministic helper refuses changed view fields, noncanonical original bytes and inconsistent embedded custody. The pure helper itself establishes internal consistency; upstream actual CI/binary/source validation remains mandatory.

For the actual a21 manifest, 119 native entries plus 379 non-GDScript build entries produce a complete 498-entry observer map, within the existing 1,024-entry bound. All 1,483 original build entries, including all scripts, remain embedded in complete custody. The ordinary record truthfully declares native-only file-observation scope; mapped-module and executed-script authority remain unverified. These review statements are not claims of new local execution after the local environment became unavailable.

Physical owner acceptance remains outstanding.
