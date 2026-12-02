# Final numerical disposition index

**REPAIR. Keep PR #796 Draft/HOLD.** The application is `421376abe3ce60b33368c9822f6b25c3d3765edd`, tree `4577e81c4f70967a423200d4f50436da92fb6b4d`. This index reconciles already sealed results; it performs no new calculation or measurement.

## Distinct measured populations

There are **191 distinct measured arms**, separated as follows. This is an evidence inventory, **not a pooled sample**.

| Population | Distinct measured arms | Required interpretation |
|---|---:|---|
| Primary mode campaigns, including their separate cadence controls | **153** | Original Linux four modes: 68; original Windows four modes: 68; sole repeated Windows Compact: 17. Keep all nine campaigns and each four-pair workload population distinct. |
| Workload surveys | **24** | Linux original: 12; sole Windows repeat: 12. Each has two pairs for paused small, 2048² and active publication; descriptive only. |
| Blueprint pilots | **4** | Separate Linux and Windows one-pair Off/On pilots; descriptive only. |
| Windows draw diagnostics | **10** | Forward/reverse diagnostic variants; no acceptance substitution. |
| **Total** | **191** | No cross-platform, cross-mode or cross-attempt pooling. |

The original failed Windows survey, artifact [15320520902](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15320520902), contributes **zero measurement windows**. Its initial startup record remains preserved. Graphical checks, screenshots, post-measurement lifecycle actions, package launches and the unexecuted soak are not additional timed arms in this count.

## Reports and principal findings

| Evidence | Direct report or original artifact | Retained finding |
|---|---|---|
| Original Windows Compact | [Full original report](reviews/windows-compact-attempt1-b.md) · [original artifact](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15322889703) | All four actor observer means, 0.26350–0.29702 ms/callback, exceed 0.25 ms. Ordinary p95 and p99 worsen in every pair. |
| Sole repeated Windows Compact and separate Blueprint | [Full repeated report](reviews/windows-compact-blueprint-attempt2-b.md) · [original repeated producer artifact](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15326105655) | The repeated primary actor pair 4 measures 2.537164835 ms/callback. The separate cadence control measures 1.050049689 ms/callback. Ordinary p95/p99 and actor p99 worsen in every pair. No original failure is replaced. |
| Original Windows Micro, Expanded and Laboratory | [Full additional-mode report](reviews/windows-extra-modes-b.md) | Combined with original Compact, the original Windows primary modes retain nine observer-budget failures among 32 paired enabled arms. Native-throughput and p50 uncertainty and all adverse tails remain in the full report. |
| Sole repeated Windows survey | [Original survey artifact](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15323824189) | Observer means are within the Compact budget, but both 2048² and publication pairs retain adverse p95/p99. Large-World native loss is inconclusive. The two-pair survey is not acceptance. |
| Linux original modes, survey and Blueprint | [Prior-review custody inventory](reviews/linux-draw-prior-review-inventory.md) · [primary/Blueprint artifact](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15321517243) | Primary observer means are within their mode budgets; Laboratory ordinary p50 remains inconclusive. Consistently adverse ordinary Expanded/Laboratory tails and the smaller surveys/pilot remain disclosed. |
| Windows draw diagnostic | [Original diagnostic artifact](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15320864451) · [review-custody scope](reviews/linux-draw-prior-review-inventory.md) | Two long draws localize elapsed time to an enclosing first chart-label region. This is not a GPU/font/CPU root-cause proof or an acceptance campaign. |

The repeated Windows Blueprint pair records **p50 +1.6100%, p95 +65.2281%, p99 +15.2223% and native loss −0.2623%**. It supplies one fixed-order descriptive observation, without a confidence interval, inferred general direction or target pass.

The raw wall-region accounting remains explicit: scheduled processing plus draw submission is divided by actual measured callbacks. Sampling and presentation are nested in processing. The historical JSON field `observer_cpu_mean_ms_per_frame` is not operating-system CPU consumption or physical-display timing. A budget-compliant observer mean does not establish acceptable frame tails or native progression.

## Qualification limits that remain open

- **Callback-buffer saturation:** the unchanged registered gate requires 96 genuine owner observations, and that gate passes. The raw callback ring's 512-entry capacity is distinct from its actual population. Original actor rings remain below capacity through their windows; repeated actor rings reach capacity only during measurement. Exact original/repeated populations are in the repeated report. Extra-mode cumulative counters are not relabeled as absent exact ring-size fields.
- **Continuous and prolonged operation:** the sole registered 20-minute full-capacity lifecycle protocol was refused before engine execution. No continuous-soak, long-duration memory or several-hour usability result follows.
- **Final source versus accepted main:** no matched campaign compares final application 421 directly with accepted main. The retained two-pair accepted-main comparison belongs to preceding source `cbf0a878`.
- **Workspace-preset and interaction-heavy performance:** Classic versus alternative preset distributions, rapid painting, replacement, persistent travel, Strata construction and multiple open panels still need prospective measurement. Their actual functional routes are a different evidence class.
- **Physical hardware:** hosted software-renderer evidence is not Windows/NVIDIA or TITAN RTX qualification. The source-matched owner evaluation route remains necessary.
- **Causal diagnosis:** the primary Micro/Compact arms retain cumulative draw costs without per-draw traces. The separately instrumented draw regions do not distinguish execution from preemption, waiting, font/backend work or GPU activity.

Four-pair intervals crossing 5% remain inconclusive; two-pair surveys and one-pair pilots remain descriptive. No threshold, warmup, history gate, source identity or pair count changed after results were observed.

Functional graphical qualification and independent Windows distribution execution are separate from this numerical disposition. Their successes cannot erase the recorded observer failures, uncertainty, tails or missing sustained/physical coverage. The application remains **REPAIR / Draft / HOLD**, with both complete Windows Compact cohorts retained.
