# Request scope and history

`normal-completion-v1.json` is the only active execution request. The revised
owner mandate on 2026-11-30 permits ordinary positive-completion checks and
historical/source review. All 28 registered processes must succeed. The runner
checks an explicit scenario/policy allowlist before creating an output directory
or building an executable. An unexpected timeout, panic, or process failure is
retained as a failed observation; none is an accepted result in this request.

`scheduler-v1.json` and `scheduler-v2.json` are superseded historical inputs.
Their bytes are preserved to interpret evidence created under the earlier scope.
They are not selected by the automatic workflow and the current runner refuses
to execute them. This status does not erase or reclassify their earlier results.
The first hosted V2 run was `46437503848` at source
`51b0d30e3605ca818e0cee6c038ce027fbdceba9`; Linux and macOS produced complete
239-observation reports each, while Windows stopped in source preflight before
executing any scheduler observation.

The earlier local V1 observation directory was in transient storage and was lost
during the environment reset. Its raw observations cannot now be independently
reviewed. Do not describe it as retained evidence or substitute the hosted V2
population for it. The dated concurrency review records the exact surviving
evidence and its limits.
