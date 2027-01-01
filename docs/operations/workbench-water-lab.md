---
title: Workbench Water Lab — consolidated controls
status: Current
document-kind: guide
canonical-for: [workbench-water-lab-controls]
scope: Water Lab controls, live Water character and distance detail, existing Wave behavior and candidate PF renaissance construction overrides
last-reviewed: 2027-01-01
related-documents: [wave-flow-evaluation.md, ../architecture/wave-flow-v1.md, ../architecture/pressure-optimization.md, ../reference/configuration-reference.md]
---

# Workbench Water Lab


## Cumulative 009 Water recovery

The ordinary Workbench's **Water Lab…** action stays in the visible quick-action
row when the control shelf is collapsed, including vehicle and ocean starts.
The separate live performance strip shows FPS, frame milliseconds, completed
ticks per wall second from the named backend, tick/worker-step duration, render exchange,
snapshot copy, texture upload, worker request/capacity and active Water law.
It reads existing copied instrumentation. Pausing or replacing a World restarts
the rate sample; scalar fallback is labelled explicitly. Worker participation retains its native sample tick and
requires the existing Details sampling path.

**Solvers & scenes → Stage Water profile** retains all eleven Water Dynamics
donor profiles. An appended **Raw Wave · reference (spill off)** stages the
historical v2 Wave parameter point with spill, ballistic Water and face release
disabled. **Gameplay Wave** restores the accepted gameplay bundle. **Wave Fast
Lip · reference** and **Wave tuning → Fast lip drain** stage the same exact
Claude #922 bundle: coast 256, three rounds, throw speed 512 and 1024 releases.
Apply installs the existing high-rate prepared-world rule with 32768 ballistic
slots. These are explicit selections; ordinary launch defaults have not been promoted.
The explicit `--workbench --claude-fast-lip` comparison entry restores Claude
#922's initial gameplay Wave/Fast Lip bundle and FreeMass carrier. Plain
`--workbench` retains PF bulk, pour 8 and inertia, including the cumulative
compartment-capacity parser. Both the direct Fast lip drain button and gallery
profile 6 stage gameplay and overrides before enabling Wave, matching #922's
original order. Recovery envelopes and explicit caller selections retain
priority. Actual original-source comparison and renewed physical acceptance
remain separate from configuration recovery.

**Transport & spray → Pour rate** remains numeric from 0 through 32; the accepted
PF bulk-inertia reference uses 8. The adjacent **Applied PF transport** line
shows copied native bulk, pour, inertia and ballistic capacity. Requested bulk,
pour and inertia differences now participate in STAGED/APPLIED readback.
Controls never establish activation without the native receipt. Apply retains
authored materials while replacing law state; Wave momentum is reset.

The recovered #929 tests cover real prepared capacity, cancellation, threshold
256, disabled spill/release, quantity conservation and bidirectional PF/Wave
replacement. The existing twelve Water Dynamics profile/Load transitions remain
unchanged. Resulting-source execution is reported by mission 009 separately;
source recovery alone is not functional or physical qualification.

PressureFlow spiking, persistent oscillation, connected-column and fast-gas
instability, sealed/evacuated-atmosphere sensitivity, and C2048 Sand/Water
compartment exhaustion remain owner-deferred defects. Angled and shallow-angle
Waterwall observations also remain adverse evidence. No numerical law, gas
allocator, capacity escalation or solver default is changed by this recovery.

The owner's evaluation found the top Workbench toolbar had become a stack of
Water solver, comparison, live status, equipment and apparatus rows. Wave Flow was
also absent from the older liquid-policy presets menu, making the correct
selection hard to discover. This change consolidates those *existing* controls;
it deliberately does **not** add another Water solver or native authority.

## Entry and navigation

In the cumulative candidate, the retained foundation shelf exposes **Tools & settings → Water Lab…**. If the shelf is hidden, use **Controls** or **Ctrl+F1**; **Commands / Ctrl+K** also finds the action. This relocation preserves the existing Lab and its callbacks.

The Workbench has **one** permanent **Water Lab…** entry in the top toolbar.
Open it to access a resizable, scrollable, non-modal six-tab Water Lab:

