# Exemplar maps

Large authored maps, drawn from code and opened as ordinary Workbench starts.

- `art.py` drawing kit and file format; `props.py` set-pieces (pots, mines, curtains, dumps, hoppers, rockets, machines).
- One module a map: `kernel`, `gridlock`, `viaduct`, `reactor`, `blackout`, `boats`, `tanks`, `flyers`, `acrobat`, `overhang`, `tricks`, `updraft`, `salvage`. Each has `draw()`, `DRIVE` and `LEGS`.
- `maps.py build [names]` writes `godot/data/exemplar_maps` and follows every wire. A sense that reaches nothing prints `LOOSE`.
- `maps.py shots NAME OUT x,y,w,h` photographs; `maps.py drive NAME OUT [legs]` plays it with key presses and reports the Course. `MAP_LIT=1` uses Vulkan with the map's light. `MAP_RIDE=model` swaps the ride.
- `rides.py OUT [models]` measures what a machine can do in one yard.
- `joins.py` decks, slopes, bulkheads and flooded dips, each with its real clearance. `swatch.py OUT.png [F|B|D|P]` photographs every material on one plane.
- `annex.py OUT updraft|salvage [MODEL ...]` sends each ride round an annex and reports the gates it passed.
- `open_map.gd` is the evaluator's opener.

`maps.py shots`, `drive` and `rides.py` need `REACTION_ATLAS_PLAYER` to point at a player holding these files.
The driver never moves a body. It taps jump when it has been stuck for a second and prints `hop free` each time.
- `build_evaluator.py OUT CAPTURES` packages the committed HEAD for Windows and refuses to finish unless every script loads (`load_all.gd`).
