---
title: Workbench session qualification apparatus
status: Current
document-kind: audit
scope: Focused ordinary Workbench session coverage and independently retained execution results
last-reviewed: 2026-12-02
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

Nineteen Python unit tests cover the original footer forms, missing/duplicate or
contradictory receipts, malformed assertions, wrong phase, zero-exit incomplete
processes, unsuccessful exit despite a successful footer, isolated profiles,
blocked dependent reads, incomplete denominators, wrong-source libraries,
unmaterialized LFS pointers, preserved original evidence and unchanged timeout
floors. These are ordinary synthetic records; no unsafe application state is
constructed by the reporting controls.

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
