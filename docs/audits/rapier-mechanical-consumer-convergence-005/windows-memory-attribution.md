# Windows interval process-memory attribution correction

The first hosted candidate (`5ae644a9396bd2d9f9ed754429fde3cd56db4996`, run `47216745428`) sampled the PID returned by launching the official Godot console executable. That executable is a launcher for the actual GUI engine process, including during headless work. Its small PSAPI counters are **launcher-only observations**. They do not qualify actual engine resident memory or private commit. Original records remain unchanged; actual engine memory for that first campaign is unavailable.

The original six sampler tests correctly checked Windows counter width and handle closure, but did not establish that an interval campaign was sampling the engine. This is a measurement attribution defect, separate from the retained physical results and adverse owned/legacy throughput comparisons.

## Corrected boundary

The Windows fixture now writes its actual `OS.get_process_id()` and `OS.get_executable_path()` before fixture setup and before measured physics intervals. The external sampler refuses to use the launcher PID as an engine identity. It verifies the reported PID's direct parent against the launched console process, reads the actual executable path from the OS, and matches that path to the independently pinned official GUI executable. Both console and GUI hashes come from the existing official reference in `third_party/workbench-godot.lock.json`. It also verifies that the child creation time does not predate the launcher.

A successfully authenticated child handle remains open during the bounded process turn. It is used for subsequent memory queries and closed in a `finally` path. This prevents PID reuse from changing the sampled process. Process enumeration occurs only during initial attribution; file hashing occurs before the campaign. Neither occurs in the engine's physics loop. Linux sampling is unchanged.

Missing, incomplete, stale, unrelated or wrong-executable identity records yield explicitly unavailable memory, never substituted launcher counters. The row records the launcher PID, engine PID, observed parent, actual path, pinned hash and creation time. API failure and process completion can still prevent a sample, particularly in a short diagnostic process; those cases remain explicit.

## Counter meanings and qualification

`peak_working_set_bytes` and `peak_private_commit_bytes` are OS peak counters for the authenticated engine. `working_set_sample_max_bytes` and `private_commit_sample_max_bytes` are maxima of successful samples. Private commit is not private resident memory. No aggregate total is inferred from separate process peaks.

Existing wide-counter, failed-query and handle-retirement controls remain. New controls reject the wrapper itself, unrelated processes, wrong actual image paths, earlier process lifetimes, duplicate/bad identity records and changed pinned executables. Actual Windows tests exercise a real child, repeated process/snapshot-handle closure, and the official console launcher with a required authenticated GUI child. Local Linux execution passes 13 tests and explicitly skips three Windows execution tests; it is not Windows qualification. The corrective candidate must run all 16 tests and its actual interval campaign on Windows before engine-memory results are admitted. Numerical thresholds, workload populations and physical oracles are unchanged.
