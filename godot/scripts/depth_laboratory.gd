extends RefCounted
## A small start for judging depth, light and air. Five bays, left to right, and a shaft:
##   Twins     one pillar three times over: in Play, on the dressing, on the wall. Only the first stops a walker.
##   Catalogue solids from both ends of the material list, a pane, and loose and liquid matter that stops nobody.
##   Gallery   a one-way deck and a ladder in front, and a slab on one orange hanger before a lit wall.
##   Machines  a line of housings with light behind them, and a turning fan in a hard beam.
##   Shaft     open behind, four layers deep, in its own colder air.
## Ordinary editable cells, layers, lights and structures. Nothing here ticks or draws.
const Kit = preload("res://scripts/cableworks_map.gd")
const Light = preload("res://scripts/light_fixtures.gd")
const Start = preload("res://scripts/deckwalker_start.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const EXTENT := Vector2i(1024,512)
const FLOOR := 430
const STEEL := 62
const SKIN := 58 | (1 << 16)
const CONCRETE := 58
const PLATE := 268
const GRATE := 274
const AMBER := 79
const CYAN := 77
const WHITE := 80
const TWIN := [[86,332,26,98],[150,332,26,98],[214,332,26,98]]     # the same pillar in Play, dressing and wall
# x, width, height, material. Numbers below and above 255; the last four stop nobody.
const STEPS := [[292,26,14,38],[322,26,26,131],[352,26,38,324],[382,26,38,310],[412,26,26,302],[442,22,12,2],[468,20,16,203]]
const DECK := [522,352,70,4]
const LADDER := [596,352,6,78]
const SLAB := [560,186,112,18]
const HANGER := [612,28,8,158]
const PIN := [612,112,8,12]


static func _room(kit: RefCounted, x: int, y: int, w: int, h: int, skin: int, trim: int) -> void:
	kit.rear(x,y,w,h,skin,"effects")
	for at: int in range(x,x+w,48): kit.rear(at,y,3,h,trim,"effects")
	for at: int in range(y,y+h,54): kit.rear(x,at,w,2,trim,"effects")


static func _housing(kit: RefCounted, x: int, w: int, h: int, plane: String) -> void:
	var top := FLOOR-h
	kit.rear(x,top+8,w,h-8,STEEL | (44 << 16),plane)
	kit.rear(x+4,top,w-8,8,PLATE,plane)
	kit.rear(x+6,top+16,w-12,10,GRATE,plane)
	kit.rear(x+6,top+h/2,w-12,4,STEEL | (7 << 16),plane)
	kit.rear(x+w/2-3,top-20,6,20,28,plane)


static func map() -> Dictionary:
	var kit := Kit.new(EXTENT)
	# The hull. Everything that can hold a walker is Play or a front deck, and nothing else is.
	kit.play(0,0,EXTENT.x,28,CONCRETE)
	kit.play(0,FLOOR,EXTENT.x,EXTENT.y-FLOOR,CONCRETE)
	kit.play(0,0,20,EXTENT.y,CONCRETE)
	kit.play(1004,0,20,EXTENT.y,CONCRETE)
	kit.play(20,FLOOR,984,6,STEEL,44)
	for x: int in [256,504,716]:
		kit.play(x,28,12,206,STEEL,45)
		kit.play(x-8,226,28,8,STEEL,44)
	# Twins.
	_room(kit,20,28,236,402,SKIN,28)
	kit.play(TWIN[0][0],TWIN[0][1],TWIN[0][2],TWIN[0][3],STEEL,121)
	kit.rear(TWIN[1][0],TWIN[1][1],TWIN[1][2],TWIN[1][3],STEEL | (121 << 16))
	kit.rear(TWIN[2][0],TWIN[2][1],TWIN[2][2],TWIN[2][3],STEEL | (121 << 16),"effects")
	kit.play(40,232,150,8,STEEL,44)
	for x: int in range(48,188,20): kit.rear(x,214,2,18,28)
	kit.rear(40,214,150,2,28)
	# Catalogue.
	_room(kit,268,28,236,402,STEEL | (120 << 16),PLATE)
	for step: Array in STEPS: kit.play(step[0],FLOOR-step[2],step[1],step[2],step[3])
	kit.play(284,300,64,7,STEEL,44)
	kit.rear(276,120,220,8,28)
	kit.rear(276,140,220,5,PLATE)
	for x: int in [300,360,430]: kit.rear(x,120,7,310,28)
	kit.rear(376,196,58,44,STEEL | (7 << 16))
	kit.rear(382,202,46,22,CYAN)
	# Gallery.
	_room(kit,516,28,200,402,SKIN,PLATE)
	kit.play(HANGER[0],HANGER[1],HANGER[2],HANGER[3],STEEL,45)
	kit.play(PIN[0],PIN[1],PIN[2],PIN[3],74)
	kit.play(SLAB[0],SLAB[1],SLAB[2],SLAB[3],STEEL,44)
	kit.play(640,372,76,8,STEEL,44)
	kit.play(700,372,8,58,STEEL,45)
	kit.rear(540,232,150,6,28)
	for x: int in range(548,690,28): kit.rear(x,238,4,86,PLATE)
	kit.rear(536,324,160,10,STEEL | (121 << 16))
	kit.rear(552,262,120,3,WHITE)
	# Machines, dark against what shines behind them.
	_room(kit,728,28,142,402,CONCRETE,28)
	_housing(kit,736,36,96,"scripted")
	_housing(kit,780,30,132,"scripted")
	_housing(kit,818,42,78,"scripted")
	kit.play(744,250,112,8,STEEL,44)
	kit.play(756,258,6,40,STEEL,45)
	kit.play(838,258,6,40,STEEL,45)
	kit.play(752,298,96,7,STEEL,45)
	kit.rear(748,296,108,3,AMBER,"scripted")
	kit.rear(734,330,120,3,AMBER,"scripted")
	# Shaft. No wall: the far layer and the sky show.
	kit.play(870,28,10,300,STEEL,45)
	kit.play(870,328,46,8,STEEL,44)
	kit.play(962,250,42,8,STEEL,44)
	kit.play(962,120,42,8,STEEL,44)
	kit.rear(880,176,124,7,28)
	kit.rear(880,372,124,5,PLATE)
	kit.rear(926,28,9,402,28)
	for x: int in [892,966]: kit.rear(x,28,12,402,STEEL | (44 << 16),"effects")
	for y: int in range(60,420,70): kit.rear(880,y,124,6,STEEL | (44 << 16),"effects")
	for row: Array in [[880,90,30,340],[914,150,26,280],[946,60,34,370],[984,200,20,230]]:
		kit.rear(row[0],row[1],row[2],row[3],CONCRETE,"background")
		for y: int in range(row[1]+8,FLOOR-10,18): kit.rear(row[0]+4,y,row[2]-9,3,AMBER if y%4 == 0 else WHITE,"background")
	var map_ := kit.start("depth-lab","Depth Laboratory",Vector2(52,FLOOR-14),"acrobat")
	map_.about = "Five bays of things that look alike and are not. The Lighting panel has the looks. Blast the orange hanger at 612,118 with radius 8."
	map_.view = [0,182,480,270]
	map_.parallax = 0.35
	map_.fog = 0.0
	map_.depths = {"effects":0.16,"background":0.7}
	map_.rides = []
	map_.deckwalker = Start.fresh(1)
	map_.deckwalker.health = 0
	map_.deckwalker.hud = false
	map_.structures = Structures.fresh()
	map_.structures.regions = [{"id":"roof","box":[0,0,1024,28],"fixed":true},{"id":"ground","box":[0,FLOOR,1024,EXTENT.y-FLOOR],"fixed":true},
		{"id":"west","box":[0,0,20,512],"fixed":true},{"id":"east","box":[1004,0,20,512],"fixed":true}]
	map_.structures.foreground = [{"id":"gallery","box":DECK,"material":STEEL,"physical":false,"joins":[],"traversal":"drop"},
		{"id":"rise","box":LADDER,"material":PLATE,"physical":false,"joins":[],"traversal":"ladder"}]
	map_.lights = _lights()
	map_.lighting = {"relief":1.0,"light":1.0,"shadow":0.9,"ambient":0.42,"mirror":0.8,"foliage":0.8,"surface":1.0,"bloom":0.3,"haze":0.0,"shafts":0.0}
	map_.air = {"version":1,"preset":"industrial","values":{},"zones":[
		{"box":[504,28,224,402],"edge":70.0,"preset":"containment","values":{}},
		{"box":[728,28,142,402],"edge":50.0,"preset":"steam","values":{}},
		{"box":[870,28,134,402],"edge":50.0,"preset":"recess","values":{}}]}
	map_.inspection_views = [[10,182,480,270],[250,182,480,270],[430,60,480,270],[620,180,400,225],[700,40,324,182]]
	return map_


static func _lights() -> Array:
	var out := []
	for row: Array in [
		["Twins key","spot",64,250,"ffcf96",62.0,64.0,250.0,2.2,0.35,"none"],
		["High slot","projector",30,60,"9fd8ff",38.0,30.0,420.0,2.0,0.12,"bars"],
		["Catalogue lamp","spot",330,312,"ffd9a0",96.0,110.0,150.0,1.7,0.5,"none"],
		["Catalogue cold","strip",452,150,"a9e6ff",100.0,120.0,300.0,1.5,0.6,"none"],
		["Gallery backlight","projector",524,214,"73e6ff",24.0,44.0,330.0,2.4,0.15,"none"],
		["Gallery down","spot",690,40,"ffbf7a",118.0,42.0,420.0,2.3,0.25,"none"],
		["Fan","projector",862,62,"ff9a5c",132.0,46.0,460.0,2.8,0.1,"fan"],
		["Shaft sky","projector",940,34,"8fb4ff",94.0,50.0,420.0,2.6,0.2,"grid"]]:
		var lamp := Light.fresh(row[1],Vector2(row[2],row[3]))
		lamp.merge({"name":row[0],"colour":row[4],"aim":row[5],"spread":row[6],"reach":row[7],"strength":row[8],"soft":row[9],"pattern":row[10],"length":44.0,"drift":0.25 if row[10] == "fan" else 0.0},true)
		out.append(lamp)
	return out
