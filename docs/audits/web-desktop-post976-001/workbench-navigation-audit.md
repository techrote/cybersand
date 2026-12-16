---
title: Post976 browser Workbench navigation source audit
status: Current
document-kind: evidence
scope: Current-source UI routes and pinned Godot control API observations; not browser execution, performance or feature qualification
canonical-for: []
last-reviewed: 2026-12-13
related-documents: [../../operations/web-threading.md, ../../architecture/simulation-tick-and-threading.md]
---

# Browser Workbench navigation audit

**Audit:** Specialist B, 2026-12-13 09:27 UTC
**Current integrated checkout observed:** `ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6`
**Focused application repair:** `c564c0b73308b0b9e40f8c9d20c67726a9ffbb0e` (B17)
**Scope:** Source-grounded navigation and actual pinned-engine control API checks. This document does not claim browser execution or feature qualification.

## Workbench entry and page ownership

Source snapshot: [workbench_workspace_layout.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_workspace_layout.gd), [shared_workbench.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/shared_workbench.gd).

The ordinary cellular browser entry is Development workbench. Its initial authored canvas is 512 × 512. The accepted Web envelope remains 2048 per side. The actual workspace layout reparents the existing controls; its current object identities, native requests and callbacks remain authoritative.

| Entry | Actual ordinary location | Readiness or restriction |
|---|---|---|
| Play / Pause, Step, Water Lab, camera controls | Persistent quick-action row | Available outside the collapsible shelf |
| Native material picker, paint editor, Save start, Load start | Paint & save tab | Current native picker preserves actual IDs and category separator roles |
| Download start…, Import start… | Paint editor inside Paint & save | Authored layout only; evolved checkpoints use Persistent areas |
| Model, pilot, actor position and source controls | Actors & sources tab | Cellular evaluator refuses actor installation without source-built Rapier |
| New from generator…, Art batches, Architecture…, Materials Lab…, Strata Theatre… | Tools & settings tab | Each opens its existing owned dialog/window |
| Restore start, New blank, Details | Tools & settings tab | New blank replaces authored World; Details is a separate disclosure |
| Browser pacing, Glow, Vapour trails | Tools & settings → Details | Existing controls and defaults; observations are separate from measured performance |
| Main tab container | WorkbenchControlGroups | Exact labels: Paint & save; Actors & sources; Tools & settings |

Saved interface preferences can collapse the shelf. Its ordinary button reads **▸ Controls** when collapsed and **▾ Controls** when expanded. A harness should reveal the actual shelf through this button before clicking hidden tabs, rather than assuming a fresh preference state. The Creative preset can move the existing paint row into quick actions; this is reparenting, not a second picker.

## Authored transport and exact catalogue identity

Source snapshot: [workbench_browser_files.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_browser_files.gd), [web_platform.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/web_platform.gd), [workbench_paint_editor_executor.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_paint_editor_executor.gd).

Download start invokes the ordinary Save path, then downloads those actual saved bytes. Import start opens the browser chooser and passes the selected bytes through the existing Strata, flattened-baseline, generated-map and ordinary Setup validators in that order. Import scratch lives outside IDBFS and is deleted after decode. The import limit is 32 MiB. Validation failure retains the installed owner; successful native admission is separate from chooser completion.

Generated-file imports open the existing generator verification dialog. They must not be classified as immediately installed just because the file chooser closed. Layered files go through Strata's complete prepared-scene admission. Ordinary start files go through the normal Workbench apply boundary.

The material catalogue is obtained from the compiled native inspection interface, not a duplicated list. Its 198 slots contain 197 valid IDs; ID 10 is reserved. Category separators precede IDs 132, 139, 150, 157 and 161. The visible labels include the native ID after “ · ”. Exact selection restoration must compare both popup index and native ID. Popup row index is not a material ID.

B17 repairs two explicit observation producers:

- The actual Web material OptionButton receives `native_material_picker` metadata, which is the existing WebPlatform guard for exporting `option_rows` and `selected_id`.
- The existing Web pacing OptionButton is named `BrowserPhysicsBudget`, matching the current harness's visibility lookup.

Both changes add one line each. Neither changes options, IDs, defaults, signal connections or simulation behavior.

A direct pinned Godot 4.7 probe produced these actual popup roles:

| Row | Native/popup ID | separator | disabled | selectable |
|---|---:|---|---|---|
| Before · 131 | 131 | false | false | true |
| Industrial & energetic | -1 | true | false | false |
| After · 132 | 132 | false | false | true |

The recovered verifier incorrectly required a separator's separate disabled flag to be true. The genuine nonselectability follows its separator role. Specialist C received the real result for a harness-only correction; product metadata must not be falsified to satisfy the historical assertion. Real browser keyboard traversal remains an independent requirement.

