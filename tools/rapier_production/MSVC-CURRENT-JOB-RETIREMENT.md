# MSVC current Job retirement seal

The production-completion successor preserves the original strict process owner
and its historical handle-coverage verdict. It adds an independently validated,
post-cleanup current-membership seal to `run_msvc.py`. Both each compiler stage
and the outer native campaign require that seal before emitting successful
source-and-binary custody.

The seal checks the actual Job limits, assignment before resume, explicit Job
termination, two stable accounting snapshots, an empty process-ID list, zero
active membership, an exited direct child and signaled status for every retained
handle. Breakaway permission, missing handles, changed lifetime counts, missing
fields, wait errors and surviving members refuse. It does not infer normal exits
from `TotalTerminatedProcesses`, which records limit violations.

The original `retirement_proof.complete` and `retired` fields still mean complete
historical retained-handle coverage. Short-lived compiler descendants which
finished before their handles were retained leave those fields false. A new
actual-Windows control deliberately demonstrates that distinction. The original
surviving-test-child refusal, unrelated-process survival, compiler error,
NTSTATUS, timeout and refused-cleanup controls remain unchanged in purpose.

The additive seal has platform-independent refusal tests. Actual Windows
execution is required to qualify its API calls and the complete native run;
Linux skips are not Windows passes. No native assertion or stack limit changes.

References: [Job accounting](https://learn.microsoft.com/windows/win32/api/winnt/ns-winnt-jobobject_basic_accounting_information),
[Job objects and non-breakaway membership](https://learn.microsoft.com/windows/win32/procthread/job-objects).
Completion-port process notifications are not a complete historical process
census and are not substituted for retained handles.

The original failure at run `46849176820`, the compiler-service successor at
`46855503663` and its [dated audit](MSVC-CUSTODY-46855503663.md) retain their exact
outcomes. The new seal requires fresh successor receipts and does not rewrite
either historical result.
