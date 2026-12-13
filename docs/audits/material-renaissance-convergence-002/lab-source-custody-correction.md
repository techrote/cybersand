# Materials Lab compact-cache source custody correction

Mission: **MATERIAL-RENAISSANCE-CONVERGENCE-002**. Disposition: **Draft/HOLD**.

## Original final-source failure

Run [46993855507](https://github.com/techrote/cybersand/actions/runs/46993855507),
attempt 1, executed source `a569b1b7fc236b488ac89170da91ad2958268b1f` with the
selected native implementation `d504f3811456e3748bf76a4e4f85edca7b32de17`.
Job `143868154027` failed `Validate source and delivery contracts`: one of 48
Materials Lab tests failed. The core native/material/sanitizer commands later in
that shell step did not execute. Other jobs have independent dispositions.

The original failing test was
`test_source_change_after_validation_before_toolchain_cannot_be_qualified`.
Its copied-source fixture lacked the newly admitted
`native/include/cybersand/botanical_noop_cache.hpp`. Independent local reproduction
captured the actual exception:

> botanical optimisation: required regular input missing: native/include/cybersand/botanical_noop_cache.hpp

The strict source guard correctly refused this incomplete copy before the test's
intended post-validation descriptor mutation occurred. The old assertion expected
a source-drift refusal, so it correctly did not count this earlier missing-file
refusal as proof of the intended race. The original assertion, raw hosted failure,
and local reproduction are retained.

The original 13,362-byte [producer artifact](https://github.com/techrote/cybersand/actions/runs/46993855507/artifacts/15667061933)
contains 19 files. Its authenticated SHA-256 is
`181fd689aea0d16cb9c2d7411b4c09d24916cccf71383d9b08b4f1906fdefd0c`.

## Narrow corrective implementation

The exact compact-cache header is added to `lab.SOURCE_FILES`, alongside the
already explicit World, work-census, profile, and Wave inputs. This fixes the
copied-source fixture and completes the before/after identity for the reviewed
compatibility inputs. The descriptor probe itself does not compile this header.
Compiled World candidates and runtime publishers already inventory complete
native source/header trees dynamically; their input coverage was not missing it.

The original material-descriptor drift test retains its source-drift and
no-publication assertions. It now also requires that the real toolchain-selection
fault-injection point was reached exactly once. A new independent test mutates
the compact-cache header at that same post-validation boundary and requires the
same strict refusal and absent output directory. An early missing-file failure
cannot satisfy either intended mutation witness. No native simulation, catalogue,
performance fixture, threshold, or original negative result is changed.

## Executed corrective evidence and limits

The full Materials Lab suite passed **49 tests** in **277.673 seconds**, with
natural exit 0 on local Linux using GCC 14.2. This includes every original test
and the new compact-cache drift adversary. The corrected before/after source
identity binds the header's exact LF SHA-256:
`4c01cd94b23fee9f69a6f06aa606ea53a62f30e60b1a49e2bbb1d8b1513ee939`.

`lab-source-custody-correction.json` records the original run/job/attempt/artifact,
raw log hashes, exact local exception, tested corrective Python source hashes,
complete source identity, and the successful local command. A fresh hosted
successor remains required. The original failed job and unexecuted downstream
native steps are not upgraded by this local correction.
