extends RefCounted
## Two rooms for judging light by itself.
##   Lamps     five bays, the same bare wall, bar and pillar in each, under a point, a cone, a tube, a panel and a slanted tube.
##             What differs between the bays is the shape of the lamp and nothing else.
##   Surfaces  forty swatches on one wall between a warm tube and a cold one, with wet and dry twins, a pool and a wet floor.
## Ordinary editable cells, layers and lamps. Nothing here ticks or draws.
const Kit = preload("res://scripts/cableworks_map.gd")
const Light = preload("res://scripts/light_fixtures.gd")
const Start = preload("res://scripts/deckwalker_start.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const EXTENT := Vector2i(1024,512)
const FLOOR := 440
const STEEL := 62
const CONCRETE := 58
const BAY := 108                       # cells from one bay to the next
const LAMP_Y := 46
const ROOM := [566,28,438,412]         # of the swatches
const SWATCH := 44
const STEP := 52
const AT := [582,52]
# Eight a row. Stock, or stock with a finish in the high word.
const SWATCHES := [
	[114 | (32 << 16),62 | (33 << 16),119,53,65,62 | (121 << 16),50,323],
	[58,58 | (39 << 16),60,57,57 | (10 << 16),40 | (16 << 16),49,39],
	[63 | (43 << 16),63,322,70,98,101,63 | (124 << 16),111],
	[35,72 | (34 << 16),120,240,9,122,121,55],
	[46,81,97,18,73,47,128,130]]
const NAMES := [
	["Brushed aluminium","Rolled steel","Brass","Copper","Rusted steel","Burnt steel","Wrought iron","Condenser fin"],
	["Concrete","Tide-stained concrete","Wet asphalt","Brick","Glazed brick","Faceted granite","Slate","Sandstone"],
	["Petrol enamel","Painted steel","Enamel steel","Ceramic tile","Marble","Obsidian","Chipped paint","Terrazzo"],
	["Glass","Clear float","Glass block","Tempered pane","Ice","Quartz","Frosted glass","Stained glass"],
	["Oak","Pine","Moss","Fungus","Rubber","Thatch","Polymer","Carbon fibre"]]


static func swatch(row: int, column: int) -> Rect2: return Rect2(AT[0]+column*STEP,AT[1]+row*STEP,SWATCH,SWATCH)


static func map() -> Dictionary:
	var kit := Kit.new(EXTENT)
	kit.play(0,0,EXTENT.x,28,CONCRETE)
	kit.play(0,FLOOR,EXTENT.x,EXTENT.y-FLOOR,CONCRETE)
	kit.play(0,0,20,EXTENT.y,CONCRETE)
	kit.play(1004,0,20,EXTENT.y,CONCRETE)
	kit.play(20,FLOOR,540,5,STEEL,44)
	# Lamps. One dry, even wall behind, so that the light is all there is to see.
	kit.rear(20,28,546,412,CONCRETE,"effects")
	for i: int in 5:
		var x := 20+i*BAY
		if i > 0: kit.play(x-3,28,6,340,STEEL,45)
		kit.play(x+38,150,26,5,STEEL,44)                   # a bar hanging under the lamp
		kit.play(x+49,28,4,8,STEEL)
		kit.play(x+70,FLOOR-64,9,64,STEEL,45)              # and a pillar on the floor
	kit.play(560,28,6,340,STEEL,45)
	# Surfaces.
	kit.rear(ROOM[0],ROOM[1],ROOM[2],ROOM[3],STEEL | (5 << 16),"effects")
	for row: int in SWATCHES.size(): for column: int in 8:
		var box := swatch(row,column)
		kit.rear(int(box.position.x),int(box.position.y),SWATCH,SWATCH,SWATCHES[row][column],"effects")
	# Twins under the swatches. Water runs down the left half of the first from a pipe under the shelf, and across to the pool.
	kit.play(ROOM[0],316,ROOM[2]-88,5,STEEL,44)
	for row: Array in [[582,58],[686,57],[790,62 | (33 << 16)],[894,40 | (16 << 16)]]: kit.rear(row[0],324,88,86,row[1],"effects")
	# The pool and the floor beside it, polished and wet.
	kit.play(700,FLOOR,170,34,0)
	kit.play(700,FLOOR+3,170,31,3)
	kit.play(694,FLOOR,6,38,STEEL,44)
	kit.play(870,FLOOR,6,38,STEEL,44)
	kit.play(566,FLOOR,128,8,60)
	kit.play(569,FLOOR-7,5,7,STEEL,44)                     # keeps the water on this side
	kit.rear(596,316,10,12,68)
	kit.play(876,FLOOR,128,8,98)
	var out := kit.start("light-bench","Light Bench",Vector2(548,FLOOR-14),"acrobat")
	out.about = "Left: a point, a cone, a tube, a panel and a slanted tube over the same bar and pillar. Right: forty surfaces between a warm and a cold lamp. L is the torch."
	out.view = [20,170,480,270]
	out.parallax = 0.0
	out.fog = 0.0
	out.depths = {"effects":0.14,"background":0.7}
	out.rides = []
	out.deckwalker = Start.fresh(1)
	out.deckwalker.health = 0
	out.deckwalker.hud = false
	out.structures = Structures.fresh()
	out.structures.regions = [{"id":"roof","box":[0,0,1024,28],"fixed":true},{"id":"ground","box":[0,FLOOR,1024,EXTENT.y-FLOOR],"fixed":true},
		{"id":"west","box":[0,0,20,512],"fixed":true},{"id":"east","box":[1004,0,20,512],"fixed":true}]
	out.equipment = {"version":1,"valves":[],"drain":[848,466,16,4,8],"nozzle":[601,330,90.0,0.5,8],"supply":300,"pump":true,"pipe_capacity":1600,
		"links":[{"when":"wet","at":[760,456,16,4],"do":"drain"},{"when":"wet","at":[760,456,16,4],"do":"nozzle"}]}
	out.lighting = {"relief":1.0,"light":1.0,"shadow":1.0,"ambient":0.5,"mirror":0.9,"foliage":1.0,"surface":1.0,"bloom":0.1,"haze":0.0,"shafts":0.0,"exposure":1.0}
	out.lights = _lights()
	out.air = CyberAirPresets.fresh("clear")
	out.air["values"] = {CyberAirPresets.DAY:0.05,"air":0.10,"ground":0.0,"depth":0.0,"sky":0.1}
	out.inspection_views = [[20,28,546,307],[20,170,480,270],[566,28,438,246],[566,230,438,246]]
	return out


static func _lights() -> Array:
	var out := []
	for row: Array in [
		["Point","spot",{"spread":360.0,"reach":330.0,"strength":1.6,"soft":0.12,"falloff":0.8}],
		["Cone","spot",{"spread":54.0,"reach":430.0,"strength":1.6,"soft":0.12,"falloff":0.6}],
		["Tube","strip",{"length":76.0,"spread":176.0,"reach":430.0,"strength":1.6,"soft":0.12,"profile":"diffuse"}],
		["Panel","panel",{"length":76.0,"width":6.0,"spread":70.0,"reach":430.0,"strength":1.6,"soft":0.3}],
		["Slanted tube","strip",{"length":76.0,"spread":176.0,"reach":430.0,"strength":1.6,"soft":0.12,"aim":62.0,"profile":"diffuse"}]]:
		var lamp := Light.fresh(row[1],Vector2(20+out.size()*BAY+54,LAMP_Y))
		lamp.merge({"name":row[0],"colour":"fff1dc"},true)
		lamp.merge(row[2],true)
		out.append(lamp)
	for row: Array in [["Warm tube",574,0.0,"ffb066"],["Cold tube",996,180.0,"6fc4ff"]]:
		var lamp := Light.fresh("strip",Vector2(row[1],180))
		lamp.merge({"name":row[0],"aim":row[2],"colour":row[3],"length":230.0,"spread":176.0,"reach":470.0,"strength":1.5,"soft":0.15,"profile":"diffuse"},true)
		out.append(lamp)
	var moved := Light.fresh("panel",Vector2(785,40))
	moved.merge({"name":"One to move","length":60.0,"width":6.0,"spread":120.0,"reach":380.0,"strength":1.3,"soft":0.2,"colour":"f4f6ff","on":false},true)
	out.append(moved)
	# Over the twins and the pool, the length of the shelf.
	var low := Light.fresh("strip",Vector2(730,324))
	low.merge({"name":"Under the shelf","length":310.0,"spread":176.0,"reach":220.0,"strength":0.75,"soft":0.15,"colour":"ffe9cf","profile":"diffuse"},true)
	out.append(low)
	return out
