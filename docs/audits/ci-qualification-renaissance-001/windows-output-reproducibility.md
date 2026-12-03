# Windows atomic-output reproducibility correction

Historical CI-QUALIFICATION-RENAISSANCE-001 evidence, 2 December 2026.
**CORRECTIVE ENGINEERING REQUIRED / PERFORMANCE HOLD** until fresh qualification.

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

A fresh pinned Windows-only four-arm proof must use the routine DLL basename
`cybersand_native.windows.x86_64.dll`, retain full raw results and enforce exact
unmodified byte equality. No hash normalization, process-success substitution,
runtime-pointer publication or automatic production admission is introduced.
Rollback reverts this builder-only correction, restoring the original random
output-basename behavior and its known reproducibility limitation.
