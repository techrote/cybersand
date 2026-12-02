---
title: Late runtime qualification and executor loss
status: Current
document-kind: audit
scope: Source-bound native provenance, partial asynchronous owner control and executor availability limits
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [WEB-RENAISSANCE-001-HANDOVER.md, docs/operations/web-threading.md]
---

# Late runtime qualification and executor loss

Date: 2026-11-30. Disposition: **Draft/HOLD**. This audit was reconstructed from retained tool outputs after the shared executor became unavailable. It does not replace the original browser reports or claim that inaccessible local files have been recovered.

## Source and runtime identities established before the outage

The last completed clean local build pair was source `995c9dd3755e42819a9c2fb4d46226bc813331a3`, tree `a7d6409f90184098ceb94151899fa0dbd5866a65`. Both application inventories reported `has_local_changes=false`; both native build records reported `compiled_source_commit=995c9dd3755e42819a9c2fb4d46226bc813331a3`. These were normal incremental native builds followed by export, not provenance relabeling of the earlier 6cd7 compilation.

| Identity | Compatibility | Threaded |
| --- | --- | --- |
| Application input SHA256 | `2246de1472c4a9771237e42f4a56177426a5e3fc5b7fdbd98d283b98a8cdef06` | `3500c6261ebd60a6e92b1f491f68e87d71f6d4fca1a70e9b45b57981afde56bc` |
| Native WASM SHA256 | `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375` | `f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4` |
| Native WASM bytes | 5,127,242 | 5,132,520 |
| Rapier WASM SHA256 | `5ff6933670c1377c24dcbac30d67758a307165eacdcbd33b25bf01669577c4c2` | `b4020962f6ff6c5f2c07436a94cdbf7b5e2096a5fc5832e4ff5526378ce88528` |

The 118 native inputs changed from the earlier 028 build only in `tools/build_web.py`, for the source identity guard. C++ solver and GDExtension semantics were unchanged, and the rebuilt module bytes matched the earlier admitted modules.

The guard is committed in 995: an explicit `--source-commit` in a Git checkout must equal actual HEAD; refusal occurs before compiler/output mutation. A history-free archive still requires its explicit identity. HEAD is captured once and checked across build/export boundaries. All 30 Web Python tests passed, including actual CLI mismatch refusal before output creation.

An earlier threaded export with application digest `c166fac73e1d83b33a2db8a5c82f155b102ff07d58aacf9b4454dde38fcaf1b0` exposed the original false-clean defect: explicit base028 was supplied after HEAD had advanced to40c2. It was rejected before any browser use or delivery, with metadata retained locally under `validation/local/web-renaissance/native/rejected-source-base-028-40c2/`. It must never be promoted as a source-clean artifact.

Both clean995 local evaluator ZIPs passed ZIP integrity and all 28 package checksum entries (29 members). They were deliberately packaged without attaching unrelated intermediate browser reports:

| Local package | Bytes | SHA256 |
| --- | --- | --- |
| `CyberSand-Web-compat-995c9dd3-local.zip` | 25,944,878 | `8d6f2a8c715a8960e160c452e6f0735b5500e32c92a74030b2a4bd763cf9c221` |
| `CyberSand-Web-threaded-995c9dd3-local.zip` | 25,964,221 | `072b707eb2608d66c0b1b8ba8e12038027bad0fe40ea25bbf01bb30b480b268b` |

Those files were created under `/workspace/scratch/bdfd5a08f962/evidence/`. Their checks were observed before executor loss. This audit alone does not establish that the files were subsequently persisted elsewhere; the final delivery ledger must use the commander's independently confirmed download locations.

Full local source inventories and checksum seals were copied to `validation/local/web-renaissance/native/export-identities/<application-digest>/`. The uncommitted local `runtime-delivery-995.json` ledger was also written before the outage; its recovery is not asserted here.

### Byte reproducibility boundary

Prefix mapping removed absolute source-root strings from the native modules. Independent compatibility build roots produced identical bytes. Threaded Binaryen output previously exhibited a 54-byte legacy exception-encoding difference; a one-core Binaryen experiment matched twice and then produced a counterexample. The unproven pin was removed and the counterevidence retained. Hosted f09/028 and the fresh local995 build matching the threaded hash above does **not** establish universal bit-for-bit reproducibility. Exact toolchain inputs and actual delivered module identities remain recorded. See the already committed native byte reproducibility audit.

