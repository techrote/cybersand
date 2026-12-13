# Owner playthrough: matched physical progression and cost

**Experimental / Draft / HOLD.** These are actual engine observations for
issue #983, not owner hardware acceptance. PressureFlow redevelopment remains
HOLD under #975. The tested application is
`3d4225da7ed6e0a593ef71a0b155155ed03d6438`, tree
`ff0edd3eb459af918ff1887fb9114e9a51965ea5`.

## Authenticated population

[Run 49072655952](https://github.com/techrote/cybersand/actions/runs/49072655952)
executed separate Linux and Windows timing jobs using freshly built, pinned
native runtimes. Each Water job passed its import and all 32 observations:
24 unthrottled coupled runs and eight ordinary graphical cadence runs. The
two operating systems therefore provide 64 completed observations, with no
invented performance threshold substituted for the actual result.

The authored workload is the original 1024×512 Amphibious Transition with the
ordinary raycast Amphibian. Each unthrottled case completes 900 actual native
and Rapier intervals, conserves the closed native Water quantity and retains a
fixed physical interval of 1/60 second. Each of six configurations runs with
one and six requested workers, then repeats in reverse worker order on the
same isolated host. Reported final vehicle position, rotation and linear and
angular velocity agree across all four runs of each configuration on each OS.
That is a comparison of those reported fields, not a full World byte-equivalence
claim. The timing populations do not replace pathological stress qualification.

Both hosted machines expose four logical CPUs. Requested/configured worker
count and observed native task claimants are recorded separately. For example,
the six-worker PF bulk case observed up to four claimants; the one-worker case
observed one. Claimants do not measure CPU utilisation or establish scaling on
the owner's six-core Ryzen.

## Coupled throughput

These ranges are the two complete 900-interval measurements, in actual coupled
steps per wall-clock second. They are unthrottled headless capacity, not displayed
FPS. Linux and Windows used different hosts; this table is not an OS contest.

| Retained Water configuration | Windows, 1 worker | Windows, 6 workers | Linux, 1 worker | Linux, 6 workers |
| --- | ---: | ---: | ---: | ---: |
| FreeMass original | 323–335 | 333–336 | 395–397 | 415–417 |
| PF standard, calm reservoirs | 251–257 | 258–268 | 297–300 | 326–327 |
| PF bulk + inertia, gas off | 116–120 | 159–166 | 125–126 | 187–194 |
| Gameplay Wave | 126–129 | 184–185 | 161–164 | 225–228 |
| Wave Fast Lip | 86–87 | 130–131 | 108–109 | 165–167 |
| PF bulk + inertia, PF-gas on | 70–77 | 105–116 | 81–82 | 123–130 |

The measured worker setting is effective on this route: the heavier profiles
gain throughput with six requested workers. PF bulk with inertia costs more
than Gameplay Wave here, and enabling PF-gas adds a further measurable cost.
PF standard is a distinct configuration and should not be conflated with bulk
inertia or gas when interpreting a generic “PressureFlow” report.

Stage means exclude the first 180 warm-up intervals; the throughput above uses
all 900 intervals, so it is not necessarily the reciprocal of the later mean.
On Windows with six workers, PF bulk without gas reports native means of
4.774–4.953 ms and total coupled means of 6.539–6.780 ms. Gameplay Wave reports
3.431–3.433 ms native and 5.148–5.171 ms coupled. Rapier remains approximately
0.079–0.086 ms in those cases. The observed additional cost is primarily in
native work, not a corresponding growth in the measured Rapier step. Native
time includes the whole native interval; it is not a dedicated Water-only CPU
measurement, and overlapping stage timings must not be added indiscriminately.

## Ordinary cadence and presentation

The graphical observer enters the original Workshop, drives into Water through
360 recorded preparation intervals, then measures six wall-clock seconds using
the ordinary P control and actual **Slow ¼** selection. It reads completed
native/Rapier turns and actual draw counts independently.

| Windows ordinary Workshop | Physical steps/s | Draws/s |
| --- | ---: | ---: |
| PF bulk, 1 worker, normal | 56.43 | 11.85 |
| PF bulk, 6 workers, normal | 60.13 | 15.49 |
| Gameplay Wave, 1 worker, normal | 60.24 | 17.09 |
| Gameplay Wave, 6 workers, normal | 60.54 | 19.52 |
| Slow ¼, all four matched cases | 15.09–15.19 | 23.71–25.76 |

The physical interval remains 1/60 second in every case. Slow ¼ reduces how
many physical intervals execute per wall-clock second; it does not reduce the
duration represented by one completed interval. Approximately 1.52 physical
seconds pass during the six-second Slow observation. Normal running advances
approximately 5.72–6.10 physical seconds on this Windows host. Linux normal
running measures 59.01–60.96 physical steps/s and Slow measures 15.12–15.26.

The actual Windows log identifies **ANGLE/D3D11 on Microsoft Basic Render
Driver**. Linux uses Compatibility with a software renderer. These draw rates
do not predict the owner's TITAN RTX. They do show why a low displayed frame
rate and a slow physical simulation need separate readback: the six-worker PF
case advances about 60 physical intervals per second while drawing about 15
frames per second on this hosted software-rendered machine.

## Long Coast and graphical cost

Both isolated Long Coast jobs passed all eight matched observations, bringing
the complete Water/Long Coast population to 80 observations across both OSes.
The scene is the principal 8192×1024 ocean canvas: 8,388,608 cells. Every case
completes the same ten authored neutral/forward/coast phases, with at least 990
actual physical intervals, retained Water and 11 framebuffer captures when
graphical. The measured route is Start Harbour and its ordinary transitions,
not the entire voyage or every alternative ocean world.

| Long Coast execution | Windows physical steps/s | Linux physical steps/s |
| --- | ---: | ---: |
| 1 worker, headless | 11.46–11.58 | 10.89–10.90 |
| 4 workers, headless | 20.74–21.34 | 18.45–18.83 |
| 1 worker, graphical | 4.85–4.91 | 6.06–6.10 |
| 4 workers, graphical | 7.20–7.36 | 8.11–8.12 |

The Windows Long Coast host is a different four-logical-CPU AMD runner from
the Intel Water runner. On this AMD host, four-worker headless native means
are 33.32–34.57 ms, with Rapier means 0.128–0.135 ms. Under graphical execution,
native means rise to 49.24–53.14 ms, while the recorded CPU upload work averages
123.52–126.98 ms. The recorded main-loop frame delta averages 129.90–130.29 ms.
Rapier medians remain 0.144–0.152 ms, although wall-time spikes raise its means
to 1.81–2.18 ms. Linux software rendering has a different cost distribution:
four-worker graphical upload averages 5.18–5.37 ms and its main-loop delta
about 120.8–120.9 ms. A single “Water time” cannot describe these pipelines.

These measurements expose native cost plus substantial graphical/publication
interaction on the hosted machines. Upload is CPU-side work; frame delta is
main-loop cadence, neither is a GPU timer. Native time can also rise when
software rendering competes for the same CPU. These observations do not isolate
the graphics hardware's independent cost or predict TITAN RTX performance.

The earlier observer deduplicates native timings by native tick; it does not
capture every completed native interval. Other stage values are sampled last
completed readbacks. In particular, `worker_step_ms` can describe a status or
coupling publication and must not be added to native time. The current
successor observer records exact completion timestamps, world/body identities
and separate render identities to make that distinction explicit. Raw samples,
sample counts, mean/median/range and complete phases are retained in the linked
summaries. No FPS acceptance threshold is inferred from these observations.

## Receipts and reproduction

- [Linux complete per-case summary](owner-playthrough-refinement-001/evidence/ci2-linux-water/summary.md)
  and [reported final-state comparison](owner-playthrough-refinement-001/evidence/ci2-linux-water/reported-final-state-comparison.json).
- [Windows complete per-case summary](owner-playthrough-refinement-001/evidence/ci2-windows-water/summary.md)
  and [reported final-state comparison](owner-playthrough-refinement-001/evidence/ci2-windows-water/reported-final-state-comparison.json).
- [Linux Long Coast summary](owner-playthrough-refinement-001/evidence/ci2-linux-boats/summary.md)
  and [Windows Long Coast summary](owner-playthrough-refinement-001/evidence/ci2-windows-boats/summary.md).
- Linux artifact `16658624204`, SHA-256
  `d01af6ca6c5b08931aba1fe20da782499a1e2f61268b943d704c528dc33c035d`.
- Windows artifact `16659138268`, SHA-256
  `80399bd3b67c5b17326aee92f0332cdc3cced8295c9b7e126339b75c6f640431`.
- Linux Long Coast artifact `16659696807`, SHA-256
  `a4c75243d24ab6eeaafed85eb4cf4b660d3a53013f46a624ef30f396f7cdad76`.
- Windows Long Coast artifact `16660215457`, SHA-256
  `f2a9f9dacc4f12a6469ceb64d7b2534f7fd148bdda9bb92468bdc97e61d60ab7`.

The committed `tools/owner_playthrough_refinement/summarize_observations.py`
verifies the downloaded artifact digest, producer run, application source and
native runtime before summarising it. Each summary records that analysis
tool's hash. Original logs, raw per-interval readbacks, recorded inputs,
screenshots and failed-case retention remain in the authenticated artifacts.
