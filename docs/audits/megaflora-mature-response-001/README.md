# MEGAFLORA-MATURE-RESPONSE-001 evidence record (2026-12-14)

Dated evidence for the [reliability analysis](../../operations/megaflora/performance-001/mature-response-reliability.md).
This record grants no merge, Ready, runtime publication or gate change. Incremental
raw evidence (job logs, case artifacts, local runs) is retained outside the checkout
in the investigator's evidence directory; the digests below identify it.

## Identities

| Item | Value |
|---|---|
| Base (handoff main, unchanged at refresh) | `0a172ca675c7b7ece438703c8ff7f10b568d8d6d` |
| Instrumentation commit | `1bb66f082c`, tree `ef804918266f94e34ca0440199fd37b845861bbf` |
| Instrumented case file tested locally | `godot/tests/test_megaflora_performance_app.gd` SHA-256 `ab24f5c4e96cc6fe6ec881296bc555f6788c5606f730d44892cf1483c51e8f73` (identical to commit `1bb66f082c`) |
| Original case file | SHA-256 `329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40` |
| Linux native runtime | `e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`: source-built at the base in run `49333846791` (artifact `linux-runtime`, ZIP `30eb93dd…`), equal to the committed LFS object |
| Windows native runtime | `d05d5a0793cfa1d44f8ceca34830d2792e9fdcfcf599193a135bee481a0822a1`: source-built at the base in run `49333846791` (`native-candidate-windows`, ZIP `8304be33…`), equal to the committed LFS object |
| Rapier (Linux / Windows) | `e2be5d38…6fc6e` / `8643a317…fd22` |
| Godot | 4.7.stable.official.5b4e0cb0f; Linux zip `0b1a6c54…cb73c` matches the workflow pin; Windows console exe `d8055fb8…161c` matches runtime provenance |

Refreshed PR state: #997 is an issue (admission register), not a PR. #1000 is Draft/HOLD,
unchanged at `eb9d5b77`; its neighbour optimisation was not revived. #1009 and #1012 are
merged and form part of the base. #1014 is open at `17ac2942`. #1024/#1025 are
Codex Draft consolidations. Attempt 3 of run `49350977611` was started by someone
else and was in progress during this work; it is not used here.

## Hosted index

`hosted-index.json` is produced by `tools/megaflora_performance/mature_response.py`
over the raw job logs of the Windows shard that ran the case (renumbered 48 in these
runs), the Linux shard-57 case artifacts and the per-run `execution-performance`
records (CPU model, wall time, result). Windows attempts:

