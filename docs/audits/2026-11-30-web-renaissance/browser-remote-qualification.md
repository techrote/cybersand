# WEB-RENAISSANCE-001: remote browser qualification ledger

**Disposition: Draft/HOLD pending owner browser evaluation.** This ledger separates source-qualified hosted results from the final candidate still running and from failed local aggregates. It does not authorize merging into main.

Observation: **30 November 2026, 14:44:50 UTC**. The accompanying JSON preserves job/step statuses, original JSON check summaries printed by test drivers, artifact identities, exact Windows preview receipts and narrowly scoped local observations. These remote facts were read from GitHub Actions APIs after the shared executor became unavailable.

## Source and acceptance boundaries

| Source | Evidence | Status at observation |
|---|---|---|
| `7af9430f925d0c099c788f2d65ba1b9cc2b56705` | [Run 46435598230](https://github.com/techrote/cybersand/actions/runs/46435598230) | Both builds, all four core browser jobs, native cross-browser parity, all six Windows Firefox extended routes, and Linux Chromium threaded tools/advanced routes passed. Linux Chromium envelopes was running; three remaining extended routes were queued. |
| `dd352f7d2c17ddb06a75f83761589c6a4871b2d6` | [Final run 46441415924](https://github.com/techrote/cybersand/actions/runs/46441415924) | Both builds passed. Browser jobs were running or queued. No earlier-source pass is promoted to this source. |

The hosted owner-priority target is actual Firefox on Windows Server 2022, with Chromium on Linux as an independent engine. These are CI environments; they do not constitute the owner's physical Windows/GPU or manual-play acceptance. The final candidate adds the preview scheduling correction and reconstructed crash diagnostics, plus focused Engine Capture and Wave visual jobs. Its qualification must be read from its own run.

## Verified Windows delivery and ordinary application

Both source-`7af` jobs actually launched the packaged PowerShell preview server and passed all four endpoint checks: HTML plus isolation headers, WASM MIME and byte size, refusal of a real sibling fixture through the encoded traversal request with HTTP 403, and a missing-file HTTP 404. The fixture SHA256 was `17f3359c56c5371403a123a5731343aef57357a9216cc4efcf4d6268450573eb`. This verifies the corrected test accepts a legitimate refusal; it does not suppress unexpected server errors. [Compatibility log](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115435), [threaded log](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115668).

Each Windows profile passed 22 ordinary-core checks. Those include actual native extension availability, rendered launcher and Workbench pixels, native authority and profile worker policy, a real pointer brush changing native revision and visible pixels, actual simulation ticks, original authored download, malformed chooser import refusal preserving owner and original bytes, valid chooser import, navigation retirement, warm reload source identity and strict browser/engine error gates. Each profile also passed the eight atomic storage/Web Locks checks, 16 full native persistent-area checks and 12 isolated Goblin checks. Compatibility additionally passed the actual pinned-engine IDBFS scratch regression, 14 checks.

Compatibility then passed 21 ordinary checks without cross-origin isolation headers. The threaded export correctly refused before application startup without required isolation, with three expected-refusal checks. The ordinary compatibility pass is evidence for a plain static host; the threaded profile requires the supplied headers.

The four-browser native parity aggregation passed. It compared complete 24-tick Current and Wave authority series across compatibility and threaded browser profiles; the summary records eight sample series per law, not eight ticks. [Parity job](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141914802909).

## Extended actual-browser coverage

All rows below are source-`7af` evidence. Check counts come from the complete JSON summaries printed in job logs, with runtime and engine console gates included.

| Route | Windows Firefox compatibility | Linux Chromium threaded | What the checks establish |
|---|---|---|---|
| Tools | [34/34](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115758) | [34/34](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115776) | Native generator adoption, Strata separate owners and rear-plane painting, real piloted body motion through native-consumed and presented poses, original scene restoration, live Material Audition changes and profile roundtrip. |
| Advanced tools | [40/40](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115871) | [40/40](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115646) | Authored Gentek composition, Architecture preview/readback and historical import fence, Wave Water brush and conserved progression, Ambient controller handoff/physics/presentation, offline Art direct/staged native changes and original traffic download. |
| 1024/2048 envelopes | [19/19](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115859) | Running at observation | Actual supported generator previews, native installs, rendered worlds, ordinary pointer edits and tick progression at both extents. This is correctness evidence, not interactive-speed acceptance. |
| Launcher features | [37/37](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909116228) | Queued at observation | Wave/Needle, Player buggy/Water field, Play session, admitted actor input and popup F2, four-plane Deepworks, actual native/Rapier progress and normal retirement. |
| Persistent backup | [29/29](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115775) | Queued at observation | Evolved original-byte archive, malformed archive refusal, independent profile copy, all-area native records, reload bookmark and unchanged original default profile. |
| Two-tab persistence | [24/24](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115902) | Queued at observation | Exclusive live owner, informative contender refusal, unchanged durable records, continued original progression/save, lease release, same-tab retry and exact durable checkpoint transfer. |

The actual IDBFS regression is causal and bounded: the pinned engine reproduces the deleted temporary-file race under its durable mount, then temporary browser transfers under MEMFS avoid that race while a durable control survives remount. Original native validators remain in use. The separate durable native-profile store still requires exclusive Web Locks, generation compare-and-swap and awaited IndexedDB transaction completion.

## Downloadable source-qualified fallback

The following evaluator ZIPs belong to source `7af9430…`. They are self-contained; qualification artifacts are retained separately because packaging occurs before browser jobs finish. Do not confuse the inner evaluator ZIP hash with the enclosing GitHub Actions artifact ZIP hash.

| Profile | Download | Inner evaluator ZIP bytes | Inner evaluator ZIP SHA256 |
|---|---|---:|---|
| Compatibility | [Artifact 15385734336](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15385734336) | 25,944,855 | `5fe9b749557ad09de7cfbef3e9a20cc9142d5ea6137f0e3649d4eda48aa18192` |
| Threaded | [Artifact 15385948793](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15385948793) | 25,964,187 | `026c830e0bbc2f9b5552d6fe03dac0a2bc584ececb079a7420076f829fe4995c` |

The outer artifact hashes are respectively `3a1e0a08eb731a895cc2bb10f71770e0a2b6c5aab9f716ce41b62789be395219` and `bc0027192d1be7bf07cac8932a75708b5f71f3f5961a1da0e68649253cf43ea4`. Their API expiry is 28 February 2027, 14:08:13 UTC. Download and preserve them before expiry if continued access is needed.

The final-`dd352` build artifacts already exist: [compatibility 15388294752](https://github.com/techrote/cybersand/actions/runs/46441415924/artifacts/15388294752), outer SHA256 `37ca6ea39d14069e0c83fd63dbd0800fb2d2bd3d1936917d5ae99625d600ada5`; [threaded 15389876385](https://github.com/techrote/cybersand/actions/runs/46441415924/artifacts/15389876385), outer SHA256 `5f49210b37ea75ba1f3845498afe1f855a6093ffbb031d134ca0df60cb8e73df`. Their browser status remains separate from their successful compilation.

Pinned build logs identify Godot `4.7.stable.official.5b4e0cb0f`, Emscripten `4.0.20`, godot-cpp `101ae38034304346a46ea9ea84ae156d3e860496`, and toolchain lock SHA256 `769539b9ebb49f45c0b7a7af80fb6f07d01a0493b366478e9a8f6d867aa41b2a`. Per-export application input and native WASM digests are inside the sealed source manifests. They were not printed in the inspected job summaries and are not substituted with earlier local digests.

## Local performance and process failures

Earlier successful local Firefox compatibility campaigns established modern tools 34/34, corrected advanced tools 40/40, ordinary 1024/2048 envelopes 19/19 and native checkpoint transport 29/29 on their individually recorded source inventories. Their report hashes and source scopes are retained in the JSON. The later clean-`995c9dd3` measurement campaign did **not** complete successfully.

The isolated Firefox core run passed 18 positive checks and produced a valid running interval before it crashed during warm reload. With other lanes paused and private native probes omitted, a 5,933.8 ms sampled interval observed 156 native ticks, 78 process frames and 82 RAF callbacks: 26.29 native ticks/s and 13.15 process frames/s. RAF p95 was 117.92 ms, p99 152.28 ms; the last native turn was 18.02 ms. Allocated WASM linear capacity was 250,085,376 bytes. The single-pointer release to observed native revision plus CPU render submission and two RAFs was an **upper bound of 508.56 ms**, with a 500 ms observer period. It is not a GPU completion or physical-display fence. No warm-start value was accepted.

Late local failures included Chromium threaded startup crashes, a Material Audition target crash after 18 positive checks, and Firefox Engine Capture closing on warm reload after 15 positive capture/source checks. Browser stderr showed content processes exited with signal 9; a Chromium CDP diagnostic reported `Target.targetCrashed: status=killed, errorCode=9`. A native Godot prerequisite also received exit 137 entering dense Wave 2048 after its Current512 synchronous/asynchronous owner comparisons had passed. There were no accessible cgroup memory-event counters. **These observations establish external process termination, not an OOM diagnosis or an application cause.**

Moving the owned SDK from tmpfs to disk was verified against 19,522 records and reclaimed about 1.1 GiB of tmpfs occupancy, but the same startup termination remained. Further retries stopped when the executor became unavailable. Raw late local workspace files cannot presently be reopened; this reconstructed summary explicitly relies on previously observed output. Hosted source-qualified success does not erase these failed local aggregates.

The earlier local software-rendered 2048 correctness route observed roughly 0.51 ticks/s and a last native turn of 1,595 ms. This is a material performance limitation, even though native install, painting and progression passed. It warrants a fresh sufficiently provisioned comparison of the existing owner modes with exact authority/publication/lifecycle checks. It does not justify silently changing simulation quanta or declaring general desktop parity.

## Evidence inventory and continuation

| Extended evidence artifact | ID | Outer artifact SHA256 |
|---|---:|---|
| [web-extended-firefox-compat-persistence-adversarial-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15389461390) | 15389461390 | `97433243dbcdcddf5566b76a1409042c82aa8f4768ca6f0d2d2880c6ab44f488` |
| [web-extended-firefox-compat-launcher-features-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15388866403) | 15388866403 | `6fd7e191e7d3fdcc4cc87551c5e0a0803709fa0e017bf3a696c2c35be18c6f1a` |
| [web-extended-firefox-compat-envelopes-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15388116647) | 15388116647 | `6d0e8b1a9dbc9e484d926468c3787b7b89be6f4536c0e3c2c5e1406a81e73869` |
| [web-extended-chromium-threaded-advanced-tools-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15387944999) | 15387944999 | `19f8dda088bcb933c27601b7a0cdf9831c6bd34927c9ed3be7e23cf4c3f39ddd` |
| [web-extended-chromium-threaded-tools-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15387857286) | 15387857286 | `2cf04fba8ae5c8fc667804115976bfe10e0a0f9cdbfbbe694dd2a76946cc7bdd` |
| [web-extended-firefox-compat-persistent-backup-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15387454660) | 15387454660 | `593ff25ca0bdc3ffcfdf4349237aa058b542c7039215f9068ac5bc62a0f829ca` |
| [web-extended-firefox-compat-advanced-tools-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15387408295) | 15387408295 | `93077a9eb5eee299c7e45b7dbabc03050f6dd9b045033f0302b9750666cdc11d` |
| [web-extended-firefox-compat-tools-1](https://github.com/techrote/cybersand/actions/runs/46435598230/artifacts/15387193420) | 15387193420 | `451dd84f77a4348ded4765b21a9344f3d6d078a183aa4399bee5175b8e9af166` |

Complete core, native parity and build artifact identities are in the JSON. Cold/warm startup, FPS/TPS, frame tails, brush timing, memory and worker values for hosted `7af` are inside its report ZIPs. The decoded job summaries do not print them; whole-job durations have not been used as proxies. The final hosted evidence collector should extract and retain those values with exact package/application identities.

Continue by checking the final run, downloading its exact matched ZIPs and evidence, and conducting owner Firefox/Windows evaluation. Keep compatibility and threaded persistent profiles separate, use the same exact hostname/port for a saved browser origin, and retain strict native checkpoint compatibility. Any incomplete or failed focused route remains an explicit continuation task; a loaded scene or successful export alone is not awarded feature parity.