## Water

Source snapshot: [workbench_water_lab.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_water_lab.gd).

Water Lab is an always-visible quick action. Its nonexclusive embedded window is titled **CyberSand / Water Lab**. It reuses the current solver, spray, equipment and policy controls; opening or closing it does not construct another World.

Its tabs are **Solvers & scenes**, **Wave tuning**, **Transport & spray**, **Equipment**, and **Advanced policy**. The actions **Apply solver / tuning**, **Restore native Wave values**, and **Close Water Lab** remain outside those tabs. The source distinguishes staged requests from acknowledged native configuration.

Applying configuration can rebuild the native owner; opening/closing the panel alone should preserve owner identity. Authored starts persist the applied material law, rule radius and starting normalization, while the documented construction/tuning/spray controls remain session scoped. Persistent-area profiles deliberately refuse solver replacement; use the ordinary Workbench for those changes.

## Implemented cellular authoring routes

### GEN-007

Source snapshot: [workbench_generator_dialog.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_generator_dialog.gd).

Use **Tools & settings → New from generator…**. This opens **GEN-007 · New playable starting map**, with no additional tab required. Select 512 × 512 and the intended current generator profile, click **Generate preview**, and wait for the real verified proposal and enabled **Install into workbench**. Installation must be followed by the normal native generation change and Workbench readiness. The dialog creates a fresh actor-free Setup. Keep original native provenance, source-fence and progression predicates.

### Materials Lab

Source snapshot: [material_lab_panel.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/material_lab_panel.gd), [workbench_lab_window_policy.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_lab_window_policy.gd).

Use **Tools & settings → Materials Lab… → Current scene** for material audition. The existing material search, Sand row, admitted live capability, **Apply draft**, named profile download/import, explicit reapply and accepted-default reset are the appropriate unchanged checks.

The embedded Lab requires a **1000 × 650 client plus title bar**. A prior 800 × 600 rendering diagnostic must restore the ordinary 1600 × 1000 viewport before trying this route. The current product explicitly refuses an undersized window; this is not a missing menu entry.

The actual tab titles are Inspect, Edit copy, Reactions, Try originals, Compare edits, and Current scene. Source compilation needs external desktop tools and is disabled on Web. Original built-in inspection and native experiments remain separate from source-definition compilation. Compatibility Web disables the four-worker experiment option; one-worker native experiments remain available.

The content button **Close** pauses the Lab experiment and hides its window.

### Offline Art

Source snapshot: [art_batch_panel.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/art_batch_panel.gd), [art_collaboration_workspace.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/art_collaboration_workspace.gd).

Use **Tools & settings → Art batches**. Browser mode starts at **Direct JSON**; model and scanline modes are disabled by the existing capability boundary. **Draw** executes the supplied local geometry through the current native authoring owner.

The supported offline collaboration route is **Collaborate → Creative brief → Focus 256 × 256 → Offline examples… / Repair the relay hall → Proposal → Refresh preview → Approve next stage**. Native preview must be zero-write, and approved completion must carry the original native changed-cell receipt and source fences.

**Traffic…** is available in Web even when provider controls are hidden. **Save full JSONL…** prepares the original complete redacted log; **Download prepared JSONL** is the separate browser download gesture. The Art window's Web input adapter forwards F2; its shared popup helper also connects the Traffic child's input before showing it. Neither adapter implements an Escape close action. The ordinary title-bar X hides the window without implicitly stopping work.

### Actor-free STRATA

Source snapshot: [workbench_strata_controller.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/depth/workbench_strata_controller.gd), [workbench_strata_panel.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/depth/workbench_strata_panel.gd), [workbench_layer_document.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/depth/workbench_layer_document.gd).

The complete historical scene examples include a Midge actor. On this cellular evaluator, importing/loading those complete scenes correctly refuses before replacing Play because Rapier is unavailable. Do not relabel the original physical-actor scenario as a cellular pass.

A supported ordinary route needs no constructed fixture:

1. Start with a blank actor-free ordinary 512 × 512 canvas.
2. Open **Tools & settings → Strata Theatre… → Layers**.
3. Enable **Layered presentation**. Opening the panel alone is lazy; this first presentation request prepares/adopts the three static decorative native owners while retaining Play.
4. Select **Rear architecture**, close via the real embedded title-bar X, return to **Paint & save**, choose an admitted native material and paint on the canvas.
5. Download the actual authored start. The ordinary Save path emits the real CYSSTRAT envelope containing all four authored planes and presentation settings.
6. Re-import that genuine download and require normal native scene admission. Compare actual plane revisions/content and Play authority separately.

