# Observer provenance experiment

**Disposition: API optimisation retained for the Draft-HOLD branch after clean native, Chromium and Firefox gates. Whole-application A/B remains a separate gate.**
The exact two-entry digest-cache candidate is prepared in the production selector.
It changes diagnostic provenance work only. The first local completed Web run and
the first hosted packaging attempt remain failed; neither is relabelled as a
successful result.

## Source recovery boundary

The executor became unavailable before this apparatus was published. The
candidate was reconstructed exactly and its SHA256 matches the measured
candidate, `b18b08ff044ef830ca6e47f810dfc289dae325a657c3a1c048ae98836ae02339`.
The stager, probe, packer and browser runner were reconstructed from their
recorded edits. At that checkpoint their bytes required new CI validation; an earlier pass
was not automatically assigned to reconstructed apparatus.

[recovery-summary.json](provenance-receipts/recovery-summary.json) preserves only
values explicitly observed in earlier tool outputs, including failed attempts.
The original full raw local receipts were not accessible at this checkpoint.
Raw samples and missing receipt hashes were not invented.

The executor subsequently returned. Every original receipt named in
[summary.json](provenance-receipts/summary.json) was recovered and its SHA-256
verified, including the original minimal candidate patch. The stager, packer,
probe and runner also match the earlier recorded source hashes exactly.
[restoration-verification.json](provenance-receipts/restoration-verification.json)
records those checks. The historical recovery summary is retained unchanged;
its unavailable-at-that-checkpoint statements are not claims that the raw files
remain missing.

The clean hosted follow-up on source `e7128423804e302fe843685145e70c5812259109`
passed on both browsers. Its original receipts, hashes and selection decision are
in [hosted-e712-summary.json](provenance-receipts/hosted-e712-summary.json).
The same staged PCK SHA-256
`9779e8586141171f3045128bee682cd2aa09c0c96f4b3bb612cf930690ed63b2`
ran on both hosts. Its engine comes from the sealed `f70455b5` compatibility
export; it contains the isolated experiment, not the full product application.

## Measured cause and candidate

The existing application observer calls `CyberPaletteShader.provenance()`
during its inspection section at a nominal 500 ms observation cadence. The
source selector at `83f68cca` (also present in the measured `f70455b5`
application) hashes `source.code` twice, hashes `palette.code`, and reads and
hashes the backing file on every call. The shader is 128,622 bytes. Both original
hosted Firefox and Chromium application receipts report
`source_file_bound=true` and the expected shader digest. The exported shader
file is available in those PCKs, unlike plain `.gd` files remapped to compiled
script resources.

The candidate retains at most two exact code-string/digest pairs. It computes
the source digest once per provenance call, reuses exact matching code digests,
and continues reading the actual current backing-file digest on **every**
call. Current source and variant code comparisons, resource path, variant
classification and returned fields retain their original semantics. It does
not cache a Shader object, RID or resource identity. An editor or Web
`user://` file can change independently of the loaded Shader without stale
custody being reported. No assumption that all Web resources are immutable is
needed.

This experiment addresses diagnostic work only. It cannot assign all observed
application inspection time to this method. The inherited geometry and
property cache is predecessor work and is not a performance-lab change.

## Method and correctness

`stage_provenance_lab.py` freezes the baseline selector from the specified Git
commit, copies the explicit candidate and actual checkout shader, and hashes
all inputs. It removes exactly the selectors' initial class declarations so
both algorithms can coexist in one process. The shader is loaded but never
attached to a draw surface. The apparatus has no World, native module, Rapier
or product scene. The probe loads its isolated selectors dynamically so
ordinary product imports do not try to preload absent standalone files.

The probe compares complete baseline and candidate dictionaries, including
native, ANGLE and Web detailed/efficient variants; loaded-source changes;
independent variant mutation; quality changes; path changes; backing-file
changes without a resource reload; independent resources with equal code;
mutation of a returned dictionary; and 32 temporary source revisions. It also
observes the cache's two-entry bound and checks that retained values are code
and digest strings.

Three cases each use ABBA order: native detailed, Web detailed and Web
efficient. Each arm has a separate first call followed by 24 measured calls.
The probe yields after each four calls and reports the longest such batch.
The clock is elapsed wall time and includes preemption. Dictionary comparisons
are outside each API timing interval. First-call values are not application
cold-start cost or a guarantee of an empty filesystem or OS cache. Receipts
report median, nearest-rank p95/p99 and max, plus the raw samples.

## Observed results and limits

Pinned Godot `4.7.stable.official.5b4e0cb0f`, Linux headless editor/debug
runtime, completed 91 checks and 12 timing arms with no failures. The first
successful native run reported these arm medians in milliseconds:

| Case | Baseline A1 | Candidate B1 | Candidate B2 | Baseline A2 |
|---|---:|---:|---:|---:|
| Native detailed | 2.179 | 0.462 | 0.4565 | 2.1515 |
| Web detailed variant on native runtime | 2.189 | 0.489 | 0.4965 | 2.140 |
| Web efficient variant on native runtime | 3.187 | 0.8485 | 0.5175 | 2.2125 |

The first two cases show a large consistent reduction in this isolated API.
The efficient case shows additional host drift; retain its full sequence
rather than choosing a favorable pair. These are not browser or application
throughput measurements. The final local apparatus recheck, after dynamic
selector loading and cache packaging corrections, again passed 91 checks and
12 arms; its medians are separately recorded in the recovery summary.

