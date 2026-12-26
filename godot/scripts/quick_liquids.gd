extends RefCounted

## How fast true liquids fall, spread and find their level. The cell rules move
## them one cell a turn and carry no pressure: oil in one arm of a pipe never rose
## in the other. With these set they fall like the things around them, level, and
## pour from a hole the faster the deeper they stand. Settings of a running World:
## a saved map does not hold them, so whoever installs one sets them again.
## Material, cells a turn it may fall, cells it may slide, readiness to level.
const LIQUIDS := [[8,4,2,4],[12,5,6,16],[16,5,6,12],[24,5,6,16],[32,4,3,3],[33,6,8,24],[36,3,1,2],[21,4,2,6]] # Lava, acid, oil, brine, sludge, quicksilver, molten glass, slush.
const WATER := 3
## Waves live on at full height for this long after a body last moved through them, then
## die down. Undamped, a stirred tray slops about for minutes and is solved all that time.
## Only for scenes that level their Water: boats ground and refloat by the waves as they were.
const SETTLES_AFTER := 180


# Wave Flow moves its own Water and only borrows the levelling. That flattens
# waves, so only a scene that wants still, quick Water asks for it.
static func apply(world: Object, on: bool, level_water: bool = false) -> void:
	if not world.has_method(&"set_head_flow"): return
	for row: Array in LIQUIDS:
		world.set_swift_fall(row[0],row[1] if on else 0,row[2] if on else 0)
		world.set_head_flow(row[0],row[3] if on else 0)
	world.set_head_flow(WATER,16 if on and level_water else 0)
	if world.has_method(&"set_wave_settling"): world.set_wave_settling(SETTLES_AFTER if on and level_water else 0)
