# Pinned godot-cpp two/four-job experiment registration

Historical preparation for CI-QUALIFICATION-RENAISSANCE-001, 2 December 2026.
**NOT RUN** at registration. No routine policy or required qualification changes.

## Question and fixed population

Accepted-main original receipts record 254.812384 seconds for Linux godot-cpp
and 183.757925 seconds for Windows-target godot-cpp on separate four-logical-CPU
Ubuntu workers. Both currently use two SCons jobs. The question is whether four
jobs safely reduce this dominant component; these observations do not justify
changing the default by themselves.

The fixed population is **2, 4, 4, 2** jobs on each of two target workers: Linux
and Windows cross-build, both `ubuntu-24.04`. Each worker runs its arms sequentially.
Literal matrix `max-parallel: 2` and `fail-fast: false` preserve independent
evidence. Four compiler jobs inside one VM do not consume four account runner
slots. Owner-wide demand remains the principal's scheduling responsibility.

## Exactness and freshness

Every arm starts with a new source/build root at godot-cpp commit
`101ae38034304346a46ea9ea84ae156d3e860496`. Existing generated inputs, objects or
archives invalidate the arm. SCons cache environment settings, injected SCons
flags, compiler drift and dry runs are refused. The same hash-locked SCons 4.10.1
and current GCC 13.3/binutils or LLVM-MinGW 20260826 pins remain in force.

Source preparation is separately timed. The unchanged command is
`tools/build_pinned_godot_cpp.sh <target>` with its existing flags and watchdog;
only the registered `SCONS_JOBS` bound differs. Objects and generated inputs are
cold in every arm. OS caches are not cleared, so ABBA controls order without
claiming fully cold host-cache measurements.

Original receipts and raw-log hashes bind to clean source/tree/run/attempt identity.
Nonzero or unnatural exits, contradictory timeout/cleanup evidence, nonfinite
durations, changed configuration and missing arms refuse comparison. Every
generated input and object is authenticated by relative path and SHA-256. Archive
membership order and multiplicity are retained, and each actual archive member's
bytes are independently hashed and matched against the object-content multiset.
Duplicate names cannot substitute one object's bytes for a different object.
All four complete inventories and
final archive bytes must match before performance differences are reported.

Read-only inspection of the pinned-source Linux dependency found 1,089 objects,
1,089 archive members and 2,135 generated inputs. Two legitimate members share
the basename `object.linux.template_debug.x86_64.o`; the reader preserves both.
That local inventory inspection is not a pinned hosted performance observation.
A real compiler/archive control proves duplicate basenames remain distinct and
missing membership refuses.

## Resources, evidence and admission

The experiment refuses local execution or a hosted worker exposing fewer than
four logical CPUs or less than four GiB initially available memory. No local
four-compiler experiment was run. Each arm retains child CPU time, sampled tree
RSS, observed process counts by program, host available memory and swap. RSS sums
can count shared pages repeatedly and are not physical peak memory.

All original logs, source preparation, receipts, before/after identities,
generated/object inventories and raw memory samples remain in run/attempt-specific
artifacts for 90 days. Each distinct complete archive is retained by content hash;
identical archives share a verified payload. No runtime or production pointer is
published.

`tools/ci/godot_cpp_compile_pair.py` and
`.github/workflows/ci-renaissance-godot-cpp-proof.yml` are experiment-only donors.
The push trigger is `qualification/ci-renaissance-godot-cpp-proof-001`; only the
principal coordinates publication and execution. The script depends on the
repaired extension-proof utilities and original command owner. Nine focused
controls originally passed; independent review then exposed missing-source and
duplicate-member-content sensitivity gaps before any hosted launch. The corrected
twelve dependency controls and eleven shared proof controls now reject those
cases, thin/truncated archives and malformed/dirty source envelopes. Pinned
actionlint and provider/scheduling checks pass locally.

Actual paired results, acceptable memory/natural outcomes, independent review
and full applicable exact-candidate qualification remain necessary for a default
change. Differing archive/object bytes require investigation with both original
outcomes retained. Reversal removes any separately admitted explicit SCons job
setting; the current default and routine two-job settings are unchanged here.
