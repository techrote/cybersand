---
title: CI Renaissance exact-source acquisition experiment
status: Historical evidence
document-kind: audit
scope: Independent twelve-trial source-only acquisition study registration
last-reviewed: 2026-12-02
---

# Exact-source acquisition experiment

**Production disposition: PERFORMANCE HOLD.** This independently reviewable
experiment leaves ordinary checkout, all runner caps, source/runtime custody,
fresh regression execution and coverage reducers unchanged. No hosted result
is asserted by this registration. Its exact population and implementation
identities are in [the frozen registration](source-fetch-experiment-registration.json).

## Question and controlled comparison

The completed [archive checkout experiment](checkout-observations.json) found
only modest changes in validated source preparation: Linux median 27.902223 to
27.434616 seconds and Windows 39.078 to 37.641 seconds. The action's object
retrieval remained around 22–24 seconds; fetching every branch and tag also
made the two arms sensitive to unrelated publications. That evidence supports
investigating source acquisition, without establishing that a new mechanism
will be faster after its own integrity checks.

The control uses the same pinned checkout action, immutable execution SHA,
`fetch-depth: 0`, `lfs: false` and `persist-credentials: false` as the existing
regression source route. The candidate starts an empty child repository and
performs one credential-free fetch of that exact SHA from the fixed public
repository. It retrieves the entire source ancestry and full working tree,
including the archived binary evidence. It does not perform the predecessor's
shallow-then-unshallow sequence; that prototype remains unwired.

Linux executes control/fresh/fresh/control/control/fresh; Windows executes
fresh/control/control/fresh/fresh/control. Each platform retains three trials
per arm on one worker. Windows starts only after Linux finishes, including a
failed Linux job, so the study's peak is one worker. This is a twelve-trial
population. Failures retain their original receipts and logs; no automatic
retry or replacement trial changes that population.

## Trust and input boundaries

The frozen workflow stages two hash-checked helper programs in the runner
temporary directory before any checkout. The staged bootstrap and verifier
run outside the fetched child. Only after exact source identity, complete
object content integrity and matching committed helper bytes are established
does the workflow execute the child's collector and existing source controls.
The compressed embedded payloads decode to the exact repository helper bytes;
the focused workflow control independently compares both representations.

The bootstrap follows the existing Materials Lab clean Git environment
conventions. It removes inherited Git repository redirects, alternate object
stores, config injection, template and executable-path overrides, askpass and
credential-helper use. System/global Git configuration is excluded during the
fresh acquisition. The original runner's six supported checkout conversion
settings are captured as validated enums and reapplied locally before checkout.
Effective settings and both platforms' physical protected-input hashes must
agree across the arms. Required LFS paths retain the exact committed pointer
bytes, without runtime acquisition or an implied runtime pass.

All historical source objects reachable from the frozen source must exist and
pass full `git fsck`. Stored unrelated objects, promisor acquisition, shallow
history, borrowed objects, grafts and replacements are refused. Every existing
literal compatibility pin must remain in the source ancestry; intake has 23
unique pins. The original material compatibility command executes independently,
followed by the source-derived plan and the Linux supplemental and Windows full
protected-input inventories. The registered current inventory is 565 Linux and
533 Windows cases in 36 and 34 shards. Actual source discovery remains required.

The full ancestry and exact-input checks are input preparation. They do not
establish any runtime build, fresh case execution, graphical fixture, natural
process exit or coverage result.

## Honest performance denominators

`admission_seconds` is the primary mechanism comparison. The control pays for
today's checkout envelope. The candidate pays for its complete acquisition
envelope, including every new source/history/fsck/LFS/ref/configuration guard,
plus the entire measured Python provisioning, trusted-helper staging and settings preparation cost.
That once-per-worker preparation is charged in full to **each** fresh trial;
it is not amortized across the three candidate observations and is not charged
to the current control. The first clock is taken by the preinstalled runner Python before setup-python.
The final clock is taken after trusted staging and settings. Both Python versions,
monotonic clock implementations and resolutions are retained; changed or
contradictory clocks fail closed. The timer includes the original provisioning
and preparation steps and their dispatch boundaries.

Common study checks start after this admission boundary. The control's optional
research fsck and pointer checks are therefore excluded from its admission
cost. Both arms separately retain common validation, actual material compatibility,
plan generation and protected-input timing. `trial_wall_seconds` is the actual
individual arm wall interval. `validated_total_seconds` adds the attributed
trusted preparation to fresh arms and retains all common checks. A difference
in this research total alone cannot establish a production benefit.

Original provider logs remain necessary to distinguish the control action's
fetch and checkout groups. Candidate command receipts retain every exact argv,
original exit and elapsed interval, plus the complete original Git output hash.
The reducer checks timing nesting, complete command population, source/run/attempt,
physical inputs, pointer inventory and same-worker identity. It hashes and
parses each original receipt from the same captured byte buffer. Matching but
malformed digests, zero inventories, failed original commands or omitted new
guard cost remain failures.

## Resource bounds and retained observations

Each new arm requires at least 4 GiB free storage and no prior registered child
checkout. Cleanup accepts only its exact direct child and refuses symlink or
path escapes. Logs, receipts, plans and comparison files remain in a sibling
evidence directory throughout cleanup. Windows read-only Git objects use the
same narrowly bounded cleanup handler as the preceding checked experiment.
Artifacts retain the existing 90-day obligation.

The public-origin candidate step has a ten-minute provider timeout; the full
object fsck has its own 180-second bound. Neither failed transport nor integrity
failure falls back to another source. Point memory observations are explicitly
not peak RSS. Actual provider job clocks will own experimental runner consumption;
the attributed per-arm setup cost must not be mistaken for additional actual
worker executions.

## Qualification and remaining limitations

Thirteen existing actual small Git-transport controls and twenty-two new bootstrap,
reducer and workflow controls passed locally. These include retained deleted
historical bytes, merged ancestry, unrelated-object exclusion, original failed
fetch, source/ref boundaries, isolated configuration/template hooks, changed
trusted bytes, LFS substitution, complete trial population, fair preparation
charges and actual bounded cleanup. Actionlint 1.7.12, provider policy and bounded
scheduling policy also passed. Independent source review precedes launch. The first review found that Python
provisioning preceded the original preparation clock and that synthetic receipts
could contradict the source-ref inventory or reuse another trial child. The
prelaunch correction charges provisioning, reconstructs the exact single-ref
digest/count and binds the candidate child to its original trial sequence.
Those synthetic witnesses remain separate from the earlier hosted archive study;
no hosted source-fetch result existed when they were corrected. Canonical bootstrap
and preparation JSON also use explicit LF bytes so Windows text translation
cannot invalidate the original byte binding during independent reduction.

Three observations on one worker per platform do not remove host, network or
page-cache effects. All-ref control contents can change when unrelated refs move.
The original full source identity remains fixed, and all such ref differences
must be reported. There is no assumed transfer-size saving or measured ordinary
runner-minute reduction. The new guards may eliminate any acquisition benefit.

Only the principal may publish and schedule the isolated branch after checking
shared demand. A subsequent production proposal would need matched input
success, a useful conservative admission benefit, independent review and the
complete applicable source-bound ordinary qualification. Reversal is immediate:
leave current checkout untouched and remove this isolated workflow/helper unit.
