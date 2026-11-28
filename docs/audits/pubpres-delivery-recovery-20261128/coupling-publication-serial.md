# Coupling-only publication serials after owner retirement

On 2026-11-28, the same Windows headless regression ran on
`cc82ceaf38d666233cd24918279dbdbd5e2af4b2` and on the separate follow-up
that changes only serial assignment in the simulation worker. The full
fallback and the normal paired early and full packets use the production
publication methods. The fixture retires the physical owner deterministically
on the same thread, with one native worker and a 128 × 128 native World.

| Observation | Original | Follow-up |
|---|---:|---:|
| First early/full pair | 1 | 1 |
| Worker serial after refusal, physical mailbox empty | 2 | 1 |
| Full fallback, physical mailbox still empty | 3 | 2 |
| Next owner's early/full pair | 4 | 3 |
| Eligible coupling publication | 5 | 4 |
| Falsely counted missed publications | 1 | 0 |
| Missed publications counted when a consumer skips one real coupling packet | 1 | 1 |
| Checks failed / executed | 2 / 11 | 0 / 11 |

The fixture uses the actual publication counter and latest-value mailbox
readers. The repaired worker allocates the coupling-only serial after the
final epoch and running checks under the mailbox mutex. An early packet for
a full snapshot reuses the serial reserved for that snapshot. On the same
repaired checkout, the existing Workbench physics publication test passed all
64 checks and the retained material baseline passed all 24.

Run from the source root with the source-matched native libraries available.
Both invocations used a 100-second watchdog.

```powershell
Godot_v4.7-stable_win64.exe --headless --audio-driver Dummy --path godot --script res://tests/test_workbench_coupling_publication_serial.gd
```

| Windows input | SHA-256 |
|---|---|
| Official Godot 4.7 `5b4e0cb0f` | `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| CyberSand native DLL | `0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8` |
| Rapier 0.35.2 DLL | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` |

The delivery campaign for the original source keeps its own package and
qualification record. This follow-up received a separate local run.