## Bounded investigation of the existing asynchronous owner

Dense2048 ordinary compatibility Workbench qualification demonstrated a material main-thread blocker: a reported native turn around1.595seconds, about0.51simulation ticks/second and roughly1presentation frame/second, despite successful install, paint and progression checks. The investigation therefore considered reuse of the existing desktop owner rather than a speculative new host.

Source evidence:

- `godot/scripts/simulation_worker.gd::_init` explicitly selects synchronous ownership on Web.
- `start_worker` already starts the existing `Thread` and `_worker_loop` when that selection is false.
- Main calls `advance_synchronous()` only when the owner reports synchronous.
- The existing command and immutable publication paths are shared. `stop_worker` revokes commands, joins the owner and joins/retire private preparation ownership.
- Earlier actual threaded Web residency tests already exercised a Godot Thread for private prefetch; that does not by itself qualify the complete application owner.

A **private outside-tree probe** reused the existing worker through a subclass. It changed only its private `_synchronous_owner` selection before start. No production owner default or application setting was changed. The subclass copied canonical native hashes inside the exclusive owner publication boundary; Main read only the copied dictionary and immutable snapshots.

The planned control sequence was synchronous Current512, asynchronous Current512, synchronous denseWave2048, asynchronous denseWave2048. Each Current control admitted the same fixture and three exact single steps, then tested free running, acknowledged pause, stable paused ticks, same-owner reset to a new generation/tick0, unchanged retained publication data, and owner stop/join. The asynchronous control additionally checked that Main had driven zero synchronous turns. Ordered comparison used tick, complete CYSD1 payload SHA256, native physical hash, moved-cell count and worker count. Current CYSD1 has its intentional fixed1024x1024x5 payload; the prototype's initial extent-based size assertion was corrected after it exposed the valid5,242,880-byte payload.

Observed native result on exact Godot4.7 and the retained accepted native runtime:

- Both Current512 cycles completed and emitted successful cycle records.
- All three ordered authority comparisons between synchronous and asynchronous execution passed; no failure line followed those records.
- Both controls completed pause/reset/retained-publication/join checks. The asynchronous path used the existing Thread, not Main-driven native turns.
- The process then received **SIGKILL, exit137**, while entering the dense2048 Wave control. No completed2048 cycle or terminal aggregate was produced. The exact instruction where the kill occurred is not established.
- There is **no actual Web asynchronous-owner qualification**, no completed dense2048 comparison, and no measured browser heartbeat advantage from this probe.

Raw local paths, now inaccessible after executor loss:

- `/tmp/web_async_owner_probe.gd` and `/tmp/web_async_owner_probe_runner.gd`.
- `/tmp/web-async-owner-native-control.log` and `-02.log`: prototype size-assertion diagnostic attempts.
- `/tmp/web-async-owner-native-control-03.log`: the two completed Current cycles followed by the externally killed process.

A later attempt to serialize a consolidated partial JSON receipt did not dispatch; do not claim that receipt exists. A reconstruction of the probe may be retained separately as an experimental audit attachment, explicitly marked unqualified on Web.

### Narrow continuation task

Use a restored, resource-accounted executor. Recreate a private worker subclass around `simulation_worker.gd`, copy hashes only inside `_publish_snapshot`, and run the same sync/async Current512 controls first. For Wave, use the full material grid plus native physical hash, preserving the existing refusal of CYSD1/physical saved-start serialization. Then run one dense2048 step per owner while recording a16ms JavaScript interval and Main frame count. Stop a second asynchronous step only after the owner has consumed its command; retain whether stop caught actual in-flight native work and measure the join.

Require exact ordered authority agreement, pause/reset ACKs, immutable publication retention, no Main-owned native turns for the async case, joined shutdown, and a working browser event loop during native work. Only after that proof should a small **explicit threaded-only experimental owner option** be considered. Compatibility must refuse it, defaults must remain qualified, and ordinary painting/actors/persistence/scene exit need application-level tests before any broader adoption. No change to native C++ is justified by the current partial result.

## Resource restoration and subsequent process failures

