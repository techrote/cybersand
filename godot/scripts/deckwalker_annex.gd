extends RefCounted

# A small patch on Greenglass. All of this compiles to ordinary authoring
# data. No map script remains in the running World.
const Start = preload("res://scripts/deckwalker_start.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Equipment = preload("res://scripts/workbench_liquid_equipment.gd")


static func changes() -> Dictionary:
	return {"version":1,"id":"deckwalker","based_on":"greenglass",
		"title":"Deckwalker · Annex shift","about":"P to play · Deckwalker for start, kit and controls",
		"view":[1170,368,320,180],
		"stamps":[
			# Open both cross passages. Their old ribs stay visible out front.
			[1370,444,62,38,0],[1370,482,62,4,58],
			[1366,515,52,41,0],[1366,556,51,6,62],
			[1416,478,16,4,0],[1357,558,9,12,62],[1348,565,9,5,62],
			# The shutter is an ordinary valve, with a bypass below the floor.
			[1400,444,1,38,58],[1444,466,9,16,13],[1453,476,7,6,13],
			[1502,462,4,20,62],[1506,469,21,13,3],[1527,462,4,20,62],
			[1500,462,8,2,268],[1525,462,8,2,268],
			# Copper terminal on the service level, with a gap for a spark.
			[1298,563,12,7,28],[1308,558,2,5,28]]}


static func dress(map: Dictionary) -> void:
	map.actors = [{"model":"acrobat","x":1310,"y":468},{"model":"cw_pure","x":1345,"y":468}]
	map.deckwalker = Start.fresh(1)
	map.equipment = Equipment.empty_config()
	map.equipment.valves = [[1400,444,1,38]]
	map.equipment.nozzle = [1483,471,-53.0,2.5,3]
	map.equipment.drain = [1507,478,19,4,4]
	map.equipment.pump = true
	map.equipment.supply = 256
	map.route = [{"label":"Service shutter","actor":1,"region":[1399,444,5,38],"action":"operate","target":0},
		{"label":"Catch basin","actor":0,"region":[1468,430,63,52],"action":"checkpoint","target":0}]
	var doc := Structures.fresh()
	# Isolate the new lintels. The two suspended galleries above can still
	# fail independently when their original hangers break.
	doc.regions = [{"id":"west-pier","box":[1236,429,14,12],"fixed":true},
		{"id":"west-head","box":[1385,426,14,15],"fixed":true},
		{"id":"east-head","box":[1402,426,14,15],"fixed":true}]
	doc.joins = [{"id":"west-pin","a":[1249,440],"b":[1249,441],"ma":62,"mb":62},
		{"id":"service-pin","a":[1385,440],"b":[1385,441],"ma":62,"mb":62}]
	doc.foreground = [
		{"id":"west-shelf","box":[1250,460,49,3],"material":62,"physical":true,"joins":["west-pin"],"traversal":"drop"},
		{"id":"gantry","box":[1328,439,56,3],"material":62,"physical":true,"joins":["service-pin"],"traversal":"drop"},
		{"id":"west-rise","box":[1262,379,6,81],"material":268,"physical":false,"joins":[],"traversal":"ladder"},
		{"id":"west-lift","box":[1268,463,6,107],"material":268,"physical":false,"joins":[],"traversal":"ladder"},
		{"id":"upper-landing","box":[1268,392,10,2],"material":62,"physical":false,"joins":[],"traversal":"deck"},
		{"id":"service-rise","box":[1332,538,6,122],"material":268,"physical":false,"joins":[],"traversal":"ladder"},
		{"id":"bypass","box":[1332,535,55,3],"material":62,"physical":false,"joins":[],"traversal":"drop"},
		{"id":"bridge-rail","box":[1382,469,16,3],"material":268,"physical":false,"joins":[]},
		{"id":"bridge-stanchion","box":[1385,444,4,25],"material":62,"physical":false,"joins":[]},
		{"id":"east-stanchion","box":[1410,444,4,38],"material":62,"physical":false,"joins":[]}]
	map.structures = doc
