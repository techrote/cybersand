# Guarded transform batching: correct experiment, rejected optimization

The clean hosted pair compares cumulative source `0f92123fa23fa7a3f73bb128d5f37263ecbf2bd8` with isolated transform-batch experiment `aef3d52754a73673a754662e26eda14c81bce71a`. Both use the same exact selected `8ff43e35fb03c53ec469dced2e7cd9b66a006e41` backend and native inputs. The only runtime source difference is the owner implementation. The experiment is retained on its auxiliary branch and **is not recommended for performance selection**.

Each platform completed 768 measured processes, 138,240 semantic ticks, 96 matched profiles and eight apparatus controls. Independent readback reopened original configurations, process receipts, outputs and raw timing samples. Original sampled physical trajectories and final completed body arrays agree exactly across source variants, repetitions and observer demand.

## Inclusive performance

Ratios are candidate/reference semantic throughput. The table reports the median of 32 profile ratios per observer demand; these are not latency percentiles.

| Demand | Linux median | Windows median | Linux profiles below 0.95 | Windows profiles below 0.95 |
| --- | ---: | ---: | ---: | ---: |
| No full observer | 0.995561 | 0.995696 | 0 | 0 |
| Every 30 steps | 0.995352 | 0.997204 | 0 | 1 |
| Every step | 0.993295 | 0.997668 | 0 | 1 |

At 256 active bodies and one worker, Linux no-observer publication increased from a median of repeat medians of **60 to 74.5 microseconds**. Windows publication increased from **53.25 to 64.5 microseconds**. The batch call still requires conversion and complete count, type and finite-value validation. In this implementation those costs exceed the avoided scalar reads. The observed inclusive results do not justify selecting the change.

Individual outcomes remain mixed. The Windows 256-active/one-worker every-step row improves from **366.595 to 370.297 semantic ticks/s** (ratio **1.010099**), while the matching Linux row changes from **248.348 to 244.217 semantic ticks/s** (ratio **0.983365**). Four repetitions retain their p50, p95, p99 and worst latencies in the companion JSON and original archives. This mixed row behavior is not a universal gain or a graphical FPS result.

The independent reader verified that every requested observation, including deferred materialization and detached result creation, remains inside the inclusive clock. Original transaction-only timing is also retained. No physical assertion or historical acceptance threshold was changed.

## Evidence

| Platform | Original hosted artifact | ZIP SHA-256 |
| --- | --- | --- |
| Linux | [15656017994](https://github.com/techrote/cybersand/actions/runs/46973099372/artifacts/15656017994) | `66d789d9f9497843a0ff560536cf54977aa10fa01d8c99eb780adb500c070dc6` |
| Windows | [15658021425](https://github.com/techrote/cybersand/actions/runs/46973099372/artifacts/15658021425) | `8ee1c13ccadec8563327600055f2a31529831dbce88c24b15551c734b331e9ad` |

`completion-batch-observation-46973099372.json` retains all 192 OS/profile comparisons, exact identities, each repeat ratio and original latency summaries. The previous local 186/192-process reconnaissance remains incomplete; these clean hosted results are independent of that unfinished run.

The selected scalar-read implementation therefore remains the production candidate. Subsequent cost work targets demonstrated overhead with new isolated controls. PR #863 remains Draft/HOLD pending final cumulative qualification and explicit physical owner acceptance.
