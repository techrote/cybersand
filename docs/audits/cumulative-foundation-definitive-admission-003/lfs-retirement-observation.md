# Owned-descendant retirement observation — 6 December 2026

Experimental / Draft / HOLD. This corrects a Linux qualification apparatus race;
it changes no acquisition, process termination, application or scientific law.

At source `acbd635b01db7312d4c7c497df409754c4bc9213`, full campaign
`47715281505`, Linux producer job `146289992133` failed before regressions.
The original fourteen-test materialization suite raised `ProcessLookupError`
while reading `/proc/<owned-child>/stat` after cleanup. The prior existence
check and subsequent read were separate operations. The task could disappear
between them. The downstream Linux custody rejection remains a valid historical
failure; it does not establish execution of the missing Linux population.

The observer now reads the state directly. Only `FileNotFoundError` (ENOENT) or
`ProcessLookupError` (ESRCH) establishes that the process has disappeared. If a
state remains readable, the unchanged assertion still requires zombie state
`Z`; live `S` and `R` states remain failures. Permission errors and malformed
stat records propagate rather than being interpreted as successful retirement.

The real owned-process test, its timeout, cooperative join requirement, descendant
ownership and ten-second completion bound remain intact. Three focused observer
tests cover both disappearance outcomes, live/zombie distinctions, permission
failure and malformed data. They supplement the original real-process test.

This source change requires fresh qualification. It neither waives the failed
campaign nor changes source/runtime publication boundaries. Local Windows cannot
execute the Linux-only `/proc` population; its original Linux execution remains
required in fresh hosted qualification.

Local Windows validation ran seventeen tests: sixteen passed and the original
Linux-only process-tree observation was skipped. Git used process-only
`core.autocrlf=true` so the existing temporary fixture's `write_text` CRLF pointer
is committed canonically as LF. An earlier process-only `false` configuration
failed the unchanged canonical-pointer setup (three failures and nine errors),
not the new retirement observer. No global Git configuration changed.
Documentation validation and `git diff --check` passed. The Linux-only population
is not credited from these Windows tests.
