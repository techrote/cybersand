# NATIVE-PRESENTATION-RENAISSANCE-003 — bounded first implementation

Disposition: Experimental / Draft / HOLD. Default remains full; existing explicit auto/blit and diagnostic full-ring paths are not repurposed.

## Source and rationale

Intake main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e` (tree `596592a843aaddbb3bca35fa20e0998bd19ccddc`). #344 is accepted; #651 remains Draft with historical transition p95 20.984→40.070 ms, despite strong Windows sparse and manual-edit results. Do not relabel those historical software-rendered cohorts as NVIDIA or this candidate's evidence. The current main already includes a bounded DrawableTexture2D array-staging publisher, compact full-image fallback and opt-in three-slot full publisher. This candidate composes the accepted interfaces rather than importing an obsolete Main or worker.

## Candidate arms

* `CYBERSAND_MATERIAL_PUBLICATION=adaptive`: starts compact; after 48 consecutive eligible sparse publications (<=8 regions, <=1/16 estimated dirty area, <=8 conservative dirty tile visits, not dense) attempts one drawable promotion with exact CPU current/previous histories. At >=1/4 estimated plane/tile coverage or four consecutive non-sparse observations attempts one compact demotion, then remains compact until texture recreation or explicit UI selection. Unsupported drivers and worlds over 4,194,304 pixels stay compact. This is a provisional heuristic, not performance admission. The two reconstruction costs and logical bytes are recorded; residency cap does not prove peak driver memory. Engine Lab has a separate explicit Adaptive option. `full` remains the startup default.
* `CYBERSAND_RENDER_PENDING_COMPACT=1`: at the existing worker dirty-byte/rectangle pressure bound, retain the newest exact rectangle for each identical geometry while preserving chronological order and the complete baseline if present. Validate all retained and dropped source geometry/bytes before producing a new bounded packet. Compact rows, no per-cell GDScript copying, no new ACK or generation behavior. Unique overflow or invalid metadata still asks native for the established full recovery. No strict capture gating, no partial ACK retirement. Separate opt-in supports attribution and ABBA.

## Qualification commands

After installing the source-matched Godot 4.7 and native/Rapier runtimes:

```
godot --headless --path godot --editor --import --quit
godot --headless --path godot --script res://tests/test_native_presentation_003.gd
godot --path godot --rendering-method gl_compatibility --script res://tests/test_native_presentation_003_render.gd
```

Set `CYBERSAND_NATIVE_PRESENTATION_EVIDENCE` to an absolute writable directory for first-read temporal and actual palette framebuffer witnesses. The regression runner discovers both tests; the `_render` suffix explicitly requires a graphical display. The graphical test is a correctness witness, not an unbiased frame benchmark. The tests are authored, not executed in the connector-only development environment. Preserve all failures.

## Qualification still required

Exact candidate Linux and Windows parsing/import, headless worker and graphical histories/framebuffers; matched full/adaptive and baseline/compact ABBA across 512², 2048x1024, 2048², 4096x1024, 8192x1024; active native worlds, manual editing, Water, vehicles, plants and camera panning. Record full distributions, logical bytes, resource population, transition cost, freshness, startup and memory. Larger canvases deliberately retain the compact reference path until resource and latency evidence warrants changing that cap. No camera-local texture representation or native solver changes in this checkpoint; no source-matched portable owner evaluator produced yet. No merge or Ready promotion.
