# Complete retained application inventory

[Independent readback run 47021128484](https://github.com/techrote/cybersand/actions/runs/47021128484), job 143962803941, passed at inspector source `9b3f0f2eb72627e4bf128d77c175634e13aaba3f`. It downloaded and authenticated all **74 actual archives**: the original complete plan, all 70 original shard archives and three explicit supplemental executions. The compressed population was 181,552,327 bytes. This inspection did not rerun the application.

## Exact selected inventory

| Selected evidence | Shards | Platform-case executions | Actual source and runtime scope |
| --- | ---: | ---: | --- |
| Original successful jobs, run 47003623589 | 67 | 1,064 | Original source 20f and its actual full-suite runtimes |
| Unchanged Windows shard0 retry, run 47009370140/job143922917123 | 1 | 10 | The same source 20f, original complete plan, unchanged limits and original Windows DLL |
| Corrected Linux6 and Windows16, run 47016678220/jobs143947760914 and143947761278 | 2 | 32 | Test source ca88; actual published a21 native/Rapier bytes; two declared qualification files corrected |
| **Complete selected inventory** | **70** | **1,106** | **569 Linux cases in 36 shards; 537 Windows cases in 34 shards; no omitted or duplicate platform-case** |

This is complete retained-inventory accounting across explicitly different source scopes. The original campaign and its aggregate jobs remain failed. This is not final source 1d928 qualification.

Original source: `20f7486413eae49c62dc81b59a6f006b1daac6d9`; tree `74898038a0b34ea35bcd360a22a75b5c8103fe8f`.

Corrected test source: `ca88fd10af322a8e5ea2b65d8a059841c8025c63`; tree `4174ebe41b9e86e844fd85fff8c036b2dce8b4f0`. It merges publication `a21e66ddc63c26546677da8a2476bd41674adccd` with correction `28ae53dc73950dd9559ac2ce6cf394ae13ad8d85`. Relative to a21, only the host-evidence test and authenticated historical native-only provenance fixture changed. Both complete corrected shards passed 1,082 host-evidence assertions.

## Preserved failures

| Original job | Complete original execution | Retained failure and corrective evidence |
| --- | --- | --- |
| Windows0,143909394616 | 10/10 cases | First actual draw at 107,104ms/process frame 1 crossed the unchanged 90,000ms mount deadline. Exact-source complete retry passed, with first draw 48,711ms and admission 49,604ms/frame 2. No budget changed. |
| Linux6,143910265306 | 16/16 cases | Host-evidence fixture assumed a script-promising manifest was native-only; invalid `native_input_binding` access prevented completion. The original 3,940-second watchdog and failure log remain retained. |
| Windows16,143909394600 | 16/16 cases | The same actual manifest/fixture mismatch, dictionary exception and original 3,940-second watchdog. The two-file fixture correction passed on the published runtime. |

The first corrective orchestration also failed before application execution because its bootstrap compared deliberately corrected test files against 20f. It was corrected to bind the actual ca88 test source while preserving equality of the original native-input ledger. Details and exact component observations are in [application-correction-and-host-phases.md](application-correction-and-host-phases.md).

## Runtime identities

| Scope | SHA-256 |
| --- | --- |
| Linux native, original suite and publication a21 | `99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f` |
| Windows native, original suite and unchanged shard0 retry | `c54343507a4fa21ec7dc35f2f1541f4e584d8ad793fa47d2bad3365622d2de12` |
| Windows native, publication a21 and corrected shard16 | `9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf` |
| Linux Rapier | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Windows Rapier | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` |

The two Windows DLL identities remain distinct. Earlier actual byte comparison found 14 differing metadata bytes; that does not make their SHA-256 values interchangeable.

## Independent checks and retained output

The readback verified every actual outer ZIP size/SHA-256, provider artifact/run/job/attempt/source identity, artifact creation inside its exact producer job interval, complete member hashes, complete ordered reports, actual log hashes, original case budgets and display requirements, source/runtime identity, natural clean exits for passes and retained case-specific independent-readback status. Seven mutated-report controls refused foreign source, incomplete execution, missing and duplicate cases, nonzero exit, unnatural completion and changed log bytes.

[Artifact 15679206443](https://github.com/techrote/cybersand/actions/runs/47021128484/artifacts/15679206443) contains all custody records, member inventories, all 73 original/supplemental execution reports, original failed-case logs, the complete plan and selected case ledger. Size: **4,064,032 bytes**. SHA-256: `0037e46bed15bac3f1a0de92fada351a6dbe955c7bd91f5c16e8c1ca4a810580`.

The [immutable input index](https://github.com/techrote/cybersand/blob/7fcd611f144222f9a92b18e76380113209aae74f/docs/audits/mainline-convergence-002/application-inventory-inputs.json) and [reviewed inspector](https://github.com/techrote/cybersand/blob/7fcd611f144222f9a92b18e76380113209aae74f/tools/mainline_convergence/inspect_application_inventory.py) are source-bound by the isolated request. Index SHA-256: `21b3a14cce548bd7fc4bb2e9bb96abf03bb928f85838237593f5e27f0a3a4b5b`.

The fresh complete campaign at `1d92833f4429a88b2e798f54a9c3758193657da2` remains separately accountable. Physical owner acceptance remains outstanding.