The exploratory Chromium 141.0.7390.37 / SwiftShader Web run completed all
91 checks and 12 timing arms in 4.23 seconds, but the outer runner marked it
failed for the missing global-script cache. Web-efficient medians were
3.8 / 1.35 / 1.15 / 3.7 ms in ABBA order. Those values are a failed-run clue, not
a clean promotion gate.

An earlier native invocation refused incorrect static-reflection syntax before
timing; that was corrected. An earlier Web invocation found no installed browser
and measured nothing. Neither failure is relabelled as a successful benchmark.

## Clean hosted result and selection

[Run 46564557340](https://github.com/techrote/cybersand/actions/runs/46564557340)
completed the native gate and both actual-browser jobs. Each browser passed all
91 dictionary/mutation checks and all 12 timing arms, with no page errors or
request failures. Three cases each retain 24 samples per arm; every timed
baseline/candidate dictionary comparison was exact. Medians are elapsed
milliseconds in ABBA order:

| Browser / case | Baseline A1 | Candidate B1 | Candidate B2 | Baseline A2 |
|---|---:|---:|---:|---:|
| Chromium native-detailed variant | 4.25 | 1.00 | 1.00 | 4.00 |
| Chromium Web-detailed variant | 4.00 | 1.00 | 1.00 | 4.00 |
| Chromium Web-efficient variant | 4.05 | 1.10 | 1.00 | 4.00 |
| Firefox native-detailed variant | 36.0 | 10.0 | 10.0 | 36.0 |
| Firefox Web-detailed variant | 36.0 | 10.0 | 11.0 | 36.0 |
| Firefox Web-efficient variant | 36.0 | 10.0 | 10.5 | 36.0 |

The label “native-detailed” identifies a selector case inside the Web microbench;
it does not mean that browser executed native machine code. Chromium 141 used
headless Linux/SwiftShader on an AMD EPYC 7763 cloud host. Firefox 142 used
headless cloud Windows 2025 software ANGLE on an Intel Xeon Platinum 8573C.
Both exposed four logical CPUs. They are separate hosts; comparisons use the
baseline/candidate arms within each run.

The Web-efficient mean of the two candidate-arm medians is 73.9% lower than
the mean of the two baseline-arm medians in Chromium, and 71.5% lower in Firefox.
That is a reduction in this diagnostic API's elapsed cost. It is not an FPS,
World-tick, rendering or input-latency speedup. Firefox's longest measured
four-call batch falls from 154 ms in a baseline arm to 51 ms or less in candidate
arms, but four calls per batch is an experiment choice, not normal observer
cadence. Every receipt retains p95, p99, max and first-call timing separately.

The promoted bytes have SHA-256
`b18b08ff044ef830ca6e47f810dfc289dae325a657c3a1c048ae98836ae02339`.
The cache remains bounded to two code strings plus their digests, retains no
Shader/RID, and refreshes the backing-file digest each call. The ordinary app's
inspection section also performs other work. Only a complete-source app A/B can
show how much of its observer cost and responsiveness this change recovers.

The preceding hosted run
[46562598488](https://github.com/techrote/cybersand/actions/runs/46562598488)
passed native validation but both browser jobs failed with ENOENT before launch:
adding a native report beside the staged directory changed upload-artifact's
common root. The follow-up places the native report inside the stage after
packing, preserving the served `web/` directory. Those failed jobs provide zero
browser windows and no performance result.

## Reproduce in an isolated stage

Use a fresh output directory, fetch the baseline commit in the checkout, and
use the compatibility runtime from an exact sealed export. The staging
manifest identifies the donor application source; only unchanged engine files
are reused. The pinned engine version is required.

```sh
python3 tools/web/stage_provenance_lab.py \
  --output "$RUNNER_TEMP/provenance-lab" \
  --candidate-selector docs/audits/2026-12-01-web-performance-lab-001/provenance-receipts/code-cache-candidate.gd \
  --engine-runtime-dir "$COMPAT_EXPORT"

"$GODOT_BIN" --headless --path "$RUNNER_TEMP/provenance-lab" \
  --script res://pack.gd

"$GODOT_BIN" --headless --path "$RUNNER_TEMP/provenance-lab" \
  -- --provenance-lab-output="$RUNNER_TEMP/provenance-lab/native.json"

node tools/web/run_provenance_lab_browser.mjs \
  --directory="$RUNNER_TEMP/provenance-lab/web" \
  --output="$RUNNER_TEMP/provenance-chromium" \
  --browser=chromium --timeout-ms=90000
```

The browser runner hosts its HTTP server in the same process lifetime as
Playwright, retains every published receipt prefix and rejects startup and
console errors. Firefox uses the already qualified software WebRender prefs.
The same staged PCK can run on cloud Chromium/Linux and Firefox/Windows;
comparisons stay within each host/browser run. Cloud Windows is not the owner's
physical Windows/Firefox/TITAN RTX environment.

Pack before native correctness runs mutate temporary resources. Preserve the
fixed global-class-cache file, all staged source hashes, native
validation and original browser reports. A subsequent whole-application
comparison is required before translating this microbenchmark reduction into a
user-visible improvement.
