# Independent checkout experiment review

CI-QUALIFICATION-RENAISSANCE-001. Reviewed sources `cb3ea572f`, `e344a48ac`
and corrected reducer `5279b1c85a9e9751336d776b21040019b6deb3dc`. The initial source
and apparatus review is followed by an additive original hosted readback below.
Ordinary GDExtension checkout is unchanged.

## Source and execution boundaries

Independent Git-tree enumeration confirms exactly **25 tracked archive chunks,
226,722,110 bytes**, excluded under the registered historical ambient evidence
directory. The workflow literal paths match the policy. All other tracked paths
remain materialized. Every arm checks exact frozen HEAD/tree, clean source,
skip-worktree inventory and complete HEAD-reachable Git objects. The sparse
action explicitly uses a 1 GiB blob filter, overriding the pinned action's
implicit blob:none sparse behavior; its source was independently inspected.
Any missing HEAD-reachable object refuses admission. Fetched-ref hashes expose
unrelated branch drift without relaxing required history custody.

Each arm runs actual material compatibility, both platform plans and protected
input hashing. Four-GiB free-space preflight and refusal of prior checkout
remnants keep failures explicit. Real Linux cleanup controls preserve an external
symlink target and sibling evidence while removing the owned checkout, and refuse
a registered checkout target that is itself an outside symlink. Native Windows
cleanup was not locally executed.

Literal Ubuntu 24.04 and Windows 2022 jobs run sequentially, one arm at a time.
Windows retains independent continuation after Linux failure. Opposite full/sparse
orders provide three observations per arm/platform. Read-only permissions, pinned
checkout of github.sha, disabled persisted credentials and run-unique concurrency
remain intact. The correct denominator is **validated preparation**, including
checkout, custody, compatibility, plans and input checks. It excludes cleanup and
final runner teardown. Host/network caches are not cleared; unrelated fetched-ref
drift must remain an explicit comparability limitation.

## Sensitivity controls and disposition

The original 18 controls passed, but independent synthetic receipts exposed three
admission gaps: malformed tree, malformed tree digest and zero total preparation
despite positive checkout/control intervals. These were apparatus controls, not
corrupt hosted observations. The corrected reducer derives the registered tree
from actual Git, validates digest and positive inventory shapes, binds protected
input counts, and checks positive finite timing envelopes with ten-microsecond
rounding tolerance. Its immutable ten-file snapshot passes **20 controls in
0.685 seconds**. All three original mutations now refuse. The adjacent
[machine-readable review](checkout-experiment-independent-review.json) retains
both outcomes and exact source/output hashes; raw outputs stay outside Git.

**SAFETY GO — PERFORMANCE BENEFIT INCONCLUSIVE.** Ready for the principal's
bounded coordinated experiment. Production checkout adoption remains PERFORMANCE
HOLD until actual original observations establish benefit across complete
validated preparation. No case, watchdog, runtime, evidence obligation or
mandatory workflow is removed or declared passed by this experiment.

## Independent original hosted readback

[Run 47001251488, attempt 1](https://github.com/techrote/cybersand/actions/runs/47001251488/attempts/1)
completed the registered input-preparation experiment on published source
`20be9f151771daa149d08299ac9c51aecfcc54c5`, tree
`2f2e53be3814030dff57970a9d2f50b77e9ef3ec`. Independent readback authenticates
the two original provider ZIP digests/sizes, CRCs for their 31 members each,
producer artifact IDs in original job logs, and exact published collector/policy
bytes. Replaying all twelve original receipts matches each original reducer's
source/tree/run/attempt, observations, medians and disposition.

| Platform | Original artifact | Full median validated preparation | Sparse median | Observed difference |
|---|---:|---:|---:|---:|
| Ubuntu 24.04 | 15670895551 | 27.902223 s | 27.434616 s | −0.467607 s (−1.6759%) |
| Windows 2022 | 15669807498 | 39.078 s | 37.641 s | −1.437 s (−3.6773%) |

The denominator includes all new source/history and compatibility controls.
Every arm retains 39,947 HEAD-reachable objects, the 565 Linux/533 Windows
source-derived cases and 36/34 planned shards. These are plan inventories, not
executed behavioral cases. Both workers record changing fetched-ref hashes:
Linux has two hashes and goes from 950 to 951 refs after the first arm; Windows
has three hashes while its ref count remains 951. Count equality alone would
therefore miss the Windows change. Host/network caches are also uncontrolled.

**Production PERFORMANCE HOLD is independently supported.** The modest observed
medians do not establish a worthwhile ordinary-workflow improvement under these
confounders. Input-preparation safety passed for this registered population;
ordinary checkout remains unchanged and no ordinary runner-minute saving or
behavioral qualification is claimed. Full original data and compact independent
digests remain available; the initial source controls above are not relabeled
as hosted performance measurements.
