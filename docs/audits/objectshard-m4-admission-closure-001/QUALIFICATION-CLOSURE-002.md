---
title: ObjectShard M4 qualification closure 002
status: Current
document-kind: audit
scope: Exact prior campaign recovery and corrective successor; Draft/HOLD
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [README.md, ADMISSION-LEDGER.md]
---

# OBJECTSHARD-M4-QUALIFICATION-CLOSURE-002

**Draft/HOLD.** Existing #851 only. No merge, Ready transition, production-runtime publication or owner acceptance.

## Recovered source and gates

Historical tested application `3286d5646cb1b96c2b7c3d62b0b50fc506518177`, tree `a1fc0935fe4083eedffe4d917acbd8f862eb2e1b`, accepted-main base `7b991938a2b66e3d82e062873eac654eada02282`.

- [Admission campaign 46847975446](https://github.com/techrote/cybersand/actions/runs/46847975446): source controls, exact Linux/Windows runtime builds, seven native sanitizer suites PASS; Linux fixed 24 cases PASS, population FAIL; Windows fixed 23/24 PASS, reabsorption FAIL; packaging withheld, extraction skipped.
- [Native campaign 46847975644](https://github.com/techrote/cybersand/actions/runs/46847975644): all applicable families PASS.
- [Ordinary regression 46847975463](https://github.com/techrote/cybersand/actions/runs/46847975463): FAIL; Windows shard 8 test_liquid_host_evidence times out after invalid native_input_binding access.
- [Art campaign 46847983968](https://github.com/techrote/cybersand/actions/runs/46847983968): Windows packaging correctly refuses twelve stale committed production native inputs. Separate production-publication blocker; do not relabel historical bytes.

Independently downloaded four provider archives, matched published outer SHA-256 and ZIP CRC, and checked runtime bytes against their exact-source manifests:

| Artifact | SHA-256 |
| --- | --- |
| [Linux evidence 15589811771](https://github.com/techrote/cybersand/actions/runs/46847975446/artifacts/15589811771) | b905deaea77a9cad0382f1a8810a250a059449664e9a26c19df6b22aea31c82d |
| [Windows evidence 15589402419](https://github.com/techrote/cybersand/actions/runs/46847975446/artifacts/15589402419) | d12100dc3509fcd98594becd27c91383ba7fb7a61fa5d7f544f128a5fcff5060 |
| [Linux runtime 15588397374](https://github.com/techrote/cybersand/actions/runs/46847975446/artifacts/15588397374) | d46ca1b7cd47c240f9d801cca7dfcedfb36337ca5bfd9d2a628d1140de36e49e |
| [Windows runtime 15586279273](https://github.com/techrote/cybersand/actions/runs/46847975446/artifacts/15586279273) | 364dc066283013cbdbb32d0f9fccd72629527d1c480b54018e6e8de179e7d6f1 |

Native binary SHA-256: Linux `43f54a41b9e4b89bbb02b32d7ff10e2a4d549ed36bb7d77b18544c9ea9317a12`; Windows `61d57d3002a08e6a18583084afe8c372a6b172498294ca82453a4fe35b3e3fa1`. These are predecessor runtime bytes only, not the successor or complete evaluator.

## Reproduced evidence failures and bounded corrections

1. Population: all 20 actual engine case receipts pass, but all 60 measurement windows observe progress exclusively in batches. Example dry 0 cold: 244 semantic ticks, 39 batched observations, 205 skipped snapshot ticks, 39 copied native timing samples, zero single-tick intervals. Retain all samples, record exact per-callback semantic advances, independently replay singles/batches and reconcile callback counts, wall times and tick counts. Empty single-tick distributions require proven batched progress; all other required cost distributions remain nonempty and independently recomputed. Six Python controls pass in isolation. Fresh hosted execution required. Do not promote predecessor measurements to admission.
2. Windows fragment return: receipt shows real falling plank, sleeping body and installed terrain contact with upward normal. The 1028x749 rendered viewport samples at about 1.12 cells per physical pixel; requested (140,456) mapped to (139,455) both in shader and input, so no Settle request was staged. Two fixed neck-cut cells were correctly addressed and exact two-cell removal succeeded. Generic Wood pointer witnesses now select an addressable same-owner Wood cell using independent shader geometry; original exact pointer mapping and receipt, material, physics and retirement assertions remain. Fixed neck cells are unchanged. Actual Windows retest required.
3. Ordinary liquid host evidence: the hardcoded Linux manifest is the older script-promising schema from accepted main, not the expected PUBPRES native-only schema. Synthetic schema-only control explicitly supplies the required consistent fields; actual current manifest and path observations above remain unchanged. Malformed mutation controls remain intact. Actual Linux/Windows execution required.

No production physics/material changes in this successor. No native runtime relabelling. Request sequence 4 requires fresh builds and full same-attempt admission. Preserve failed run 46847975446 attempt 1. Package only after all required gates; verify downloaded complete ZIP independently. Physical owner evaluation remains mandatory.

## Performance boundary

Historical rendered Linux engine receipts give descriptive semantic ticks/s, not FPS: 12-body dry 49.89 cold / 51.95 settled / 50.96 mutation; Water 42.38 / 46.55 / 46.23; Sand 44.55 / 49.71 / 49.04; Lava 36.89 / 40.60 / 38.62. Final population validator failed, so these are explicitly not admitted performance results. Worst callbacks across these windows reach 167219 us. No physical-machine claim.

## Remaining gates

Fresh successor native, Linux/Windows fixed cases, full population matrix on both platforms, ordinary regression, complete portable Windows archive, independent extraction, owner acceptance. Retain the separate historical production manifest mismatch without modifying or publishing production native assets. At publication, Godot execution is unavailable in the editing environment; the source edits and isolated Python controls are not a hosted pass.
