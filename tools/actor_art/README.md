# Machine art tools

Contract: [Machine art, contact and carried light](../../docs/architecture/machine-art-and-light.md).

- `brush.py` pixel brush: colour, height, polish and glow in cells, three texels each. `paint.py` every skin.
- `paint.py build` writes `godot/data/actor_art`. `paint.py sheet OUT.png [models] [scale]` assembles machines on their real parts for a quick look.
- `yard.py sheets OUT [--lit] [SET ...]` photographs the roster in one yard; `yard.py pool OUT --lit` the wet rigs; `yard.py parts OUT` records live part sizes.
- `trials.py OUT [--lit] [MODEL ...]` drives every machine through its signature move and reset. `roster.py` writes the status page.

All but `paint.py` need `REACTION_ATLAS_PLAYER`, a private Workbench player folder. Yards are written there, not into the repository.
