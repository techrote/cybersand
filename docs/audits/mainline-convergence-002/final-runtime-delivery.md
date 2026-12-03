# Final source-matched native runtime and portable Windows delivery

## Source and publication custody

Application and build source: `1d92833f4429a88b2e798f54a9c3758193657da2`, tree `cf017b21a080a15f952a5a74b86c3749fe89d8ee`.

The [fresh publisher campaign 47020087514](https://github.com/techrote/cybersand/actions/runs/47020087514) built both native runtimes, executed all **22 focused cases plus import on each actual target OS**, consolidated complete source/binary/log custody and executed the actual shipped Windows evaluator. The final source-bound publication is `6235af5ef3ee9b15ceb16a2135870b34fd193ff8`, tree `911c0150beef50be6540728470789084ba6fcae3`, with the application checkpoint as its single direct parent.

Exactly three paths changed at publication: the Windows native DLL and both runtime provenance manifests. The fresh deterministic Linux build reproduced the previously stored native bytes, so its LFS pointer correctly remained unchanged. No predecessor binary was relabelled as a fresh build.

Both published views preserve the full original source/build manifest and its exact canonical byte digest. Independent reconstruction of each embedded manifest matched its declared size and SHA-256. The source maps match across platforms: **119 native inputs and 1,486 complete build inputs**. The runtime-facing native-only binding contains the exact 501-entry union of native inputs and non-GDScript build inputs. Production host-observation code, physical identities and admission guards were unchanged; the existing explicit native-only observation contract is used. The complete application/test ledger remains embedded and is checked against fresh source.

| Platform | Native bytes | Native SHA-256 | Published view SHA-256 | Original full manifest SHA-256 |
| --- | ---: | --- | --- | --- |
| Linux | 5,703,728 | `99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f` | `f7e050cd4a5a26662a8be18413566106e9e83df86d3416bfa03fd7099ae02f30` | `d16dfb493e77aec510916c0f94d61c2d47f4af5d5b497f3cfb2caeac61398955` |
| Windows | 6,995,968 | `ad3def739d3c50f00eae0525cbab6b060d03db68faaad344582471db7b300c13` | `0d331138abbe89096bf885192370d6fd510caabcfe68b7a637248295e95c3833` | `8bbe13adfe798634e814e8e7dcefc26c516bf8ba7480c356032cae0b3ac3c107` |

The Linux view is 282,968 bytes and embeds the 195,557-byte original manifest. The Windows view is 283,494 bytes and embeds the 195,820-byte original manifest. Original validation-receipt SHA-256 values are `94cd57171caea7c9b9efbe0e1da6aae40955fdc5ab071b7ed4e4ecedd2013161` (Linux) and `72f83fec7ab5333c4085351d752c631eb58e7530397da887432501f5a1721280` (Windows).

Selected Rapier runtime hashes remain `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` (Linux) and `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` (Windows). The accepted-main ref remained `7b991938a2b66e3d82e062873eac654eada02282` at the independent checkpoint.

The actual published commit was then checked out afresh and the existing `published_runtime.verify_publication` verifier passed. It verified the exact parent/tree/three-path publication transition, both complete input ledgers, both actual native LFS objects and both selected Rapier LFS objects. The published Linux Rapier object is 117,275,416 bytes and the Windows object 9,987,072 bytes, with the hashes above. Temporary isolated LFS storage addressed workspace quota without changing object identities. This readback authenticates actual published bytes, independently of the earlier owner ZIP.

## Actual portable evaluator

**Download:** [final Windows evaluator, artifact 15678189560](https://github.com/techrote/cybersand/actions/runs/47020087514/artifacts/15678189560).

The Actions artifact contains `CyberSand-Mainline-Convergence-Windows-1d92833f4429.zip` and its checksum sidecar. The inner ZIP is the portable evaluator to extract.

| Object | Bytes | SHA-256 |
| --- | ---: | --- |
| Actions artifact ZIP | 99,175,131 | `2e18b42fdc277bef86fc78fa46585226adbc870daed0870aa1c844833bec0711` |
| Portable evaluator ZIP | 99,582,317 | `f1ef771930ae1cbc3a2960b6de7102781cf14d244860edbd1d225cd9ca841cbd` |
| Sealed candidate manifest | — | `814fb191cc435eb660b8c11428cf1517d2f177ebc27e8628de0346775a2c9aa4` |

The actual downloaded archive was independently extracted into `/tmp/Independent final evaluator with spaces`. All **1,726 sealed files**, plus the candidate manifest, matched the declared inventory. The retained package verifier and runtime case verifier accepted the full focused case/import/source/log custody. A fresh checkout of the exact application source reproduced both complete input ledgers. This local archive readback did not claim Windows execution.

The ordinary launcher is **Open Workbench.cmd**. Owner routes and optional bounded observations are documented in [mainline-convergence-owner.md](../../operations/mainline-convergence-owner.md). No source compilation is required. Physical acceptance on the specified Ryzen 5600X/TITAN RTX Windows 11 machine remains outstanding.

## Actual shipped Windows execution

The exact delivered ZIP was downloaded and extracted independently on Windows into `D:\a\_temp\Independent cumulative evaluator with spaces`. The actual shipped launcher ran from the unrelated directory `D:\a\cybersand\cybersand\build\mainline-package-execution\unrelated-working-directory`.

| Execution | Actual job | Required complete inventory | Result archive |
| --- | ---: | --- | --- |
| Headless | [143964608738](https://github.com/techrote/cybersand/actions/runs/47020087514/job/143964608738) | Import; Wave flow; Workbench canvas; Workbench Wave; actual launcher | [15680175495](https://github.com/techrote/cybersand/actions/runs/47020087514/artifacts/15680175495) |
| Graphical | [143964608760](https://github.com/techrote/cybersand/actions/runs/47020087514/job/143964608760) | Import; graphical Workbench canvas; actual graphical launcher | [15680622041](https://github.com/techrote/cybersand/actions/runs/47020087514/artifacts/15680622041) |

All five headless and three graphical phases completed naturally with exit 0, no skipped cases and unchanged sealed payload. Actual headless results included 4,986 Wave assertions, 199 canvas checks and 1,272 Workbench Wave assertions. The graphical canvas passed 200 checks and retained an actual PNG; both launchers entered the ordinary Shared Workbench.

The headless execution archive is 18,387 bytes, SHA-256 `ea3d2f72d2bcbf239aacc9f9722c59b34785341e03708a0b0bdd5ee5ebe56e54`. The graphical archive is 80,707 bytes, SHA-256 `71f859afd248f96c4a9688326d4ce8b41c4dc824fa16d7338efa16c8c4f76a7d`.

The [independent receipt verifier at 48ed4c162313fa7643d774e03a07eb604b7eb6da](https://github.com/techrote/cybersand/blob/48ed4c162313fa7643d774e03a07eb604b7eb6da/tools/mainline_convergence/verify_final_evaluator_execution.py) was executed against both actual downloaded result archives. It binds the external archive, manifest and native hashes; checks exact 5+3 case inventories, natural zero exits, complete actual log hashes, the delivered launcher command and unrelated working directory; and verifies the actual graphical PNG bytes.

Independent receipt JSON SHA-256: `d9f177ef756677fa5fca8f015546ad5591ca326e2f3ec14ba252115d0df25093`. PNG SHA-256: `f1dc8c3be883f0e490f056e4b460ce6ad513fcbd1fe3dd043675c1b281e6f0ed`.

The full graphical canvas process took 247.318 seconds; graphical launcher 111.177 seconds; graphical import 14.705 seconds; headless launcher 21.716 seconds. These are complete intensive fixture/import/launcher windows on the hosted software-rendering environment. They are **not** Place/Reset/Restore admission measurements or owner-machine responsiveness results. No phase was shortened or relabelled.

## Distinct full-suite and delivered Windows binary identities

The full application suite used its own freshly compiled Windows DLL, SHA-256 `a961c5d4e48b60bda91069c7c4f101c2ec57d50f86ec62093e338f3a0654900a`, from [artifact 15678578867](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15678578867). The artifact is 2,521,190 bytes, SHA-256 `a25541d47a21764f2bd8d30699346d1021401480587c5d03545086b91f60bcb9`.

Actual whole-file comparison found both DLLs are 6,995,968 bytes, with exactly 14 differing metadata bytes: six atomic export-basename suffix bytes at offsets 4639661–4639666 and eight build-ID bytes at 5107232–5107239. The suffixes are `.partial.uidzUZ` and `.partial.RT64o2`. Timestamp and PE checksum are both zero. Every other byte matched, including code, data, unwind, TLS, relocation and debug sections. The shared `.text` SHA-256 is `43b5d0c3416fd6d4de4dad0284ead1be3509b77adea2a0e0ac5623a99ecdefcd`.

The two original hashes and qualification populations remain separate. Exact source and identical executable sections do not make distinct binary hashes interchangeable.

## Admission scope

This record closes the fresh focused runtime and portable Windows delivery gates. Complete Native, exact differential, sanitizer, full current application inventory, performance and published Workbench observation campaigns retain their own source-bound records. The published Workbench campaign runs against the exact publication 6235af5 and actual native bytes; its complete admission/cadence/resource populations must be read before making performance claims.

The integration remains Draft/HOLD. No main merge, Ready promotion or physical owner acceptance is claimed.
