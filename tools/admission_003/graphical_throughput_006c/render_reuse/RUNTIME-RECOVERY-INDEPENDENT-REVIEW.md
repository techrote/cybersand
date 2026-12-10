# Independent Linux runtime recovery review

**PASS for the bounded recovery segment.** This verifies recoverable executable bytes and their exact published B provenance. It does not select a new runtime or add performance or numerical qualification.

| Item | Independently verified identity |
| --- | --- |
| Archive | `006C-linux-runtime.tar.zst`, 96,119,145 bytes |
| Archive SHA256 | `5f1c0d17dfcacf3520778d3320fbff0d50c6c88ddc41f6f3f02cd3610127a91f` |
| External and embedded manifest | Byte-identical; SHA256 `38c79147eb71eed6ccd80a00b3f10df9a71b1f977290907c57cc77183c9329df` |
| Complete population | 12 unique regular members, 201,586,922 uncompressed member bytes |
| Actual binary payloads | Exactly three: retained Godot ZIP and original Linux native/Rapier shared libraries |
| Expanded engine | 144,186,224 bytes, mode 100755, SHA256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Native shared library | 6,728,272 bytes, SHA256 `4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c` |
| Rapier shared library | 117,219,088 bytes, SHA256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |

The independent reader streamed every archive member, checked path safety, uniqueness, regular-file type, mode, ownership, size and full SHA256, and joined the external build receipt to the actual archive. It then expanded the ZIP's sole executable member in a stream and checked its complete byte identity. Only the compressed engine ZIP was temporarily spooled; no expanded runtime or source worktree was overwritten.

Both archived provenance files and both Git LFS pointers match the exact bytes at their named paths in B `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`, tree `907bb921f42375afae6b2b909019b5682c7a3ecc`. Git blob identities, SHA256, artifact paths, compiled source commits, sizes and engine pins all join. The native source subtree `native` remains `53c97551ee3a45e1eb655ea6cb750ebc2b0b3a4b` in B and compiled source `5feaf97c9bde0525b360bbb3f25a978d75aaddc6`; this field does not refer to the separate Godot bridge directory.

The requirements record has exactly three unique Linux payload recommendations and exactly four original Linux/Windows provenance summaries. Every summary field and full provenance digest matches B. Windows metadata is a custody reference; Windows executable bytes are not in this Linux segment. The original packaged verifier also passed. Its retained source SHA is `74c1f71638a86191cf2f3bf6269fd062ceb9bb04e6837fd9716db7904eaa661a`; the independent reader adds complete requirements-population and B path/blob joins without modifying the archived verifier.

The original Godot ZIP acquisition receipt was not retained. The available custody is the complete retained ZIP identity and its exact expansion to the executable pinned by both authenticated B Linux provenance records. No download, signature or acquisition event is reconstructed. A compatible Linux system, host libraries, display and driver remain external dependencies.

Machine-readable evidence is in `RUNTIME-RECOVERY-INDEPENDENT-REVIEW.json`. The reproducible independent reader is `verify_runtime_recovery_independent.py`; raw replay receipts are retained under `render-evidence/runtime-segment-audit/`. All application production files and previous archives remain unchanged.
