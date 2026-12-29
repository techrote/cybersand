# Reaction Atlas tools

Generates, measures and checks the labelled Workbench grids for material interactions.
The [guide](../../docs/operations/reaction-atlas.md) explains use, verdicts and the baseline.
Set `REACTION_ATLAS_PLAYER` to a private copy of a Workbench player folder first.

| Command | Result |
| --- | --- |
| `python atlas.py measure OUT [Grid ...]` | runs the native World headless; writes counts, ticks and verdicts |
| `python atlas.py check OUT [Grid ...] [--workers N]` | reruns and compares with `baseline/`; use before and after a tuning change |
| `python atlas.py shift MEASURED [Grid ...]` | the same grids at other canvas positions (3, or 9 for grids 4 and 5) |
| `python build.py MEASURED ATLAS` | saves, launchers, guide data and the index and coverage files |
| `python verify.py ATLAS OUT [Grid ... or ui]` | plays the built saves in the real Workbench and compares cells |
| `python quality.py run OUT Fire,React [--shifts N]` | measures the tuning benches; `quality/` holds the before and after |
| `python ledger.py ATLAS_OUT` | where a build changes an Atlas verdict |
| `python build_quality.py OUT BEFORE.json AFTER.json` | the playable evaluator; `verify_quality.py` plays it |
| `python recipes.py` | regenerates the Creative reaction recipes |

At most three players run at once across all of these commands (Windows only).

Drawings are in `grid_*.py`, authoring notes in `notes.py`, generated tables in `index/`.
Baseline source: `e5b4795ceb178714fa6cc25f18474eb4e433c878`.

The [reaction quality pass](../../docs/operations/reaction-quality.md) explains the tuning benches.
