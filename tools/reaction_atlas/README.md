# Reaction Atlas tools

Generates and measures the CyberSand Reaction Atlas: labelled Workbench grids for material interactions.
Set `REACTION_ATLAS_PLAYER` to a private copy of a Workbench player folder first.

| Command | Result |
| --- | --- |
| `python atlas.py measure OUT [Grid ...]` | runs the native World headless and writes cell counts, ticks and verdicts |
| `python atlas.py check OUT [Grid ...] [--workers N]` | reruns and compares with `baseline/`; use it before and after a tuning change |
| `python atlas.py shift MEASURED` | the same grids at three other canvas positions, to find outcomes that depend on position |
| `python build.py MEASURED ATLAS` | saves, launchers, pocket guide data, `INDEX.md`, `INDEX.csv` |

Grids: 1A, 1B, 1C standard reactions; 2A, 2B plants; 3 smart matter; 4 mechanisms; 5 showcases.
Authoring notes are in `notes.py`. Baseline source: `e5b4795ceb178714fa6cc25f18474eb4e433c878`.
