---
title: Web UX experiments qualification and disposition
status: Current
document-kind: research
scope: Dated cloud-only coverage, original evidence custody and remaining gates for WEB-UX-EXPERIMENTS-001; Draft/HOLD
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [README.md, display-input.md, files-recovery.md, offline-share.md, ../../systems/web-ux-experiments.md, ../../operations/web-threading.md]
---

# Qualification and disposition

**Initial ledger, 1 December 2026. Experimental / Draft-HOLD.**
WEB-RENAISSANCE-002 owns selective adoption. This record maps all 39 programme
areas to source, tests and explicit gaps. It does not certify the final native
application, mainline adoption, a physical tablet or the owner's Firefox/TITAN
RTX system. The [current guide](../../systems/web-ux-experiments.md) owns controls
and boundaries; the three lane reports own their detailed rationale.

The starting integration source is
`83f68cca90dc3b221eed54a39c63d74be24ebdf4`. The first hosted campaign,
[run 46555003985](https://github.com/techrote/cybersand/actions/runs/46555003985)
at source `3320fb5f`, was pending when this ledger was commissioned and has now
failed its Firefox leave-page-warning gate. Chromium's complete contract lane passed;
native/application jobs were skipped. The integration owner will append later
source/attempt/export outcomes without replacing that original failed run.

A later reconciliation commit, `3659c5118a309e27b249204060f54a4c4348603f`,
consumes WEB-RENAISSANCE-002 owner source `afe40dae`, including its focus/popup
and Windows-test refinements. Intake remains `83f68cca90dc`; the later union is
a distinct source boundary, with no native-law change. Earlier fixture passes
must not be presented as a complete qualification of that union.

## Evidence layers and source boundaries

| Layer | What it can establish | What it cannot establish |
| --- | --- | --- |
| Source and pure contracts | Explicit settings, validation boundaries, geometry, wording and bounded algorithms. | Browser behavior or native execution. |
| Real browser fixtures | Actual Chromium/Firefox DOM, fullscreen, focus, input dispatch, file APIs, downloads, Web Locks, IndexedDB and disposable service-worker behavior, within each fixture's declared scope. | Godot/native importer admission, World correctness, physical usability or power-loss durability. |
| Generated shell | Actual Python installer output, real modules/styles/platform bridge, pre-engine configuration and refusal. | The Engine sink and observer states are synthetic; no WASM or PCK executes. |
| Exported application | Source-matched Godot/WASM routes through ordinary controls and original importer/profile owners, when actually run. | Owner-device or physical-touch acceptance, including on hosted Windows. |
| Physical evaluation | Unavailable in this cloud-only mission. | No cloud result substitutes for it. |

The local integrated Chromium pass records Git base
`a5d16bc41680db9c2ab879f5e88f3bc508f48feb` **with local changes**, and hashes all
12 participating sources. The recovered files matched those hashes before the
later native-observer change. Its declared identity is
`generated-shell-fixture-with-source-hashes-no-native-payload`; its synthetic
runtime hash is not an executed native-library identity.

| Source boundary | SHA-256 |
| --- | --- |
| Display module in the earlier standalone 30-check passes | `bfdd08e0effb7eaf46d7619c9d1edd99cd512f61afc914e3df7b708089f3875f` |
| Display module after the composed Escape fix, used by local integrated Chromium | `216ddd061e42fc882317b104534105c3b367d9fd032d70dbb866d6c5f77cafb6` |
| Original recovered integrated harness, 23,311 bytes | `eb8b5ecd85299c390680823ba08c007abe6ed4ae59163732d7acaae762440695` |
| Platform bridge used by that local integrated run | `8d598093990034c790762902e6eea0671596fabc2352f401db0e5d63694ee178` |
| Offline/share module used by both local 20-check passes | `da507e1c967bf0364b3fc97457e408d23ee8581f50ceee723117c01c59020132` |

The standalone display passes precede the final Escape-bubbling change; the
generated Chromium run covers that correction. Source `3320fb5f` subsequently
adds the test-only `middle_pressed` native observation. Therefore **no local
pass certifies all final source bytes**. Offline/share's later harness cleanup
also makes its console-error gate unconditional: the application module stayed
unchanged and both original error arrays were empty. Hosted source receipts
must qualify that later harness separately; the Chromium lane now does so.

## Original local results and failures

Local browsers were Chromium **141.0.7390.37** and Firefox **142.0.1**, using
Playwright **1.56.1** on Linux x86-64 with Node **24.22.3**. Browser runs became
sequential after shared-host pressure was observed. Original failed attempts
remain distinct from successful retries.

| Route / attempt | Recorded result | Interpretation and custody |
| --- | --- | --- |
| Display/input pure contracts | 5/5 passed | Geometry, invalid-setting and shortcut boundaries; no native execution. |
| Standalone display Chromium and Firefox | 30/30 each; zero browser errors | Earlier module hash above. Deliberately synthetic 1920 × 1080 backing; the shipped LAB reference is 1280 × 800. Both reports survive. |
| Generated shell, Chromium initial | Failed at check 22, `escape-from-display-control-closes-tools` | Real composed-input defect: the display section swallowed Escape. Fixed by allowing the outer panel to receive it. Report/failure image survive. |
| Generated shell, Chromium second | Failed at check 28, `download-notice-visible-with-panel-closed` | Harness wording error: it rejected “completed” even in an honest instruction to check browser downloads. Corrected to require request/browser-verification wording and no fixture filename leak. Original report survives. |
| Generated shell, Chromium third | **37/37 passed**, zero page/console errors | Installer output, source receipts, layout captures, original settings download and controller-refusal capture survive. This is a fixture pass. |
| Generated shell, Firefox first | Incomplete after 28 successful checks | Browser/context closed during the next presentation-link navigation. Recorded failed, not a Firefox pass. |
| Generated shell, Firefox retry | Incomplete after 26 successful checks | Browser/context closed before the drop assertion. Raw log records content-process signal 9. Cause unestablished; memory observations do not prove an out-of-memory kill. |
| Files/recovery pure contracts | 5/5 recorded | Lane report records execution; separate temporary raw receipts were not recovered. |
| Files/recovery Chromium | Earlier 34/34; final 35/35 recorded | Final module `8c69f3c32145492cbb0c711e84dcbfbc98ee9896403e69b69d6213e350a6dba9`; harness `40bdd6375e3d054ad1b9d1581d9bfe5844155120ed8639ea8b02aadd560bc048`. Local temporary reports were lost; these local claims are recorded outcomes, not inspectable originals. |
| Files/recovery Firefox | Incomplete recorded attempts; final attempt terminated before checks | Lane records parent SIGKILL and child signal 9, not a product assertion pass. Temporary receipts were lost. The initial asynchronous-capability fixture startup error remains described in its lane report. |
| Offline/share Chromium and Firefox | **20/20 each**, zero page/console errors | Both original reports and 80-byte settings downloads survive; application/identity bytes are synthetic. |
| Offline/share pure / HTTP contracts | Node 5/5 and Python 10/10 recorded | Actual local HTTP identity/header/MIME/redirect/SPA/bounded-response controls; separate raw logs are not promised. |

Earlier standalone failures remain in the display/input lane record: a
nonboolean result, a missing resize wait, Firefox mouse-pointer behavior under
touch emulation and process terminations. Splitting desktop and touch contexts
followed a minimal browser probe; it did not convert synthetic Firefox dragging
into trusted touchscreen evidence.

### Custody and visual evidence

Recovered paths are relative to `/workspace/scratch/429869c9ff38/`, outside the
source checkout:

- `evidence-integrated/chromium-initial/`, `chromium-second/`,
  `chromium-third/`, `firefox-first/` and `firefox-retry/` retain separate reports.
- `evidence-integrated/firefox-retry-process.log` and
  `post-firefox-host-state.json` retain termination evidence.
- `evidence-display-input/chromium-final/report.json` and its `firefox-final`
  counterpart retain both earlier standalone passes.
- `offline-share-evidence/chromium/report.json` and its `firefox` counterpart
  retain both sharing passes. Their report hashes are respectively
  `85c268263c6819150a4f2a4855c26d6ddcb0fb8bce3b48136fb53037d4f9c5c6` and
  `8b232070620757d24a9baa7045e7ac511defc26b10c49a61bb159ef2185d9e7e`.

Integrated captures at 1600 × 1000, 1920 × 1080 and 360 × 740 show the generated
shell with a labelled synthetic canvas. The narrow capture was visually reviewed
for readable controls and clipping; geometry checks independently verify bounds
and no horizontal overflow. This is not a native Workbench image, a measured
contrast audit or comfortable-phone-authoring evidence.

The integration owner preserved **33 original report/log/JSON files** in
`CyberSand-Web-UX-001-Local-Evidence.zip`, **49,505 bytes**, SHA-256
`82ad98a94e66eac00656818c978023c9a45f70514e63e8c64e586af6b8387ba2`.
That bundle excludes screenshots and repository source, and cannot restore the
lost files/recovery temporary receipts. Its private delivery link belongs in the
owner handoff, not a public PR. This ledger adds no generated logs or archives
to the source repository.

## First hosted campaign

Source **`3320fb5f`**, run **46555003985**:

| Hosted Linux lane | Passed | Failure / skipped coverage |
| --- | --- | --- |
| Chromium | 63 Python, 17 Node, 37 generated-shell, 30 display/input, 35 files/recovery, 20 offline/share checks. | No fixture failure reported in this lane. Native qualification is a different layer. |
| Firefox | 63 Python, 17 Node, 37 generated-shell and 30 display/input checks. | Files fixture completed 19 checks, then timed out after 30 seconds waiting for a beforeunload dialog event. Offline/share did not run. |
| Export / native application / recovery | None in this run. | Contract dependency failed; builds and downstream application/evaluator/recovery jobs were skipped. |

The hosted Firefox failure is a **dialog-event timeout**, distinct from the
local signal-9 terminations. Do not relabel it as a process kill or silently
extend the timeout. Follow-up investigation found that Firefox's privileged
Playwright page.reload route bypassed beforeunload, while a user-activated
in-page location.reload produced the real dialog and allowed dismissal. The
correction changes the harness route, not product behavior; the later replay
and hosted outcomes are recorded separately below. No native evaluator was
produced by the first run.

| Original artifact | Archive SHA-256 |
| --- | --- |
| [Chromium 15442108857](https://github.com/techrote/cybersand/actions/runs/46555003985/artifacts/15442108857) | `b38fad084a0dc63c33393703bf26cc1434abdd5a980b389075ae17272fb1ec07` |
| [Firefox 15443526274](https://github.com/techrote/cybersand/actions/runs/46555003985/artifacts/15443526274) | `6f4deb9855c14be3721ea92247ee1949930be10af775550b89f7d03af1b08dc1` |

Retain each artifact's own source receipt, browser version and individual checks.
The counts above do not imply every browser ran every fixture, or that any
Godot/native route passed. Subsequent attempts belong in an additional dated
entry with their own source and artifact identities.

## Corrected reload route and visible profile state

After reconciliation, the unchanged original Firefox file fixture failed at the
same 19-check boundary in contract-only run
[46556204698](https://github.com/techrote/cybersand/actions/runs/46556204698).
That is the same diagnosed navigation-route failure, not a new product defect.
Its [original Firefox artifact 15444310939](https://github.com/techrote/cybersand/actions/runs/46556204698/artifacts/15444310939)
has SHA-256 `cc918e2ed148afef97740f653370306f88f0725b26fb052b11572a58a5a35acc`.

Commit `d7bb2db7` changes the strict warning fixture to a trusted button calling
`location.reload()`. It keeps the original product handler and timeout, records
sticky activation, requires a real dialog and proves dismissal retained the
same document marker and dirty state. Normal acknowledged reload still uses
`page.reload()`. The [files lane follow-up](files-recovery.md) records the
minimal reference-handler probe and primary-source links. There is no
absent-prompt success branch or preference override.

The corrected local Firefox 142.0.1 run passed **36/36** in approximately 3.8 s,
with no page errors. Its harness SHA-256 is
`497436e177697ee15e783a1370809f37bb5fad59295e29d632310a78d1fcbd25`;
the product module remains
`8c69f3c32145492cbb0c711e84dcbfbc98ee9896403e69b69d6213e350a6dba9`.
The full receipt, original bytes and logs are retained under
`qualification/files-firefox-reload-control-r2/`. The preceding distinct
missing-browser launch attempt is retained separately; it is not a product
assertion failure. New browser dependencies were placed in a workspace-owned
cache after the ephemeral cache disappeared.

Commit `7be09635` also makes the existing Files recovery code visible in the
desktop header. It maps unsaved, acknowledged, busy, locked, incompatible,
uncertain and recovery states without adding detection or an observation loop.
Protected browser storage by itself still shows a capability label. Local
generated-shell Firefox passed **41/41**, including the four new closed-panel
badge assertions; all 60 identical observations still caused zero DOM mutations
and zero semantic rerenders. This report's SHA-256 is
`c23ac8f184f69c8f7f40449cb483a1830ca0240ba28e02576ee48c83ca0f7cc0`,
retained under `evidence-integrated/firefox-profile-badge/`. It records base
`3659c511` plus the exact local delta. Pure JavaScript contracts now total **18**;
the full Web Python contract suite remains **63**.

The new full campaign is
[46557519543](https://github.com/techrote/cybersand/actions/runs/46557519543),
at exact source `7be096356e5402d1eadef61c58701fd41aba4553`. Its native backup and
two-tab scenarios now also observe the remounted LAB, rendered recovery state,
leave-warning ownership and safe lock-conflict advice alongside the original
exact native-record comparisons. Those checks do not inject observer state.
This run passed the entire Chromium contract lane: **63 Python, 18 Node,
41 generated-shell, 30 display/input, 36 files/recovery and 20 offline/share**
checks. Firefox passed the same Python/Node, generated-shell, display and files
gates, then completed 14 offline/share checks before a navigation abort.
The native builds and their application/recovery dependants were therefore
skipped. The corrected reload gate itself passed in hosted Firefox.

| Original 7be09635 artifact | Archive SHA-256 |
| --- | --- |
| [Chromium 15444252741](https://github.com/techrote/cybersand/actions/runs/46557519543/artifacts/15444252741) | `44d49bef99e89f48404368703a80412166dc74b25174c04c766106900fc0079e` |
| [Firefox 15444143301](https://github.com/techrote/cybersand/actions/runs/46557519543/artifacts/15444143301) | `ecb920af585d107615ec61154a02a321e1920a8e223d835e861b703aeb003c1c` |

The Firefox failure was `NS_BINDING_ABORTED` on the first navigation after the
fixture deliberately made loopback unreachable and required reload to fail.
It occurred before the separate service-worker sentinel scenario. The bounded
correction retains that expected offline failure and all 20 original gates,
then closes the failed-navigation page and starts the independent cache-control
scenario in a fresh page of the same context and origin. It adds no retry and
does not change product code, timeout or error assertions.

The revised local Firefox 142.0.1 fixture passed **20/20**, with zero page/console
errors or crashes, and separately records the expected `NS_ERROR_OFFLINE`
rejection. Its report is `qualification/offline-share-ff-page-isolation/report.json`,
SHA-256 `2117e0b4721c82ac7824ce4377c850dde2ed0e84d85bbc0f5ca767dcf88c0375`;
harness SHA-256 is `14d42bd312b27609e8e545b2d197a5d97379378718cac368741eff3867dccd4c`.
An unmodified local replay also passed, so this remains an intermittent failed-
navigation lifecycle in the apparatus, not a reproducible product-module defect.
The [offline lane follow-up](offline-share.md) retains the original hosted
failure, separate missing-browser launch attempt and local replay identities.
A new full campaign must qualify the corrected harness and exact native export.

## Coverage map for all 39 programme areas

**PROMOTE** means a strong selective-adoption recommendation; **CANDIDATE** needs
further application or physical evaluation; **LAB** remains experimental;
**REJECT** refuses an unsafe or unhelpful design. None means merged or accepted
on the owner's device. Keys identify source and coverage, not a pass for every
row.

| Key | Source and apparatus |
| --- | --- |
| S | [Installer](../../../tools/web/browser_shell.py), [shell](../../../tools/web/ux_lab.mjs), [CSS](../../../tools/web/ux_lab.css), [pure shell](../../../tools/web/test_ux_lab.mjs) and [installer tests](../../../tools/web/test_ux_shell.py). |
| D | [Display/input](../../../tools/web/ux_display_input.mjs), [CSS](../../../tools/web/ux_display_input.css), [pure tests](../../../tools/web/test_ux_display_input.mjs), [browser fixture](../../../tools/web/test_ux_display_input_dom.mjs). |
| F | [Files](../../../tools/web/ux_files.mjs), [pure tests](../../../tools/web/test_ux_files.mjs), [browser fixture](../../../tools/web/test_ux_files_browser.mjs), existing [platform bridge](../../../godot/scripts/web_platform.gd) and [storage owner](../../../godot/scripts/web_persistent_storage.gd). |
| O | [Offline/share](../../../tools/web/ux_offline_share.mjs), [pure tests](../../../tools/web/test_ux_offline_share.mjs), [browser fixture](../../../tools/web/test_ux_offline_share_dom.mjs). |
| I | [Generated-shell fixture](../../../tools/web/test_ux_lab_dom.mjs): actual installer output and explicit synthetic Engine startup sink. |
| H | [Static auditor](../../../tools/web/audit_static_deployment.py), [HTTP tests](../../../tools/web/test_audit_static_deployment.py), existing [hosting guide](../../../tools/web/hosting/HOSTING.md) and payload verifier. |
| N | [Native scenario](../../../tools/web/ux_app_scenario.mjs), [ordinary browser runner](../../../tools/web/browser_smoke.mjs), existing import/persistence/two-tab routes, [hosted workflow](../../../.github/workflows/web-ux-experiments.yml). Actual native results pending. |

| # | Programme area | Response / source | Qualification and remaining gap | Disposition |
| --- | --- | --- | --- | --- |
| 1 | Principal mandate | Opt-in additive modules; existing native/integration owners retained (S/D/F/O). | I verifies default launch loads no LAB assets and keeps ordinary sizing. N union pending. | PROMOTE boundary |
| 2 | Product principle | Existing launcher, Workbench and import owners stay available (S/F). | I reopens full browser controls; N real authoring pending. No reduced application. | PROMOTE boundary |
| 3 | Strike-team organisation | Principal plus exactly three specialists; [lane ownership](README.md). | Coherent slices and lane records; organisational accountability is not a runtime assertion. | PROMOTE ownership split |
| 4 | First launch | Profile, readiness, storage and next-action text without a modal tour (S). | I covers loading/ready/refusal and separates readiness from save acknowledgement. | PROMOTE wording |
| 5 | Fullscreen | Browser enter/exit/refusal, Escape boundary and geometry cancellation (S/D). | I/D actual enter/exit; Escape propagation synthetic while fullscreen. Native held-gesture and physical chrome evaluation remain gaps. | CANDIDATE |
| 6 | Pixel scaling | Fixed 1280 × 800 backing, fit/integer/device alignment, letterboxing and explicit fallback (S/D). | I production geometry; D synthetic 1920 × 1080 high-DPI control. Native pixels/physical display quality pending. | CANDIDATE |
| 7 | Responsive layout | Summonable bounded scrolling tools (S/D). | I checks 1600/1920/360 widths; small-window native Workbench ergonomics not established. | CANDIDATE |
| 8 | Pointer behaviour | Capture/cancel on exit, lost capture, focus and geometry changes (D/bridge). | Browser sink tested; N painting/release pending. Cancel never emits a normal mouseup that commits a shape. | CANDIDATE |
| 9 | Keyboard | Browser navigation/reload/tab/address defaults retained; app shortcuts pass through (D). | Pure/synthetic routing tests, not every OS shortcut. N actual held-key release pending. | PROMOTE routing contract |
| 10 | Focus recovery | Existing native blur cancellation plus Focus canvas (S/D). | DOM focus/lifecycle covered; physical Alt-Tab/browser chrome unavailable. | CANDIDATE |
| 11 | Touch feasibility | One-finger paint/tap, pan, last-touch zoom; multiple fingers cancel (D). | Trusted taps, Chromium protocol drag and labelled Firefox synthetic drag. N seam pending; selection uses existing tools. | LAB |
| 12 | Touch ergonomics | Only relevant/coarse-pointer targets enlarge (D/S). | CSS/bounds inspected; physical fingers, stylus and tablet comfort untested. | CANDIDATE |
| 13 | File import | Opaque staging, explicit importer confirmation, existing validators (F). | Fixture byte transport; N corrupt/valid authored-start pending. Other native format families not newly qualified. | CANDIDATE |
| 14 | Drag and drop | File-only navigation prevention; type/count/size/folder refusals (F). | I/F use DOM DataTransfer files; physical OS dragging remains a gap. | CANDIDATE |
| 15 | Export | Request-only notice; original exporter retained (F/S). | Actual browser downloads exercised; N exporter receipt pending. No durable-disk promise. | PROMOTE wording |
| 16 | Persistence status | Observed dirty/busy/acknowledged/incompatible/locked/unavailable states (F/S). | I wording and Chromium F primitive coverage; ordinary authoring has no complete dirty-state oracle. | PROMOTE meaning |
| 17 | Reload recovery | Conditional warning; existing atomic/acknowledgement semantics (F). | Original Firefox route failed; corrected real-dialog fixture passed 36 checks locally and on both hosted browsers. Native reload pending; no save-on-close. | CANDIDATE |
| 18 | Crash/restart UX | Guidance follows retained owner/acknowledged generation (F). | A crashed test is not crash-recovery proof. Native abrupt termination/power-loss matrix incomplete. | CANDIDATE guidance |
| 19 | Two-tab UX | Explain owner tab, Save & Menu there, then retry; no lock stealing (F). | Chromium F real Web Locks control; N two-tab profile route pending. | PROMOTE guidance |
| 20 | Profile management | Compatibility/Threaded and origin/port separation explained (S/F). | Existing import copies/bookmark retained; no new migration/deletion/silent switching. N restore pending. | PROMOTE explanation |
| 21 | Offline feasibility | Complete verified evaluator plus running local preview (O/H). | Local reload with non-loopback blocked; synthetic inventory audit. Actual sealed evaluator/browser pending. | CANDIDATE route |
| 22 | PWA experiment | No installer/worker; pre-start refusal of unknown cache control (S/O). | I real disposable controller refusal preserves registration. Immutable whole-version protocol only proposed. | REJECT generic PWA; LAB future protocol |
| 23 | Static hosting | Exact bytes/MIME/headers/no-SPA audit; profile-specific guidance (H). | Actual local HTTP controls pass; real production host and extracted native runtime pending. | PROMOTE auditor |
| 24 | Capability refusal | Subprocess, unrestricted disk and private-service limits explained (S/app). | Mounted guidance tested; original tool refusals remain owners. No new dead control. | PROMOTE honesty |
| 25 | Shareable artifacts | Existing authored exports plus tiny view-settings download (F/O). | O/I retain original JSON; scenes/checkpoints keep existing validators. No sharing backend. | CANDIDATE controls |
| 26 | URL state | Four allowed keys; strict version/enums; one-time application; redaction (O). | O/I allowlist/refusal tests. Host/path visible for review; no World, profile or touch data encoded. | PROMOTE contract |
| 27 | Browser-native notifications | Event-driven status regions and visible recovery text (S/D/F/O). | I request notice visible with panel closed; no OS notification permission or toast stream. | PROMOTE |
| 28 | Long operations | Existing tool progress/cancel remains authoritative; late file bytes discarded (F/S). | No claim to cancel an indivisible native step or running arrayBuffer read. Expensive native routes pending. | CANDIDATE guidance |
| 29 | Error UX | Actionable native refusal summaries and optional diagnostics (S/F/O). | Fixture errors tested; N corrupt import pending. Original validator messages retained. | PROMOTE wording |
| 30 | Accessibility | Keyboard-reachable DOM, focus visibility, readable status, targeted scaling (S/D/F). | No new motion loop; keyboard/bounds coverage. Full screen-reader, measured contrast and native UI audit absent. | CANDIDATE |
| 31 | Browser differences | Separate pinned Chromium/Firefox routes (D/F/O/I). | Reconciled hosted shell41/display30/files36 pass in both browsers. Firefox offline fixture lifecycle correction passes locally; full native matrix pending. | CANDIDATE |
| 32 | Presentation modes | Standard/focus/exhibition with summonable full controls (S/D). | I closing/reopening tested; no separate app or private Godot UI hook. | LAB |
| 33 | Web exhibition mode | Minimal outer UI; existing pause/reset/specimen/authoring remains in app (S/D). | Browser mode tested; no new scene-sharing system or native exhibition acceptance. | LAB |
| 34 | Touch/tablet LAB | Off by default; explicit bounded profile retained (D). | No tablet support from emulation; pinch/full mobile redesign excluded. | LAB |
| 35 | Performance discipline | Existing cadence, semantic DOM writes, event-driven geometry (S/D/F/O). | I: 60 unchanged publications/zero mutations; F: 100/zero. No whole-app FPS or new performance-team result. | PROMOTE bounded design |
| 36 | Qualification | Pure, fixture, generated shell, HTTP and exported-app apparatus (I/D/F/O/H/N). | Original failures retained; native builds skipped by failed contract dependency. Final union remains open. | CANDIDATE evidence set |
| 37 | Experiment disposition | Four dispositions in lane records and this matrix. | Recommendations separate from integration approval and physical acceptance. | PROMOTE curation |
| 38 | Continuous delivery | Independently consumable display/files/offline/shell/test commits. | Research branch Draft/HOLD; no automatic mainline merge. | PROMOTE delivery shape |
| 39 | Success criteria | Source, controls, refusals and apparatus address the 16 outcomes through the rows above. | Full native union, all importer families, physical input/display and follow-up hosted gates remain open. | CANDIDATE for selective adoption |

## Continuation and remaining gates

The [workflow](../../../.github/workflows/web-ux-experiments.yml) configures
independent Linux Chromium/Firefox contracts, compatibility/threaded exports,
sealed-payload/static checks, Linux Chromium application routes, hosted Windows
Firefox/preview routes and existing recovery/two-tab routes. It retains source
receipts and original outcomes on failure. Configuration alone is not execution;
the first run reached only the contract layers described above.

The native scenario uses ordinary controls and read-only observations.
Chromium touch uses its input protocol; Firefox touch is explicitly synthetic
adapter-to-Godot integration. Source review confirmed CSS-to-backing mapping
and middle-button/wheel ownership. Native held-gesture fullscreen cancellation
remains distinct from idle enter/exit. A private probe or synthetic sink cannot
replace an ordinary application route.

Fixture reproduction uses the pinned tools/web dependency installation; run
browsers sequentially on a constrained host:

```sh
node tools/web/test_ux_lab_dom.mjs --browser chromium --output validation/web-ux/generated-chromium
node tools/web/test_ux_lab_dom.mjs --browser firefox --output validation/web-ux/generated-firefox
node tools/web/test_ux_display_input_dom.mjs --browser chromium --output validation/web-ux/display-chromium
node tools/web/test_ux_display_input_dom.mjs --browser firefox --output validation/web-ux/display-firefox
node tools/web/test_ux_files_browser.mjs --browser chromium --output validation/web-ux/files-chromium
node tools/web/test_ux_files_browser.mjs --browser firefox --output validation/web-ux/files-firefox
node tools/web/test_ux_offline_share_dom.mjs --browser chromium --output validation/web-ux/share-chromium
node tools/web/test_ux_offline_share_dom.mjs --browser firefox --output validation/web-ux/share-firefox
```

Before claiming hosted completion, join each result to exact source, profile,
PCK/WASM/shell seal, browser/platform, run attempt and original artifact.
Retain incomplete/failed jobs and distinguish compatibility without isolation
from threaded refusal without isolation. Native checkpoint recovery, all native
importer families, production host deployment, physical Firefox/TITAN RTX and
physical touch remain separately bounded claims.
