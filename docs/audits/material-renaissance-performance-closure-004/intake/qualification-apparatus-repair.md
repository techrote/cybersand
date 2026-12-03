# Frozen qualification source Q and its apparatus repair

The first closure-004 qualification source is
`4c0d9ef37e4f3581e23f52cfd9abf458a3ad31aa` (Q), tree
`56009e42706411c72c7456889d14a4631c39d94b`, executed by
[run 47206857481](https://github.com/techrote/cybersand/actions/runs/47206857481).
Its implementation parent is `abdc119f935d2a0f36bbd5cb9b28710cada12366`.
The campaign is retained in full; it is neither cancelled nor retrospectively
relabeled as the repaired qualification source.

## Observed apparatus defects

| Boundary | Actual observation | Narrow correction |
| --- | --- | --- |
| Copied catalogue Lab sources | Two source-drift adversaries stop before reaching their intended compiler boundary because the copy omits `native/src/world_base_kernels.inc` and the three other shared fragments | Add all four literal fragments to `lab.SOURCE_FILES`; retain the original assertions and add post-validation drift cases for each fragment |
| Lab reaction authoring | The endpoint-effect adapter still seeks the pair-application block inside `world.cpp` | Preserve legacy staging; admit only the exact reviewed shared include chain and bind both generated files and their original hashes |
| Reciprocal build archives | Linux and Windows build-bearing archives omit `sources/.github/workflows/material-performance-closure-004.yml`, although the exact source inventory requires it | Enable hidden-file retention on these two artifact uploads; verify the downloaded bytes against the unchanged source inventory |
| Actual Windows Reciprocal checkout | Job `144615176375` fails before execution with a long-path checkout error | Supply the same scoped `core.longpaths=true` checkout configuration already used by the other Windows lanes, including the existing published-checkout consumer |

The Q Linux Reciprocal build and bounded native execution completed successfully.
Its portable downloaded artifact is nevertheless invalid because required source
bytes are absent. The Q Windows Reciprocal consumer did **not** reach native
execution: its checkout failed first. These are distinct observations.

The Q source job's failed Lab tests precede its later material-native, sanitizer
and dedicated mutation-oracle commands. Those later commands cannot be credited
as executed by that job. Separately, the actual MSVC native job completed the
mutation oracle on Q. Its archive and execution are independently retained;
neither result transfers automatically to the repaired source.

## Boundaries of the correction

These repairs change qualification and packaging inputs, not native production
implementation inputs. All native implementation files must remain byte-identical
to Q. `lab.py` is an exact source/build helper; it is not a member of the protected
legacy/catalogue/botanical per-file transition sets. Its new bytes therefore need
fresh source-bound qualification, without a source-lock refresh or a new material
law exception. The four shared native fragments remain the already reviewed P
implementation inputs.

The inventory repair passed all 50 Lab tests on clean local source
`748d761d1213d229b5326de9a69b278d71468e58`, using explicit GCC 14. The reaction
adapter passed 26 focused tests and both existing native endpoint-effect cases on
clean source `1e72c6d0c115f6b0db16d7f441aa7e0a0897d841`: four real World
builds/executions, retained state and temperature, exact finite Water debit, both
source orientations and same-build persistence. An earlier interrupted suite has
no terminal result and remains INCOMPLETE. Hosted GCC 13 and Windows renewal
remain required.

The original botanical-cost and matched-timing job bodies, workloads, thresholds
and watchdogs are unchanged. The separately authorized extended predecessor join
retains every original timeout, all candidate 600-second budget observations and
same-host comparison boundaries. It does not replace the maturity contract.

## Preserve the original AMD population

The repaired campaign preregisters Q's run and all four AMD allocation slots in
`.github/megaflora-performance-001-run.json`. The combined reader verifies the
complete native-tree bytes, ordinary and botanical measurement drivers and the
AMD workflow job body before joining these actual sources. It retains every exact
attempt and the existing prohibition on redrawing a supported failed allocation.

All four Q slots must finish. Every supported Q observation must pass; a missing,
invalid or failed supported observation blocks the combined decision. A genuinely
non-AMD host remains unsupported. The repaired source must independently complete
its own original AMD coverage, including the adverse EPYC 7763 configuration.
The repair is not an opportunity to choose a favorable new timing population.

At source-freeze preparation, Q has two passing EPYC 7763 populations, a passing
EPYC 9V74 allocation, one unsupported Intel allocation and a failed EPYC 9V45
allocation. The latter records one-worker p99 ratios `1.1949106114` (512 square)
and `1.5214945958` (1024 square). Its actual control and candidate ELF bytes
match the other AMD allocations. No per-tick CPU or interruption measurements
establish the cause. This valid adverse population continues to block the
unchanged-native successor even if its new draws pass.

A separately registered ordinary-entry prototype, `47d3cb19`, reduced the local
GCC 14 stack frame but regressed in three of its four completed timing groups,
including whole-child CPU cost. It is unselected. The candidate native bytes
remain Q; neither the prototype nor a timing threshold change is included.

No original failure is changed to a pass by this note. Fresh qualification,
source-bound runtime admission, actual publication, compact-archive consumers and
physical owner acceptance remain separate requirements.
