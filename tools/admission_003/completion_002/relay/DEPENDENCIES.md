# Exact-source relay publication dependencies

Status: Experimental / Draft / HOLD. This helper stages content-addressed LFS
objects and prepares the original eight-path payload. It never changes the
principal ref, marks a pull request Ready, merges, or grants physical acceptance.

## Original publication proof

The target checkout's unchanged `tools/rapier_production/runtime_publication.py`
defines preparation eligibility. Its dependencies are substantive artifact
checks, rather than an overall GitHub workflow label:

| Original validator | Required evidence |
|---|---|
| `original_archive` and outer archive identity | Exact repository, source, run, original API artifact, byte size and SHA-256. |
| `verify_source_custody` and `verify_project` | Complete before/after tracked source inventory, clean exact commit/tree, immutable project and both admitted runtime overlays. |
| `verify_application_record` | Complete source-owned application registry, every original process/log/marker, return0, joined ownership, no timeout/error and unchanged project. |
| `build_from_archive` and selection binding | Original nested runtime archives and their complete inventories; exactly the frozen source selection and actually executed native/Rapier bytes. |
| `verify_native_record` | All compiled and build inputs, actual build commit/tree, binary identity and pinned toolchain. The application commit may differ when these inputs match. |
| `publication_frontier` | No application or qualification change since that exact application execution; only the original eight runtime/provenance paths are allowed. |

The separate unchanged `tools/ci/foundation_portable_readback.py` adds a stricter
fresh-delivery predicate: the native build commit/tree must equal the delivered
application commit/tree. A committed selection can deliberately refer to an
earlier native producer with identical compiled/build inputs. It can therefore
qualify under the original application/publication reader while its reuse-based
portable archive is rejected **before any launch** by the fresh-delivery reader.
That rejection supplies no launcher samples and remains a failed job/run.

## Narrow relay correction

The initial auxiliary relay incorrectly required every selected-run job to
succeed, including this fresh-only native-source check. The relay now permits
exactly one additional publication-input state, with all these conditions:

- The independently requested **fresh** preflight is complete SUCCESS at the
  exact target source, with every original job and both native producers SUCCESS.
- The selected preflight is terminal FAILURE solely because its original cold
  portable job is FAILURE. Every other original selected job succeeds, and the
  complete original native population is legitimately skipped. Unknown jobs,
  partial skips, nonterminal or contradictory statuses refuse.
- The original selected portable artifact is authenticated through API source,
  run, name, repository, size, SHA-256, ZIP CRC and closed bounded membership.
  Its exact receipt must say `complete:false`, `ok:false`, `paths:[]`, literal90,
  and `ValueError: Native build must match the delivered source and tree`.
  Any real launcher attempt, timeout, other rejection or missing evidence refuses.
- Both original selected application archives still pass the complete unchanged
  `runtime_publication.prepare` checks. No original predicate is removed.
- The actual fresh native producer must have the target commit/tree and match
  the selected application's native binary SHA-256 **and size**. The selected
  Windows native build must actually have the older source/tree described by
  the rejection; otherwise the rejection is inconsistent and refuses.
- The original eight-path frontier and principal Draft source lease are checked
  again before LFS object upload. Upload never performs the separate Git commit.

Raw API responses are written before adjudication. The output retains literal
selected run/job FAILURE, zero portable samples, the rejected archive identity
and both native source identities. It does not normalize the selected run into
SUCCESS. Fresh portable acceptance comes only from the independent successful
fresh producer chain. Fresh final-source and committed-checkout qualification,
all applicable original gates and physical owner acceptance remain separate.

## Executed dependency demonstration

At source `7576cf6b485b7390299411f6addf0335f212a2e2`, tree
`3b72aa0a8d02fcb7c243e430d74721ff5b164b0f`, selected run47981871850 attempt1
finished FAILURE. All other selected jobs succeeded and its native producer was
legitimately skipped. Portable artifact16132838270 has SHA-256
`f1d2678d78b4325476a1ac6ebf2b1fd57cebac048e324e11f5d117b92e799a49`; its exact
prelaunch native-source rejection has no launch paths. Fresh run47981419052
attempt1 separately finished SUCCESS with all nine original jobs.

The unchanged original preparation CLI was actually executed in a clean exact
source checkout against both selected application archives:

| Platform | Original artifact | Archive SHA-256 | Original preparation |
|---|---|---|---|
| Windows | 16133441692 | `77bc62435cd1bf642074a026aa3cc03f972698bb8405952f6fab789cca67bdfb` | Natural0; complete original provenance prepared. |
| Linux | 16134330742 | `b893288ab179708b5a62a090b62db437eae85bf2aba9c9b93ba3e598e1ed0ff3` | Natural0; complete original provenance prepared. |

The original reader file SHA-256 was
`adfa5aeba8c8ac93dcf63a035b3bd9febd4416a30a743ea86d74497e50e51cca`, byte-equal to
that commit. Its outputs retain selected native producer346fa1e, exact qualified
application7576cf6 and the unchanged eight-path frontier. Only review files were
created: no LFS object upload, runtime modification, principal write or promotion
was performed by this demonstration. This is historical dependency evidence,
not qualification of a later source.

## Controls and execution boundary

```sh
python -m unittest discover -s tools/admission_003/completion_002/relay -p test_exact_source_relay.py
```

The controls exercise every fresh prerequisite failure, all other selected
failures, exact skipped aliases, incomplete API inventories, late/nonterminal
states, stale source/ref leases, duplicate/nonfinite JSON, foreign artifacts,
actual-launch rejection, incorrect error/deadline, archive membership/custody,
fresh/native size/hash/source mismatch and literal failed-status retention.
Synthetic controls do not authorize an upload. An actual armed exact-source
request must still pass the complete production path, including both original
preparations and verified native joins, before a content-addressed upload starts.
