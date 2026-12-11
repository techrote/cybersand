# Retained donor qualification: foundation Rapier identity correction

Disposition: **Experimental / Draft / HOLD**. This is a qualification wiring
correction. It does not establish application qualification or owner admission.

## Demonstrated mismatch and selected authority

The owner selected provisional foundation
`8a1c235842dc52fdd2929f631d81820d4d37348d`, tree
`ed8032d130a7c902a024cc8951481b1a58e8a364`. Its committed Rapier LFS pointers
already select the two runtimes below. The imported #949 and #947 application
workflows still compared materialized foundation files against their earlier
donor hashes. These exact comparisons would refuse the selected foundation
before reaching the retained application populations.

| Platform | Historical donor SHA-256 | Selected foundation SHA-256 | Foundation bytes |
| --- | --- | --- | --- |
| Linux | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` | 117,219,088 |
| Windows | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` | 9,985,536 |

The Linux pointer is
`godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so`;
the Windows pointer is
`godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll`.
Both were authenticated by reading the exact foundation Git objects and comparing
them with the isolated integration worktree's committed pointer objects.

## Exact correction

Four expected-hash literals change across two workflows:

- `.github/workflows/native-creative-authoring-003.yml`: update
  `RAPIER_WINDOWS_SHA256` and the Linux job's `RAPIER_SHA256`.
- `.github/workflows/water-dynamics-006-application.yml`: update the Linux and
  Windows `sha256sum --check --strict` expectations.

The acquisition commands, exact hash comparisons, source selection, job graph,
inputs, populations, thresholds, phases, defaults and deadlines are preserved.
No runtime file, LFS pointer, provenance record, dependency lock or donor branch
changes. The selected #949 and #947 commit objects and all historical donor
evidence continue to identify their original runtimes.

Inspection found no matching stale literals in the Strata workflows, Strata
packager, authoring packager, authoring result reducers or Water helper directory.
Strata's workflows remain explicitly fenced to their original donor branch.
Their unchanged `tools/ci/qualify_strata_worldgen.py` runner must be reused through
an authenticated cumulative-source route; a skipped donor-branch job is not a
pass. Water's retained application workflow also remains push-only on its donor
branch. This correction does not silently expand either trigger contract.

## Local validation and scope

The correction was prepared over isolated worktree commit
`cfaa16c79886e60933fc850c6745184154ab0efb`.

A read-only validation parsed both YAML documents with `yaml.BaseLoader`,
confirmed their six-job and four-job structures, and compared their complete
bytes against the previous committed versions with only the two authenticated
hash substitutions per file permitted. Both comparisons passed. The two
resulting workflow hashes in that isolated worktree were:

| Workflow | SHA-256 |
| --- | --- |
| `native-creative-authoring-003.yml` | `d9675438902293858da3f6d5215b9f57ba5dd5b1e4ba1c3ab9f8cac1487a3bbc` |
| `water-dynamics-006-application.yml` | `5a14d78bac8b3669181238c4bdaf591b7814d663cec3f87c4d7c46588e717526` |

The scoped whitespace check passed. No Actions job or application was executed
for this correction. Parent scheduling corrections may give the final integrated
workflow different complete-file hashes; the four-literal patch remains the
reviewable change. Final qualification still requires the completed foundation
from accepted main, the resulting exact candidate, all required populations and
the owner's admission decision.
