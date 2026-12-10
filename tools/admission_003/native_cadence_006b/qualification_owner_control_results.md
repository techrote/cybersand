# 006B independent bounded owner-priority control

**Result: the actual Windows control supplies evidence that owner scheduling can affect graphical cadence. It does not select a production policy.** The independent replay admits all eight sequential ABBA groups and 32 actual process lifetimes. Every process executes the same frozen application, genuine native DLL and original polling helper. The external controller changes only the authenticated native owner from relative priority 0 to +1 for eight requested seconds, then verifies restoration. Headless runs remain at about 60 Hz; graphical effects and their CPU/frame tradeoffs remain explicit.

## Source and control boundary

Frozen application/genuine producer: `3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9`, tree `2137678404f1b41ca3b51fca5507aa1cbeb23f57`. External observer: `1e3cf52340d3910699b611deb72d7c18a1f09e10`, tree `a147284c95584179546565bf7cb4910157d0d372`. Windows native DLL SHA-256: `2fbca7dde1ee2b5ac0ad62ba1d9facd1f1966f3de7dd71f7ff51afe6b06909ab`. The same pinned Godot 4.7 stable and original Rapier binaries are used in every arm.

The [actual control run](https://github.com/techrote/cybersand/actions/runs/48576283403) preserves a separate headless and ANGLE campaign. Each campaign runs wall and sand/water fixtures at one and four workers, with A/B/B/A assignment, 120 warmup ticks and exactly 600 measured native ticks. All companion commands use `arm=observation` and `published_poll`; the external intervention assignment is separate. Reference arms perform the same read-only controller work and never write priority.

**Scope correction:** the frozen collector receipt says the intervention is “inside the measured interval.” Its retained witnesses establish an authenticated intervention after the warmup marker and before supervised process completion. They do not independently establish full overlap with the 600-tick measured interval: there is no terminal native QPC marker, and process completion includes final hashing/shutdown. The independent addendum preserves the original text and replaces that stronger interpretation with the narrower witnessed scope. It makes no Godot/QPC epoch assumption or assignment of individual ticks to the intervention.

## All eight equal-work comparisons

Cadence cells preserve both observations per arm. Completion ratio is mean reference elapsed divided by mean changed-arm elapsed. Native-start p95 and frame p99 columns use the larger of the two independently computed per-process percentiles in each arm, not a pooled percentile. CPU is mean measured owner-thread CPU milliseconds. All millisecond quantities and adverse runs remain in the adjacent 32-process CSV.

### Windows headless

Artifact `16419003988`, ZIP SHA-256 `cd2b22f04465b7f1eae5d98e92818bd0dc432889d7e997442b30bd65c03c164a`. Each campaign is sequential on its own authenticated controller/runner; the two jobs are not a cross-display matched pair.

| Fixture / workers | Reference Hz | +1 arm Hz | Completion ratio | Native gap p95 R → +1 | Owner CPU R → +1 | Frame p99 R → +1 | Backlog resets R → +1 |
|---|---:|---:|---:|---:|---:|---:|---:|
| wall / 1 | 60.000 / 60.001 | 60.001 / 60.000 | 1.000016 | 17.083 → 17.072 | 148.438 → 85.938 | 7.055 → 7.062 | 0 → 0 |
| wall / 4 | 59.999 / 60.001 | 59.996 / 60.002 | 0.999974 | 17.055 → 17.069 | 156.250 → 93.750 | 7.075 → 7.084 | 0 → 0 |
| sand_water / 1 | 60.002 / 59.997 | 59.998 / 59.998 | 0.999951 | 17.102 → 17.081 | 4718.750 → 4820.312 | 7.135 → 7.084 | 0 → 0 |
| sand_water / 4 | 59.998 / 60.001 | 59.998 / 60.001 | 1.000008 | 17.029 → 17.069 | 640.625 → 625.000 | 7.153 → 7.212 | 0 → 0 |

### Windows ANGLE

Artifact `16419924055`, ZIP SHA-256 `f638f77af659e456b3a9f7fdc2bd6c60b6b089fbd04f7163f7e1acef6de9f2d6`. Each campaign is sequential on its own authenticated controller/runner; the two jobs are not a cross-display matched pair.

| Fixture / workers | Reference Hz | +1 arm Hz | Completion ratio | Native gap p95 R → +1 | Owner CPU R → +1 | Frame p99 R → +1 | Backlog resets R → +1 |
|---|---:|---:|---:|---:|---:|---:|---:|
| wall / 1 | 59.175 / 40.133 | 59.686 / 59.339 | 1.245358 | 74.295 → 25.426 | 609.375 → 687.500 | 99.025 → 83.504 | 88 → 3 |
| wall / 4 | 58.613 / 58.741 | 58.499 / 59.645 | 1.004323 | 59.504 → 23.838 | 664.062 → 718.750 | 99.982 → 83.798 | 8 → 7 |
| sand_water / 1 | 55.735 / 56.499 | 58.272 / 58.575 | 1.043809 | 54.620 → 27.603 | 5835.938 → 5601.562 | 138.611 → 101.131 | 25 → 7 |
| sand_water / 4 | 59.996 / 59.996 | 59.929 / 59.999 | 0.999950 | 17.518 → 17.125 | 1281.250 → 1218.750 | 124.523 → 115.279 | 0 → 0 |

The [32-process metrics CSV](qualification_owner_control_metrics.csv) preserves exact exposure, owner process/thread creation, raw/marker/control identity, full cadence/CPU/frame/deadline distributions and shutdown. Every arm has the same ordered physical-work identity within its group; no tick is skipped, synthesized or credited from another run.

## Causal interpretation and tradeoffs

All headless arms remain approximately 60 Hz. They supply no cadence improvement and include adverse CPU observations. The graphical wall/four-worker and sand-water/one-worker groups show repeated shorter native-start p95 tails under the bounded +1 intervention. Because the helper and application source are unchanged, these differences are evidence for a scheduling-policy contribution under these recorded hosted conditions. The controller does not establish the kernel’s timer-expiration time or the unique cause of each remaining delay.

The wall/one-worker graphical completion ratio is influenced by a roughly 40 Hz reference run; the report preserves that variability rather than treating the ratio as a repeatable general improvement. Cheap-wall owner CPU rises under some +1 observations. Despite improved frame p99 values, mean frame interval is adverse in two graphical groups: wall/four-workers rises from 72.744 to 77.201 ms (+6.13%), and sand-water/one-worker rises from 89.527 to 92.109 ms (+2.88%), taking the mean of each arm's two per-process means. Raising the owner's relative scheduling preference can move contention costs to other work. The new experiment therefore justifies a default-OFF production mechanism for further qualification, not an unconditional priority increase or a claim of free CPU/energy benefit.

The actual-application ETW evidence is a separate observation: it distinguishes Waiting-to-Ready from Ready-to-Running and reports substantial graphical Ready delays. It is consistent with this controlled scheduling sensitivity, but no untraced controller process is assigned ETW events from another run. Only two observations per arm, partially timed intervention, and uncontrolled external host load limit the causal conclusion.

## Policy restoration and process authority

All 16 elevated arms restore relative priority zero. Conservative first-write-begin to restore-write-end exposure ranges from **8.0004616 to 8.0514773 seconds**, within the admitted nine-second bound. The shorter hold-only duration is not substituted for this exposure. All 16 reference arms record zero priority writes. The observed process class and dynamic-boost setting remain equal before/applied/restored and across each group; the controller never writes process priority or boost policy.

Before writing, the controller authenticates the actual engine as the pinned console launcher’s child, the launcher as this controller’s child, and the retained process creation FILETIME. The original supervisor later supplies the same engine identity. The query and write handles refer to the same retained native thread creation; restoring through a retained handle cannot redirect to a newly reused thread ID. The reader also joins the controller PID to actual launcher-parent samples and requires 16 distinct OS-created application processes in each campaign.

Mutation intent is set before the first +1 call. The finally path attempts restoration after setup/readback failures, and failure or early process completion refuses comparison. Query/write/hold/restore QPC timestamps form one monotonic sequence. Source review and synthetic restoration controls do not replace actual Win32 observations; both are retained separately.

## Independent replay and remaining admission

Independent combined receipt `owner-control-complete-independent.json` SHA-256: `cdc5d368ddae88d34e23efc0d035c608d085ae3e612d810f7e6fb5d53ae45fcc`. Independent reader SHA-256: `a866d4c3c1516fa965358350640548719ee6bc382552b8f24568b1ea3b8b5d66`. It checks original ZIP/extracted bytes, separate application and observer Git inputs, genuine native producer and all runtime pins, exact original commands/flags/watchdogs, actual `observation` arm and `published_poll` path, warmup/native account equality, external assignment, complete fixed work, OS creation identities and independently recalculated policy/exposure/elapsed results.

The reader rejects 89 independent adversaries while accepting all 16 positive headless processes. Mutations include a delayed restore API that preserves an eight-second hold, a changed controller consistently retagged inside its own record, missing/mismatched process lifetimes, priority/boost/process-class changes, foreign owner identity, failed API calls, wrong commands/arms/binaries, and nonfinite or ill-typed timing data. Adversary receipt SHA-256: `ca30533f6793e890755b0b864123f36f4f2471b826c50abc1ec1c09041f2014f`. All original receipts and first reader outcomes remain unchanged.

An in-application scope must still prove its own native source and binary, main-thread refusal, restoration on every worker-loop exit, foreign-thread cleanup through the retained handle, fresh loop identity after mechanical refusal/restart, failure behavior and every requested worker population. It requires normal/ASan/UBSan/TSan controls as applicable, original affected application cohorts and actual balanced fixed-work observations. The external control supplies no such production lifecycle credit by itself and no original Mature or focused Megaflora completion credit.
