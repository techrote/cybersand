# Actual compact producer archive byte review

**Passed producer byte verification for frozen source
`58186571629d0eba0cd9616b14b04b60921c77a5`, tree
`ded21457c3c6dbdee19a1c0c52032825272bafb5`, run `47066389080`, attempt 1.**
The actual Linux compact producer job `144193471430` passed. This independent
observer downloaded both original compact artifacts and the actual runtime
producer archive, then used the unchanged frozen implementation to verify the
complete compact ZIP, every payload member, exact dependency layout, original
parent manifest and included canonical source inputs.

**Both actual compact Windows archive executions remain pending at this review.**
The package remains Draft/HOLD. No Windows process or application was executed
by this byte observer, no runtime was published and no physical owner acceptance
was inferred.

| Measured property | Compact ordinary evaluator | Retained engineering evaluator |
|---|---:|---:|
| Original hosted artifact bytes | 97,041,314 | 2,187,677,370 |
| Inner application ZIP bytes | 97,455,689 | 2,196,721,808 |
| Payload files, excluding manifest | 1,657 | 31,413 |
| Uncompressed payload bytes, excluding manifest | 222,206,602 | 3,261,585,679 |
| Longest relative path | 82 characters | 242 characters |

The actual compact download is 95.56% smaller. It retains Godot, the exact
native DLL and required Rapier DLL, the complete Godot project, material
catalogue, world-generation examples and notices. It preserves ordinary
Workbench and all established landscape resources. The original engineering
archive remains unchanged and separately required for source authoring,
compile/test, native comparisons and the existing diagnostic launchers.

## Exact archive identities

- [Actual compact artifact 15710202344](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15710202344):
  `a8610c39ce893906a33fe8b0335b088cde3ee1e21ca647659f9b5cae63317b07`.
- Inner `CyberSand-Material-Renaissance-Windows.zip`:
  `b2ec84d1a7f03ed0aaa686514306a448473b43252e19cf46af81190e9d5dbc74`.
- Original compact manifest:
  `07af46e3bc305d1ea5ecac0a0dd64d3f28071e279578f9a353b878594697c17b`.
- [Producer receipt artifact 15710267315](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15710267315):
  `c050f514983569b5858824b9d7dbd86202f207e4474c15772d51f29d8a32aa9b`.
- Final-source DLL:
  `aaeb1235e94bd8834f1d3a0b40bc1cb94c8078668c1cee628266465ea7f97b40`.
- Required Rapier DLL:
  `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7`.

The [complete review](review.json) and [raw inner inventory](inner-members.json)
authenticate all 1,658 original inner members, including the manifest. The
[included source-input ledger](canonical-included-source-inputs.json) verifies
1,530 source members against their established canonical identities after raw
member validation. Only the two included registered PowerShell inputs differ
under the existing CRLF normalization; arbitrary binary content is unchanged.

The original full engineering manifest is retained losslessly in gzip form,
together with the original compact manifest. The parent relationship binds
engineering archive SHA-256
`b3b63c00c4574dc2a5ef9fe54cf8ba7bec0da738880467e5f831bec7fa205451`
and manifest SHA-256
`156752fc56ba5433387ad319caf28264751d7f09bea2dfb15b4f5e1b6fd7da4a`.
The hosted producer executed the complete raw parent verification before
deriving compact output. This local observer did not download or reread the
2.2 GB engineering archive; its separate actual full-archive observer is still
required.

All original compact package and producer ZIP bytes are retained as ordered
binary parts under the [part inventory](original-archive-parts.json).
Concatenating each role's ordered parts reconstructs its original provider ZIP
exactly; each part and complete reconstruction was independently hashed.

Actual shipped-launcher execution from an unrelated working directory, all
five original compact application families, natural completion and unchanged
post-execution payload/ZIP integrity must pass on both separate Windows
consumers before the compact package is qualified. Those jobs retain their
own 360-minute budgets after the corresponding original engineering consumers.
