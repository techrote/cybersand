# Browser transient-file and IDBFS correction

## Observed failure

The original 028f378c application completed all 36 advanced feature assertions in both hosted Windows Firefox and local Linux Firefox, then reported `Failed to save IDB file system: undefined` while exporting Art traffic. Those aggregate failures remain retained; this correction does not classify or suppress the application error.

The pinned Godot 4.7 engine enumerates local IDBFS paths synchronously, then reads those paths after the asynchronous IndexedDB inventory returns. The old browser file helper placed disposable chooser/download staging under `user://browser-import`. Deleting such a file between enumeration and reading produces ENOENT (errno 44); the engine formats its missing error message as `undefined`.

## Correction

Only the Web temporary directory changes, to `/tmp/cybersand-browser-import`, outside the persistent `/userfs` mount. Desktop staging remains unchanged. Original import validators, original downloaded bytes, automatic filesystem synchronization and the independently acknowledged native persistent-area storage protocol remain in use.

## Causal regression

`tools/web/idbfs_probe.mjs` instantiates the actual exported pinned engine with `noInitialRun`, mounts its real IDBFS backend, and deliberately recreates the old race. Each browser produced exactly the original errno 44 console error. Eight create/delete operations at the production helper's new MEMFS path each synchronized successfully. The probe then unmounted/remounted persistent user storage, verified retained bytes exactly, and checked IndexedDB contained no transient payload. All 14 checks passed in each engine, with no unexpected page or console error. This is a filesystem regression, not application visual/play acceptance.

The helper source is retained alongside each report and its SHA256 is recorded. The engine export is the sealed, clean 028f378c evaluator; the test deliberately uses the new helper's path constant from the current source. A later full application run is required to qualify the corrected Art workflow end to end.

| Browser | Checks | Probe time | Original report SHA256 |
|---|---:|---:|---|
| chromium 141.0.7390.37 | 14/14 | 339.13 ms | `b305bce818328e49c1b157070ca6f49583c22c8d6722e540205aa878eeb0f7a1` |
| firefox 142.0.1 | 14/14 | 3013.77 ms | `c76c11b456902bca67cfcac265910777d922ac7694892db43a7e8c829dcfc9e4` |

Reports: [Chromium](browser-idbfs-chromium.json), [Firefox](browser-idbfs-firefox.json). Full original harness, helper, export inventory and checksum seals are retained under `validation/local/web-renaissance/browser/web-idbfs-scratch-*`.

Run against a qualified compatibility export:

```sh
python tools/web_browser_smoke.py --directory build/web --browser chromium --engine-filesystem-probe --output evidence/idbfs-chromium --timeout-seconds 120
python tools/web_browser_smoke.py --directory build/web --browser firefox --engine-filesystem-probe --output evidence/idbfs-firefox --timeout-seconds 120
```

The maintained Web workflow runs this gate inside existing compatibility storage qualification on Linux Chromium and Windows Firefox. The original storage ownership/atomic publication probe and fresh-session native profile restore remain separate required gates. Pinned native authored-file transport also passes 23 checks after this path correction; the Web Python suite passes 28 and CI scheduling policy passes 10.
