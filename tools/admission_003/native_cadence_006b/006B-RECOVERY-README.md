# CyberSand 006B recovery and integration donor

This package preserves the native-cadence mission's actual sources, compiled
binaries, original evidence, rejected approaches and independent qualification.
The donor remains **Experimental / Draft / HOLD**. Convergence007 owns final
runtime/default selection, combined sibling qualification and owner admission.

## Read these first

| File | Purpose |
| --- | --- |
| `006B-HANDOFF.json` | Machine-readable source identities, selected experimental configuration, qualified populations, exact157 compiled inputs, scientific limits and unresolved conditions. |
| `006B-CAUSAL-AND-QUALIFICATION-REPORT.md` | Standalone causal explanation, actual timing/CPU/frame results, Step authority correction, original qualification and graphical-route adjudication. |
| `006B-RECOVERY-MANIFEST.json` | SHA-256 and byte size of every outer archive member, except this manifest itself. |
| `source/changed-files.json` | Complete no-rename changed-file inventory against published B, with Git blobs, modes and byte hashes. |
| `source/changed-files/` | Readable exact source bytes for all changed files at the recorded evidence head. |
| `source/bundle-verification.json` | Explicit base-history prerequisites, bundled heads, required executed commits/trees and custody scope. |
| `evidence/ORIGINAL-ARCHIVE-MEMBERS.json` | Every original retained artifact ZIP and its original member hashes. |
| `evidence/EXPANDED-COPY-RECOVERY.json` | Exact locators for duplicate expanded files omitted from the outer package. |
| Separate `006B-DELIVERY-RECEIPT.json` | Final archive hash, independent archive verification and durable delivery references; kept outside the archive to avoid circular self-hashes. |

The source-level detailed reports are also readable under
`source/changed-files/tools/admission_003/native_cadence_006b/`.
Start with `timing-production-policy-report.md`,
`timing-priority-reversal-report.md`,
`timing-quiescence-windows-report.md`,
`qualification_population_02ee.md`, and the final handoff.

## Distinguish application source from compiled source

The actual cadence application and genuine native producer are
`02ee99eb882890301af2946c4566ab8b64e587eb`.
The separate published paused-Step application is
`33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1`.
Its native inputs remain exactly02ee; it reuses those genuine binaries without
rewriting their provenance or claiming a new build. Later evidence/report heads
are not substituted for actually executed application source.

The Windows DLL SHA-256 is
`f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad`.
The Linux SO SHA-256 is
`f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314`.
Their original producer archives are respectively
`evidence/hosted/production-48586115226/16425640956.zip` and
`evidence/hosted/production-48586115226/16424516814.zip`.
The same directory retains actual compiler/build records, controls and Rapier
acquisition. B's separately retained Linux native binary and original provenance
are under `baseline/`; they are not candidate binaries.

## Restore source history into an isolated checkout

The incremental bundle requires the authenticated history of published B:

`cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`

It does not contain a complete offline clone of the repository's large historical
documentation. Supply complete B commit ancestry and its prerequisite tree/blob
objects. A source ZIP, a depth-one checkout, or an unresolved `blob:none` partial
clone does not itself satisfy that requirement. `git bundle verify` must succeed
against the required existing history before importing the donor.

For an existing Windows Git checkout, the following PowerShell example uses
short extraction/worktree paths and creates a detached evaluation worktree.
Adjust only the two existing directory locations; no principal or sibling ref
is advanced by these commands.

```powershell
$csRepo = "C:\src\cybersand"
$csRecovery = "C:\cs006b"
git -C $csRepo cat-file -t cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f
git -C $csRepo bundle verify "$csRecovery\source\006B-B-prerequisite.bundle"
git -C $csRepo fetch "$csRecovery\source\006B-B-prerequisite.bundle" "refs/heads/renaissance/admission-003-native-cadence-006b:refs/remotes/006b/donor"
git -C $csRepo fetch "$csRecovery\source\006B-B-prerequisite.bundle" "refs/*:refs/remotes/006b/recovered/*"
git -C $csRepo worktree add --detach "C:\cs006b-app" 33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1
```

All bundled recovery heads are enumerated in `source/bundle-heads.txt`.
The bundle also preserves actual local specialist/source histories needed to
interpret earlier compiled and observed receipts. They are evidence identities,
not a recommendation to replace the selected application with an arbitrary tip.

The original wait-boundary application, observer, strict reader and scientific
join remain in the unchanged historical intake ZIP. Its nested bundle is
`source/Completion005-Q-prerequisite.bundle`. Independent verification checks
its actual original PACK: 851 original objects, 49 resolved B-history bases and
all 775 required post-B objects. Its three explicit prerequisites are all in
complete B history. The apparent extra-lineage problem recorded during intake
review came from an artificial shallow boundary and is explicitly superseded
by the raw-parent proof; no independent non-B history is required.