The late shared executor had approximately633MiB free on the20GiB ext4 workspace and3.3GiB occupied on the4.9GiB `/tmp` tmpfs. The SDK accounted for1,098,271,259 actual bytes there. The apparent60GiB free `/opt` overlay was read-only.

The completed cleanup removed **735,602,845 bytes** of this mission's redundant data:

- Both reproducible generated Web project stages, `build/web-project` and `build/web-project-threaded`.
- The redundant downloaded `Godot_v4.7-stable_linux.x86_64.zip`, after confirming the retained executable's pinned SHA256.
- Git LFS cache objects only when each object's SHA256 exactly matched a retained materialized working-tree native/Rapier binary.
- Independent reproduction object/static-library caches only. Sources and rare WASM variants were preserved.

All sealed Web exports, evaluator ZIPs, receipts and working runtime payloads were preserved. No unrelated Rapier project directories were deleted.

The SDK was copied to `/workspace/scratch/bdfd5a08f962/web-toolchain/emsdk-4.0.20-disk`. Before removal of the old tmpfs tree, **19,522 regular-file/symlink/permission records matched exactly**. The canonical inventory SHA256 was:

`a0c8f4e5cedbb38ab9a4d7faef83d5c2617116537c1c96a45828549bc51b655d`

The old `/tmp/cybersand-web-toolchain/emsdk-4.0.20` became a symlink to the disk location; the original public toolchain symlink continued to resolve. Emscripten4.0.20 then passed its sanity/version invocation. It detected the canonical LLVM path change and refreshed only its disposable compiler cache.

The full removal/copy receipt was successfully written as `/workspace/scratch/bdfd5a08f962/evidence/web-resource-restoration.json`. It is not currently retrievable. The figures above come from its printed successful result. Immediately after the move, `/tmp` fell to2.3GiB used; ext4 had only52MiB free. The later compiler-cache refresh increased observed disk space to roughly86–91MiB, still insufficient for a conventional226MiB stage.

Read-only observation also found approximately2.6GiB under `/dev/shm/rapier-renaissance-001` and approximately2GiB under `/tmp/rapier-renaissance-001` and `-002`. Those paths were outside this lane's ownership and preserved. Their existence limits claims of a globally isolated performance environment; it does not establish the cause of any individual kill.

After SDK relocation:

- Browser lane C's bounded Chromium threaded startup diagnostic reported CDP `status='killed'`, `errorCode=9`, around1.21seconds before application readiness, with no application/engine error.
- The private native probe described above independently ended with exit137.
- The one reserved Firefox threaded launcher replay also failed before application readiness. Its actual report recorded `page-crash` at4,120.369582ms and `page-close` at4,125.27146ms, no JavaScript errors, no Godot console output, and only the HTTP isolation-header check completed. The wrapper exited1.

Firefox replay evidence was retained locally under `/tmp/web-launcher-firefox-threaded-02/`, with exact clean995 source metadata and checksum seals. It did **not** exercise the corrected actor readiness harness and supplies no new launcher parity claim. The earlier clean028 actor-admission failure and earlier Chromium compatibility launcher35/35 success remain distinct evidence, with their original scopes.

Repeated process termination suggests a host/resource investigation is warranted, but **OOM was not proven**. No kernel or cgroup kill receipt was obtained. No Web shader, solver, actor or filesystem error was established by these startup deaths. Broad retries stopped.

## Executor loss and disposition

The next command to read files for a narrow staging optimization failed before process creation:

`exec-server transport disconnected; failed to resume exec-server session: recovery timed out after45s`.

The environment was then explicitly reported unavailable. No additional local edit or test could be performed. The proposed optimization—hard-linking only immutable regular Rapier payloads into staging, with copy fallback—was **not implemented**, and must not be represented as tested.

The production owner default remains synchronous. The final handover must distinguish:

- Earlier qualified source/artifact-specific browser and desktop evidence.
- Clean995 compiled/exported/package identities verified before the outage.
- The unqualified late startup failures and incomplete async experiment.
- Locally observed evidence that could not be recovered after executor loss.
- Independently preserved hosted or downloadable artifacts, whose availability must be checked through their actual providers.

Preserve Draft/HOLD and owner browser acceptance. The outage is a limit on the final qualification window, not permission to mark incomplete probes passed.
