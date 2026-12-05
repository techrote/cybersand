# Pending native motion observation correction — 5 December 2026

Experimental / Draft / HOLD. Hosted recovery R4 Windows retained a real
transition-queue failure: an actual `WorldCommitted` pending receipt reported
nine active earlier motion claims but omitted their detailed observation. The
engine completed its assertions; the independent material/motion reader refused
that unavailable nonempty cohort. Its failure and raw artifact remain unchanged.

## Source seam and correction

`commit_placement` credits native cells through the existing Coordinator. The
mutation invalidates the native motion lane's completed frontier before later
terrain acknowledgement adopts the new motion. A bounded queue return can occur
between those two operations. Earlier claims remain present but their observation
must be reconciled against current authoritative per-coordinate witnesses.

The bridge now calls the existing `reconcile_owner_mutations()` after every
actual native credit attempt, including known partial prefixes, before returning
status. The same operation is already used by compact retirement and native
editing. It also refreshes an empty lane with prior history. Reconciliation
failure preserves the actual material prefix, marks quarantine and returns a
full unsuccessful receipt. It creates no new motion claims or material and
advances no simulation interval. New motion still requires actual terrain
acknowledgement. This correction changes no bounds, physical laws or owner.

## Deterministic regression and historical preservation

A new actual-engine programme starts with nine previously admitted native
claims, then explicitly pauses a later nine-cell transfer after a four-cell
prefix and after full native credit. It exercises dynamic and stationary later
transfers, an actual duplicate-cursor refusal, exact native cell readback, full
source/held/World partition, continuing intervals and acknowledged owner
retirement. The predecessor pinned R3 native produces six missing-observation
assertion failures across those two cases, with exit 1 and no engine diagnostics.

The existing three queue cases, their requested budgets and strict unavailable
motion predicate are unchanged. Their adverse input selector also recognizes the
newly available empty first-credit observation; all old adverse mutations remain,
and a missing reconciled empty observation is additionally rejected. The old
first-credit exception remains strict when reducing historical evidence.

The unchanged fast-return fixture checks every full receipt field. Three pending
empty observations now expose `motion`, `motion_frontier` and
`motion_lane_generation` instead of one unavailable flag. Its independent reader
requires these exact three fresh empty frontiers before admitting the resulting
six additional assertions: 861 instead of 855 on the recovered recut source.
Legacy counts remain separately accepted only with their original field
population. Additional adverse controls reject absent motion, concealed
reconciliation failure and a stale completed frontier.

## Qualification scope

A fresh isolated exploratory GCC 14.2 build binds native source
`f0e74688881b79f441408ac1df1ebaaa47bbda08` and before/after native plus tool-header
inputs to ELF SHA-256
`12bb25322c8ed02b93301138d11b2a636338e4dc8225ea549ed9c6ea86c7ec3c`.
The complete raw build, predecessor reproduction, corrected execution and exact
source/runtime ledgers are retained in the recovery evidence. The first corrected
execution passed all five engine programmes; its original fast-return reader
refused the changed derived assertion count, and that refusal remains retained.
The corrected reader proves the precise field-count change rather than allowing
a range. Full pinned Linux/Windows qualification remains a separate final gate.
No new allocation-failure injection, general physical equivalence, performance
closure or physical owner acceptance is claimed.
