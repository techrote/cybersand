# CyberSand 007 — separate cache and publication comparison add-on

**Experimental / Draft / HOLD. Kit004 remains sealed and still contains seven sources and 25 profiles.**

This add-on uses the exact extracted Kit004 published-B and selected-007 applications. It changes no original application file, native binary, profile or launcher. It supplies six separate benchmark configurations and paired forward/reverse choices. It does not add ordinary-play world selection.

## Using the add-on

Extract this add-on into its own folder. It can sit beside the extracted Kit004 folder, or inside a new subfolder of Kit004. Start 000CACHE-COMPARE.bat and choose the extracted kit folder if prompted. Choose either source's pair to compare its literal profile with the existing direct-render path.

Start 001PUBLICATION-DIAGNOSTIC.bat for selected 007's CPU candidate with nested publication observation OFF and ON. This is an instrumented comparison; keep its frame populations separate from standard gameplay measurements.

The entry points remain usable on other real GPUs. They request Godot 4.7 Compatibility, ANGLE/D3D11 and 1920×1080; they do not request WARP or another software renderer. Known process-local renderer override variables are cleared and restored, with only their names and effective absence recorded. CPU/driver inventory and the actual adapter are retained. TITAN RTX, another adapter and known software adapters are classified separately. A hosted Microsoft Basic/WARP process does not satisfy the owner target. Add -RequireTitanRTX when an exact target-adapter guard is desired; no adapter automatically grants physical acceptance.

The default measured window is 30 seconds after the existing warm-up and exact active-world reset. Worker choices are 1, 4 and 6; the default is 6. Two repetitions of a pair run in forward then reverse order. Keep the application visible and preserve complete results. Existing profile controls do not change any native solver or cap.

For a specific fixture or worker count, these batch arguments are supported:

```bat
000CACHE-COMPARE.bat -Workers 4 -Seconds 30 -Fixture water
001PUBLICATION-DIAGNOSTIC.bat -Workers 6 -Seconds 30
```

002VERIFY-ADDON.bat verifies both original base manifests, every original payload and every add-on helper without starting Godot. 003PLAN-ADDON.bat writes an authenticated plan without starting the application.

The new launcher is independent because the sealed Launch.ps1 intentionally clears inherited CyberSand variables. Setting CYBERSAND_PALETTE_CACHE in a wrapper around that original launcher would be discarded.

## Meaning of each comparison

| Comparison | Exact settings |
|---|---|
| Published B cache pair | Original B literal profile versus the identical profile plus CYBERSAND_PALETTE_CACHE=0 |
| Selected cache pair | Original selected literal profile versus the identical profile plus CYBERSAND_PALETTE_CACHE=0 |
| Publication pair | Original selected candidate profile in both cases; only CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES changes 0→1 |

Disabling the existing grid cache invokes the source's direct rendering path. It does not disable either material history, material finishes or glow. A baseline cache request can still be refused by its original capacity or correctness guards; both the requested state and actual active/refusal status are recorded. Before/after images are retained for visual comparison. Numerical rendering qualification remains separate.

The publication comparison uses byte-identical external observer 61a4107d4e2b1287b730bd769519e762cfa02151cd905cf34447798aae644dac from a5a717963bad69d00051159b407075a24497f178. That observer already executed its Windows OFF/ON control. This add-on's new PowerShell route has separate validation.

When publication capture is ON, full status is copied **after** the enclosing upload-call timer. Its own elapsed time is recorded separately and can affect later frame intervals. Nested callback spans can overlap. A publication-counter gap is retained; omitted publications are not reconstructed. CPU wall-call time is not GPU execution.

## Evidence and scope

Results live in this add-on's results folder. Each case keeps gameplay.json with every raw frame/upload row, original PNGs, process and metrics logs, and SUPPLEMENT-RECEIPT.json. CAMPAIGN.json retains exact order and receipt hashes. Authored user settings use a separate add-on user-data folder; they do not alter another installed application.

The receipt binds original PACKAGE.json/source/native identities, the exact external observer and launcher files, requested and observed environment, actual cache status, actual work, viewport/camera, hardware identity and before/after file integrity. The optional metrics collector can be unavailable without discarding an otherwise valid application observation; any collection error remains recorded.

Fixtures are those of the original common observer. Its botanical fixture is young woodland; its mechanical fixture is water_evaluation. These names do not imply full admitted-actor or Mature coverage. Startup and warm-up are excluded from frame populations. Requested worker counts and actual native capacity are separate recorded values.

Water Feel coverage/oriented modes 1/2 use a different original constructor and are supplied by a separate, explicitly bound add-on after its functional controls. They are benchmark choices, not ordinary-play world selectors. This add-on neither substitutes ordinary PressureFlow mode 0 for those modes nor claims to include them.

Hosted and other non-target functional results retain the actual adapter and target classification. Known software results must not be labelled owner physical performance. Other real GPU comparisons remain usable but are off-target for TITAN RTX acceptance. No software sample is used here to rank source performance.

Original Main60, cold90, numerical, native physical and lifecycle gates remain unchanged. No hardware acceptance, production-default adoption or merge permission is granted.
