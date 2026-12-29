extends RefCounted

## Lockflight is a normal authored level. The load, the only flood source and
## the sill are real materials. No startup forces, animation or refill.
const Setup = preload("res://scripts/workbench_setup.gd")
const Sill = preload("res://scripts/workbench_breach.gd")
const Deck = preload("res://scripts/workbench_air_deck.gd")
const WALL := 1
const NAME := "Lockflight · Break the dam"
const HELP := "Drive → Share Structures. P to land. Pause, Pick shard on the timber under the arrow and Split. P then W to ferry Wisp. At each pause switch pilot. Drive #1 with D, launch #3 with W."
const VIEW := Rect2i(56,74,712,396)
const PORT := Rect2i(267,310,481,114)
const BERTH := Vector2i(530,341)

static func build(policy: PackedInt32Array) -> Dictionary:
	var air := Deck.build(policy)
	if air.is_empty(): return {}
	var doc := Sill.build(air.liquid_policy)
	doc.extent = [768,512]
	doc.rule_radius = air.rule_radius
	var terrain: Array = []
	for row: Array in doc.edits:
		if row[0]==0 and row[1]==338: continue
		if row[0]>=172 and row[1]>=314: continue
		if row[0]==388 and row[1]==215: continue
		terrain.append(row)
	# The eastern shelf hangs from a return over the reservoir. Only the
	# sill rests loose, and the Amphibian can exit beneath the shelf.
	terrain.append_array([
		[0,338,267,10,WALL],[164,144,8,71,WALL],[172,144,224,8,WALL],[388,152,8,89,WALL],
		[172,302,30,36,WALL],[202,306,10,32,WALL],[212,310,10,28,WALL],
		[222,314,10,24,WALL],[232,318,10,20,WALL],[242,322,10,16,WALL],
		[252,326,10,12,WALL],[262,330,5,8,WALL],[259,348,8,88,WALL],
		[292,277,8,31,WALL],[300,300,90,8,WALL],[390,300,14,10,WALL],[404,304,10,8,WALL],
		[267,424,481,12,WALL],[748,292,12,144,WALL],
		[267,BERTH.y,481,424-BERTH.y,Setup.WATER]])
	_dress(terrain)
	doc.edits = terrain
	for i: int in 2:
		var actor: Dictionary = air.actors[i].duplicate(true)
		actor.id = i+2
		actor.spawn = [BERTH.x+10*i,BERTH.y-4-80*i]
		doc.actors.append(actor)
	doc.next_id = 4
	doc.selected = 3
	doc.route_events = [
		{"label":"Wisp on deck","actor":3,"region":[432,279,175,94],"action":"board","target":2},
		{"label":"Ship east · W","actor":2,"region":[585,279,140,109],"action":"carry","target":3},
		{"label":"Amphibian · D","actor":1,"region":[449,314,98,89],"action":"pause","target":0},
		{"label":"Launch Wisp · W","actor":3,"region":[410,140,340,104],"action":"pause","target":0}]

	return doc


# Every strip is a real, editable native stamp. Keep the underside of the
# spillway and the entire flight lane clear of signs and ornament.
static func _dress(terrain: Array) -> void:
	const PLATE := 49
	const RUST := 65
	const PIPE := 69
	const MARK := 76
	const ICE := 77
	const LIGHT := 79
	const WHITE := 80
	const GRATE := 67
	const BRICK := 65
	terrain.append_array([
		[162,143,236,3,PLATE],[166,140,228,3,PIPE],[179,137,106,3,RUST],
		[169,152,3,58,RUST],[164,160,2,90,PIPE],[164,253,2,66,PIPE],
		[150,338,108,4,BRICK],[298,215,89,4,PLATE],[299,215,3,4,WHITE],
		[283,209,108,6,BRICK],[286,207,105,2,PIPE],[389,150,4,87,PLATE],
		[286,212,4,3,LIGHT],[292,224,2,75,RUST],[301,304,88,3,PLATE],
		[394,301,8,5,MARK],[268,427,478,6,PLATE],[269,426,475,1,PIPE],
		[751,294,9,123,RUST],[751,348,2,61,PIPE],[748,286,12,6,PLATE],
		[751,268,6,18,PIPE],[751,264,6,4,LIGHT],[748,273,14,3,MARK],
		[104,250,40,3,MARK],[100,221,4,5,ICE],[144,221,4,5,ICE],
		[217,316,8,3,MARK],[237,324,9,3,MARK],
		[173,216,20,3,MARK],[270,216,20,3,MARK]])
	# Tower, vents and an illuminated heading above the gate.
	for x: int in [180,222,264,306,348,382]:
		terrain.append_array([[x,134,7,6,PLATE],[x+1,132,5,2,ICE],[x+2,146,2,4,LIGHT]])
	for x: int in range(311,384,11):
		terrain.append_array([[x,190,7,17,GRATE],[x,190,7,2,PIPE],[x,200,7,1,ICE]])
	for x: int in [179,280]:
		terrain.append_array([[x,152,3,19,PLATE],[x-2,171,7,3,LIGHT]])
	for i: int in 5:
		terrain.append_array([[218+i*3,153+i*2,28-i*6,2,LIGHT],
			[298+i*3,151,3,28-i*5,PLATE],[366+i*3,151,3,8+i*5,PLATE]])
	for x: int in range(314,390,14):
		terrain.append([x,300,8,2,ICE])
	for x: int in range(273,732,27):
		terrain.append_array([[x,429,11,3,GRATE],[x,432,5,1,ICE]])
	for i: int in 9:
		terrain.append([754,304+i*12,3 if i%2 else 6,2,WHITE if i%2 else LIGHT])
