---
title: Web UX experiments selective adoption map
status: Current
document-kind: research
scope: Reviewable experiment slices, their dependencies and source-bound acceptance; Draft/HOLD
last-reviewed: 2026-12-02
---

# Selective adoption by WEB-RENAISSANCE-002

**Experimental / Draft-HOLD.** WEB-RENAISSANCE-002 owns integration. This map
identifies the pieces worth reviewing together, the existing owners they depend
on and the evidence needed to adopt them. The full CyberSand application stays
available. Native simulation laws, file validation, checkpoint identity, atomic
profile storage and Web Locks retain their existing owners.

The [controls guide](../../systems/web-ux-experiments.md) describes the product.
The [qualification ledger](qualification.md) records original successes and
failures. The [display](display-input.md), [files](files-recovery.md) and
[offline](offline-share.md) records retain detailed source and artifact joins.

## Current source boundary

The continuation deliberately consumed owner
`e0d87528017e79a7457cca60b883976281a433f0` and accepted main
`7b991938a2b66e3d82e062873eac654eada02282`, reconciled at
`08f94b0867200eda80dbcc9dd4f8ace47022aee7`. Later owner changes require a new
review of the resulting union. Each adopted runtime change needs a newly built,
sealed evaluator whose source matches the tested package.

The earlier fully successful 12-job campaign remains tied to `4809c59c`.
The continuation's `d698dc5d` campaign has successful Linux application,
checkpoint-backup and delivery cells alongside six failed cells. The following
candidate, `63bbcf0a77209a2a411672e87089a99714f04415`, completed a fresh 20-job
[campaign](https://github.com/techrote/cybersand/actions/runs/46802097684), including
the native file-family routes and corrections for the observed failures.
Seventeen jobs passed. Both Windows Firefox application routes failed at docked
touch zoom; Firefox Threaded's adversarial route failed before the second tab
published its native launcher. The original failures remain preserved. All four
file-family and backup routes passed, as did the other three adversarial routes
and both standard-user Windows delivery checks. The resident-offline helper,
zoom correction, delayed-readiness notice and bounded second-tab diagnostics
are subsequent slices requiring fresh native qualification.

## Experiments and required companions

**PROMOTE** recommends selective integration review. **CANDIDATE** retains an
execution or physical-evaluation gate. **LAB** preserves a bounded experiment.
**REJECT** records a design or apparatus that should not become the product.
Apply each slice together with its listed companions and source-matched checks.

| Experiment | Reviewable published slices | Required companions and owner boundary | Disposition |
| --- | --- | --- | --- |
| Contextual launch and visible profile state | `c79997b3`, `7be09635`, `f61cb25d` | Existing application capability/scene/profile publication; files recovery-state mapping; semantic DOM-write signature. Native availability never acknowledges a save. The launcher, ready Workbench and Persistent areas get distinct next-action text. | PROMOTE meaning; native context transition must pass on the adopted export. |
| Fullscreen, fit/integer/readable canvas and keyboard tools | `3920dba6`, `7e50db0c` | Opt-in fixed-backing bootstrap, the same canvas element, owned viewport wrapper, original canvas-blur cancellation and interpolation owner. The readable region and wide dock/narrow dialog are one coordinated geometry change. | CANDIDATE for desktop readability, focus and physical DPI/zoom review. |
| File inbox and accurate transfer lifecycle | `b2f4afc0`, `3035e7ee` | Original importer owns accepted type, limit, validation and adoption. Preserve its request identity, the explicit staged-file confirmation, same-importer picker fallback and cancellation fence. Keep transfer delivery separate from original application result messages. | PROMOTE ownership/status contract; CANDIDATE complete interaction. |
| Small view links and previewed settings documents | `a5d16bc4`, `b4e94187` | Allowlisted version/view/scale values, bounded strict UTF-8 document parser, explicit preview/apply and the actual display provider. `readable` requires the owned scrolling viewport. Touch remains an explicit local choice. | PROMOTE privacy/validation contract; CANDIDATE controls. |
| Exact static-host auditor and verified LAB launchers | `a5d16bc4`, `8426fe36`, `17128126` | Existing closed-payload verifier, MIME/header contracts and matching WASM/PCK/module seal. Preserve progress, cancellation receipts and original framing failures. Launchers keep the selected origin and port. | PROMOTE audit tooling; CANDIDATE complete delivery. |
| Bounded Windows header-refusal shutdown | `22e35a3d` | Owner TCP listener, unchanged header admission/concurrency bounds and exact response-body test under the owned standard-user process. The rejected request is discarded within the stated byte/time bound. Payload delivery and source verification remain intact. | PROMOTE scoped correction: ordinary 27/27 and standard-user 28/28 per profile at `63bbcf0a`; no packet-level FIN claim. |
| Prepared Art-export cancellation | `245f1b86` | Existing `_browser_export_ready`/path ownership and existing cancel method. The panel enables its original Cancel control and explains fresh preparation; provider journaling, verification and atomic publication are unchanged. Retain the original Art storage regression plus real browser prepare/cancel/reprepare/download checks. | PROMOTE narrow affordance: four native file-family routes pass; original Art storage integrity is one separate 19/19 hosted gate. |
| Native file-family qualification | `245f1b86` | Original Material Audition draft/Apply, Architecture stage/session and Strata inspection/preview owners. Art is export-only. Keep the common brush/file roundtrip, original console checks, real navigation and warm reload. | PROMOTE apparatus: 66/66 per profile/browser at `63bbcf0a`, with the original browser errors and expected teardown classifications retained. |
| Completed-transaction/before-confirmation recovery proof | `3035e7ee`, `0a8aaea4` | The test wrapper holds one original callback after transaction completion, independently reads original native envelopes and reloads through the existing loader. Require the traced two startup publications and unchanged native records; foreground the actual contender tab and retain failure diagnostics. | CANDIDATE: three 57/57 routes pass; Windows Firefox Threaded stops before contention. No arbitrary crash or power-loss guarantee. |
| Loaded-session offline continuity | Subsequent `resident_offline_scenario.mjs` slice | Already loaded exact application; one unique same-origin HTTP refusal; ordinary native controls and original authored download; guaranteed attempted online restoration and exact full release identity. Preserve the exact URL/phase/error classification and all other console gates. | LAB until both profiles and browsers execute it; its small helper fixture alone is insufficient. |
| One-finger paint/pan/zoom and exhibition presentation | `3920dba6`, `7e50db0c` | Existing mouse/wheel/keyboard owners, all-fingers-up cancellation boundary, backing-coordinate anchor, summonable full authoring controls. | LAB; no physical tablet or exhibition acceptance. |

Seven shipped UX assets belong to one optional `browser_shell.ux_lab` receipt.
The bootstrap, assets, closed-payload verification and static MIME handling
must agree. Their ordinary launch policy remains opt-in: the default route
keeps its original canvas sizing and loads no UX assets. Test-only scenario
modules and fixtures are not shipped application modules.

## Integration sequence

1. Choose the owner source and feature slices, then reconcile their named
   dependencies. Keep the original application/native owners and the opt-in
   activation boundary visible in review.
2. Build and seal Compatibility and Threaded evaluators from that resulting
   source. Match package bytes, runtime identity and every participating harness
   input to the reports. Preserve any failed original attempt separately.
3. Run the relevant real-browser fixtures and ordinary native routes. Use the
   actual Windows preview for Windows gameplay, standard-user delivery for its
   account/transport claim, and headerless hosting for Compatibility/refusal
   claims. A fixture's synthetic Engine never qualifies native behavior.
4. Keep physical acceptance explicit. Readable scaling, browser chrome/Alt-Tab,
   platform screen readers, comfortable touch targets and owner Firefox/TITAN
   RTX behavior remain owner-device work. The cloud mission supplies reviewable
   candidates and original evidence for that later evaluation.

## Rejected approaches and retained limits

The generic cache-first PWA remains **REJECT**. A future installable design
needs one immutable version identity for all runtime/application bytes, a
qualified activation/rollback boundary and correct handling of retained
profiles before it can replace the current deliberate refusal. This experiment
installs no worker and removes no registration or profile data.

General offline isolation inferred from Playwright request interception is
also **REJECT**. The retained owned-loopback counterexample reached a second
server while the observed redirect chain was incomplete. The discarded gate
cannot be used to certify a native session's network isolation. Loaded-session
offline emulation has a narrower, explicitly reported meaning.

Automatic ambiguous-JSON routing, silent profile switching or lock stealing,
unload-time save promises, downloaded-file durability claims, private/world URL
payloads and a separate reduced mobile application remain **REJECT**. Ordinary
downloads and existing native checkpoints already provide the portable routes.

The implementation uses bounded state, existing publications and event-driven
geometry. Repeated identical publications are checked for zero DOM mutations.
No result claims a whole-application performance improvement from those local
UI checks, and software-rendered cloud timings do not replace owner hardware
acceptance.
