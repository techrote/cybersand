# Renewed portable comparison custody

The frozen implementation remains `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`, tree `b73f3d399a52b0877a0cd9c9733215dea3058cfc`. This is a fresh read-only source, binary and original-build-log replay after the latest executor reset. The earlier temporary receipts were lost; `pre-consumer-audit.json` remains their explicitly reconstructed summary. These new receipts record a separately executed renewal.

## What was authenticated

The original portable comparison producer artifact **15672536440** contains the manifest and two executables. Its 1,070,956 bytes were rehashed against the fresh provider digest `d42b39cfbc5fa53ca7ff2468b3abc60e79e7ba72e72a64118c8637cdacefe41e`. The restored files match the exact hashes previously verified inside the sealed owner archive:

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| manifest.json | 60,796 | `f63643f8f241dd6d06a3e2967d499e69d3286b2632f37d251827a32e42a4b655` |
| control-megaflora-scale.exe | 1,056,768 | `2923433db9a953186efdf7ca8f85bee3ebd80a08618c89931002198553faf86d` |
| candidate-megaflora-scale.exe | 1,062,400 | `7d9a8e7e82053f9eed6e9623d433ec5b4d41d3738aa2b74b1887f4e3bbd5f11a` |

The unchanged frozen `timing.load_bundle` and `delivery_contract.validate_native_bundle` validators passed against a clean full-ancestry checkout. They authenticated all **95 control** and **98 candidate** native input files, both source trees, the original scale apparatus, matched normal MSVC configuration, static runtime and both retained PE executables.

The separately retained full MSVC artifact **15671333088** was also rehashed: 27,322,067 bytes, SHA-256 `580704d13ea1932b84862d50556f3c43bfcb4dc74bc9228e630a97508181acdd`. Both original `build.json` records equal the portable manifest, and all **ten original compile/link logs** match their recorded hashes and successful process receipts. The full MSVC artifact supplies those logs; the smaller portable artifact supplies the three files above.

The 2.2 GB owner archive was not reopened during this restoration. Matching its already authenticated member hashes establishes the identity of these restored comparison files. The actual archive consumers and native execution results remain separate evidence.

## Reproduction and retained records

`renewed-portable-custody.py` performs the bounded read-only replay. Supply a clean full-ancestry source checkout at the frozen commit, the original portable-native directory, the original full MSVC ZIP and a new output path:

```text
python renewed-portable-custody.py --repository <frozen-source-checkout> --bundle <portable-native> --msvc-archive <15671333088.zip> --output <new-receipt.json>
```

`renewed-portable-custody.json` preserves the executed result, exact validator Git blobs and SHA-256 identities, source/input/binary fingerprints, compiler configuration and all ten original commands/log hashes. `portable-restoration-receipt.json` preserves the separately restored file identities. No compiler, benchmark or graphical program was executed by this renewal.

## Three distinct source references

The registered ordinary-material comparison uses historical baseline **`2e8d81dd9510657e537e52a6e9e493e9576bf89c`**. The botanical comparison uses complete Megaflora II control **`867b31fcb3bee9a7b092e74641e30053fe1bb27a`**. Accepted main is **`7b991938a2b66e3d82e062873eac654eada02282`**. These roles must remain separate.

`ordinary-baseline-identity-confirmation.json` authenticates the exact 41 ASCII bytes of `accepted-source.txt`, including its trailing newline. The frozen workflow and retained actual job log establish the assignment and write operation. An independent SHA-256 computation, checked against the empty-string and `abc` known answers, reproduces `8ff3f6e2a62816e99d6e5ea41a127dbb1bfc38cfeefeda9f78246e22caaefb51`; Python hashlib independently reproduced the result after recovery. The original file was not reopened during this confirmation.

The original AMD ordinary-material median and p99 results therefore compare against `2e8d81dd`, separately from the botanical speedups. The original **HOLD_FOR_TAIL_REVIEW** and production **Draft/HOLD** dispositions remain unchanged. Actual shipped native-comparison execution will be appended only after its original consumer completes and its raw records are independently reviewed.
