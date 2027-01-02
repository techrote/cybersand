# RAPIER-0361-MIGRATION-LAB-001 — mechanical and semantic replay

Draft/HOLD; no production pin, save, or architecture change. This is a separate
lane from compound/lifetime/profiling and Windows delivery qualification.

Replay exact ordinary M0 binaries from run 46779690450, not later unqualified
rebuilds. The source-bound artifact admission is shared with the existing
qualification lane. Three unchanged #835 donor files are pinned by Git blob
identity at 2527391887398b44346f02ca399ce6850a69c232; the runner reuses the original machinery
catalog and its physical and negative-control oracle without threshold changes.
Flight reductions independently verify the original return status, step count,
argument envelope and original numerical oracle. The no-CCD arm is observational.
Candidate and control remain distinct; baseline physical failures are not
automatically candidate failures or passes.

The new isolated semantic fixture reconstructs two bodies after an ordinary
completed step, explicitly initializes the fresh space before reapplying values,
then compares pose, velocity, geometry and sleep over contact-free continuation.
It independently witnesses query visibility, wake and pin-joint constraint/release.
It does not test opaque StateManager interchange, contact warm-start continuation,
CYSD1 migration, or native-cellular coupling.

Campaign: 14 machinery cases + 8 flight reductions + one state/joint case,
each with two baseline-auto processes and four candidate processes (1 and 4
workers, two repeats). 138 child processes per platform. Raw observations,
requests, actual exit status, source/artifact identity and negative controls
are retained. Any invalid apparatus or unmet candidate expectation yields HOLD.
The candidate's known regressions remain genuine failures, not expected passes.

Hosted runtime execution is pending; no new physical result is claimed by this
commit. #825 and #840 retain authority. The full #835 corpus, mixed native
workloads, patched Web, and physical Windows acceptance remain outstanding.
