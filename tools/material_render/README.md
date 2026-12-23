# Material render tools

Contract: [Material light, texture and display sizing](../../docs/architecture/material-light-and-texture.md).

- `shading.py [--check]` one table for every material; generates `godot/scripts/material_shading.gd`.
- `sync_surface.py [--check]` copies the palette's look surfaces into the compute shader.
- `review.py OUT` photographs all materials and looks under mixed lamps. `tour.py OUT MAP x,y,w,h ...` photographs a map lit.
- `bench.py OUT compare|relief`, `cost.py OUT` frame times. `steady.py`, `layers.py` stability while the camera moves.
- `order.py OUT [arm] [cases]` holds a tank, a boat, a body and a craft still with lighting off, on and off: machines must not change.
- `scenes.py OUT` goes from a lit map to the graded Grey Area 51 and back by F2 and the menu, and checks the player and machines there.
- `display.gd` (run through `bench.run`) checks window modes, exact cells and picking. It opens fullscreen windows for a few seconds.
- `pyro.py OUT` sets off every set-piece at once.

They need `REACTION_ATLAS_PLAYER`.
