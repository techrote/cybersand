# Exact source inventory batching in the diagnostic observer

This is an isolated measurement-apparatus change. No application, shader, engine, native binary, scientific predicate, original acceptance runner or watchdog changes.

Two retained Windows experiments failed to acquire the first live compiler observation: run48287683256 returned EnumProcessModulesEx error299; run48292540898 cancelled its first observer after11.146 seconds when the naturally completed producer exited. The latter emitted no compiler receipt. The failed observations remain failed; their first API comparison arms remain NOT RUN.

The observer previously ran12 separate Git ls-files processes for12 fixed required files before querying the live compiler. Combined with HEAD, diff and tree lookup this is15 Git processes per source identity. The new equivalent exact-path inventory uses one call and verifies the complete count and sorted path list, reducing that total to4. Every actual file hash, committed HEAD/tree, protected diff, engine file hash, actual live process identity, compiler module/file identity and before/after validation remains required. Source and engine authentication durations are separately recorded outside the stable identity dictionaries.

The parent still cancels an unfinished observer when the producer exits. The original40-second observer allowance, engine180-second deadline,180-frame natural exit and process-tree ownership are unchanged. This patch does not guess a compiler, retry a dead process, keep the engine alive or treat any failed observation as success. Actual Windows effectiveness is NOT RUN until a new source-bound workflow supplies evidence.

Additional adversaries reject missing/untracked paths, substituted paths, duplicates and extra entries. Existing cache parser, actual C++ encoder, ownership and watchdog tests remain mandatory.
