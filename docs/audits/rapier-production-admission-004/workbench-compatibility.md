# Workbench ownership compatibility — 3 December 2026

The production branch adopts the narrow two-file native-response retirement correction from #883 commit `1abcdaca57e379736309e2fcfe579dd7d8f58d2c`, with its corrected fixture from `4239af72e7cbd491e587bed1e407ac63727e4e91`. No menu, creative, persistence or session feature stack is imported.

## Demonstrated defect and correction

An ordinary native edit can retire a coupling-only response after its body sample has already passed native preparation. Clearing the prepared-sample identity then offers that same serial again; the unchanged native freshness check correctly refuses it. The repair keeps the prepared identity, retires the obsolete response, and publishes a copied receipt requesting one fresh observation from the existing Main-owned physical session. It neither advances Rapier nor reuses forces.

The current Main/worker guards retain session, epoch, World generation, exact sample and revision checks; paused/stopped/failed/persistent-leased workers, pending replacement, prepared-owner holds and cancellation keep their existing authority. The existing body packer and native effect admission remain the only publication path.

## Actual local paired evidence

`retirement-comparison.json` binds the exact application delta, Godot, native and backend identities and original logs. Both arms use source-matched `ec375537` native/Rapier binaries and the same additive fixture. The baseline differs only in the two production scripts. The fixture retains all #883 assertions and adds an explicit assertion that the requested mechanical owner is actually active, plus an affirmative terminal status for the production reader.

| Arm | Compatibility route | Production-owned route |
| --- | --- | --- |
| Original `ec375537` | 24 checks, two expected failures, natural exit 1 | 24 checks, the same two failures, natural exit 1 |
| Narrow correction | 118 checks, zero failures, natural exit 0 | 118 checks, zero failures, natural exit 0 |

Both complete projects import naturally with exit 0. Corrected executions have zero captured engine diagnostics. The checks include unchanged poses/ticks during refresh, rejection of stale receipts, actual single-consumption equipment/material writes, explicit pause/resume, one requested physical step, and ordinary cleanup. This constructs a reachable ordering with a real native World and real RIDs; it does not claim reproduction of a previous hosted thread schedule.

Fresh frozen-source Linux/Windows and extracted-package execution remain separate gates. Full #880 Workbench functionality and #879 session behavior are not qualified by this compact witness.

## Prepared reference and trial retirement

The isolated #878 native/physics rehearsal exposed a second, independent
ownership defect. Reference and trial prepared owners use a compatibility
bridge without an owned-session object. The common `close()` path previously
called their cleanup override only when that session object was present. Their
private World could therefore retire before the bridge's bodies, producing 514
captured body-leak diagnostics during the prepared-admission specimen.

The correction dispatches the existing cleanup override for a fresh owner even
when its session is absent, then uses the existing `RetirementCustody` contract
to retain the bridge and exact World until cleanup completes. Main retains this
custody for pending, adopted and early-refusal candidates. A retiring bridge is
not reacquired as Main's active bridge. Reusing a fully retired prepared owner
resets its readiness counter and requires two fresh frozen-frame observations.

The additive fixture first ran against `47fb28ded24bf677858ff0da78d2d5ed3ccdb4a5`:
48 checks, four expected failures, natural exit 1, and zero captured diagnostics.
At `62155a861ba42de3c639e3c733c5e708fa510334` the expanded fixture passes 112
checks; the existing reference-body pose fixture passes 50 assertions and trial
native-continuation passes 117. A second specialist independently replayed all
three with the pinned Godot and original source-matching native/Rapier bytes.
The corrected isolated union also passes all 26 requested processes without
diagnostics. See [native-foundation-compatibility.md](native-foundation-compatibility.md).

The three lifecycle fixtures are now explicit production application registry
obligations. Their fresh Windows, graphical and installed-package counterparts
remain governed by the final qualification register rather than these local
control results.