| Run / attempt | Source | CPU | Result | Wall s | Growth start s | Growth ticks/s | FPS | Rest ticks/s | Paused pub/s | Frontier at end |
|---|---|---|---|---|---|---|---|---|---|---|
| 49258388051/1 | `1406bedb` | Intel Fam 6 Mod 106 | timeout | 1200.08 | 79.4 | 39.9 | 4.09 | 42.7 | 47.0 | mature-after-cut 33,837 |
| 49274686482/1 | `f889dd5f` | AMD Fam 25 Mod 1 | timeout | 1200.02 | 81.8 | 37.5 | 4.19 | 40.1 | 49.0 | damage-response 33,631 |
| 49283872534/1 | `a6dd8c57` | Intel Fam 6 Mod 106 | timeout | 1200.00 | 83.8 | 39.4 | 4.10 | 42.2 | 49.1 | mature-after-cut 33,748 |
| 49305133188/1 | `6b9cb882` | AMD Fam 25 Mod 17 | passed | 997.63 | 55.2 | 48.8 | 5.33 | 51.9 | 52.4 | complete |
| 49316476801/1 (main) | `09a8eb4e` | Intel Fam 6 Mod 207 | timeout | 1200.06 | 113.4 | 41.9 | 3.95 | 47.2 | 51.3 | mature-after-cut 33,835 |
| 49316609434/1 | `961de3b9` | Intel Fam 6 Mod 173 | passed | 1081.75 | 85.3 | 46.6 | 5.11 | 50.3 | 48.6 | complete |
| 49333846791/1 (main) | `0a172ca6` | AMD Fam 25 Mod 17 | passed | 990.09 | 55.2 | 49.4 | 5.28 | 52.3 | 52.2 | complete |
| 49350977611/1 (#1014) | `17ac2942` | AMD Fam 25 Mod 1 | timeout | 1200.00 | 72.3 | 39.0 | 4.17 | 42.1 | 45.9 | mature-after-cut 33,748 |
| 49350977611/2 (#1014) | `17ac2942` | AMD Fam 25 Mod 17 | timeout | 1200.10 | 94.2 | 40.2 | 4.14 | 43.6 | 53.0 | damage-response 33,663 |

All nine used ANGLE on the Microsoft Basic Render Driver (D3D11 WARP, 10.0.20348).
Linux used Mesa 25.2.8 llvmpipe (LLVM 20.1.2): eight of eight passed (730–841 s, Intel
6975P-C/6973P-C/8573C, AMD EPYC 7763/9V74). Its two retrieved case logs show growth starts
of 13.1 s and 16.0 s, 57.4–59.6 growth ticks/s at 5.6–7.6 FPS, and exactly 60.0 resting
ticks/s and paused publications/s. Attempt 2's job 151924490688 log
(SHA-256 `e5294b4b…f663f`) also repeats output tails; the analyzer removes six duplicates.
Its case artifact (ZIP `a08873dd…352e`) gives the frontier above. Two later rows at
1,207.5 s and 1,210.7 s were emitted after the 1,200.1 s deadline while two 12-second
diagnostic captures timed out (`SNAPSHOT UNAVAILABLE`) before Job retirement.

Earlier failures that preceded this evidence and the original 1,800/1,200-second
parent/child inconsistency remain as recorded in the CI performance planning notes.

## Local runs

`local-runs.json` summarises them. Environment: separate WSL2 Ubuntu 24.04 clone at the
base (candidate: same commit with the instrumented case file), Xvfb `1920x1080x24`,
`LIBGL_ALWAYS_SOFTWARE=1`, Mesa 25.2.8 llvmpipe (LLVM 20.1.2), `taskset -c 0-3` on a
12-thread host, pinned Godot 4.7. Launches go through the unchanged runner's own
`run_case` (same command, isolated profile, environment, 1,200-second watchdog, native pin
`e8ba4c7b…` verified against the run `49333846791` runtime artifact). One native worker,
2,048 × 1,024, the registered recipe, every screenshot, census and persistence step.

Order: B1, D1, C1, B2, C2, B3, C3, D2. Pairs are (B1,C1), (B2,C2), (B3,C3).

| Run | Variant | Wall s | Result / checks | Growth window (app clock) | Growth frames, p50/p95 ms | Response Steps | Regrown cut cells |
|---|---|---|---|---|---|---|---|
| B1 | untouched base | 625.2 | passed, 1,935 | 547.1 s, 32,770 ticks | 9,008, 57.4/80.5 | 723 | 2,005 of 2,670 |
| C1 | instrumented candidate | 626.8 | passed, 1,935 | 547.4 s, 32,770 | 9,217, 55.9/78.4 | 723 | 2,005 |
| B2 | untouched base | 622.6 | passed, 1,889 | 547.0 s, 32,769 | 8,856, 59.9/77.3 | 677 | 1,968 |
| C2 | instrumented candidate | 626.5 | passed, 1,884 | 546.7 s, 32,771 | 9,183, 55.9/79.3 | 672 | 1,961 |
| B3 | untouched base | 611.3 | passed, 1,934 | 546.9 s, 32,768 | 9,685, 53.8/72.3 | 722 | 2,005 |
| C3 | instrumented candidate | 614.8 | passed, 1,934 | 546.3 s, 32,768 | 9,562, 55.3/70.1 | 722 | 2,005 |
| D1 | base + `frames+trace` observer | 626.7 | passed, 1,889 | 547.0 s, 32,769 | 9,619, 54.2/71.2 | 677 | 1,968 |

**Contention flag (recorded after publication).** A separate local Pixelboats functional
campaign (`test_pixelboats_lab_campaign.gd`, 244.8 s) ran on the same host from about
22:10:00 to 22:14:05 UTC. It overlapped B2 (22:03:12–22:13:35) for about 3.5 minutes, and possibly
the first seconds of C2 (from 22:14:12). Pair 2 is therefore contended. Without it, pairs 1
and 3 differ by +1.6 and +3.5 s, and the conclusion is unchanged. B1, C1, B3, C3, D1 and D2
did not overlap that window.

Base median 622.6 s (range 611.3–625.2); candidate median 626.5 s (614.8–626.8). Paired
differences (candidate − base): +1.6, +3.9 and +3.5 s. They are all positive but inside the 13.9 s
spread among baselines. Small instrumentation overhead cannot be excluded at this sample
size, and none is attributed. Check counts vary with the response-Step count, which follows
the cut tick; no failure was recorded. Every run kept about 600 s of headroom on this
faster host. That headroom says nothing about hosted Windows.

D1 per-frame and trace findings (Linux): median frame 54.2 ms; resting growth worker turns
16.68 ms apart (maximum 24.2 ms), 0 dropped-debt overruns, no render publication at rest;
resting literal Steps advance 0.99 ticks per rendered frame (51.8 ms median turn gap); damage
response native ticks 18.4 ms median (32.9 ms maximum) with 0.53 ms render captures of 224 KB
median dirty patches and no full refresh. Observer cost: 18.8 µs per frame.

D2 (`frames+render` observer with the existing `CYBERSAND_FOUNDATION_TIMING=1`, wall 611.3 s,
passed with 1,935 checks) splits the frame. `main.gd`'s own `_process` takes a median 1.0 ms (p95 5.3 ms)
in growth and 0.7 ms in literal-Step phases. The root viewport's measured render CPU takes a median
39.0 ms in growth, 39.5 ms in mature rest and 42.1 ms in damage response, of 55–63 ms frames.
Literal-Step cost under software rendering is therefore rasterization, not GDScript or material
upload (0.0–0.3 ms). `Performance.TIME_PROCESS` is a per-second maximum of process plus draw and
was not used for attribution. Observer cost: 21.7 µs per frame.

WSL2 caveat: Godot's monotonic clock ran 4.97% fast against system time (20.99 s against
20.00 s), so the application-clock growth window (≈547 s) is about 521 s of wall time.
Compare runs only by runner wall time.

## Probes

Headless synthetic pacing probe (`tools/megaflora_performance/pacing_probe.gd`). It is not
case evidence.

| Series | OS | CPUs | Hogs | Priority | Backlog | Ticks/s | Overruns | Max gap ms |
|---|---|---|---|---|---|---|---|---|
| windows-20s-powershell | Windows | 4 | 0 | normal | 3 | 60.00 | 0 | 17.8 |
| windows-20s-powershell | Windows | 4 | 4 | normal | 3 | 59.83 | 1 | 60.3 |
| windows-20s-powershell | Windows | 4 | 8 | normal | 3 | 59.97 | 0 | 31.6 |
| windows-20s-powershell | Windows | 4 | 4 | high | 3 | 60.00 | 0 | 28.6 |
| windows-20s-powershell | Windows | 4 | 8 | high | 3 | 59.95 | 0 | 43.2 |
| windows-20s-powershell | Windows | 4 | 8 | normal | 12 | 59.96 | 0 | 47.9 |
| windows-20s-powershell | Windows | 4 | 8 | normal | 3 | 59.95 | 0 | 32.6 |
| windows-10s-driver | Windows | 4 | 0 | normal | 3 | 60.00 | 0 | 17.9 |
| windows-10s-driver | Windows | 4 | 4 | normal | 3 | 59.99 | 0 | 27.3 |
| windows-10s-driver | Windows | 4 | 8 | normal | 3 | 59.85 | 0 | 32.2 |
| windows-10s-driver | Windows | 4 | 8 | high | 3 | 59.84 | 0 | 31.1 |
| windows-10s-driver | Windows | 4 | 8 | normal | 12 | 59.89 | 0 | 34.0 |
| linux-wsl-10s-driver | Linux | 4 | 0 | normal | 3 | 60.00 | 0 | 17.0 |
| linux-wsl-10s-driver | Linux | 4 | 4 | normal | 3 | 60.00 | 0 | 17.7 |
| linux-wsl-10s-driver | Linux | 4 | 8 | normal | 3 | 60.00 | 0 | 24.2 |
| linux-wsl-10s-driver | Linux | 4 | 8 | high | 3 | 60.00 | 0 | 32.2 |
| linux-wsl-10s-driver | Linux | 4 | 8 | normal | 12 | 60.00 | 0 | 24.4 |

Local host: Windows 11 Pro 10.0.26300 on 12 logical CPUs, with the probe process restricted to logical CPUs 0–3;
WSL2 for the Linux series. Only one of 16 runs dropped debt (one 60 ms gap). Neither the client
scheduler nor Linux reproduces the hosted Windows Server shortfall. The probe's purpose is a
same-runner hosted Windows witness.

## Commands

```text
python tools/megaflora_performance/mature_response.py <case.log> --process <case.process.json>
python -B -m unittest discover -s tools/megaflora_performance -p test_mature_response.py
python tools/megaflora_performance/pacing_probe.py --godot <Godot 4.7> --output <probe.jsonl>
# local graphical runs: xvfb-run … taskset -c 0-3 python3 <driver around run_godot_regressions.run_case>
#   observer: --script <abs>/tools/megaflora_performance/mature_frame_observer.gd with DIAG_OBSERVER_MODE
```

## Unavailable measurements

* Hosted Windows `worker_overruns`, phase budget and worker traces: the instrumentation is
  new, so no hosted Windows run has recorded them.
* Windows WARP locally: the only local Windows graphical route would open windows on the
  shared desktop, which Codex operates. Not attempted.
* Physical GPU (TITAN RTX) graphical control: not run, for the same reason.
* Startup split on hosted Windows: hosted case logs carry no timestamps before the first
  progress row. The new `startup`/`fixture-install`/`seed-census` phases provide it from
  the next hosted run.
