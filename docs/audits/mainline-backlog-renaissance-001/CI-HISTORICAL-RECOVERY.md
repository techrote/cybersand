---
title: Historical CI residuals and conditional archival decisions
status: Historical evidence
document-kind: audit
scope: Nine selected historical CI families, exact donor source, preserved failures and five conditional archival recommendations
last-reviewed: 2026-12-04
---

# Historical CI: retain useful evidence and separate pending admission

Nine historical CI PRs received targeted source review. Five completed
fan-out/storage experiments can be archived as historical evidence **only after
the owner explicitly selects the ordinary #877 strategy, chooses nonselection of
those alternatives and confirms original evidence retention**. This is not a
claim that #877 implements their experimental mechanisms. No PR was closed or
branch deleted. Four other PRs retain distinct residual value or an unresolved
technical admission path.

## Review method and source custody

The review enumerated each donor's complete change set from its merge base with
accepted main, read the relevant application-independent implementation and
assertion changes, and compared every non-audit changed blob with accepted main
`7b991938a2b66e3d82e062873eac654eada02282` and frozen CI candidate
`ef21476c230d19fe900cec103e13ecbc981e5f1a`. None of those complete changed files is
byte-identical to current main. That absence alone proves neither missing useful
behaviour nor safe retirement; the decisions below identify retained semantics,
deliberate nonselection and unique residuals separately.

The original executed merge sources for #708, #718, #731, corrected #735 and
#739 have complete trees equal to their respective current PR heads. #721's
same-worker experiment has a distinct apparatus API head and separately pinned
baseline/candidate arms. Its candidate arm is the actual PR source, not the
apparatus commit. Both identities are preserved in the original recovery record.

Thirteen original workflow identities were reauthenticated against the provider,
including both original policy failures. Complete current artifact pagination
found **260 unexpired artifacts, 590,554,368 bytes**, with the earliest expiry on
**21 December 2026**. Metadata authentication is not a new replay of all original
archives. The previous #877 source-bound recoveries retain the original raw
readback scope. The two failed Documentation job logs were freshly retrieved and
retain their explicit rejection of caps above eight; their hashes and custody are
recorded outside Git with the owner evidence bundle.

Source inventories, individual changed blob identities and tested-source tree
comparisons are in [ci-historical-source-register.json](ci-historical-source-register.json).
Original terminal identities are in
[ci-historical-run-authentication.json](ci-historical-run-authentication.json),
and artifact/failure custody is in
[ci-historical-custody-register.json](ci-historical-custody-register.json).

## Five conditional archival recommendations

