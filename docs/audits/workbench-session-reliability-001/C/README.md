---
title: Workbench session qualification apparatus
status: Current
document-kind: audit
scope: Focused ordinary Workbench session coverage and independently retained execution results
last-reviewed: 2026-12-03
---

# Workbench session qualification

This maintenance campaign supplements the complete Godot regression corpus. It
does not replace existing qualification, change assertion thresholds, investigate
historical engine faults or establish physical Windows/NVIDIA acceptance.

## Executable coverage

`tools/ci/workbench_session_cases.json` maps ordinary S01–S10 session requirements
to retained fixtures and the focused navigation, preferences and Engine Lab
regressions. `tools/ci/run_workbench_sessions.py` discovers those fixtures through
the existing Godot runner. Each process retains its existing timeout and strict
diagnostic checks. Every phase additionally needs one complete successful
assertion footer and a successful natural process exit.

Authored canvas, generated World and worker-preference pairs use the same new
isolated user profile in two separate processes. Each repeated pair gets another
profile. A failed author/write phase blocks its dependent read and remains a
failure; an unexecuted read is never counted as a passed process. The original
environment's reopen selectors are cleared before preparing each phase.

```sh
python3 tools/ci/run_workbench_sessions.py --list
python3 tools/ci/run_workbench_sessions.py --godot /path/to/pinned/Godot \
  --output /new/evidence/path --repeat 2
python3 tools/ci/run_workbench_sessions.py --godot /path/to/pinned/Godot \
  --output /new/graphical/evidence --graphical --family S10
python3 -m unittest discover -s tools/ci -p test_workbench_sessions.py
```

`--case` and `--family` explicitly select a smaller supplementary scope.
`--graphical` requires an actual display and retains Compatibility rendering;
Windows uses its supported ANGLE driver. It cannot reduce original watchdogs.
No headless result establishes the display-dependent checks' success.

The default requires committed application/test/tool inputs. Local development
may explicitly use `--allow-worktree`; its complete actual input hashes and
changed file names are recorded. Generated untracked `.uid`/`.import` sidecars
are not promoted into source. All tracked sidecars remain identity inputs.

The runner verifies materialized native/Rapier library bytes against their actual
provenance and compares native source inputs with the checkout. An explicit
`--native-provenance` may identify a separately built candidate; it cannot waive
the binary or source comparison. Engine version and executable hash, Git commit
and tree, source hashes, run/attempt, original logs and process observations are
retained. Source/runtime changes during a cohort invalidate its result.

Output paths must be new or empty, so a retry cannot overwrite an earlier
attempt. The report distinguishes planned phases, actual processes, blocked
reads, successful footers, natural zero exits, unsuccessful exits and complete
qualification. Its timings measure whole fixture processes, not individual UI
transition latency or owner-machine responsiveness.

## Apparatus controls

The initial nineteen runner controls covered the original footer forms, missing/duplicate or
contradictory receipts, malformed assertions, wrong phase, zero-exit incomplete
processes, unsuccessful exit despite a successful footer, isolated profiles,
blocked dependent reads, incomplete denominators, wrong-source libraries,
unmaterialized LFS pointers, preserved original evidence and unchanged timeout
floors. These are ordinary synthetic records; no unsafe application state is
constructed by the reporting controls.

The integrated apparatus now has 61 passing Python controls: 29 runner controls,
17 independent reducer controls, six package controls and nine shipped-launcher
controls. Sixty use synthetic records and one executes a benign child to verify
scoped environment and output handling. The reducer re-reads original logs, checks the complete ordered matrix,
replays each phase's registered environment/profile/source/attempt context,
checks the exact import and fixture project commands, and rejects a changed
watchdog, skipped execution or contradictory graphical claim. Source identity
covers the complete `tools` helper closure used to stage the evaluator.

`tools/ci/verify_workbench_sessions.py` independently reduces a complete campaign;
smaller selected diagnostic scopes retain their own runner receipts but cannot
qualify the full owner evaluator. Package and downloaded-launch commands are
described in [the portable evaluation contract](portable-evaluation.md).

## Incomplete first integration attempt

The first 13-phase cumulative attempt at source `815b88b6e` stopped during ordinary
import after 12.682 seconds with process status `-9`. No application fixture was
executed and no assertions were counted. The original log contains the normal
engine/extension banners without an application error diagnostic. The execution
environment had limited available memory at observation time; the reason for
this process result was not established. The original receipt is retained at
`/dev/shm/workbench-session-c-integrated-first` and its reduction is in
`incomplete-integration-attempt.json`. This attempt is separate from the six
successful original baseline processes and from later qualified source versions.