Observation fields include `strata.ready`, `enabled`, `active`, `owner.native_world_count`, `owner.owns_play_world`, and per-layer native revisions. Expected decorative ownership is three Worlds, none owning Play. Rear edits must retain Play generation/simulation revision and the untouched decorative planes. Decorative clocks are static.

The current scene envelope uses magic **CYSSTRAT**, a 52-byte header, version and section sizes, and SHA-256 over exact manifest plus payload. It is an authored document, not four continued simulations. Reusing the application's genuine download gives stronger end-to-end transport evidence than inventing a parallel writer.

If testing the complete Scenes route, **Load selected example…** first opens exclusive **StrataSceneReplacementConfirmation**. Its actual confirmation button is **Replace authored scene** and Cancel initially has focus. The historical harness omitted this confirmation.

### Architecture

Source snapshot: [architecture_stage_panel.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/batch_lab/architecture_stage_panel.gd), [architecture_examples.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/batch_lab/architecture_examples.gd).

Opening Architecture deliberately creates no proposal. Existing tests that immediately require stages are stale. Supported local examples are under **Advanced tools → Construction → Load example**; the initial typed Assembly hangar plan fits the ordinary 512 canvas. Its source region is 480 × 320 at the current explicit origin. Loading a plan proposes only; native inspection and stage approval are separate.

**Advanced tools** also reveals **Save session…** and **Open session…**. Imported history remains historical and requires fresh native preview/approval. The ordinary title-bar X routes to the existing close owner. There is no content button named Close Architecture.

## Window closure and launcher return

Source snapshot: [feature_navigation.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/feature_navigation.gd), [workbench_workspace_layout.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/workbench_workspace_layout.gd).

Current STRATA and Architecture have ordinary embedded title-bar close controls, not the historical harness labels **Close Strata Theatre** or **Close Architecture**. The current observer reports Control descendants, not Window decoration geometry. This is a harness navigation issue; adding product controls only to satisfy old selectors was rejected.

Ordinary Workbench F2 now opens **WorkbenchLauncherConfirmation**. Its buttons are **Return without saving** and **Stay**, with Stay initially focused. The harness must explicitly click the intended confirmation before waiting for the launcher. Active native/authoring transactions may correctly refuse exit until settled.

Persistent areas uses its own save/retirement transaction instead. Do not apply the ordinary discard confirmation to a persistent profile.

## Persistence

Source snapshot: [persistent_areas_controller.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/persistent_areas_controller.gd), [persistent_areas_panel.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/persistent_areas_panel.gd), [feature_launcher.gd](https://github.com/techrote/cybersand/blob/ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6/godot/scripts/feature_launcher.gd).

The launcher exposes **Persistent areas** and **Open persistent checkpoint…**; the latter restores a downloaded checkpoint as an independent profile with exact native identity. **Continue imported profile** appears only when a matching bookmark exists.

Within Persistent areas, travel A/B/C, **Save all areas**, **Save & download checkpoint**, **Retry safely**, **Recover previous save**, and **Save & Menu** are ordinary visible controls. Recovery-only controls depend on actual failed/retained state.

Readiness is `persistent_areas.ready && !persistent_areas.busy`; durability is not inferred from that alone. Preserve existing durable generation, manifest identity, storage transaction acknowledgements and exact native clock checks. The download path requests an actual save first, waits for its acknowledged completion, and then exports the original checkpoint bytes. Checkpoint import has its separate 64 MiB bound.

The persistent profile permits paint, Art, Flatten, save, camera and pause/step. It deliberately excludes native replacement, solver changes, actors, emitters and STRATA composition. The browser shell's generic IDBFS synchronization request is not a durable persistent-profile transaction acknowledgement.

## Validation and residual scope

- B17 SharedWorkbench: pinned Godot 4.7 check-only exit 0, no parse errors, 4.82 seconds.
- B17 Main: pinned Godot 4.7 check-only exit 0, no parse errors, 2.69 seconds.
- Probe used actual pinned OptionButton/PopupMenu APIs; it did not claim browser keyboard behavior.
- No new native source, rendering route, shader, default, material identity or persistence validator changed during this audit.
- No additional product edit is proposed after B17.
- Specialist C owns the new separately named cellular authoring scenario and retains the original unsupported physical/vehicle predicates.
- Real source-built Chromium/Firefox execution remains the decisive feature and performance evidence. Historical source8348/f7 stalls and their failed timing predicates remain preserved.


Portable source/API evidence and exact candidate hashes are retained in [observation-validation.json](observation-validation.json). This audit is a dated snapshot, not a replacement for the current product guide or final browser qualification record.