| Tab | Controls |
|---|---|
| Solvers & scenes | One Water-law selector for FreeMass, Wave Flow, PressureFlow reference/cached/dormant and Inertial; 23 authored comparison scenes, fourteen staged profiles and pool workers |
| Wave tuning | Bounded Wave controls, Body push (Water force on Rapier actors), presets, Reset, Revert and native values |
| Transport & spray | Ballistic, IN signed, face release and tuning, PF gas/capacity, Fast PF gas, PF bulk/pour/inertia, fine cores, impact spray, jet tuning |
| Equipment | Valves, drains, nozzles, aiming, pumps, supply, placement and built-in equipment starts |
| Advanced policy | Full native-backed liquid policy assignment editor, original presets, geometry and one-shot normalization |
| Character | A named Wave law, a blend with a second one, five directions, ramp, preview and distance detail, [changed while Water runs](#character-change-water-while-it-runs) |

The native **Applied/Requested/STAGED/REFUSED** report and **Apply solver /
tuning** action stay fixed below the tabs. No secondary Wave/spray popups are
created by Shared Workbench. The older per-material policy dropdown is retained
only in **Advanced policy** and remains semantically distinct from Wave Flow's
FreeMass-carrier overlay.

The action commits pending numeric text in the clicked Water Lab Window, then
in the main Workbench Window, before collecting its request. Both Windows can
retain focused fields: a pending main X/Y and a pending child supply value must
both reach an equipment action. Typing a value and clicking **Apply solver /
tuning** does not require Enter or a click outside the field first. The moved
scene, equipment and tuning actions use the same Window-aware field commitment.

When a saved setup requests an invalid liquid policy, the native preparation reports the refusal. The running World retains its applied policy and any paint already committed. [Refusal regression](../audits/2026-11-19-wave-oil-lava.md#ready-for-review-validation-20-november)

**Fresh launcher-opened Workbench sessions retain Wave Flow with Waterfall spill and Ballistic release.** The explicit `--workbench` launch uses the owner-approved PF profile described below. Loading an ordinary authored canvas uses the current Water selection. To switch back to Wave after trying another solver, select it and press **Apply solver / tuning** or **Load / reset scene**. The active native column confirms the accepted law. Returning
to PF/Inertial/FreeMass restores Water's law-specific requests over the current
policy. Edits to Brine or other liquids made while Wave is active remain current.
Remembered Water parameters return only where they belong to Water or to a
currently dormant family; an already active shared family keeps its current
parameters, including its defaults. Native validation still decides admission.
The [water ramp evaluation](../audits/2026-11-19-wave-water-ramp-003.md) compares the fresh settings against Sloshy + Max over-ledge on the same authored canvas.

## Character: change Water while it runs

**Experimental, January 2027, draft branch.** The other tabs build a new World on
Apply and waves start from rest. This page changes the law of the World that is
running: Water, waves and flying drops go on. The window shrinks to a strip along
the lower edge, so the canvas stays in view.

| Control | What it does |
|---|---|
| Water | The law to start from. It names the law that runs when it is a known one, otherwise **As it runs** |
| blend, second law | Moves from the first law towards the second. Both ends are exact |
| over | Ticks of the World to change over. A paused World waits, one Step moves one tick, 0 changes at once |
| Preview | The World follows the page while it is on. Off puts the earlier law back, value for value. Water that has moved stays where it is, and the page keeps its settings so that you can compare again |
| Apply | Keeps the law for this session. The other tabs then stage it, and Restore start returns to it. Where the law cannot change in place the button reads **Rebuild**, and the tooltip says why |
| Waves, Flow, Spray, Glug | -100 to 100, 0 is the chosen law. Spray and Glug act on thrown Water and need ballistic release |
| Rest | 0 to 100. Ripples too small to see may end, so old pools stop costing time |
| Distance detail | Distant Water runs slower: away from the view, from actors and from anything that happens, it takes fewer rounds. Off, the default, is full speed everywhere |
| May lose drops | Far Water only. Loose drops of up to 8 of a cell's 255 units may vanish, never more in all than the limit, 0.1% of the World's Water unless you change it |
| Map | The whole World drawn small: green near, amber coarse, violet far, white the view. Water asleep has no colour |

Below the sliders the page lists every parameter they move, from the first law to
the one asked for. Green runs already, amber does not yet. The last line gives what
runs, the time of a tick, and the workers set against those that took part.

**The laws.** Exact reference is the shipped gameplay law, value for value. Quiet
pools adds a quiet limit of 96. High throughput (Flow 70), Splashier (Spray 60,
Glug 20) and Long waves (Waves 70) are starting points, not measured defaults. Every
older preset and profile is there unchanged; a test compares each with what its own
button stages. *Tuning* presets change only Wave tuning, over the spill that runs.
FreeMass and PressureFlow need a rebuild and keep their own settings on the other tabs.

**What needs a rebuild.** Turning Wave Flow, Hybrid transport or Ballistic Water on
or off. A World also keeps the number of parcel slots it was built with: 4,096 at
the shipped release budget, 32,768 when a law above 256 parcels a tick is rebuilt.
Under a live change to such a law the smaller pool can fill; the Wave tuning tab
counts those ticks.

**Nothing is stored by itself.** Moving a slider changes nothing until Preview or
Apply. A saved start holds no Wave law, as before. The new options are mentioned in
the session's settings only once one of them has been set, and staging an older
profile takes them back to their defaults.

**While Structures holds the World** the page works the same. Main then owns the
World, so a request waits for the turn under way.

Six scenes were made for this page and stand at the end of the scene list: glugging
necks, stacked pools, a flooding building, falls and showers, a dam break past
barrels, and a 4096 × 1536 map for distance detail.
`tools/water_renaissance/lab_scenes.py` writes them. In the lit view the first five
are dark, because an ordinary start holds no lamps.

For scripts, the native adapter offers `retune_wave(options)` and
`ramp_wave(options, ticks)`, which return an empty text or the reason for a refusal,
`set_wave_view(rects)`, `get_wave_tiers()`, and the pure `shape_wave_options` and
`blend_wave_options`. The options name a whole law in the Workbench's own option
names. They are read by the same code that reads them for a new World, and an option
left out has its default. Only the owner of the World may call the first four,
between ticks. `get_wave_flow_status()` reports the running law as `law`, the ramp as
`ramp` and the tiers as `detail`. See the
[Wave law](../architecture/wave-flow-v1.md) for what each option does.

## Ordinary Water Feel transition candidate — 007

The separate [007 Water successor](performance-purge-007.md#workbench-to-water-feel-successor)
repairs the existing ordinary Water Feel Apply/Reset path after an explicit PF
Workbench session. It preserves the PF launch settings and native validation;
destination-incompatible PF construction options are cleared only in a private
candidate. Refused preparation retains the old World and main-thread actor
owner. Accepted installation requires the actual request serial and new
generation before Main retires that owner and restores the Water presentation
extent. A second pending Apply is refused.

This is a source-specific experimental correction, not a new solver, alternate
Water Lab menu or accepted default. Original public-controller and native
controls retain their original scope. The `311da0ce` owner/pause/four-cell
follow-up passed on hosted Windows; physical Windows/NVIDIA evaluation,
broader platform qualification and accepted-main admission remain separate.

## PressureFlow renaissance controls

**Owner-authorized #920 admission candidate, 2026-12-04.** The selected Water
feel has owner approval; source-matched publication and final-head qualification
still determine mainline admission. A fresh explicit **`--workbench`** launch
opens PressureFlow Water (`cached_dormant`) with **PF bulk**, **Bulk ballistic
pour** at 8 and **PF bulk inertia** enabled. Ballistic Water has 32,768 parcel
slots in that profile. This does not change the separate terrain-rectangle
presentation limit or the existing Wave profile at other entry points.

In **Transport & spray**, these switches stage a construction change until
**Apply solver / tuning** or an explicit scene load:

| Control | Effect and limit |
|---|---|
| Fast PF gas | Off keeps the ordinary exact gas execution. On stages cadence 4 and atmosphere recheck 8; air-pocket response can lag and small splash bubbles may vent. It does not enable PF bulk. |
| PF bulk | Uses the PressureFlow head field with a separate approximate bulk transport law. Requires PressureFlow Water. Water no longer uses its per-cell coherence, reactions or flow mixing. |
| Bulk ballistic pour | With PF bulk and Ballistic Water, enables stream and face launches; the toggle stages pour 8. |
| PF bulk inertia | Retains sideways momentum, with a selected cap of six cells per tick, and enables the selected face-launch and landing behavior. Requires PF bulk. |

**Fast PF gas remains off in the owner launch.** PF bulk is not an exact
PressureFlow speedup: turn it off to compare the ordinary PressureFlow kernel.
The exact head-repair, lookup and fixed-point-gas optimizations operate
separately. Check the native Applied/Requested readback after applying settings.

### Explicit gas capacity

In **Transport & spray**, **PF gas capacity 2048** selects the existing C2048
construction profile. Off selects ordinary C1024. The adjacent **native 1024**
or **native 2048** label comes from the accepted native World; a staged checkbox
does not change that label. The fixed status also reports requested and native
capacity and retains any refusal.

Changing capacity requires a **fresh World**. Choose the capacity, then use
**Solvers & scenes → Load / reset scene** to rebuild the authored comparison
canvas. Save an authored canvas first if it is needed. **Apply solver / tuning**
preserves live physical state and refuses a same-law capacity mismatch; it does
not silently resize or discard gas compartments. A restored physical state must
use its original capacity contract.

The 008 portable configuration can select C2048 before a fresh launch. The
equivalent explicit source launch is `--workbench
--workbench-pressure-gas-capacity=2048`; `1024` selects the historical comparison.
Only those two values are accepted. Absence retains the existing ordinary
default. Accepted recovery settings and caller-supplied construction settings
take precedence over a launch profile. Capacity is independent of solver,
gas cadence, native optimizations and graphical options. Wave Flow and other
non-PressureFlow laws retain their ordinary construction capacity.

A saved starting canvas remains an authored starting recipe. Native exact
B2 continuation requires the same construction options when restoring; its
fall-speed and inertia parcel state have separate native save/hash coverage.
See [configuration and capacity](../reference/configuration-reference.md#pf-renaissance-construction-and-workbench-controls)
and the [source-backed solver contract](../architecture/pressure-optimization.md#configuration-continuation-and-admission-limits)
for the supported domain and preserved limitations. The
[original investigation](../audits/2026-12-03-pf-renaissance-001.md) retains the
selected spike correction, measurements and accepted performance trade-offs.

## Water Dynamics 006 (experimental)

The Solvers & scenes tab adds a **Stage Water profile** action and eleven matched
Water experiments. Select a profile, Stage, then Apply or Load / reset. Scene
load is destructive to the current authored canvas; save first. In the cumulative candidate, Load / reset requires explicit confirmation naming the selected scene and replacement of canvas, history and Strata layers. Cancel preserves the current World; a changed native generation refuses stale confirmation. Staging and refusal feedback stays visible below those five tabs. Profile choices
are requests, not active-native acknowledgements. PF profiles retain the existing
shared gas policy; compare like gas settings. Standard PF uses cached/dormant
PressureFlow with bulk disabled; the owner reference uses bulk, pour 8 and inertia.
The pour rate now exposes the admitted 0–32 range. Wave Fast Lip reproduces the
#922 parameter point (3 rounds, coast 256, throw 512, 1024 releases); balanced
lip (2 rounds, coast 128, throw 384, 512 releases) is included in the selected qualified donor product `54f5c626`. Donor qualification does not qualify the cumulative Draft/HOLD implementation.
High-rate Wave spill uses a bounded 32768-slot pool; ordinary gameplay Wave and
ordinary launch defaults are unchanged; `--claude-fast-lip` is an explicit
comparison entry. A profile does not modify worker count,
other material assignments, or introduce a new simulation owner.

An additional **Claude #922 owner canvas · 1280×1024** scene exposes the exact
original 1,530-stamp owner input. It is appended after all fifteen existing
scenes. Stage the desired complete profile, use **Load / reset scene**, confirm
replacement, then inspect native readback before running. The resulting named
canvas is `water-claude-922-original`, initially paused with 29,325,255 Water
units. Its bundled recipe is authenticated against original source
`27d41d8b8512bab6220be3e6ae707499a44ba84c` before use. The historical profile
runs on the cumulative native implementation; the
[independent original-source witness](water-dynamics-evaluation.md#independent-original-source-witness)
uses the untouched original project and its separately identified runtime.
The same guide gives reset/stage/Apply order for the tank and boat environments.

Measured short-run comparison: [native campaign reduction](../audits/water-dynamics-006/campaign-47511385100.md). Balanced Lip increases drainage over Gameplay Wave with modest median cost in these fixtures; high-inertia PF has the fastest drawdown but is costly in dense canals. Neither is a new default.

See [the experimental campaign](../audits/water-dynamics-006/README.md) for
reproduction commands and outstanding admission evidence.

## Body push (Water force on actors)

**Bodies (Rapier actors)** on the Wave tab sets how hard Wave Water pushes
actors and bodies. It changes only the force offered to Rapier, never the Water.

- **Body push** is n/256 of the original push. 256 means unchanged, and 0 means
  Water never pushes a body.
- **Push by amount** = 1 scales each wet cell's push by the Water it holds. A
  faint trickle (a few units) then presses about 1% as hard as a full cell. In
  original Wave, a trickle across a flyer's top pressed as hard as a solid sheet
  and could pin even large flyers. 0 keeps original Wave.

The Water Lab stages Push by amount = 1. A World constructed without the option
keeps the original per-cell push.

Body push and Push by amount cover every path by which Water pushes a body:

- Wave contact with resting or leaning Water;
- the Workbench boundary pressure of Water touching a body face (the strongest
  term, 0.19 per cell per tick);
- displacement when a body moves into Water;
- ballistic parcel splash and optional impact-spray launch reaction (Body push
  only, since both already account for the exact parcel quantity).

In the impact comparison scene, after 150 ticks the first body sank 131.5 cells
at Body push 256 and 143.0 at 0, where Water offers no resistance.

## Waterwall spill (WAVE-WATERWALL-001, Draft/HOLD)

The **Wave tuning** tab ends with a **Waterwall spill** subsection. It adds no
toolbar control.

| Control | Meaning |
|---|---|
| Waterwall spill | On: exposed Wave faces beside open air discharge quickly, and unsupported Water falls faster. Off: original Wave Flow, for direct comparison |
| Ballistic release | Exposed faces throw Water outward as parcels that arc, land and rejoin the grid. It throws through the Ballistic Water parcels, so turning it on also turns on Waterwall spill and Ballistic Water; turning Ballistic Water off turns it off |
| Fall speed / Pool feed | Cells per round for unsupported Water, and mass units per round a pool may move toward its draining edge |
| Throw speed / Parcels per tick | Outward speed as n/256 of √(2gh), and the per-tick launch budget (ballistic release only) |
| Blobs / Stream share | Blobs (1, the default) clumps thrown water into blobs where it meets falling water. Stream share keeps part of each throw pouring straight down (0, the default, is off). Both apply to ballistic release only |
| Stream draw | Adds a vertical stream poured straight down from each throwing face, on top of the full throw. The pool behind the face refills it, unlike Stream share, which takes the stream out of the throw. 0 (the default) is off. Ballistic release only |

As with every Water Lab control, these settings are staged until **Apply solver /
tuning** or **Load / reset scene**. The native readback beside each control and
the spill status line show what is actually running: exposed-face transfer,
falling cells, parcels launched, in flight, landed, refused or deferred, ticks
with a full parcel pool, and launch and flight time. A spill request is only
sent with Wave Flow. **Gameplay default** stages the complete Wave and spill bundle. The older Wave presets and **Reset Wave defaults** stage Wave tuning alone.

**Ballistic Water** (Transport & spray tab) works with Wave Flow, with or
without spill: impact spray, jets, nozzles and Water thrown by bodies fly as
ballistic parcels and rejoin the Wave grid. Choosing Wave keeps its setting.
With spill on but Ballistic release off, the native release budget reads 0 by
design. **Face release** is available under Wave only while Waterwall spill is
off, because spill owns exposed faces.

To compare, load a start, select **Wave Flow** and press **Apply** with spill
off. Then turn **Waterwall spill** (and optionally **Ballistic release**) on and
press **Apply** again. Apply retains the current cells, so to compare from the
same authored state, reload the start between runs.

## Native failure and recovery (Waterwall branch)

If a native operation fails, Workbench pauses and keeps its last valid view.
The message begins `Native tick … stopped:` and retains the first native error.
For body-occupancy preparation it also identifies the failing stage, body/proxy,
source cell and intended destination. Copy the full message before resetting.
The error is retained through later reads and refused edits. Reset or Restore
start rebuilds the authored setup; it does not resume a partially failed World.

Body push = 0 disables the force offered to Rapier, but overlap reconciliation
still moves Water out of the body. Thus zero push does not disable relocation
or ballistic launch and does not rule out an occupancy-preparation fault.

The provisional protection covers native exceptions during editing, coupling
and copied observations, including a fault discovered during publication.
The original underwater surface-crest trigger remains unconfirmed. The native
boundary stress suite and the focused Godot failure/recovery tests are separate
from physical Windows/NVIDIA owner acceptance. Source-matched execution results
and the current evaluation package belong in the Draft PR ledger.

## Acceptance and retained boundary

The original #661 consolidation mounts the existing control objects inside
Water Lab and changes no native solver. The later #672 review repairs add native
Water-only policy restoration and correct the ballistic corner, coordinate and
Body push contracts described in the
[dated remediation record](../audits/2026-11-18-waterwall-review-remediation.md).
Material IDs, producer/generation services and scenario schemas are unchanged.
Editor Save/Load remains a starting-canvas recipe, not a physical Wave snapshot.
Changing Wave settings preserves compatible cells/actors but resets Wave's
retained flux; illegal conversion or configuration still refuses atomically.

Regression added to the real Shared Workbench Wave test verifies all tabs,
the exact original control objects and always-visible native readback, no extra
Wave/spray popup, and tab switching. The remediation adds keyboard-entered
numeric text followed by an action click, native readback, and preservation of
accepted non-Water assignments/shared-family settings across Water-law changes.
Existing native Wave and Workbench tests
remain required. Physical Windows 11/NVIDIA GUI acceptance, including low-height
displays and pointer interaction, remains owner-gated.

The original UI branch is `experiment/waterlab-631-consolidated-ui` (#661),
stacked on #631. Review repairs are carried only by the combined
`claude/wave-waterwall-001` candidate (#672); the parent branches stay unchanged.
**HOLD, do not merge.** Source/runtime/CI qualification and human acceptance are
separate evidence requirements.

## Faster horizontal spread on the water ramp

Open Shared Workbench, enter **water-ramp** in the setup name field, press **Load**, then **Run**. The Windows evaluation package installs this named canvas on first launch if the name is free. Fresh launcher-opened sessions use Wave, spill, blobs and ballistic release; the explicit `--workbench` PF launch is the exception above. To return to the Wave setup after trying another law, select **Wave Flow**, stage **Gameplay default**, then press **Apply solver / tuning**. Reload the canvas to start the Water from the top again.

The gameplay profile runs **two rounds per tick**, with Gain 32, Deep gain 32, Floor gain 1024, flux smoothing 16, Coast 32, Empty pour shift 2 and Feed head limit 255. **Floor gain** adds horizontal momentum to the first few rows of a shallow front over continuous, level solid ground. **Gain** drives the general Water response and **Deep gain** controls the restoring force in a pool. **Feed head limit** bounds how strongly pool feed can persist against a rising Water level. Water can still run up a slope on impact. See the [measured ramp and flat-floor comparisons](../audits/2026-11-19-wave-water-ramp-003.md). To reduce frame cost, stage **Rounds** at 1 and Apply.

The ordinary v2 authored setup records the **applied per-material solver policy**, rule radius and starting normalization. This includes the admitted Water family and its policy parameters, including **PF gas on/off** and inertial damping; for example, a saved PressureFlow assignment takes effect on load. Strata saves embed the same authored Play setup alongside the three decorative planes. Staged choices that have not been applied are not saved.

The setup has no fields for **Wave selection or tuning, spill settings, native worker requests, PF 2048/Fast PF gas/bulk/pour/inertia, Ballistic Water/Face release/IN signed/Fine cores or live spray**. These are session settings. PF 2048 and Fast PF gas control construction capacity and cadence/recheck; they are distinct from the saved policy's PF gas on/off switch. A FreeMass-carrier file such as the ramp uses the current session's Wave selection; a fresh process starts with the launch entry point's existing defaults. Reopening a canvas therefore does not restore a Fast Lip, Balanced Lip or custom construction configuration. Record those settings and explicitly stage/apply them again after reopening. Inspect the actual native values before resuming a comparison. Save and Load report this scope in the ordinary Workbench, and Water Lab keeps it visible below every tab. The inherited **Wave Flow · default** selector label does not override the explicit `--workbench` PressureFlow launch described above.

The older experiment tower's **Save Water policy** is a separate Water Feel profile: precision, coherence, rest policy, rendering/interface, scenario and seed. It does not save the Workbench's per-material assignment editor or any of the session settings listed above. The Workbench's applied per-material assignment is saved by **Save start** itself.

Save start remains available for these supported authored recipes. It does not capture a physical Wave continuation; the native physical-state export retains its explicit refusal of unsupported retained Wave state.

## Try the Waterwall 002 candidate

Open **Water Lab → Wave**. Select **Sloshy** to stage the deep-water response and short-wave smoothing. Select **Max over-ledge** to stage the sheet, crest flight, blobs and ballistic release together. You can combine both. Press **Apply** and check the native values beside the controls. Apply resets retained Wave momentum. Reload the same starting setup for a fair comparison.

**Deep gain** sets how hard a deep pool pushes back. Ordinary **Gain** controls a shallow advancing front. **Flux smoothing** reduces sharp changes in the movement of adjacent wet faces. **Sheet rate** sends deeper exposed rows through the grid while the crest can still throw. **Coyote ticks** sets how long a crest parcel travels level. Set the four new values to zero to turn off their effects. Reset Wave tuning and restore the previous spill settings to reverse a whole bundle. The [dated evaluation](../audits/2026-11-19-wave-waterwall-002.md) records the tested settings and results.

A face can spend its share only once. If the crest throw already uses the whole allowance, Stream draw has no spare Water to pour on that face. Deeper sheet rows can still pour.

## Try full-face release at fall speed 3

For a large drop, load **water-ramp**, let the pool form, then use a radius-24 brush to paint Oil and drop Lava where Oil meets Water. The [recorded replay](../audits/2026-11-19-wave-oil-lava.md) gives exact positions, ticks and results.

To see a wave travel under a slick, load **oil-impinge** in the Windows evaluation and press **P**. Let the falling Water hit the shelf and the two layers settle. Drop a fresh brushful of Water on the left and watch the Water–Oil boundary on the right. This uses the existing Wave gameplay settings. [Tank replay](../audits/2026-11-20-wave-oil-impinge.md)

In the Oil evaluation ZIP, load **oil-tank** and press **P**. A strip of Oil starts ten cells below the surface while Sand drops onto the pool. After it settles, erase a stretch of the thin right wall at the Water line to release a wave into the lower basin. The Wave gameplay profile already has spill, ballistic release and fall speed 3 enabled. [Oil tank evaluation](../audits/2026-11-19-wave-oil-buoyancy.md)

Load **water-wall** in the Shared Workbench and press **Run**. On the full-face evaluation branch, **Gameplay default** enables **Full face**, **Ballistic release** and **Blobs**, and sets **Fall speed** to **3**. Fall speed counts grid cells per solver round. The gameplay profile runs two rounds per tick. Parcels use their own gravity and velocity.

For a comparison, open **Water Lab → Wave**, keep Fall speed at 3, clear **Full face**, and press **Apply**. Reload the same start for each run. The previous sheet setting sends spray from the crest and pours deeper rows down the edge. Selecting **Full face** lets exposed rows below the crest feed both the outward spray and the falling sheet. The native readback beside the controls shows which settings are active. [Experiment and measurements](../audits/2026-11-19-wave-water-face-004.md)

The same evaluation sets **Deep pool feed** to **64** and keeps **Pool feed** at **127**. This keeps the shallow front fast while reducing the vertical cuts in deep moving Water. For an A/B on **water-ramp**, compare Deep pool feed **0** and **64**, use **Apply**, and reload the same start. Zero uses ordinary Pool feed at every depth. Leave **Full face** and **Fall speed** at the same values for both runs.
