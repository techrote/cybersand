---
title: Extracted evaluator index integrity and read-only source admission
status: Historical record
document-kind: audit
scope: Original sequence-11 Windows integrity failure, real Git controls and bounded release-observer correction
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [README.md, extracted-route-review.md, ../../operations/objectshard-mainline-convergence.md]
---

# Extracted evaluator index integrity and read-only source admission

**Draft/HOLD. The sequence-11 portable evaluator failed its final payload
integrity check. Its successful narrower execution scopes do not make the
package qualified. A new source and fresh delivery campaign are required.**

## Original Windows result and immutable custody

Application `089702de6d09a0a37175004021bdf9bbe4b59f96`, tree
`8dd78b83398d69cf103f67f90d4867fee6305c1f`, completed the source gates in
[delivery run 46233278984](https://github.com/techrote/cybersand/actions/runs/46233278984).
The [fresh independent Windows job](https://github.com/techrote/cybersand/actions/runs/46233278984/job/141279902524)
downloaded, authenticated, extracted and executed the exact uploaded evaluator.
The final actual `Verify Evaluator.cmd` failed with
`Changed evaluator payload: source/.git/index`. The separate subsequent
Materials Lab linker audit was skipped. Original failure evidence was uploaded,
and the guarded runtime publisher was skipped. No runtime publication occurred.

| Original artifact | Exact identity |
|---|---|
| [Uploaded evaluator](https://github.com/techrote/cybersand/actions/runs/46233278984/artifacts/15301879811) | Inner ZIP `CyberSand-ObjectShard-Mainline-Windows-089702de6d09.zip`, 1,507,256,548 bytes |
| Inner archive SHA-256 | `cedb16e071f770ae618891500521b6127b56f78273021f3f216bdbb7913e6f87` |
| Manifest SHA-256 | `aec88ff0ff6e93be7d4f6969623f15750adfa0764a382b331a9ce14583920b3d` |
| [Original failed execution proof](https://github.com/techrote/cybersand/actions/runs/46233278984/artifacts/15306097190) | 111,922,320 bytes, 4,000 ZIP members |
| Failed proof ZIP SHA-256 | `185ebb38ffce26e42f0bab9c4aab84dd876e2794c32e02b82b90a0feea921784` |
| Manifest's expected index SHA-256 | `70aed1ed652030a2ca0e4d0f9aa370f24e9fba967f1c58eb3e2ddbbc6fe2468c` |

The original combined payload guard requires a regular non-symlink file with
the expected hash. Its error alone does not distinguish missing, linked or
changed bytes. The failed index was entry 18,227 of 27,006 expected payload
files; the guard stopped before a complete post-execution census. Neither the
4,000-member proof nor the nested owner export contains the post-execution
index. Therefore the original evidence cannot establish its precise byte
change, prove that cached metadata was the only change, or exclude later
payload mismatches. That limitation remains explicit.

Independent reviewers authenticated narrower original results: 70 natural M4
case passes, 63 screenshot hashes, all three graphical compounds, all 44
RAMCACHE/Strata/shared/Lab cases, the actual ordinary/structural/persistent
launcher process trees, shipped DLL loading and local diagnostic collection.
The structural shortcut's paused readiness reports no attached structural
coordinator; falling/attached behaviour is witnessed separately by the M4
campaign. The deliberately terminated DLL probe is not natural-shutdown proof.
None of these observations replaces the failed final integrity gate.

## Reproduced query mechanism and rejected repairs

The executed `run_m4.py` input reader used the inherited `common.git` helper to
run `git diff --name-only -z HEAD --` over its registered scopes. Git's
[documented `diff.autoRefreshIndex` behaviour](https://git-scm.com/docs/git-config)
can update cached index metadata during a working-tree diff.

Isolated real repositories contained exact frozen Main/helper bytes. Archive
extraction and deliberately stale file metadata reproduced the input condition.
Before/after index bytes, staged object/mode identities, working-file hashes,
HEAD, tree, commands, outputs and natural process results were retained. These
are real Git diagnostic executions, not native, Godot or Windows application
qualification and not recovery of the missing original Windows index.

| Tested query | Clean content result | Raw index | Disposition |
|---|---|---|---|
| Original name-only query | No changed paths | Rewritten | Demonstrated mechanism |
| Name-only with optional locks disabled | No changed paths | Rewritten | Rejected repair |
| Name-only with auto-refresh disabled | All four unchanged paths reported | Preserved | Rejected false-positive admission |
| Both flags with name-only | All four unchanged paths reported | Preserved | Rejected false-positive admission |
| Both flags with numstat and renames disabled | Text controls clean; unchanged stale binary falsely reported | Preserved | Rejected after stronger regression |
| Numstat plus `--text` | Unchanged stale binary still falsely reported | Preserved | Rejected repair |
| Original name-only query with an external exact index copy | Clean text and binary correctly reported clean | Original preserved; disposable copy refreshed | Accepted bounded correction |

The numstat attempt initially passed content-edit, mode, deletion and changed
binary controls. A stronger real repository regression then included an
unchanged binary file with stale cached metadata. Both a binary extension and
a selected `.json` suffix were falsely reported. Adding `--text` did not correct
that behaviour. An independent control using the exact committed Strata PNG
also failed. The rejected test snapshot, six-failure source-test log and all
diagnostic outputs remain preserved. No clean-source oracle was weakened and
no such attempt was committed or published.

The final correction instead copies the exact actual index into an external
temporary directory and runs the unchanged original query against that copy:

```text
git -C SOURCE diff --name-only -z HEAD -- SCOPES
```

Only that subprocess receives `GIT_INDEX_FILE` pointing to the disposable copy.
The parent environment is not mutated. Git can perform its normal content
comparison and refresh that copy. The helper then requires the original actual
index to remain byte-identical. The original timeout, scopes and source query
semantics are retained. Parsing requires a terminal NUL, nonempty UTF-8 paths
and no duplicates; tabs inside a path remain ordinary path bytes.

Twelve real Git diagnostic arms retained clean text and binary content,
unstaged and staged content changes, both deletion forms, mode-only changes,
dirty binary content, Unicode/space renames and clean/dirty split-index cases.
The original index, working bytes, staged entries, HEAD and tree remain
unchanged by each query. The disposable indices actually refresh. Default rename detection
reports the destination, matching the original query; the selected destination
is still refused as an uncommitted input. Malformed, truncated, duplicate and
invalid-UTF-8 path outputs are refused by separate reader controls.
An initial binary diagnostic appended a NUL at the end of the 450 KB source
file and did not produce the expected binary record; that setup failure is
retained separately from the corrected leading-NUL control.

A staged-only mutation followed by restoring the working bytes to HEAD can
still yield an empty HEAD-versus-worktree diff. The raw index checksum remains
mandatory and refuses that mutation. The query alone is not complete staged
state or package integrity enforcement. The existing selected-input scopes,
sole native-manifest overlay exception, runtime confirmation, committed-source
and complete payload checks are unchanged.

Representative retained diagnostic identities:

| Independent record | SHA-256 |
|---|---|
| A temporary exact-index diagnostic, twelve actual arms | `29b8b8e8b4d6818be5a587eb3ba704df9ef57994368fe43c71e6609d0763f5f8` |
| A rejected clean selected-suffix binary variation | `20d6ce86e6ebb4bfd42d7350a5bf1b02487eff510a3d0a8f0860b6cb05f02cbc` |
| C rejected exact Strata PNG variation | `849f4a9b48d4d9ead1cb2b2ad3908530cfef1d06588f26c12e757a3ac8d3f798` |
| A earlier numstat controls, superseded by the clean-binary failure | `37aecc500d36d0ec18e0b0122799c1104664b4b4dbc92d204f9b2be6264f73dd` |
| C earlier mode/deletion/changed-binary edge controls | `9b11e965c197f79739410f95a5d8e7ae81b86b6aaadb080a14ad85a2f81f6074` |
| B actual extracted M4/graphics review | `b9951b3e688d9dd2ea57be18cd7ba3956efab370058f5036994bfa57ef6c2e27` |
| B actual extracted feature/launcher review | `162774863ff331bf764323d3c4fd656b74c5d77cfbf79026b19944eea4ae8868` |

## Failure-only evidence and next qualification

The extracted runner now retains failure evidence outside the installation
before re-raising the original exception. It captures the current index first,
including explicit missing/link/type/read-error states and bounded raw bytes
when available. It then retains the original index member from the already
authenticated ZIP and compares that copy with the already admitted manifest.
It sequentially visits every expected payload entry and records all mismatches
and read errors instead of stopping at the first refusal. Observation times and
metadata make clear that this is not an atomic filesystem snapshot.

The diagnostic performs no Git query, writes no package bytes and never
refreshes the admitted expected hashes. Generated cache and userdata entries
remain outside the existing `pristine=False` policy. An unavailable or partial
diagnostic is recorded where possible; a secondary diagnostic/write error cannot
replace the actual original exception. A census is never a passing qualification
result. The strict inherited package/source verifiers are unmodified, including
their byte-for-byte index requirement.

Focused regression tests use actual temporary Git repositories and ZIP/files
for this release-observer failure, with separately identified parser and error
injection controls. They do not create synthetic native or graphical success
witnesses. Request sequence 12 uses `delivery` with all runtime-reuse coordinates
null. It must build, execute source-matched gates, upload a new archive and run
that exact archive in a new independent Windows job before guarded publication.

No native simulation, Workbench, material, actor, publication, rendering or
persistence application code changes in this correction. All original failures,
archives and receipts retain their source identities. The separate unresolved
first Windows equipment-extent crash and its successful unchanged-source repeat
remain in the evidence chain. Physical acceptance, default activation and merge
remain HOLD; M5 remains separate.
