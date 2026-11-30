# Native simulation qualification

These tools promote the eight-channel methodology and authored workloads from
PERF-ENGINE-001 closure `c87b18e870c2428c1216dc3d5ba8f721c97fb833`. They do not
import its source patches or turn historical results into current passes.

`build.py --source-root <checkout> --out <new-directory> --mode release` builds
the public-API benchmark against that checkout's unmodified native source.
It records every source input, compiler, command and executable digest. Core
objects are shared only within that exact invocation. Use the same current
harness against the accepted baseline and candidate. `verify` enables all
certificate, epoch, activity and resident-order diagnostics; `fallback` also
forces the conservative occupied-rectangle body-mask path. `normal`, `asan`
and `tsan` preserve assertions for focused native tests. Sanitizer execution
must be recorded separately from compilation.

`differential.py <baseline> <candidate> --verify <verified-candidate> --set all
--jobs 1 --out <results.jsonl>` compares physical hash, state hash, both liquid
projections, Water quantity, body/contact impulses, render-dirty digest and
activity after every tick. Missing or malformed channels, skipped/reordered
ticks, failed processes and projection exceptions cannot pass. The exact
fixture set adds an 800-tick Wave case and explicit 1/4/12-worker variants.
Output retains executable digests, configuration and first divergence.

`run_suite.py <build-directory> --out <evidence-directory>` explicitly executes
Wave flow/spill/body/empty-derived, coordinate limits, 800-tick epoch wraps in
four directory configurations and both separate persistent-area suites.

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
