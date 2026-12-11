# CyberSand 008 — cumulative stability evaluator

Draft / HOLD. This package keeps the cumulative application, genuine source-equivalent native runtime, Rapier, optional graphics and ordinary Water Lab controls. Hosted software-rendered results establish delivery and functionality. Your TITAN RTX remains the physical performance authority.

## Quick owner route

1. Extract the entire inner ZIP into a new folder, then run **003VERIFY.bat**.
2. Run **000PLAY.bat**. Open **Water Lab**, confirm PressureFlow and the native applied gas capacity of **2048**, then try Play, Pause and Step. Try a small Water/Sand scene, paint/erase, camera movement and Save/reopen.
3. Run **001CONFIGURE.bat** to choose a configuration by number. It saves your selection and opens Workbench. Capacity is an explicit fresh-world construction profile. The normal application default outside this evaluator remains C1024. Apply does not resize an existing physical world; use Water Lab Load/reset to construct the staged capacity.
4. Run **002BENCHMARK.bat** for the ordinary gameplay campaign. Every fixture runs in its own process. All fixtures finish independently, and the campaign returns failure if a required fixture fails. Keep the entire newly created `results` folder when reporting a failure.
5. Run **004WATER-STRESS.bat** for the original 2048 × 1024 Water stress recipe with C2048, six workers, at least 30 elapsed seconds and 180 completed native ticks. This fixture is deliberately large; rendering FPS and native ticks/s are reported separately.

The portable folder's `user-data`, `logs`, `results`, and generated Godot import caches are writable working data. Packaged source, binaries, profiles and manifests remain verified immutable inputs. Re-running 003VERIFY after play checks those inputs again.

## Configurations

- **candidate:** corrected cumulative application with the explicitly selected C2048 construction profile.
- **literal:** retained reference optimisation switches with the same C2048 capacity. It retains the cumulative correctness fixes.
- **capacity-c1024:** original capacity comparison. The large stress recipe is expected to reproduce the historical fail-closed boundary. It is not the recommended stress configuration.
- **graphics-006a:** optional Water neighbour reuse.
- **graphics-rgba:** optional compact RGBA material cache.
- **graphics-006c:** optional exact material upload and emission presentation reuse.

Water solver selection is still in Water Lab. Capacity, solver, native optimisation and graphical optimisation remain distinct controls.

## Additional campaigns

The additional launchers require no script or environment editing:

- **004WATER-STRESS.bat:** exact original Water recipe, C2048, sustained elapsed-time and native-tick qualification.
- **005ALL-STRESS.bat:** retained Water, Sand/Water, Ocean, Botanical, Mechanical, Catalogue, Camera, Editing, and Save/reopen workloads, plus static controls.
- **006CAPACITY-CONTROL.bat:** exact Water recipe at C1024 followed by an independent empty fixture. An aggregate nonzero result is expected when the historical native boundary is reached. This checks that the failure is retained and the next process still runs.

Native failures are written to `native-fault.json` before final Pause or screenshots. It retains the authoritative `failed_tick_index`, `tick_failure_count`, and `last_tick_error`. Partial frame data is retained in `gameplay.json`, marked as failed, and never treated as a completed PASS. Separate `stdout.log`, `stderr.log`, `process.json`, per-fixture `summary.json`, and campaign `host.json`, `campaign.json`, and `SUMMARY.csv` support diagnosis.

Do not compare hosted software rendering timings to hardware acceleration. No 60-native-ticks/s admission target is imposed on the pathological stress recipe. Any physical acceptance or merge remains your decision.