## Qualified local integration

The frozen application/tool checkpoint `fb25592ff4237ca90d84f9caeb7050fb5bbe77b4`
completed all 14 registered Linux fixture processes with 674 successful original
assertions/checks and natural zero exits. The ordinary import also exited
naturally with zero status. The independent reducer replay passed against the
original logs and phase contexts before subsequent apparatus edits.
`integrated-linux-qualification.json` retains the exact source, engine, libraries,
process outcomes, original log hashes, functional receipts and observation scope.

The real native Engine Lab fixture requested a ten-second uninterrupted capture
and reported 9.981054 seconds of measured elapsed time, 591 native ticks and zero
Rapier steps in its blank Workbench. Its two session transitions and restored
clock settings passed. Authored and generated projects reopened in new processes;
worker preferences passed the original unit, same-process next-worker and fresh
process readback phases.

These are focused functional results on shared Linux, with one sample per phase
at this checkpoint. They do not establish Windows/default-driver delivery or a
user-visible performance improvement. The separate original `-9` import attempt
remains incomplete. Whole fixture times and available direct-process peak RSS
remain observations; absent resource readings remain null.

## First hosted attempt

[The first hosted register](hosted-attempt-001.json) binds run `46999911850`,
attempt 1, to source `abed743f898a41c9c7c912efae9bb38010bf3ffe` and its original
job and artifact identities. Both platform jobs stopped in qualification setup;
**zero Godot imports and zero Workbench fixture processes executed**.

Linux passed all 61 session apparatus tests, then the workflow incorrectly used
unittest discovery for the existing process-owner suite whose custom CLI must
initialize an output directory. Windows passed 60 of 61 apparatus tests; one
synthetic expectation compared an unresolved 8.3 temporary path with the correctly
resolved engine identity. These require narrow workflow/test corrections and
fresh qualification. They do not establish an application defect or an
application success rate. The portable build and downloaded-launcher job did not
execute. Original setup failures and decoded log hashes remain retained.

## Hosted graphical campaign at a14873014

[The second hosted register](hosted-attempt-002.json) retains run `47001643868`,
attempt 1, and exact application/tool source
`a14873014fb5912e3749c46e8d7aa70a26a3ffb9`. Both platforms completed all three
fixed fifteen-phase matrices. Their original imports also exited naturally
with zero status.

| Platform | Fixture processes | Natural zero exits | Functional checks | Functional failures |
|---|---:|---:|---:|---:|
| Linux, graphical X11 | 45 | 43 | 2,172 | 2 |
| Windows, graphical | 45 | 45 | 2,181 | 0 |

The Linux failures were the original native Engine Lab Pause compound assertion
in repeats 1 and 2; repeat 3 passed. Those original receipts did not record the
capture-state and cancellation-text operands separately. The source has a
status-loss path in which ordinary refresh can replace the cancellation Label,
but those two logs alone do not identify the false operand. All other registered
Linux phases passed in all three repeats. Per-case outcomes remain separate
from any claim about underlying failure probability.

Both downloaded artifact ZIP identities and original log/context hashes were
replayed. The original source-matched verifier passed the complete Windows
campaign and continued to refuse the failed Linux campaign. A local environment
restart cleared temporary copies; the original hosted archives were recovered
again with the same authenticated hashes and preserved in the workspace.

The cumulative failure correctly prevented portable package construction and
the downloaded-launcher job. There was no evaluator archive or shipped-launcher
execution in this run. Later feedback and capture changes are separate source
and need fresh qualification; this campaign contains no Engine Lab screenshots
and establishes no physical owner acceptance.

## Accepted-main baseline

[The reduced original baseline](baseline-qualification.json) records two fixed
Linux repeats of three unchanged fixtures against accepted main
`7b991938a2b66e3d82e062873eac654eada02282`:

| Fixture | Executions | Assertions per process | Natural zero exits |
|---|---:|---:|---:|
| Feature launcher | 2 | 43 | 2 |
| Worker preference | 2 | 31 | 2 |
| Full native Engine Lab | 2 | 94 | 2 |

All six processes passed. The exact native and Rapier hashes are recorded in
the JSON; all 115 native source input hashes match the retained native library.
This small ordinary baseline establishes apparatus operation and preserves
unchanged functionality. It is not a reliability-rate claim or qualification
of the subsequent maintenance correction.

Local graphical setup was unavailable initially: no Xvfb binary or `sudo`, and
unprivileged acquisition through the configured package mirror returned HTTP403.
The runner's graphical mode remains executable on supported hosted displays;
actual graphical and Windows outcomes require their own receipts.
