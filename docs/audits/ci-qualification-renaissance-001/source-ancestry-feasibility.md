---
title: CI Renaissance exact-source ancestry feasibility
status: Historical evidence
document-kind: audit
scope: Unwired source-acquisition prototype and synthetic history controls
last-reviewed: 2026-12-03
---

# Exact-source full ancestry prototype

**Production disposition: PERFORMANCE HOLD.** The prototype is implemented and
thirteen actual small Git-transport controls pass locally. No ordinary workflow
uses it. No hosted acquisition timing, Windows execution or fresh game
qualification is claimed for this mechanism. The completed archive checkout
experiment remains a separate frozen twelve-trial campaign.

## Why investigate acquisition

The [archive checkout observations](checkout-observations.json) show provider
object retrieval medians around 22–24 seconds and complete all-ref Git storage
around 1.16 GB per fresh checkout. Omitting 226.7 MB of archived working-tree
files produced only modest total preparation differences. The pinned checkout
action's `fetch-depth: 0` code fetches every branch and tag, including active
programmes outside the frozen qualification source.

An earlier local partial-clone graph inventory had 922 origin refs, 118,635
origin-reachable entries and 39,916 accepted-main entries. It also had 43,244
and 11,016 missing-object markers respectively. These are graph observations,
not stored-byte or network-transfer measurements. The hosted archive experiment
later fetched 950–951 refs and retained 39,947 complete HEAD objects. None of
these counts establishes the cost of source-specific acquisition.

## Existing history obligations

The audited regression path uses immutable source identity and complete
ancestry. It does not use the names of unrelated remote branches or tags.

| Existing consumer | Retained requirement |
|---|---|
| Material compatibility baseline | Original baseline source blobs and ancestor relationship |
| Thirty reviewed material transitions | Each exact source commit is an ancestor of HEAD; original path bytes and committed review records remain available |
| Native capability route | Its pinned source commit and generated inputs remain in admitted ancestry |
| Linux/Windows regression wrappers | Exact current commit/tree, current tracked inputs and runtime source/hash identity |
| Retained PLAY readbacks | Canonical verifier bytes read from the exact tested source commit |
| 4LY003 readback and case fixtures | Exact current source/runtime and GitHub execution identity |

The baseline, transitions and native route together require 23 distinct
immutable commits. A read-only ancestry check found all 23 to be ancestors of
the tested archive-experiment source
`20be9f151771daa149d08299ac9c51aecfcc54c5`; all twelve hosted arms also executed
the existing material compatibility guard successfully. This is evidence for
investigating complete source ancestry. It is not permission to shallow away
historical blobs or replace the existing compatibility guard.

## Implemented prototype

`tools/ci/exact_source_ancestry.py` has separate `plan` and `verify` operations.
It does not launch network acquisition. A future registered provider step
would first use the pinned checkout action with the exact execution SHA,
ordinary full materialization, `fetch-depth: 1` and
`persist-credentials: false`. The source-bound plan emits this explicit argv
for a bounded provider step:

```text
git -c credential.helper= fetch --no-tags --no-recurse-submodules --unshallow origin <complete frozen commit>
```

The verifier requires the original fetch's zero exit; source/run/attempt and
the registered command must agree. It rejects changed source, modified or
assumed-unchanged tracked inputs, changed origin, shallow history, partial or
promisor acquisition, borrowed objects, grafts and replacement objects. It
requires all Git objects reachable from the frozen source, every immutable
compatibility commit in that ancestry, unchanged source refs and no stored
objects outside the frozen source graph. The current compatibility pins are
read from the committed module's literal data without executing the module.
Missing, duplicate or nonliteral direct registrations fail closed. The existing
compatibility guard remains authoritative for its complete behavioural contract.

Independent review demonstrated that a valid zlib historical blob stored under
the wrong object ID could satisfy the object-presence inventories. The corrected
prototype additionally runs bounded `git fsck --full --no-reflogs --no-dangling`,
refuses custom fsck policy, retains the original check diagnostics and exit, and
cannot report complete source history when content authentication fails. This
full object-read cost must be included in total validated preparation; it may
erase any acquisition benefit.

The source tree, full working tree and GitHub execution identity remain the
same. Runtime distribution, source/hash verification, all fresh cases and
both independent coverage reducers remain mandatory. The prototype reports
`source-history-only-not-behavioral-qualification`; it cannot grant a game pass.
Existing material compatibility, plan and runtime controls must still execute
after acquisition.

## Sensitivity controls

The fixture creates a real Git origin with a retained baseline, a deleted
historical file, a merged reviewed branch and a separate unrelated branch
with an annotated tag and unique payload. Actual shallow clone and exact-SHA
unshallow fetch prove that every expected source object and historical byte is
present while the unrelated commit, payload, branch and tag are absent.

Further controls reject omitted acquisition, incomplete upstream history,
missing historical blobs even while the current source is readable, changed
historical blob contents under an unchanged object ID,
source/origin/run/attempt, altered fetch registration, dirty or hidden edited
inputs, extra unrelated objects even without an extra ref, and original
nonzero fetch results despite a complete resulting graph. Moving the remote
branch does not move the frozen source in the local transport fixture. This
does not promise that GitHub will serve a no-longer-reachable commit; refusal
must remain a failure, without fallback to a newer branch tip.

## Remaining admission work and reversal

The prototype is unwired. A future small registered full-versus-exact-source
campaign must measure both cold acquisition operations, all verification,
actual compatibility, plan production, total validated preparation, source
object/storage inventories and original provider exits. It must validate
public GitHub transport and Windows behavior, preserve the provider's bounded
process lifetime, and then run complete applicable Linux/Windows behavioural
qualification before any named regression-job adoption.

The literal command and object-set check intentionally reject unsupported
initial repositories, unrelated refs, partial clones and unexpected objects.
Other workflows may need additional historical references; this audit covers
the two regression shard paths only. A future feature that requires a new
non-ancestor source or a tag needs explicit review. No general checkout
exception or global workflow change is proposed.

Reversal is to leave the current `fetch-depth: 0` regression checkout in place.
The prototype, its tests and this assessment can be removed independently of
the measured archive experiment, the scheduling model and all mandatory gates.
