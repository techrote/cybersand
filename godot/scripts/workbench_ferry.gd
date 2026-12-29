extends RefCounted

# A normal editable authored start. The road, piles, piers and channel are
# native materials. Both actors come from the existing Workbench catalogue.
const Setup = preload("res://scripts/workbench_setup.gd")
const Sea = preload("res://scripts/pixelboats_config.gd")
const PLATFORM := "pixelboat_platform"
const SCOUT := "pixeltank_scout_virtual"
const EXTENT := Vector2i(512,512)
const WATERLINE := 288
const PIER_END := 219
const PLANK_Y := 277
const BERTH := Vector2(269,273)
const START := Vector2(151,258)


static func build(policy: Variant) -> Dictionary:
	var start := Setup.fresh(PackedInt32Array(policy),EXTENT)
	start.material = Setup.WOOD
	start.brush = 3
	start.pixelboats = Sea.defaults("flotation")
	var e: Array = start.edits
	e.append([0,384,512,128,Setup.WALL])
	e.append([0,PLANK_Y,104,384-PLANK_Y,Setup.WALL])
	e.append([504,248,8,136,Setup.WALL])
	e.append([104,WATERLINE,400,384-WATERLINE,Setup.WATER])
	# The overhang clears the drogue below deck level. The Scout has to
	# bridge open space before any roller can bear on the free stern.
	e.append([104,PLANK_Y,PIER_END-104,4,Setup.WOOD])
	e.append([435,PLANK_Y,69,4,Setup.WOOD])
	for x: int in [112,144,176,202,445,475,495]:
		e.append([x,PLANK_Y+4,4,384-PLANK_Y-4,Setup.WOOD])
		e.append([x-3,PLANK_Y+4,10,5,Setup.WALL])
	# Two tide gauges and the roof of a small loading shed.
	for x: int in [91,493]:
		e.append([x,229,3,PLANK_Y-229,Setup.WOOD])
		for y: int in range(232,275,8): e.append([x,y,3,3,Setup.WALL])
	e.append([20,242,5,35,Setup.WOOD])
	e.append([69,242,5,35,Setup.WOOD])
	e.append([13,237,68,5,Setup.WALL])
	e.append([19,231,56,6,Setup.WOOD])
	e.append([28,226,38,5,Setup.WOOD])
	var platform := Setup.instance(PLATFORM,1,BERTH)
	platform.control.source = "passive"
	platform.options.hydromechanics = {"density":0.028,"drag":1.0,"slam":1.0}
	platform.options.flotation_damping = 0.6
	platform.options.flotation_pitch_damping = 0.5
	start.actors.append(platform)
	start.actors.append(Setup.instance(SCOUT,2,START))
	start.selected = 2
	start.next_id = 3
	return start
