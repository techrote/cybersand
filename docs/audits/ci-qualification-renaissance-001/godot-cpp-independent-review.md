# Independent dependency experiment review

Historical review for CI-QUALIFICATION-RENAISSANCE-001, 2 December 2026.
This reviews experiment apparatus; it is not a hosted performance observation.

## Initial controls and original refusals required

Initial registration `3fb418da86d93071495a7bdf42e85bf3a86fa243` passed its 19
dependency/shared-proof controls in an independent immutable snapshot. Two
additional controls nevertheless exposed evidence-validation gaps:

- Removing source commit and tree from the baseline and every matching arm
  envelope still produced `passed`, `complete: true`. The execution-side source
  admission prevented generating that shape, but the re-adjudicator did not
  reject the malformed identity independently.
- Two distinct compiled objects with basename `unit.o` were created in separate
  directories. An actual archive containing the first object twice and omitting
  the second passed inventory because the member names and multiplicities
  matched. The distinct second object's bytes were absent.

Both controls and their original accepted results remain recorded. Neither is
evidence that an actual hosted build had corrupted source or objects. The initial
experiment registration remained on HOLD while these checks were repaired.

## Repaired source and independent replay

Frozen correction `eec544dddc808c8ce23287637fa9839ae69023e7` now requires full
40-hex source commit/tree values, clean tracked source, and matching run/attempt
envelopes. The exact godot-cpp commit `101ae38034304346a46ea9ea84ae156d3e860496`
and tree `1a7d1ea86a686531bde1db3538dda04b609fcc59` must match the seed, fresh
checkout and post-build source of every arm.

The archive reader hashes actual member payloads. Their `(name, hash)` multiset
must equal the complete path-indexed object inventory, preserving legitimate
duplicate basenames and each occurrence. External `ar t` output independently
agrees with member order. GNU/LLVM long names and BSD extended names are parsed
explicitly; malformed, truncated, thin and path-bearing members fail closed.
The reader does not extract member paths. All arm inventories and retained
archive bytes must still match exactly.

An independent 13-file snapshot of the frozen correction passes **23 controls**
in 0.098 seconds. The two original witnesses were rerun independently and now
refuse: the missing-source envelope returns failed/incomplete, and the actual
substituted-object archive raises a membership refusal. A separate real GNU
archive with a long object name and a synthetic BSD extended-name payload both
produce the expected exact payload hashes. The latter is a parser control, not
a production BSD build result.

## Scope and launch review

Static review confirms fixed 2/4/4/2 jobs within each target worker, fresh source
and build roots per arm, existing pinned dependency/compiler/SCons settings,
original command ownership and natural-exit checks, raw-log hashes, and source
identity before and after each build. Inherited SCons caches/flags, dry runs and
compiler drift refuse. The experiment uses at most two Ubuntu workers, literal
bounded matrix concurrency, `fail-fast: false`, read-only contents permission and
run-unique concurrency without cancelling unrelated work.

OS caches are not cleared. This is a fresh-object same-worker comparison, not a
fully cold machine comparison. A configured four-job bound does not establish
four simultaneous compiler processes; sampled counts remain observational. The
experiment does not change routine SCons settings or replace behavioural gates.

**SAFETY GO for centrally coordinated experimental execution. PERFORMANCE HOLD
until original hosted results are recovered and independently authenticated.**
No actual four-job build was run by this independent review, and no runner-minute
or throughput benefit is claimed here. Later results must retain both this
original fault history and the actual new execution identities.

The adjacent [review record](godot-cpp-independent-review.json) includes snapshot
hashes, control evidence and the original/corrected witness results. Raw test
output and ephemeral test artifacts are kept outside Git in the mission evidence.

## Actual format refusal and subsequent apparatus correction

The [original Windows dependency attempt](godot-cpp-original-refusal-review.md)
subsequently refused its first completed build while decoding an archive long
name. Its missing library payload cannot be reconstructed by a parser repair.
That original failure and the earlier review above remain historical records.

On 3 December 2026, independent review of frozen correction
`f988af4e6a8d0b06a71caeb1eb4e084e65ce9826` (tree
`a04b70b1d0fe2b021ff8f56ea51e9e59d1e98508`) confirms explicit COFF
NUL-terminated long-name support alongside the existing GNU and BSD forms.
Malformed offsets, offsets into an entry, mixed delimiters, truncated entries
and unsafe member names still refuse. The exact original synthetic COFF witness
now returns both expected same-name members with their distinct original
payload hashes. This remains a synthetic format control; it does not identify
the unavailable original Windows archive bytes.

The corrected collector writes the completed arm and original command receipt
before inventory. It retains and hashes the original library before decoding
it, writes a `preserved_unverified` receipt, and only promotes that receipt to
`preserved_verified` after complete inventory verification. A later decoding
failure therefore preserves the original command outcome and library while
keeping the experiment incomplete.

A cheap preflight uses the actual registered compiler and archiver to build
three tiny long-name objects, including two different objects with the same
basename. It checks the complete actual archive and rejects an archive that
substitutes the first duplicate for the second. Original sources, objects,
archives and five timed command receipts/logs are retained. This runs before
the expensive four-arm population. The local independent preflight used GNU;
the pinned Windows LLVM archiver still requires actual hosted execution.

An immutable 14-file snapshot passes **27 dependency/shared controls in 0.306
seconds**, including the real local compiler/archiver preflight and archive
preservation on inventory refusal. The focused Windows workflow uses one
literal Ubuntu worker, `max-parallel: 1`, `fail-fast: false`, fixed 2/4/4/2
builds, pinned inputs, the actual execution source, read-only permissions,
run-unique non-cancelling concurrency and always-uploaded 90-day evidence.
Routine SCons settings and behavioural gates remain unchanged.

**SAFETY GO for a centrally coordinated fresh Windows experiment.** This source
review establishes no Windows performance benefit. The original Linux build
population has a separate [independent readback](godot-cpp-linux-independent-review.md).
It was re-adjudicated with its original frozen reducer: the corrected apparatus
adds a retained-archive size field absent from those historical arm records.
