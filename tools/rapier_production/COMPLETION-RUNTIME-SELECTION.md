# Completion runtime selection custody

The completion selection points to newly downloaded and independently audited
original archives. Backend builds use actual source
`42bcd6e3167a09e59a39877024dac6d6090f72f8`, tree
`eec6d2fc70da5cc022fced47e0a493c5068ba25d`; native extension builds use actual
source `86499bdab5bb281b8eae8b338675f9d3fcb87b26`, tree
`addabd20237401dba4802dd509dbb89e65f9ec54`. Native compiled inputs remain
unchanged; the build identities are retained rather than relabeled as a later
application source. Selection is not publication of the committed runtime bytes.

| Platform / component | Run | Artifact | Runtime SHA-256 |
| --- | --- | --- | --- |
| Linux backend | 46967366206 | 15653768496 | `c3ea8bf4f399d99996bdf1cfc2df8b00a4fb3e72abe91d95fc7d0379d13ca0e3` |
| Windows backend | 46967366206 | 15654532401 | `72882f67208e23e3caac810da283ca15ff5c1cb6bab475a6ba096a24f95cc1b8` |
| Linux native | 46963575232 | 15652740239 | `dec571b820bdb921c879e4936e58df041307b05745d9ce9b3c30f1692ec5103c` |
| Windows native | 46963575232 | 15650381284 | `040bab8a767121c47dcfc48fb2cb135ff13d767ce59e95f45135220df9df7d03` |

The complete archive SHA-256 values, exact run/source identities and original
artifact names are machine readable in `runtime-selection.json`. All four
actual downloaded ZIPs passed digest, size and CRC checks. Native validation
also checked full source/build-input equality, compiler/dependency identity and
ELF/PE x86_64 headers.

The backend reader recomputed all 162 original and 128 supplemental rows per
platform, including 108 required passes and four retained exploratory failures.
Twelve core lifetimes and six held-owner controls passed. The new source-declared
contact-space gate also passed all six lifetimes per platform, with 24 local
analytical impulse checks, 24 foreign-pair zero checks and 12 detached/rejoined
controls. Actual Windows executable identity is separately bound to the official
GUI executable; the backend generation input remains the official console
launcher. The original historical archives remain readable without inventing
this newer gate for earlier sources.

The companion native campaign passed all 192 normal, 192 ASan/UBSan and 192
actual Windows MSVC native tests. The unchanged sanitizer command disables
LeakSanitizer and does not establish a leak-sanitizer claim. All 16 Windows
process controls passed. Independent MSVC ZIP readback verified all 20 original
file hashes, the original build recipe, the default 1 MiB executable stack
reserve, and empty current non-breakaway Jobs with signaled retained handles.
The historical handle census remains incomplete and is not relabeled.

The selected corrective backend only adds contact World identity fencing to the
existing production repairs. Experimental CCD and batch-observation research
remain separate. Final cumulative application qualification, runtime publication,
fresh committed checkout and independent evaluator execution are still required.
The candidate remains Draft/HOLD pending physical Windows owner acceptance.