To import those historical observer refs after extracting the nested bundle:

```powershell
Expand-Archive "$csRecovery\intake\CYBERSAND-COMPLETION005-Source-and-Decision.zip" "$csRecovery\history005"
git -C $csRepo bundle verify "$csRecovery\history005\source\Completion005-Q-prerequisite.bundle"
git -C $csRepo fetch "$csRecovery\history005\source\Completion005-Q-prerequisite.bundle" "refs/completion005/final/*:refs/remotes/006b/completion005/*"
```

The complete proof is in
`evidence/scheduler/historical-intake-pack-verification.json`.

The donor checkout deliberately retains canonical runtime pointers. Use the
recorded targeted producer/consumer workflows and their strict source/binary
verification to materialize the actual candidate. Simply opening a checkout
with an older retained native binary does not test the new native code. The
three-checkout reuse implementation is retained in
`timing_native_runtime_reuse.py`; the original strict verifier is unchanged.

## Recover original raw evidence

Original artifact ZIPs remain byte-for-byte intact. Their nested members are
fully inventoried. Many expanded copies are omitted to avoid duplicating the
same raw trace, log or binary. For an omitted expanded path, look it up in
`evidence/EXPANDED-COPY-RECOVERY.json`, extract the named member from the named
original archive, and verify its exact size and SHA-256 before use.

Old expanded ETL cache copies were separately removed only after byte equality
with retained ZIP members was verified. Their original restoration locators
and hashes are in `evidence/parent/recovery-pruned-ETL-cache.json`. No original
ETL archive or unique measurement was deleted. Decoded records and the original
decoder identity remain available for numerical replay.

Historical source-and-decision material and the relevant original scientific
evidence are retained as unchanged archives under `intake/`. Their contents
retain the previous mission's own prerequisites and disposition. The original
failures, historical goldens, old collector statuses and exact-known-refusal
addenda remain separate.

Private acquisition URLs, build intermediates, reproducible full-source caches
and redundant application profile directories are excluded. These exclusions
do not replace or modify original measurement archives.

## Reproduce the relevant evidence

Use the exact commands, script identities and source/binary inputs in each
campaign receipt. The major populations are:

| Run | Scope |
| --- | --- |
| 48559922878 | Actual timer-path observation with API success/fallback witnesses; diagnostic application. |
| 48582678820 | Same-owner ready-resumption reversal; old3d application and its genuine DLL. |
| 48586115226 | Genuine02ee producers,72 original affected cases,112 fixed-work processes and original graphical comparisons. |
| 48589240923 | Separate primary Windows Step policy observation; retained failed collector plus narrow successful replay addendum. |
| 48590716573 | Actual World capacities1–32,64 processes; physical equality with seven explicit participation inequalities. |
| 48596112930 | GDS33617 follow-up using unchanged genuine02ee binaries:18 originals,600 protocol checks,1024 Steps and separately adjudicated original focused route. |

The baseline and candidate original bodies, source joins and numerical readers
are all preserved. Reader execution is not a new native process, sanitizer run
or graphical qualification. A fresh production comparison must retain the same
physical work, original watchdog, complete process population, actual runtime
identity and CPU/frame scopes.

For the experimental Windows cadence configuration, the relevant selectors are:

```text
CYBERSAND_NATIVE_OWNER_POLICY=owner_plus_one
CYBERSAND_NATIVE_CADENCE_MODE=published_poll
```

The separately qualified paused-status option is
`CYBERSAND_NATIVE_STEP_QUIESCENCE=1`.
The optional remaining-wait selector is
`CYBERSAND_NATIVE_CADENCE_MODE=interruptible_remaining_deadline`;
it is not globally selected. All ordinary defaults remain unchanged. Setting a
selector does not override availability/refusal or the authoritative owner,
generation, publication and completed-image checks.

## Independent archive verification

The separate verification receipt records checks of the outer archive, all
original nested archives/members, exact aliases, B's binary/provenance, selected
Git blobs, declared source trees and actual bundle PACK closure. The verifier
does not mistake an object available in the existing repository for an object
included in the bundle. Only declared objects from B's prerequisite history may
be supplied by the read-only base object database.

The verifier's synthetic custody controls include missing post-B objects,
undeclared thin bases, corrupted PACK bytes, false aliases and changed nested
members. These checks establish recovery integrity; they grant no additional
scientific exception, performance acceptance or merge permission.
