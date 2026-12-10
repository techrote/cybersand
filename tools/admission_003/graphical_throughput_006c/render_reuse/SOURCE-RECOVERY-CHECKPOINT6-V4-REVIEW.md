# Independent checkpoint6-v4 source recovery review

**Source recovery and exact historical receipt grounding pass within the declared B-prerequisite scope. This is an intermediate package, not final selection. One derived numerical review changed after its inventory; its exact old bytes were subsequently recovered and independently matched to the recorded SHA256. The evolved live path remains explicit, and final recovery must refresh its inventory.**

The independently written [verifier](verify_source_recovery_independent.py) and [full result](SOURCE-RECOVERY-CHECKPOINT6-V4-REVIEW.json) bind application `bc9f2cc7eabad7c9710b5b9735513b4f8e4aa73b` to tree `ccb67cc7a931c3b0aaa1c97ff49b5c5d9a024826`. The package is `publication-evidence/source-closure/checkpoint6-v4`. Bundle size is 4,353,359 bytes, SHA256 `cf5890b833dfd78125494eeb9c15846f18b6da3f2b43762e0b8b4b606c27d95c`.

## Isolated reconstruction and closure

The audit created three fresh bare repositories with no alternate object database, inherited Git configuration, remote or lazy fetch. A physical B-only store was seeded exclusively from authenticated compact-snapshot objects. The binary patch was applied in a separate copy **before the audit imported the candidate bundle into its pack store**. The candidate commit was absent from the B store both before and after patch application. The reconstructed tree exactly matched `ccb67cc7a931c3b0aaa1c97ff49b5c5d9a024826`.

The compact snapshot intentionally omits payloads. Consequently `write-tree --missing-ok` was necessary for 8,146 missing index objects, each independently proven to belong to the exact B prerequisite by authenticated B tree metadata. No missing candidate object was permitted, no candidate repository supplied bytes, and the generated patch objects were never a provider for bundle validation. This proves the patch's tree reconstruction while preserving the external B payload requirement.

The bundle pack was then imported into a separate initially empty repository. The audit verified all 34 declared reference tips, their exact trees, all 836 packed object identities and 45,198 graph edges. Every external source read came from the physically B-only store: 2,095 objects. The one packed B overlap is the original 7,109-byte emission shader blob; it explains the difference from the manifest's 835 non-B input objects.

Every embedded source-plan/inventory byte matched its external file and manifest digest. All recorded source/state occurrences were joined back to their retained JSON pointers: 81,173 observations across 140 source-bearing receipt files. The source closure consists of:

| Identity population | Independently verified scope |
|---|---|
| 2,136 Git source records | Exact blob/path/commit bytes, including only explicitly recorded full-file line-ending transformations |
| 9 retained source records | Complete bytes recovered from the source-only payload commit |
| 4 LFS records | Exact pointer OID and size bindings; **raw executable runtime bytes are not embedded** |
| 41 source-packet payloads | Complete size and SHA256 validation, including additional retained sources |
| 39 architecture state hashes | Separate, corroborated native material-input identities; no source-file substitution |

Thus 2,145 complete source-byte digests plus four LFS bindings satisfy the 2,149 recorded source-identity population. All 39 architecture values are disjoint from it. The original preview receipt shape, bounded flagship path and matching session/workflow copies were checked independently.

## Preserved limits and one evolved review

The 29,622,423-byte compact B archive contains **4,341 selected source files and all 1,624 B tree objects**, bound through the original B commit. Its **10,754 omitted payload paths** were independently recomputed and matched the complete omission list. It is neither a complete B object database nor the complete historical capture population. The explicit prerequisite remains `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`, tree `907bb921f42375afae6b2b909019b5682c7a3ecc`.

All 430 inventoried receipt files were checked. Exactly one had evolved: `qualification-evidence/seq2-display-emission-independent-review.json`, 67,678 bytes. Its recorded SHA256 is `0125634c0afe51e54cac3c87d39e9736609332a3eb54b0655f281834e49c71fc`; its current SHA256 is `d68615a9ee16774843b9345588ac4303772fd7f241d117e3e0ead4c5a203a1c0`. Qualification confirmed intentional regeneration after reader hardening. All 52 recorded source fields still match, and original hosted inputs/logs remain separate immutable evidence. The changed file is **not** presented as the old receipt.

The strict default audit refused this mismatch; its source and refusal receipt are retained under `render-evidence/source-closure-audit`. An initial explicitly requested intermediate-only mode allowed the derived review to evolve while still requiring every recorded source/state field to match. That historical result remains retained; its exception is prohibited when the package declares final selection.

Qualification subsequently recovered the exact 67,678-byte old review under `qualification-evidence/review-history/0125634c0afe51e54cac3c87d39e9736609332a3eb54b0655f281834e49c71fc.json`, together with the exact old reader source. A fresh audit independently verified the complete old receipt bytes and every source/state pointer through that explicit content-addressed provider. **No intermediate drift exception was used in this final intermediate-package audit.** All 430 inventoried receipt byte identities are now recoverable; the current live path is still correctly reported as different. The final builder must refresh and freeze its receipt inventory.

The unarchived inline outer B/C/C/B controller remains a source gap. Its supplemental outer CPU/RSS remains unqualified. No substitute controller is labeled executed code. Existing archives and saved copies were not modified by this audit; temporary repositories were removed after validation. The final archive still requires an independent pass after assembly and exact final-source selection.
