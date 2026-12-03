# Windows atomic-output reproducibility correction

Historical CI-QUALIFICATION-RENAISSANCE-001 evidence, 2 December 2026.
The original refusal is preserved. The corrected atomic-output mechanism now has
a successful fresh pinned proof; complete final-candidate behavioural qualification
and production admission remain independently required.

## Original hosted refusal

[Run 46994186488](https://github.com/techrote/cybersand/actions/runs/46994186488),
attempt 1, executed source `598fee78337703965a68debdb2335954e8cabbc3`.
Windows artifact `15666258475` was downloaded and its original ZIP hash matched:
`bc29ea85cd91545092cad97519af481695c24b46129b677411b9d419fdd8b869`.

All four original builds passed naturally. Their observed wall times were
55.485859, 30.169764, 30.272427 and 55.612708 seconds for the registered 1/2/2/1
driver order. The final reducer correctly refused: **Paired runtime bytes differ**.
That failed evidence remains authoritative and is not normalized into a pass.

Independent binary examination found that each 6,901,760-byte DLL differs from
the first in exactly fourteen bytes: six random temporary output-name characters
in the PE export DLL name, plus eight bytes in `.buildid`. The PE timestamp is
zero and every section other than `.rdata` and `.buildid` is byte-identical.
Even the two original serial builds differ. Specialist C independently reproduced
the same finding. Original command receipts, logs, runtime hashes and helper
log hashes were independently checked; the complete observations appear in
[windows-pe-original-diagnosis.json](windows-pe-original-diagnosis.json).

## Bounded correction

The existing shell builder created a random **file basename** with `mktemp` and
then renamed it. The Windows linker embeds that basename in PE export metadata.
The correction creates a unique private **directory** beside the destination,
links to the final requested basename inside it, and retains the same-filesystem
atomic rename after compilation and the historical optional M11 equality check.
Compiler flags, source order, dependency pins and expected historical hashes do
not change. Failed compilation still preserves the previous runtime and removes
the private partial output. Linux builder behavior remains unchanged.

The real shell builder is tested with a deterministic driver fixture that records
the link output path. Two successful builds use distinct temporary directories
and identical final basenames, including paths with spaces; a later exit 19
preserves the previous runtime and leaves no partial directory. Together with the
thirteen real compiler/process controls, all fourteen controls pass. This fixture
does not pretend to execute the pinned Windows compiler.

A fresh pinned Windows-only four-arm proof uses the routine DLL basename
`cybersand_native.windows.x86_64.dll`, retains full raw results and enforces exact
unmodified byte equality. No hash normalization, process-success substitution,
runtime-pointer publication or automatic production admission is introduced.
Rollback reverts this builder-only correction, restoring the original random
output-basename behavior and its known reproducibility limitation.

## Fresh original evidence and outcome

[Run 46997812612](https://github.com/techrote/cybersand/actions/runs/46997812612),
attempt 1, completed successfully on source
`83a1a61086c1371ad1133ddfdc469b64e7325f9b`, tree
`988b2d465f00e907ee6033df9f0a521ba2d67d34`. GitHub independently reports that same
tree, which exactly matches reviewed local proof `f7ee3dfbd`. The single worker
performed the predeclared serial/two-driver/two-driver/serial population.

Original artifact `15667748251` is 10,683,769 ZIP bytes, SHA-256
`f360487121e0e6ed206ed54fdbcbdab3b021cd99a7d7d3438cd14a00c9106910`.
Independent readback authenticated all 61 members, 39 original log hashes,
384 registered source/build file hashes against the reviewed tree, all four
runtime payloads and every raw resource-sample aggregate. Source/run/attempt
envelopes agree with the original receipts. No arm timed out, required descendant
cleanup or substituted a failed natural process result.

All four 6,901,760-byte DLLs are identical, SHA-256
`5ba1be05f43750ce1fd157d6104675307a5d515ba28104a731ef35c406a4be7c`.
Their actual PE export name is `cybersand_native.windows.x86_64.dll`, their
timestamp is zero, and every section is byte-identical across the population.
This is equality of complete original files, with no metadata normalization.

| Arm | Compiler drivers | Original extension elapsed time |
|---|---:|---:|
| A1 | 1 | 72.860288 s |
| B1 | 2 | 43.664066 s |
| B2 | 2 | 43.783378 s |
| A2 | 1 | 72.827950 s |

The serial mean is 72.844119 seconds and the two-driver mean is 43.723722
seconds: **29.120397 seconds / 39.9763% lower extension elapsed time**, or
**0.485340 unweighted runner-minutes saved per extension build**. Both arms use
the corrected stable basename, so this comparison measures bounded compilation;
it does not attribute a speedup to the atomic-name correction itself.

The worker reports four logical CPUs, AMD EPYC 7763 and Ubuntu image
`20261129.29.1`. Mean waited-child CPU rises from 72.764977 to 99.867369 CPU-seconds
(**37.2465%**), a material resource tradeoff. Peak sampled parallel tree RSS is
0.910 GB and minimum available host memory is 15.031 GB, in decimal units.
RSS is sampled and can count shared pages repeatedly. Per-process CPU was not
recorded, so the increase cannot be partitioned between compiler contention,
extra drivers and the exact-identity process owner.

The common dependency build took 316.164630 seconds and is excluded from the
reported extension saving, along with queueing and artifact transfer. This one
same-worker population is a cross-build on Ubuntu, not Windows behavioural
execution or a population-wide workflow estimate. Full observations and the
independent original readback are in
[windows-hosted-compilation-comparison.json](windows-hosted-compilation-comparison.json).

The stable atomic naming correction has demonstrated correctness value; its own
performance benefit is inconclusive. The bounded compilation mechanism has
demonstrated build-command correctness and benefit under this recorded scope.
The initial run's byte-equality failure remains a failed original observation.
