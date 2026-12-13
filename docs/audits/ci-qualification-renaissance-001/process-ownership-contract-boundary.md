# Process ownership contract boundary

An independent sensitivity control compared the corrected bounded compiler owner
at source `15648158621e8417cc42e4eec0dfb1b793aab2a9` with the accepted
`run_timed_command.py` owner. This is an artificial driver fixture, not a real
compiler invocation or behavioral qualification. It supplements the separate
[real surviving-descendant defect and correction](compilation-independent-review.md).

## Observed result

The fixture forks a child, detaches its session, and exits that child with code
19. The parent uses kernel waitid with WNOWAIT to observe actual exit 19 and
state Z, then deliberately returns zero and writes its fake output. Both the
bounded compile/link owner and the accepted root-command owner return a completed
pass for their zero-exit root. No descendant remains alive. The bounded helper's
two fixture children are absent afterward; the accepted wrapper's child is still
present as a retired zombie at the immediate inspection. This distinction is
retained in the [machine-readable observation](process-ownership-contract-boundary.json).

The witness establishes retirement before driver exit and classification. It does
not instrument the absolute instant of the first process sample. Original process
receipts, exact creation identities, fixture bytes and output hashes remain in
the separate evidence bundle.

## Interpretation

The accepted contract requires successful root exit and retirement of live owned
descendants. It does not aggregate arbitrary exited-descendant status values or
replace the compiler driver's responsibility to propagate failures. A retired
child with a nonzero historical exit is therefore not the previously demonstrated
surviving-process defect. Reaping and absence are distinct from retirement.

**No production correction or new all-descendants-success requirement is proposed
from this observation.** The existing negative controls for live detached children,
TERM-ignoring children, original nonzero driver results and unrelated sibling
preservation remain applicable. This boundary review grants no fresh application
qualification and does not weaken the original nonzero-root or surviving-process
refusal.
