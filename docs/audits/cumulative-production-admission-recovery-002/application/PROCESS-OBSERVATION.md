# Optional original-process resource observation

This is held diagnostic apparatus. It makes no new Windows execution, product
correction, performance admission or physical owner acceptance claim.

The shared regression runner's existing direct-process resource reader uses
`/proc`. On Windows it correctly reports unavailable resources. The console
wrapper is also distinct from the engine process, so its counters cannot stand
in for the engine's work. This limits attribution of the retained graphical
timeouts and slow startup to application work, native work or rendering.

The focused recovery driver accepts an explicit `--observe-process-tree` flag.
It enables the existing `strata_process_metrics.ProcessTree` observer within the
original runner's sampling callback. That observer queries only the launched
process and descendants identified by the operating system, binding each PID to
its creation identity. No debugger, process-memory read, renderer setting,
script action, native step, input event or test predicate is added.

Sampling uses the original process watchdog divided by 1,200, with a minimum
interval of 0.5 seconds. The existing 1,203-sample ceiling therefore covers even
the original long cases without relaxing the limit. The receipt declares the
actual configured interval, each observed process identity and cumulative CPU
counter, sampled working set, sampling cost and missing observations. CPU values
are lower bounds: short-lived descendants and exit tails may be missed. Shared
pages can appear in more than one working set. These values cannot establish GPU
cost, GPU completion or physical presentation rate.

Sample elapsed time starts at sampler construction after process launch; the
receipt separately records that origin's approximate offset from the case's own
elapsed clock. It is not the Godot engine clock. Reported observer wall time
covers sampling only, excluding lazy import, construction and receipt assembly.
Sampling runs synchronously in the existing monitor callback and may perturb
polling, so timing comparisons require matched original and observed arms.

The original command, display mode, selectors, watchdog, timeout classification,
shutdown, log and acceptance checks remain in the original runner. Observer
unavailability stays explicit and supplies no performance credit. When the flag
is absent, the original result shape and execution path remain unchanged.

Local controls use actual small Python processes to check separate parent/child
identities and positive CPU/memory observations, retained script-error and
nonzero-exit failures, unavailable observation, and the original timeout outcome.
They are apparatus controls, not Godot or Windows qualification. Any actual
observed replay must retain its source, original process result and full raw
resource samples, and distinguish timing influence from a product correction.
