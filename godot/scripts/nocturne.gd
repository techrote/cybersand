extends RefCounted
## One building, two nights. Every cell, layer and collider is the same in both; only the lamps and the air differ.
##   night-works    nearly nothing is lit. A lamp at the end of a corridor, a shaft, a bench. The dark is the absence of light.
##   night-garden   the same hall in flower: living light, a moon through the roof, lanterns, coloured bounce.
## A door hangs between corridor and hall on one amber pin, so light can be let through by opening it.
const Kit = preload("res://scripts/cableworks_map.gd")
const Light = preload("res://scripts/light_fixtures.gd")
const Start = preload("res://scripts/deckwalker_start.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const EXTENT := Vector2i(1024,512)
const FLOOR := 440
const STEEL := 62
const CONCRETE := 58
const SKIN := 58 | (1 << 16)
const PLATE := 268
const DOOR := [430,376,8,62]
const PIN := [432,366,4,10]
const CRATE := [934,408,24,32]
const AMBER := 79
const WHITE := 80
const MAGENTA := 78
const BLOOM := 185
const PRISM := 183
const CORAL := 154
const FUNGUS := 181
const WEAVE := 184
const LATTICE := 172
const VINE := 193


static func _wall(kit: RefCounted, x: int, y: int, w: int, h: int, skin: int) -> void:
	kit.rear(x,y,w,h,skin,"effects")
	for at: int in range(x+10,x+w-3,56): kit.rear(at,y,4,h,STEEL | (45 << 16),"effects")
	for at: int in range(y+30,y+h-3,64): kit.rear(x,at,w,3,STEEL | (45 << 16),"effects")


static func _plant(kit: RefCounted, x: int, base: int, tall: int, leaf: int, flower: int, lean: int) -> void:
	for i: int in tall/6: kit.rear(x+lean*i*i/60,base-6*(i+1),3,6,LATTICE)
	var top := Vector2i(x+lean*(tall/6)*(tall/6)/60,base-tall)
	# A crown of small leaves, thin enough for light to come through, with a few lit flowers hanging under it.
	for k: int in 46:
		var turn := float(k)*2.39996
		var out_ := sqrt(float(k)/46.0)
		var at := top+Vector2i(int(cos(turn)*out_*19.0),int(sin(turn)*out_*11.0)-3+absi(int(cos(turn)*out_*4.0)))
		kit.rear(at.x,at.y,2+k%3,1+k%2,leaf if k%4 else LATTICE)
		if k%9 == 4: kit.rear(at.x,at.y+2,2,3,flower)


static func _fern(kit: RefCounted, x: int, base: int, kind: int) -> void:
	for k: int in 7:
		var h: int = [7,13,18,22,17,12,6][k]
		kit.rear(x+k*4,base-h,3,h,kind if k%3 else WEAVE)


static func map(garden: bool) -> Dictionary:
	var kit := Kit.new(EXTENT)
	kit.play(0,0,EXTENT.x,28,CONCRETE)
	kit.play(0,FLOOR,EXTENT.x,EXTENT.y-FLOOR,CONCRETE)
	kit.play(0,0,20,EXTENT.y,CONCRETE)
	kit.play(1004,0,20,EXTENT.y,CONCRETE)
	kit.play(20,FLOOR,984,5,STEEL,44)
	# The roof light: panes in the slab, and a way up to the sky.
	kit.play(570,0,120,28,0)
	# Three panes, three colours: what falls through each is the colour of its glass.
	kit.play(572,16,36,5,55)
	kit.play(612,16,36,5,35)
	kit.play(652,16,36,5,71)
	for x: int in [568,608,648,688]: kit.play(x,0,4,28,STEEL,45)
	# Corridor below, store above.
	kit.play(20,318,411,12,STEEL,44)
	kit.play(428,28,12,338,STEEL,45)
	# A slot in the floor takes the door when it is let go.
	kit.play(428,FLOOR,12,66,0)
	kit.play(428,196,12,64,71)
	kit.play(PIN[0],PIN[1],PIN[2],PIN[3],74)
	kit.play(DOOR[0],DOOR[1],DOOR[2],DOOR[3],STEEL,121)
	for x: int in [120,210,300]: kit.play(x,330,8,20,STEEL,45)
	kit.play(150,222,120,7,STEEL,44)
	kit.play(330,262,12,56,STEEL,45)
	# The hall.
	kit.play(800,28,12,340,STEEL,45)
	kit.play(552,412,8,28,STEEL,44)
	kit.play(700,412,8,28,STEEL,44)
	kit.play(560,420,140,20,3)
	kit.play(470,330,66,7,STEEL,44)
	kit.play(716,290,84,7,STEEL,44)
	kit.play(440,190,54,7,STEEL,44)
	# Shaft and workshop.
	kit.play(880,28,12,350,STEEL,45)
	kit.play(812,150,38,7,STEEL,44)
	kit.play(842,250,38,7,STEEL,44)
	kit.play(812,345,34,7,STEEL,44)
	kit.play(892,300,70,7,STEEL,44)
	kit.play(CRATE[0],CRATE[1],CRATE[2],CRATE[3],STEEL,121)
	# Behind.
	_wall(kit,20,330,408,110,SKIN)
	_wall(kit,20,28,408,290,CONCRETE)
	_wall(kit,440,28,130,412,SKIN)
	_wall(kit,690,28,110,412,SKIN)
	_wall(kit,570,150,120,290,CONCRETE)
	_wall(kit,812,28,68,412,CONCRETE)
	_wall(kit,892,28,112,412,SKIN)
	for x: int in [52,397]: kit.rear(x,332,8,108,28)
	kit.rear(20,342,408,5,28)
	kit.rear(20,350,408,2,PLATE)
	for x: int in range(60,420,90): kit.rear(x,374,34,40,STEEL | (44 << 16))
	for x: int in range(46,400,70): kit.rear(x,254,46,64,STEEL | (7 << 16))
	for x: int in range(50,400,70): kit.rear(x,262,38,3,PLATE)
	kit.rear(440,150,360,5,28)
	kit.rear(820,28,5,412,28)
	kit.rear(866,28,5,412,28)
	kit.rear(900,396,66,6,PLATE)
	kit.rear(904,402,5,38,28)
	kit.rear(958,402,5,38,28)
	kit.rear(970,330,26,110,STEEL | (44 << 16))
	# What grows. Scenery, so it neither spreads nor blocks; it does shine, by as much as the air's living light allows.
	_plant(kit,470,FLOOR,96,WEAVE,BLOOM,1)
	_plant(kit,520,FLOOR,58,LATTICE,PRISM,-1)
	_plant(kit,736,FLOOR,112,WEAVE,BLOOM,-1)
	_plant(kit,776,FLOOR,70,LATTICE,CORAL,-1)
	_plant(kit,500,330,50,WEAVE,PRISM,1)
	_plant(kit,760,290,62,WEAVE,BLOOM,-1)
	for row: Array in [[446,FUNGUS],[536,PRISM],[712,CORAL],[748,FUNGUS],[574,BLOOM],[662,PRISM]]: _fern(kit,row[0],FLOOR if row[0] != 574 and row[0] != 662 else FLOOR-4,row[1])
	for x: int in range(446,566,13): kit.rear(x,155,2,22+x*7%34,VINE)
	for x: int in range(696,798,11): kit.rear(x,155,2,20+x*5%46,VINE)
	for x: int in range(452,800,39): kit.rear(x,176+x*3%30,4,4,BLOOM)
	# Small fixed lamps: a few cells each, and long where a tube is long.
	kit.rear(23,428,4,7,WHITE)
	kit.rear(66,246,7,3,AMBER)
	kit.rear(908,384,26,2,AMBER)
	kit.rear(848,338,3,14,MAGENTA)
	kit.play(976,322,14,4,AMBER)
	# Far off, a town.
	for row: Array in [[566,70,24,80],[596,40,30,110],[634,84,20,66],[660,54,26,96]]:
		kit.rear(row[0],row[1],row[2],row[3],CONCRETE,"background")
		for y: int in range(row[1]+6,146,12): kit.rear(row[0]+5+y%7,y,3,2,AMBER if y%3 else WHITE,"background")
	var id := "night-garden" if garden else "night-works"
	var out := kit.start(id,"Night Garden" if garden else "Night Works",Vector2(56,FLOOR-14),"acrobat")
	out.about = "The same building as %s. Blast the amber pin at 434,370 with radius 5 to open the door. The Lighting panel has the looks and the light views." % ("Night Works" if garden else "Night Garden")
	out.view = [200,182,480,270]
	out.parallax = 0.3
	out.fog = 0.0
	out.depths = {"effects":0.14,"background":0.7}
	out.rides = []
	# Something else lives here. In the dark it is a shape before a light, and its shadow comes first.
	out.actors.append({"model":"scrabbler","x":524.0,"y":float(FLOOR-12)})
	out.deckwalker = Start.fresh(1)
	out.deckwalker.health = 0
	out.deckwalker.hud = false
	out.structures = Structures.fresh()
	out.structures.regions = [{"id":"roof","box":[0,0,1024,28],"fixed":true},{"id":"ground","box":[0,FLOOR,1024,EXTENT.y-FLOOR],"fixed":true},
		{"id":"west","box":[0,0,20,512],"fixed":true},{"id":"east","box":[1004,0,20,512],"fixed":true}]
	out.lighting = {"relief":1.0,"light":1.0,"shadow":1.0,"ambient":0.5,"mirror":0.9,"foliage":1.0,"surface":1.0,"bloom":0.12,"haze":0.0,"shafts":0.0,"exposure":1.0}
	out.lights = _lights(garden)
	out.air = CyberAirPresets.fresh("garden" if garden else "night")
	out.inspection_views = [[10,200,480,270],[200,182,480,270],[430,180,480,270],[540,20,480,270],[700,170,324,182]]
	return out


static func _lights(garden: bool) -> Array:
	var rows := [
		["Corridor lamp","spot",27,432,"ffd6a0",-9.0,30.0,820.0,2.6,0.10,0.25,"none"],
		["Shaft","projector",846,34,"9cc8ff",92.0,34.0,460.0,2.4,0.08,0.6,"none"],
		["Bench","spot",921,388,"ffb867",98.0,96.0,90.0,1.9,0.3,0.9,"none"]]
	if garden: rows = [
		["Moon","key",630,20,"b4ccff",80.0,50.0,360.0,1.1,0.22,0.0,"none"],
		["Lantern west","spot",500,212,"ffbd78",90.0,150.0,170.0,0.9,0.8,0.8,"none"],
		["Lantern east","spot",754,312,"ff9fd0",92.0,140.0,140.0,0.8,0.8,0.8,"none"],
		["Pond","strip",630,404,"6ff0e0",270.0,160.0,200.0,0.75,0.9,0.7,"caustic"],
		["Corridor glow","strip",230,338,"8fd0ff",90.0,150.0,150.0,0.55,0.9,0.8,"none"],
		["Shaft","projector",846,34,"b9a6ff",92.0,42.0,460.0,1.2,0.5,0.6,"none"]]
	var out := []
	for row: Array in rows:
		var lamp := Light.fresh(row[1],Vector2(row[2],row[3]))
		lamp.merge({"name":row[0],"colour":row[4],"aim":row[5],"spread":row[6],"reach":row[7],"strength":row[8],"soft":row[9],"falloff":row[10],"pattern":row[11],"length":60.0,"drift":0.3 if row[11] == "caustic" else 0.0},true)
		out.append(lamp)
	return out
