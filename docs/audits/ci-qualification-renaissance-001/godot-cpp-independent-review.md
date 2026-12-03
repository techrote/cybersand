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
