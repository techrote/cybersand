extends RefCounted

# Ordinary authored materials and one pilotable machine. No driver, scripted
# opening or refill. Only the timber separates the Water from the lower bay.
const Setup = preload("res://scripts/workbench_setup.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const ID := "timber-spillway"
const LABEL := "Timber spillway · Amphibian"
const HELP := "Share actor space, Enable, play briefly and pause. Inspect the Wood under the upper Water tank at (232, 212), then Split selected. Resume to flood the bay. Pilot Amphibian with A/D. For corrosion, paint Acid over the small Wood block in the left tray."
const WALL := 1
const PILOT := "pixeltank_amphibian_virtual"
const TARGET := Vector2i(232,212)
const TRAY := Rect2i(114,236,20,7)
const FLOOR_BEAM := Rect2i(188,210,88,4)
const STORE := Rect2i(204,172,56,20)
const CATCH := Rect2i(172,226,216,112)
const VIEW := Rect2i(80,150,352,198)

static func build(policy: Variant) -> Dictionary:
	var doc := Setup.fresh(PackedInt32Array(policy),Vector2i(512,512))
	doc.material = Setup.ACID
	doc.brush = 2
	doc.pixelboats = Config.defaults("flotation")
	# A one-cell drop seats the unanchored timber on opposing Wall shelves.
	# The narrower Water charge falls as timber takes its seat. No driver
	# or auxiliary liquid source fills the reservoir after admission.
	doc.edits = [
		# Both shelves and the Acid tray must reach the foundation. A
		# detached Wall is a free component under the current owner.
		[0,338,512,10,WALL],[164,215,8,123,WALL],[388,215,8,123,WALL],
		[172,314,44,24,WALL],[216,318,28,20,WALL],[244,322,24,16,WALL],
		[268,326,16,12,WALL],[284,330,12,8,WALL],[296,334,12,4,WALL],
		[172,215,24,6,WALL],[268,215,120,6,WALL],[292,221,8,56,WALL],
		[172,221,14,4,WALL],[278,221,14,4,WALL],
		[188,178,4,32,Setup.WOOD],[272,178,4,32,Setup.WOOD],
		[FLOOR_BEAM.position.x,FLOOR_BEAM.position.y,FLOOR_BEAM.size.x,FLOOR_BEAM.size.y,Setup.WOOD],
		[STORE.position.x,STORE.position.y,STORE.size.x,STORE.size.y,Setup.WATER],
		# A dry, isolated corrosion tray leaves the Water ledger independent.
		[100,250,64,7,WALL],[100,221,4,29,WALL],[144,221,4,29,WALL],
		[106,243,36,6,Setup.WOOD]]
	doc.actors.append(Setup.instance(PILOT,1,Vector2(338,282)))
	doc.next_id = 2
	doc.selected = 1
	return doc
