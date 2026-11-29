# GEN-006 recoverable Workbench failure publication race

Date: 2026-11-29. This focused record supports source fix
[`e7cb2eb2056ca052b98904e4b85c89e40747115e`](../../godot/tests/test_persistent_area_recoverable_workbench.gd).
Base application source was `9e8bfa3de9775b3e06da92a18a21582d2fd1b984`;
the fix commit tree is `85095c8aae43209d0a9871984b2c2ac9daf9579b`. The committed
test file SHA-256 is
`2e19989671cd04e4f327fabea3058f36951e815537a21dc24a6782195b3951e3`.

## Diagnosis

The failure was a publication race in the test. The simulation worker marks the
native World failed, and the persistent-area controller quarantines that owner
in its own process callback. Main consumes the worker's latest-value snapshot
in a separate callback. The old test waited only for `worker.has_failed()` and
`not controller.active_ready`, then immediately read `host.latest_snapshot`.
That read could still be the prior healthy snapshot. The native scheduling
capacity fault itself is real.

The fix retains the exact `active scheduling-core capacity exhausted` assertion.
It waits until Main publishes a failed snapshot on the pre-failure owner's
world generation, then joins that snapshot to the failed native resident's
area, handle, incarnation, and owner-fence generation. A test-only command-line
control delays Main processing to exercise the ordering adversarially.

## Source and runtime identity

The original failure came from [run 46203380354](https://github.com/techrote/cybersand/actions/runs/46203380354),
attempt 1, `ubuntu-24.04`, Linux Godot shard 11, at source
`9e8bfa3de9775b3e06da92a18a21582d2fd1b984`. Artifact
`linux-godot-shard-11-46203380354-1` (ID `15285964735`, 777,236 bytes) has
archive digest `sha256:bd5afe3e52f95056b29d5286c4a0c8d55f0e26212cfd8c6ac375f46b502a29fb`.
Its selected raw test log SHA-256 is
`4f54ab2e2101d5fe518852adbcada50e3a53727b49b12cd18f9b9a6e21dcc5e9`. The
job ended naturally with exit 1, 88 checks and one failure at the exact error
assertion.

Local reproductions used the same official Godot `4.7.stable.official.5b4e0cb0f`
Linux binary, SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`, and the
attempt-1 runtime artifacts from that run. Native candidate artifact
`15286826970` has digest
`sha256:b6a15a8535958fdb086025dbcc53bb2035b8f65f157ee01f8aa2c1af56acc51a`;
its native library SHA-256 is
`c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d` and
its `source-sha.txt` identifies native build source `c6aa0d87b59479749646d136ad62843728261ff9`.
The Linux runtime artifact `15286567681` has digest
`sha256:70677dabeb3cdc5c3bb888941589c3999799120288ce670dbe4934513e7e0dfc`;
its Rapier library SHA-256 is
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.

## Focused results

Each invocation used a fresh profile and evidence directory with
`--headless --path godot --script res://tests/test_persistent_area_recoverable_workbench.gd -- --persistent-start-paused --persistent-test-mode=write --persistent-test-workers=1`.
The test's startup and failure/publication waits are bounded at 180 and 15
seconds respectively; each process completed naturally.

| Source/test mode | Result | Engine log SHA-256 | Report JSON SHA-256 |
| --- | --- | --- | --- |
| `9e8bfa3de` unmodified baseline | exit 0; 89 checks, 0 failures | `7ab87f29188d8e32526e32df5367bbeb003576991237d8de1dbd832c43bdb416` | `a2199c7a457d1e469352999bc73a8fe2c17f4eb1c6b38257e9c19cd5ccdb8f93` |
| `9e8bfa3de` plus delay-only test hook (pre-fix); script SHA-256 `469683aefb9dfb17fe9cf1f9ab375a6d8b4a4d0d3d2c912df81ece7bc8da53c0` | exit 1; 91 checks, 1 original error assertion failure | `9f23bfe562b35310dedc794dfbdb301a0c4fe6f9a181f392e85b48cedc9060d3` | `44877128d816ce17bfc95842943f4040deaad72a43cd120041cf945bcaa324b4` |
| `e7cb2eb20` patched normal | exit 0; 95 checks, 0 failures | `c3cf1aefa1c7db5467fcf73c5d7d39055d7677f29163bed3cf15379ec0405d87` | `934cd016dcfc0713b82654af379e974f0662466335b0154685bacdb6e3114d54` |
| `e7cb2eb20` delayed Main publication | exit 0; 97 checks, 0 failures | `3fbebd5ed7b7fb8b05fdf8afb92199ee21d1cf5da0ea41676ac3f307d7d6e410` | `97174a57be1cf08799dab94955dd5f61b8fe2ba28bcfadb996fc6a4e91e9a80e` |
| `e7cb2eb20` strict-exit variant | exit 0; 98 checks, 0 failures | `ab719bffb3fffeda92ec0aeb5febd670eb62e4439f34ab32118c963f7558f45c` | `60aa1d5900ac19345935492a5cfa999a8b52b37dcd661034c00aebc1a76be0e8` |
| `e7cb2eb20` first-area variant | exit 0; 47 checks, 0 failures | `614b19a7ac87dae8ea6881a59b6020b2b4c4cee97e0f8ed138113d62b4079de9` | `a12849d926a559a513ae45b7aab1ec5bc5b13a0c4dc7f5befbbdf51dd8257aea` |
| `e7cb2eb20` during-Ahead variant | exit 0; 104 checks, 0 failures | `10f1f252d8a9cc83e0402d91741a1cb270912ab2cee1e49a3a2ece4006746f84` | `fd520dfd897187fdfd22b5c6e19ea6a8a165555a8a5ae22cc0de8c14405f9f40` |

The successful patched normal report joins failed tick 1 and error
`simulation_tick failed: active scheduling-core capacity exhausted` to active
Area A, handle 1, the same incarnation as before failure, and world generation
8 in both the snapshot and native owner fence.

The existing terminal console summary reports one more check than the saved
report JSON in all examined runs, including the unmodified baseline. This
pre-existing report-count discrepancy is outside the source fix; exit status
and failure arrays agree.

## Repository checks

`git diff --check` passed. `check_m11_consistency.py` passed with 18 retained
records and 28 source hashes checked. `retrieval_eval.py` completed over 199
documents and 33 questions (canonical hit at 1: 19; at k: 31). On this
lightweight 9e worktree, `check_docs.py` and `check_repository.py` reported six
pre-existing missing expected-fact references to five paths: `SOURCE-PROVENANCE.json`,
`docs/WEB_THREADING.md`, `tools/dev.py`, `docs/LOCAL_DEVELOPMENT.md`, and
`validation/browser-results.json` (the `tools/dev.py` reference is used by two
questions). The repository check also reported the intentionally unmaterialized
platform LFS runtimes after the exact Linux test binaries were returned to LFS
pointers. Neither checker reported a link or metadata error for this record.
