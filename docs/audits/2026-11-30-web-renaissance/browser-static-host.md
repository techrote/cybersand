# WEB-RENAISSANCE-001 static-host browser contract

Disposition: **Draft/HOLD** pending owner browser evaluation. Actual Linux
Chromium 141.0.7390.37 with SwiftShader completed the ordinary compatibility
Workbench route with **COOP, COEP, and CORP omitted**. The separate threaded
control displayed the required missing-isolation notice before starting an
application or creating a worker.

| Profile and exact application digest | Actual outcome | Retained evidence |
| --- | --- | --- |
| Compatibility `d6c0f2d0ed0f0d086a459529fa0b443ce69089e0a645bd111e6804f0d6c1a085` | 17/17 ordinary browser checks passed without isolation | [Receipt](browser-plain-host-chromium-compat.json), [source inventory](browser-plain-host-chromium-compat-application-source.json), [checksum seal](browser-plain-host-chromium-compat-SHA256SUMS) |
| Threaded `a00970df89ba98431e33a98190927637aeda1adc726ca13d06bb62b7ccc409f4` | Expected startup refusal; two checks passed, zero workers, no unhandled exception | [Refusal receipt](browser-plain-host-chromium-threaded-refusal.json), [source inventory](browser-plain-host-chromium-threaded-refusal-application-source.json), [checksum seal](browser-plain-host-chromium-threaded-refusal-SHA256SUMS) |

These are explicitly identified intermediate exports, not one shared source
snapshot. The compatibility base was `b136be5dd7267edeb06ff856a41ffa6ffe1134dd`;
the refusal control base was `6cd7c9f2a7090bde8a98e82c2bf2a1f682344cdd`. Both
receipts preserve the dirty-source flag and full original input inventories.
The maintained workflow repeats both contracts on each exact source-matched
build in Linux Chromium and Windows Firefox.

## Ordinary compatibility execution

The real page reported `crossOriginIsolated=false` and completed native
Workbench startup, a short pointer click, a longer brush gesture, an original
authored-start download, native Play ticks, file-chooser import/adoption,
ordinary menu navigation, and warm reload. It raised no runtime exception or
application engine console error. No private qualification World was created;
the observer was read-only.

Measured cold launcher startup was 4.61 seconds; warm fresh-page startup was
4.71 seconds; launcher-to-Workbench transition was 6.08 seconds. The short
pointer release to an observed native revision submitted for rendering plus
two RAF callbacks was **1.97 seconds upper bound**. This includes 500ms observer
sampling and is neither a GPU fence nor physical-display latency. The complete
multi-event brush gesture took 12.59 seconds to its observed revision, a
different metric. The route took 87.04 seconds overall.

During a bounded playing sample the application reported 5 FPS and 9.31 native
ticks/second. Thirty-seven RAF intervals had median 233.3ms, p95 283.4ms, p99
299.9ms, and maximum 300ms. These software-renderer values do not establish
interactive hardware acceptance. Allocated WASM linear capacity grew from
120,586,240 bytes at the launcher to 250,085,376 bytes in the Workbench; the fresh
warm VM returned to 120,586,240 bytes. No Web Worker was created. Allocated
linear capacity is distinct from native live bytes and process RSS.

## Threaded refusal and hosting delivery

The threaded control showed explicit `Cross-Origin Isolation` and
`SharedArrayBuffer` missing-feature text. The application did not start and
created zero workers. Its status is `expected-refusal`, deliberately distinct
from an ordinary application pass.

![Required isolation notice in actual Chromium](browser-plain-host-chromium-threaded-refusal.png)

`tools/serve_web.py --without-isolation` provides this negative hosting control.
The default preview and bundled Windows launcher continue supplying the full
isolation policy. The evaluator package now includes:

- A complete generic nginx HTTPS example with explicit application/certificate
  placeholders.
- An equivalent `_headers.example` for hosts supporting that format.
- `hosting/HOSTING.md` with direct `curl` verification, MIME types, complete-
  version publication, and a reproducible browser check.
- `hosting/HOST-FILE-SIZES.json`, recording the exact largest uncompressed
  payload and per-file byte counts for checking a host's upload limits.

The local preview is the primary evaluator path. No third-party hosting service
is claimed as deployed or qualified. In particular, ZIP upload size does not
prove that an uncompressed WASM asset fits a host's per-file limit. Browser
durability additionally requires the secure-context/IndexedDB/Web Locks
capabilities and an acknowledged profile transaction; headerless compatibility
does not waive that contract.

## Reproduce the controls

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser chromium \
  --without-isolation --skip-native-probe \
  --output validation/local/compat-plain-host --timeout-seconds 600
python3 tools/web_browser_smoke.py --directory build/web-threaded --browser chromium \
  --without-isolation --expect-isolation-refusal \
  --output validation/local/threaded-plain-host-refusal --timeout-seconds 120
```

The wrapper seals a private copy before launching and retains the actual source
inventory and checksum manifest. Later browser reports also retain the observed
HTTP header map and exact harness source files, preventing a later code/export
update from silently changing the meaning of an earlier witness.
