# Wave Hybrid anti-spike trial

In desktop **Shared Workbench → Water → Wave**, choose **Stage Hybrid anti-spike trial**, then **Apply solver / tuning** or load a canvas. This selects the same configuration as **Wave Hybrid · smooth drains**, except it sets the existing deep-water compression cap to 4 instead of the native default of 65,535. The cap limits net lateral overfill in deep, unsealed resting Water; it does not disable Hybrid, turn on parcel release, or change the rule for sealed passages. Staging does not rebuild or advance the current World. To switch it off, stage the ordinary Smooth Drains profile and apply. Revert brings back what is actually running.

The trial is intentionally not the default. No native source/binaries, release artifacts, profile indices, defaults, explicit CLI paths, or save formats changed. Use the existing Workbench flow for authored starts; this is not a live simulation checkpoint.

## Why this is opt-in

The exploratory Windows A/B used a separate flooded copy of Stressy (not a replay of the owner's open live World). Both arms started with identical published cell bytes and 78,180,450 reported Water units. Six observations at ticks 120 through 720 counted runs at least eight cells long in x=[535,750), y=[500,1024), with the opposite context within six cells on both sides:

| Metric (sum across snapshots) | Stock Smooth Drains | Trial |
| --- | ---: | ---: |
| Low-fill Water runs | 496 | 2 |
| Longest low-fill run | 237 cells | 9 cells |
| Empty-in-Water fingers | 56 | 6 |
| Water-in-air fingers | 21 | 0 |

Reported Water units matched through tick 480. The flooded scene contains other material and later the Water-only quantity changed in both arms; it is not a closed conservation fixture. Counting snapshot runs does not count distinct events or measure velocity. The separate closed native showcase had zero Water drift. Hole flow was 14.65 vs 14.58 equivalent full cells/tick; reservoir half-drain moved from tick 520 to 565. In a separate 360-tick communicating-vessels case the residual level difference increased from 101.39 to 157.87 cells. Do not infer equivalent feel or advance this to a general default from those trials.

## Qualification

Run `godot --headless --path godot --script res://tests/test_wave_hybrid_drain_slot.gd -- --workbench`. The regression exercises exact native slot/cap readback, closed showcase conservation, leaving the current World unchanged during staging, Revert and refusal for missing readback, plus returning to the unchanged Smooth Drains and non-Hybrid profiles. No shader or renderer change is required for the trial.
