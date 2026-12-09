# Native simulation qualification

These tools promote the eight-channel methodology and authored workloads from
PERF-ENGINE-001 closure `c87b18e870c2428c1216dc3d5ba8f721c97fb833`. They do not
import its source patches or turn historical results into current passes.

`build.py --source-root <checkout> --out <new-directory> --mode release` builds
the public-API benchmark against that checkout's unmodified native source.
It records every source input, compiler, command and executable digest. Core
objects are shared only within that exact invocation. Use the same current
harness against the accepted baseline and candidate. Build modes preserve
distinct execution paths:

| Mode | Wave execution | Additional checks |
| --- | --- | --- |
| `release` | Optimized production paths | Release configuration |
| `normal` | Optimized production paths | Test assertions |
| `verify` | Original full-law loops | All derived-state diagnostics and assertions |
| `fallback` | Original full-law loops with forced conservative mask rectangle | All diagnostics and assertions |
| `asan` | Optimized production paths | Address/undefined sanitizers, derived-state diagnostics and assertions |
| `tsan` | Optimized production paths | Thread sanitizer, derived-state diagnostics and assertions |
| `tsan-verify` | Original full-law loops | Thread sanitizer, all diagnostics and assertions |

`CYBERSAND_WAVE_VERIFY_NOWET` deliberately disables the Wave shortcuts to
check their claims against full computation. It belongs only to the three
control modes above; combining it with every sanitizer run would leave the
optimized paths untested. The other four diagnostic macros remain enabled in
`asan` and `tsan`. `test_build_modes.py` preprocesses the actual Wave source
to verify this distinction. Record sanitizer execution separately from compilation.

The standalone Make targets provide epoch and coordinate witnesses.
`make simulation-optimizations-test` keeps the complete original Wave computation
as an independent control. Its `-sanitize` and `-thread-sanitize` counterparts
exercise production paths with the same four diagnostics as the Python builder.
The mode regression expands the actual Make recipes and checks their diagnostic
and sanitizer flags against the source-bound modes.

For cumulative native/admission qualification, add `--physical-hash-oracle` to
the builder. This explicitly records the extra test-only flag and checks every
production physical/projection fingerprint against the retained serial per-byte
evaluation while running the selected invariant fixtures. The optional target
`test_physical_hash_oracle` requires that flag and builds the existing fingerprint
suite as a standalone executable, sharing the same source-bound core objects.
Its cumulative witnesses compare scalar and bulk stored captures after Wave
certificate warming and invalidation, mask relocation, clear/re-reservation,
literal epoch wraps, and supported Current-mode save/restore with pending wakes
at 1/4/12 workers. Wave live-state continuation remains unsupported. Leave this
option off for release performance measurements; oracle overhead is diagnostic.

`differential.py <baseline> <candidate> --verify <verified-candidate> --set all
--jobs 1 --out <results.jsonl>` compares physical hash, state hash, both liquid
projections, Water quantity, body/contact impulses, render-dirty digest and
activity after every tick. Missing or malformed channels, skipped/reordered
ticks, failed processes and projection exceptions cannot pass. The exact
fixture set adds an 800-tick Wave case and explicit 1/4/12-worker variants.
Output retains executable digests, configuration and first divergence.

`run_suite.py <build-directory> --out <evidence-directory>` explicitly executes
Wave flow/spill/body/empty-derived, coordinate limits, 800-tick epoch wraps in
four directory configurations and both separate persistent-area suites. It reads
the source-bound mode from `build.json`. Each fixture has a 600-second limit;
only TSan spill has a bounded 1200-second limit. `--only test_wave_spill`
runs that unchanged fixture alone for a diagnostic retry. Failed runs and
partial logs remain evidence even if a later retry passes.

`performance.py <baseline> <candidate> --plan all --max-side 4096 --reps 3
--out <measurements.jsonl>` alternates both arms. Actor, Wave, sparse resident,
activity density and reactive plans retain the application's parallel threshold
2. Dimensions are bounded; 24,576-square research results are not reproduced by
a smaller run. Output includes per-tick distributions, whole-process CPU time,
peak/live RSS and RSS after destruction at equal semantic tick counts. These
are native harness results, not graphical physical cadence or retained-memory
proof. Equal wall-clock graphical windows require a separate target-PC run.

The native source defaults, material laws and receipt identity are unchanged.
The benchmark removes the research signal profiler and bounds job scratch to
four scheduling cores per ordinary chunk (sixteen for the fine-core option).
All retained fixture geometry and material choices remain source-visible.