| PR | Actual unique scope | Retained result and conditional disposition |
| --- | --- | --- |
| [#731](https://github.com/techrote/cybersand/pull/731) | Two files: 12/12 regression caps and their candidate assertion | GDE run [44974802645](https://github.com/techrote/cybersand/actions/runs/44974802645) succeeded, while Documentation [44974802604](https://github.com/techrote/cybersand/actions/runs/44974802604) failed scheduling policy. Preserve both. #877 selects ordinary 8/8; no separate correctness fix is lost. |
| [#735](https://github.com/techrote/cybersand/pull/735) | Five files: 16/16 caps, narrowly scoped policy exception, tests and documentation | The early roughly 15-minute result accompanied policy failure [44977850017](https://github.com/techrote/cybersand/actions/runs/44977850017). Corrected [44984940287](https://github.com/techrote/cybersand/actions/runs/44984940287) succeeded and reached workflow update at 20m22. Preserve the failed source and corrected source separately. |
| [#739](https://github.com/techrote/cybersand/pull/739) | Five files: Linux14/Windows18 scheduling with distinct 16/18 policy ceilings | Original [44989006830](https://github.com/techrote/cybersand/actions/runs/44989006830) succeeded. Shorter shard spans did not establish a shorter whole path. The owner-reported shared capacity is not an authenticated or reserved quota. Ordinary 8/8 remains selected. |
| [#732](https://github.com/techrote/cybersand/pull/732) | Three experiment files: stock versus copy-to-tmpfs execution for four Linux shards | [44976089046](https://github.com/techrote/cybersand/actions/runs/44976089046) completed the original 24 trials and 336 case executions. It copied an existing source workspace into RAM; it did not perform RAM-first checkout. Preserve that distinction and the full comparison. |
| [#733](https://github.com/techrote/cybersand/pull/733) | Three experiment files: mount tmpfs before direct independent checkouts and paired builds/runs | [44976706404](https://github.com/techrote/cybersand/actions/runs/44976706404) completed another 24 trials and 336 case executions. This is the distinct true RAM-first experiment. Its recovered medians were approximately 0.04–0.51% slower; no production benefit was established. |

These five records are classified **SUPERSEDED — CONDITIONAL RETIREMENT** with
proof kind **deliberate-nonselection**. The superseded item is their pending
production choice, not their historical scientific value. Preserve every
original branch and immutable source. The useful experimental harnesses and
negative observations remain accessible for a future explicitly owned study;
they are not imported into ordinary CI during this mission.

The three fan-out records can be reviewed together as one archival group, and
the two filesystem records as another. Acceptance of #877 by itself does not
authorize either archival action. The owner must also confirm nonselection and
durable raw-evidence custody. The precise source-bound conditions are in
[ci-historical-reviews.json](ci-historical-reviews.json).

## Four records retaining independent residual value

| PR | Classification | Actual remaining value and admission limit |
| --- | --- | --- |
| [#701](https://github.com/techrote/cybersand/pull/701) | TARGETED CORRECTION REQUIRED | The exact-current-main friend-playtest package is distinct from source-specific Workbench evaluators. Its one-page run/artifact search, latest-attempt naming assumptions and pre-upload staging copy need reconciliation with accepted retry custody and actual immutable archive extraction. Preserve it as a narrow convenience donor; do not merge the stale workflow or call it fully superseded. |
| [#708](https://github.com/techrote/cybersand/pull/708) | PARTIALLY INCORPORATED | Current Documentation already checks docs/provenance before native compilation, while the historical selective acquisition/shared-engine producer and explicit Gentek publication-request architecture remain distinct. Its [44903909709](https://github.com/techrote/cybersand/actions/runs/44903909709) fast contract pass did not execute application/Windows behaviour or establish matched performance. No runtime publisher or acquisition replacement is admitted. |
| [#718](https://github.com/techrote/cybersand/pull/718) | HISTORICAL EVIDENCE | A seventh Native family separates worldgen sanitizer execution, with matching matrix and custody controls. All twenty commands were retained in original [44948729271](https://github.com/techrote/cybersand/actions/runs/44948729271). The comparison shortened required-result time by 25 seconds while adding 298 runner-seconds and delaying first ordinary feedback by 209 seconds across different hosts. The selected source remains six families; the alternative is not qualified for current admission. |
| [#721](https://github.com/techrote/cybersand/pull/721) | HISTORICAL EVIDENCE | Its cold Make graph begins two long world-generation object compilations together and includes useful graph-specific rendezvous controls. Original [44959131042](https://github.com/techrote/cybersand/actions/runs/44959131042) preserved compiler/test commands but observed only a 1.0576% combined interval difference; the long sanitizer/showcase tail dominated. Current main has later accepted worldgen correctness work but does not contain this exact scheduling alternative. Keep its source and original profiles; do not add graph-specific assertions to a different selected graph. |

No independent implementation is recovered merely because it is missing from
main. #701 is a genuine bounded future projection, while #708 requires a current
publisher/acquisition decision and fresh applicable execution. #718 and #721
retain reusable technical evidence and unique alternative source; no closure is
recommended for them in this register.

## Selected infrastructure and next admission boundary

The mature independent admission remains frozen **#877**. It preserves accepted
#845 custody, conservative provider/cap policy, all original cases and independent
reducers. Historical component improvements already accepted into main are not
counted again as newly recovered features. See
[CI-ADMISSION-REVIEW.md](CI-ADMISSION-REVIEW.md).

The new session parent-budget correction is separate actual engineering: it
retains the original provider receipt and API response through portable delivery
and independently validates each full admission allowance and decreasing parent
budget. Its exact resulting CI/Workbench/session source has completed the Linux
and Windows apparatus campaign, recorded in
[session-budget-qualification-review.json](session-budget-qualification-review.json).
Complete application populations and physical owner acceptance have their own
gates; apparatus success does not substitute for them.
