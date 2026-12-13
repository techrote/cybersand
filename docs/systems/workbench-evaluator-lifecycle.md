---
title: Optional Workbench evaluator session ownership
status: Current
document-kind: contract
scope: Independent recovery of the optional evaluator lifecycle from PR 939; Draft/HOLD
canonical-for: [workbench-evaluator-lifecycle]
last-reviewed: 2026-12-13
related-documents: [workbench-art-providers.md, workbench-direct-art-batches.md]
---

# Optional Workbench evaluator session ownership

The optional `run_art_owner_evaluator.gd` observer follows the ordinary launcher
and its current scene. The launcher applies the saved native worker preference
before admitting Main. Returning through Menu or F2 retires that Workbench while
the observer remains available for a fresh ordinary admission. Opening the
observer does not send a provider request or apply a native edit.

Orderly close prevents a deferred initial admission, retires the current owner,
and observes scenes that arrive during an already admitted replacement. The
diagnostic report claims completed teardown only after those scene owners are
gone. The ordinary Main, launcher, navigation and shared Workbench owners remain
unchanged by this recovery.

## Source and qualification boundary

The observer and three adversarial fixtures are exact blobs from PR #939 at
`80e6576109731fc978b80e33600b897226ab7a3a`, recovered independently onto main
`521cf16d94e16e49811fd4707556b96fcc642c36`. The original early-close fixture fails
on that main observer with four checks and one failure, then passes with four
checks and no failures after recovery. This is executable headless failure
evidence, not a rendered local claim.

The scoped workflow runs each original fixture independently on Linux and
Windows. Early close stays headless; sessions and transition-close use actual
X11 or Windows/ANGLE displays. Each retains its complete registered 3,940-second
case allowance, following a separately bounded import. Completion requires a
natural successful exit, a unique successful fixture footer, and for displayed
cases the original semantic JSON receipt plus actual source/engine/display
admission. An inherited observer `quit(0)` without fixture completion is refused.

This successor remains Draft/HOLD pending its actual resulting-source receipts
and owner review. Hosted lifecycle coverage does not establish physical input,
owner hardware acceptance, provider service behaviour, package/installer
qualification, or the other unincorporated portions of #939.
