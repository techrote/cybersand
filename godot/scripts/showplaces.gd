extends RefCounted
## Two places made to be walked through with the light in mind.
##   rainworks     Pump Nine: a flooded pumping station on a wet night. Failing tubes, a ceiling panel, a polished drum beside rusted
##                 pipe, water running down two ledges into a sump, and a shutter on one amber pin with a lit room behind it.
##   lumen-hollow  a cave that lives: pools under crystals, thin caps the light comes through, moss, and lamps that grew.
## Ordinary editable cells, layers, lamps, actors and liquid equipment. Nothing here ticks or draws.
const Kit = preload("res://scripts/cableworks_map.gd")
const Light = preload("res://scripts/light_fixtures.gd")
const Start = preload("res://scripts/deckwalker_start.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const EXTENT := Vector2i(1280,512)
const FLOOR := 440
const WATER := 3
const CONCRETE := 58
const STEEL := 62
const PAINT := 63
const RUST := 65
const PIPE := 68
const COPPER := 53
const CABLE := 74
const GLASS := 72
const PLATE := 268
const AMBER := 79
const CYAN := 77
const MAGENTA := 78
const WHITE := 80
const WET := CONCRETE | (39 << 16)
const SEAM := CONCRETE | (118 << 16)
const ROLLED := STEEL | (33 << 16)
const SHEET := 114 | (32 << 16)
const DARK := STEEL | (5 << 16)
const DOOR := [702,378,8,60]
const PIN := [704,366,4,12]
const SUMP := [470,446,180,36]


static func _ease(x: float) -> float: return x*x*(3.0-2.0*x)
static func _chance(a: int, b: int = 0) -> float: return fposmod(sin(float(a)*12.9898+float(b)*78.233)*43758.5453,1.0)
# A slow curve through points that chance picked, one every `step` cells.
static func _wave(x: float, step: float, seed: int) -> float:
	var i := floori(x/step)
	return lerpf(_chance(i,seed),_chance(i+1,seed),_ease(x/step-float(i)))*2.0-1.0


static func _disc(kit: RefCounted, cx: int, cy: int, rx: int, ry: int, value: int, plane: String = "scripted") -> void:
	var y := -ry
	while y <= ry:
		var half := int(sqrt(maxf(0.0,1.0-float(y*y)/float(ry*ry)))*rx)
		var high := 1
		while y+high <= ry and int(sqrt(maxf(0.0,1.0-float((y+high)*(y+high))/float(ry*ry)))*rx) == half: high += 1
		if half > 0: kit.rear(cx-half,cy+y,half*2,high,value,plane)
		y += high


static func _pipe(kit: RefCounted, x: int, y: int, w: int, h: int, value: int, plane: String = "scripted", collar: int = PLATE) -> void:
	kit.rear(x,y,w,h,value,plane)
	# A collar every so often, a little wider than the pipe.
	if h > w: for at: int in range(y+17,y+h-6,58): kit.rear(x-1,at,w+2,4,collar,plane)
	else: for at: int in range(x+21,x+w-6,66): kit.rear(at,y-1,4,h+2,collar,plane)


static func _wall(kit: RefCounted, x: int, y: int, w: int, h: int, skin: int, rib: int, every: Vector2i) -> void:
	kit.rear(x,y,w,h,skin,"effects")
	for at: int in range(x+every.x/2,x+w-4,every.x): kit.rear(at,y,5,h,rib,"effects")
	for at: int in range(y+every.y/2,y+h-4,every.y): kit.rear(x,at,w,3,rib,"effects")


static func _housing(kit: RefCounted, x: int, w: int, h: int, skin: int, lamp: int) -> void:
	var top := FLOOR-h
	kit.rear(x,top+6,w,h-6,skin)
	kit.rear(x+3,top,w-6,6,PLATE)
	kit.rear(x-2,FLOOR-5,w+4,5,DARK)
	kit.rear(x+5,top+13,w-10,h/3,DARK)
	for at: int in range(top+16,top+10+h/3,4): kit.rear(x+7,at,w-14,2,STEEL | (7 << 16))
	kit.rear(x+5,top+19+h/3,w-10,9,GLASS | (34 << 16))
	kit.rear(x+w-9,top+33+h/3,4,3,lamp)


static func _finish(kit: RefCounted, id: String, title: String, about: String, spawn: Vector2, view: Array) -> Dictionary:
	var out: Dictionary = kit.start(id,title,spawn,"acrobat")
	out.about = about
	out.view = view
	out.parallax = 0.28
	out.fog = 0.0
	out.depths = {"effects":0.14,"background":0.72}
	out.rides = []
	out.deckwalker = Start.fresh(1)
	out.deckwalker.health = 0
	out.deckwalker.hud = false
	out.structures = Structures.fresh()
	return out


static func _lamps(rows: Array) -> Array:
	var out := []
	for row: Array in rows:
		var lamp := Light.fresh(row[1],Vector2(row[2],row[3]))
		lamp.merge({"name":row[0],"colour":row[4],"aim":row[5]},true)
		lamp.merge(row[6],true)
		out.append(lamp)
	return out


static func rainworks() -> Dictionary:
	var kit := Kit.new(EXTENT)
	# ---- what one can stand on and walk into
	kit.play(0,FLOOR,1280,72,CONCRETE)
	kit.play(0,0,20,512,CONCRETE)
	kit.play(1260,0,20,512,CONCRETE)
	kit.play(0,0,942,28,CONCRETE)
	kit.play(20,FLOOR,450,5,CONCRETE,118)
	kit.play(650,FLOOR,50,5,STEEL,44)
	kit.play(712,FLOOR,230,5,STEEL,44)
	kit.play(942,FLOOR,318,5,60)
	for row: Array in [[74,40],[176,58],[380,46]]:            # shallow puddles worn into the floor
		kit.play(row[0],FLOOR,row[1],4,0)
		kit.play(row[0],FLOOR+1,row[1],3,WATER)
	kit.play(SUMP[0],FLOOR,SUMP[2],SUMP[3]+6,0)
	kit.play(SUMP[0],SUMP[1],SUMP[2],SUMP[3],WATER)
	kit.play(SUMP[0]-5,FLOOR,5,44,STEEL,45)
	kit.play(SUMP[0]+SUMP[2],FLOOR,5,44,STEEL,45)
	# Intake below, control room above it behind glass.
	kit.play(20,330,300,11,CONCRETE,118)
	kit.play(20,196,300,8,CONCRETE,118)
	kit.play(316,28,14,176,CONCRETE,118)
	kit.play(318,204,6,20,STEEL,45)
	kit.play(319,224,4,92,GLASS,34)
	kit.play(318,316,6,76,STEEL,45)
	for x: int in [92,188,284]: kit.play(x,341,7,14,STEEL,45)
	# Hall: gantries, and two ledges the water comes down.
	kit.play(324,304,104,6,STEEL,44)
	kit.play(420,310,6,26,STEEL,45)
	kit.play(612,150,88,7,STEEL,44)
	kit.play(692,138,8,12,STEEL,45)
	kit.play(556,234,70,7,STEEL,44)
	kit.play(619,224,7,10,STEEL,45)
	kit.play(626,300,74,6,STEEL,44)
	# The bulkhead, its shutter on the pin, and a slot for it to fall into.
	kit.play(700,28,12,338,STEEL,45)
	kit.play(700,FLOOR,12,66,0)
	kit.play(PIN[0],PIN[1],PIN[2],PIN[3],CABLE)
	kit.play(DOOR[0],DOOR[1],DOOR[2],DOOR[3],STEEL,121)
	# Substation and yard.
	kit.play(712,300,70,6,STEEL,44)
	kit.play(930,28,12,338,CONCRETE,118)
	kit.play(942,180,36,6,STEEL,44)
	kit.play(1120,330,140,6,STEEL,44)
	kit.play(1128,336,6,104,RUST)
	kit.play(1010,250,78,6,STEEL,44)
	kit.play(1046,256,5,184,RUST)
	kit.play(1060,FLOOR,58,4,0)
	kit.play(1060,FLOOR+1,58,3,WATER)
	kit.play(1172,404,62,36,RUST)
	kit.play(1186,374,44,30,PAINT,19)
	# ---- behind: walls
	_wall(kit,20,341,300,99,WET,DARK,Vector2i(64,70))
	_wall(kit,20,204,298,126,PAINT | (30 << 16),PLATE,Vector2i(74,90))
	_wall(kit,20,28,296,168,57 | (8 << 16),DARK,Vector2i(98,200))
	_wall(kit,324,28,376,412,WET,STEEL | (45 << 16),Vector2i(92,104))
	_wall(kit,712,28,218,412,SEAM,ROLLED,Vector2i(70,86))
	_wall(kit,942,60,318,380,57 | (8 << 16),RUST,Vector2i(104,96))
	# Patches where the skin has come off, and glazed tile under it.
	for row: Array in [[40,372,52,34],[226,360,60,40],[344,360,70,48],[640,330,52,60],[470,110,70,46]]: kit.rear(row[0],row[1],row[2],row[3],57 | (10 << 16),"effects")
	for row: Array in [[150,352,40,26],[520,300,46,70],[590,48,60,70]]: kit.rear(row[0],row[1],row[2],row[3],CONCRETE | (102 << 16),"effects")
	# The drum: polished, banded, with a gauge. Rusted and bright pipe side by side.
	_disc(kit,452,232,62,66,DARK)
	_disc(kit,452,232,58,62,ROLLED)
	_disc(kit,452,232,40,43,SHEET)
	_disc(kit,452,232,12,13,119 | (42 << 16))
	for k: int in 12: _disc(kit,452+int(cos(k*TAU/12.0)*49.0),232+int(sin(k*TAU/12.0)*52.0),2,2,PLATE)
	kit.rear(386,290,132,12,PAINT | (19 << 16))
	kit.rear(396,302,16,138,DARK)
	kit.rear(492,302,16,138,DARK)
	_pipe(kit,338,28,13,412,RUST)
	_pipe(kit,356,28,9,412,COPPER | (47 << 16))
	_pipe(kit,540,28,15,206,ROLLED)
	_pipe(kit,660,157,12,283,RUST)
	_pipe(kit,676,157,7,283,PIPE | (109 << 16))
	_pipe(kit,324,84,376,11,ROLLED)
	_pipe(kit,324,102,376,6,COPPER | (47 << 16))
	_pipe(kit,20,350,300,8,RUST)
	_pipe(kit,20,361,300,4,COPPER | (47 << 16))
	for x: int in range(346,690,43): kit.rear(x,112,1,14+x*7%23,CABLE)
	# Intake machines, and lockers.
	_housing(kit,36,34,52,PAINT | (124 << 16),AMBER)
	_housing(kit,128,40,62,STEEL | (120 << 16),CYAN)
	_housing(kit,238,46,56,PAINT | (19 << 16),AMBER)
	# Control room: desks and screens, seen through the glass.
	kit.rear(60,292,210,38,DARK)
	for x: int in range(68,260,32):
		kit.rear(x,262,26,24,DARK)
		kit.rear(x+2,264,22,18,GLASS | ((29 if x%3 else 28) << 16))
	kit.rear(40,210,250,4,ROLLED)
	# Substation: switchgear, insulators, bright sheet.
	for x: int in [730,772,814,856]:
		_housing(kit,x,34,104,SHEET if x%4 else PAINT | (20 << 16),CYAN)
		kit.rear(x+12,300,4,36,PLATE)
		for y: int in range(302,336,7): kit.rear(x+9,y,10,3,322)
	_pipe(kit,712,270,218,7,COPPER | (47 << 16))
	# Yard: a stack of boxes, a mast and a sign that still works.
	kit.rear(964,330,70,110,RUST)
	for x: int in range(968,1032,8): kit.rear(x,334,3,102,STEEL | (121 << 16))
	kit.rear(972,262,60,68,PAINT | (124 << 16))
	for x: int in range(976,1030,8): kit.rear(x,266,3,60,PAINT | (30 << 16))
	_pipe(kit,1216,60,9,380,RUST)
	kit.rear(1108,196,84,40,DARK)
	kit.rear(1112,200,76,32,PAINT | (43 << 16))
	# 9 in tubes, and an arrow under it
	for row: Array in [[1122,204,16,3],[1122,204,3,12],[1135,204,3,24],[1122,213,16,3],[1124,226,14,3]]: kit.rear(row[0],row[1],row[2],row[3],MAGENTA)
	for row: Array in [[1150,214,26,3],[1170,208,3,15],[1174,211,3,9],[1178,214,3,3]]: kit.rear(row[0],row[1],row[2],row[3],CYAN)
	# Far: a wet town.
	for row: Array in [[942,40,36,400],[984,110,44,330],[1034,66,30,374],[1070,150,50,290],[1126,92,38,348],[1170,130,44,310],[1218,54,42,386]]:
		kit.rear(row[0],row[1],row[2],row[3],CONCRETE,"background")
		for y: int in range(row[1]+8,420,13):
			for x: int in range(row[0]+5,row[0]+row[2]-5,8): if _chance(x,y) > 0.72: kit.rear(x,y,3,3,AMBER if _chance(y,x) > 0.35 else WHITE,"background")
	# The lamps themselves, as long as the light they give.
	kit.rear(128,345,48,2,WHITE)
	kit.rear(466,30,118,3,WHITE)
	kit.rear(334,311,86,2,AMBER)
	kit.rear(718,330,2,34,MAGENTA)
	kit.rear(636,308,56,2,CYAN)
	kit.rear(920,362,3,66,WHITE)
	kit.rear(1010,257,34,2,WHITE)
	var out := _finish(kit,"rainworks","Rainworks · Pump Nine","P to play, L is the torch. Blast the amber pin at 706,372 with radius 5: the shutter drops and the lit room shows in the water.",Vector2(52,FLOOR-14),[16,214,480,270])
	out.actors.append({"model":"scrabbler","x":604.0-20.0,"y":288.0})
	out.actors.append({"model":"stuntbuggy","x":1094.0,"y":float(FLOOR-14)})
	out.actors.append({"model":"runner","x":820.0,"y":float(FLOOR-14)})
	out.structures.regions = [{"id":"roof","box":[0,0,942,28],"fixed":true},{"id":"ground","box":[0,FLOOR,1280,72],"fixed":true},
		{"id":"west","box":[0,0,20,512],"fixed":true},{"id":"east","box":[1260,0,20,512],"fixed":true}]
	# The sump's own water goes round: out through its floor and back in over the upper ledge, for as long as there is some.
	out.equipment = {"version":1,"valves":[],"drain":[630,477,16,4,8],"nozzle":[676,132,-160.0,1.6,8],"supply":420,"pump":true,"pipe_capacity":2400,
		"links":[{"when":"wet","at":[500,456,16,4],"do":"drain"},{"when":"wet","at":[500,456,16,4],"do":"nozzle"}]}
	out.lighting = {"relief":1.0,"light":1.0,"shadow":1.0,"ambient":0.5,"mirror":1.0,"foliage":1.0,"surface":1.0,"bloom":0.22,"glow_from":0.62,"haze":0.0,"shafts":0.0,"exposure":1.0,"flash":true}
	out.air = CyberAirPresets.fresh("night")
	out.air["values"] = {CyberAirPresets.DAY:0.05,"damp":0.75,"air":0.62,"bounce":1.0,"ground":0.35,"sky":0.25,"reflect":1.15,"contact":0.8,"tint_r":0.035,"tint_g":0.06,"tint_b":0.085}
	out.air.zones = [{"box":[942,28,318,412],"edge":90.0,"preset":"night","values":{CyberAirPresets.DAY:0.12,"damp":1.0,"air":0.8,"sky":0.5,"reflect":1.2,"tint_r":0.05,"tint_g":0.08,"tint_b":0.12}},
		{"box":[20,204,298,126],"edge":24.0,"preset":"night","values":{CyberAirPresets.DAY:0.08,"damp":0.0,"air":0.3}}]
	out.lights = _lamps([
		["Failing tube","strip",152,347,"d2ecff",90.0,{"length":48.0,"spread":174.0,"reach":170.0,"strength":1.5,"soft":0.2,"profile":"diffuse","flicker":0.55}],
		["Hall panel","panel",525,34,"dfeaff",90.0,{"length":118.0,"width":4.0,"spread":128.0,"reach":430.0,"strength":0.62,"soft":0.35,"profile":"diffuse"}],
		["Gantry strip","strip",377,313,"ffb057",90.0,{"length":86.0,"spread":150.0,"reach":150.0,"strength":1.15,"soft":0.25}],
		["Ledge strip","strip",664,311,"59e8ff",90.0,{"length":56.0,"spread":160.0,"reach":140.0,"strength":1.0,"soft":0.25}],
		["Substation","panel",916,394,"e8f6ff",184.0,{"length":66.0,"width":4.0,"spread":70.0,"reach":640.0,"strength":2.3,"soft":0.15,"falloff":0.35}],
		["Substation strip","strip",822,40,"bfe0ff",90.0,{"length":120.0,"spread":150.0,"reach":300.0,"strength":0.7,"soft":0.4}],
		["Shutter","strip",719,347,"ff4f8c",0.0,{"length":34.0,"spread":170.0,"reach":80.0,"strength":0.9,"soft":0.3}],
		["Control room","panel",160,206,"ffd49a",90.0,{"length":200.0,"width":4.0,"spread":140.0,"reach":170.0,"strength":0.42,"soft":0.4}],
		["Yard strip","strip",1027,259,"ffe2b8",90.0,{"length":34.0,"spread":140.0,"reach":230.0,"strength":1.5,"soft":0.2}],
		["Far glow","key",1100,40,"7f9fd8",74.0,{"strength":0.16,"soft":0.8}]])
	out.inspection_views = [[16,214,480,270],[330,220,480,270],[560,220,480,270],[790,214,480,270],[330,20,480,270]]
	return out


# ---- the cave. Floor and roof are curves, so nothing in it is level but the water.
static func _ground(x: float) -> float:
	var y := 424.0+_wave(x,96.0,3)*17.0+_wave(x,31.0,7)*6.0+_wave(x,11.0,9)*2.2
	for basin: Array in BASINS:
		var t := clampf(1.0-absf(x-basin[0])/basin[1],0.0,1.0)
		y = lerpf(y,basin[2]+basin[3],_ease(clampf(t*1.9,0.0,1.0)))
	return clampf(y,350.0,500.0)


static func _roof(x: float) -> float:
	var y := 74.0+_wave(x,120.0,11)*34.0+_wave(x,37.0,13)*13.0+_wave(x,9.0,17)*4.0
	var well := clampf(1.0-absf(x-628.0)/58.0,0.0,1.0)
	return 0.0 if well > 0.30 else clampf(y*(1.0-well*1.6),14.0,160.0)


const BASINS := [[330.0,120.0,430.0,38.0],[812.0,150.0,436.0,44.0],[1120.0,70.0,420.0,24.0]]     # middle, half width, water line, depth
const ROCK := 40 | (17 << 16)
const MOSS := 97 | (38 << 16)


static func _crystals(kit: RefCounted, x: int, base: int, tall: int, kind: int, plane: String, seed: int) -> void:
	for k: int in 5:
		var lean := (float(k)-2.0)*0.34
		var h := int(tall*(1.0-absf(float(k)-2.0)*0.20)*(0.8+0.35*_chance(seed,k)))
		var w := 5+int(_chance(seed,k+9)*4.0)
		for i: int in range(0,h,3):
			var at := x+(k-2)*6+int(float(i)*lean)
			var wide := maxi(1,int(w*(1.0-_ease(float(i)/float(h))*0.9)))
			if plane == "play": kit.play(at-wide/2,base-i-3,wide,3,kind)
			else: kit.rear(at-wide/2,base-i-3,wide,3,kind,plane)


static func _cap(kit: RefCounted, x: int, base: int, tall: int, wide: int, skin: int, gills: int, stem: int, plane: String) -> void:
	for i: int in range(0,tall,4): kit.rear(x-2+int(sin(float(i)*0.05+x)*4.0),base-i-4,5-int(3.0*float(i)/tall),4,stem,plane)
	var top := base-tall
	var at := x+int(sin(float(tall)*0.05+x)*4.0)
	for r: int in range(0,wide/3,2):
		var half := int(sqrt(1.0-pow(float(r)/(wide/3.0),2.0))*wide*0.5)
		kit.rear(at-half,top-r,half*2,2,skin,plane)
	for k: int in range(-wide/2+2,wide/2-1,4): kit.rear(at+k,top+2,2,3+int(_chance(x,k)*4.0),gills,plane)


static func lumen_hollow() -> Dictionary:
	var kit := Kit.new(EXTENT)
	# Rock, column by column, in strips of four.
	for x: int in range(0,1280,4):
		var low := int(_ground(x+2.0))
		kit.play(x,low,4,512-low,40,17)
		kit.play(x,low,4,3+int(_chance(x,2)*3.0),97,38)
		var high := int(_roof(x+2.0))
		if high > 0: kit.play(x,0,4,high,40,17)
		if high > 0 and _chance(x,5) > 0.55: kit.play(x,high-2,4,3,97,38)
	kit.play(0,0,18,512,40,17)
	kit.play(1262,0,18,512,40,17)
	for basin: Array in BASINS:
		for x: int in range(int(basin[0]-basin[1]),int(basin[0]+basin[1]),4):
			var low := int(_ground(x+2.0))
			if low > basin[2]: kit.play(x,int(basin[2]),4,low-int(basin[2]),WATER)
	# Shelves to climb by, and crystal one can stand on.
	for row: Array in [[430,356,84],[540,312,70],[664,352,92],[930,360,86],[1010,300,78],[200,350,66],[92,300,58],[724,262,60]]:
		for x: int in range(0,row[2],4):
			var thick := int(sin(PI*float(x+2)/float(row[2]))*13.0)+4
			kit.play(row[0]+x,row[1]+int(_wave(row[0]+x,19.0,5)*2.0),4,thick,40,16)
			kit.play(row[0]+x,row[1]+int(_wave(row[0]+x,19.0,5)*2.0),4,2,97,38)
	for row: Array in [[596,int(_ground(596))+2,44,122],[1196,int(_ground(1196))+2,56,122],[978,int(_ground(978))+2,30,9]]: _crystals(kit,row[0],row[1],row[2],row[3],"play",row[0])
	# Behind: wet rock in two tones, with seams of something that shines.
	kit.rear(0,0,1280,512,ROCK,"effects")
	# Moss in cushions, thick at the top and hanging in strands below, and a few folds of bare paler rock between.
	for k: int in 34:
		var cx := int((float(k)+_chance(k,31))/34.0*1280.0)
		var cy := 96+int(_chance(k,32)*270.0)
		var wide := 26+int(_chance(k,33)*52.0)
		var skin: int = [97 | (38 << 16),97 | (22 << 16),177,216][k%4]
		if k%5 == 2: skin = 40 | (16 << 16)
		for x: int in range(-wide,wide,3):
			var lift := sqrt(maxf(0.0,1.0-pow(float(x)/wide,2.0)))
			var top := cy-int(lift*wide*0.32)+int(_wave(cx+x,9.0,35)*3.0)
			var hang := int(lift*wide*0.26)+(0 if skin == 40 | (16 << 16) else int(maxf(0.0,_wave(cx+x,5.0,36))*lift*34.0))
			if cy+hang > top: kit.rear(cx+x,top,3,cy-top+hang,skin,"effects")
	for k: int in 9:
		var at := Vector2(60+k*142+_chance(k,41)*50.0,150+_chance(k,42)*170.0)
		for i: int in 26:
			kit.rear(int(at.x),int(at.y),3,2,166 if k%2 else 183,"effects")
			at += Vector2(3.0,(_chance(i,k+50)-0.5)*7.0)
	# The well of daylight that is not there at night, and roots that hang from it.
	for x: int in range(590,668,7): kit.rear(x,0,2,60+int(_chance(x,61)*110.0),193)
	for x: int in range(30,1250,17):
		if _chance(x,62) > 0.45 and absf(x-628.0) > 60.0: kit.rear(x,int(_roof(x))-2,2,12+int(_chance(x,63)*64.0),193 if _chance(x,64) > 0.3 else 171)
	# What grows: caps of three kinds, fans, fern and lanterns.
	for row: Array in [[150,118,62,181,180,185],[246,64,40,154,180,183],[470,150,78,181,180,183],[556,70,44,182,180,185],[700,112,58,154,180,183],[940,140,72,181,180,185],[1046,84,50,182,180,183],[1160,126,66,154,180,185]]:
		_cap(kit,row[0],int(_ground(row[0]))+4,row[1],row[2],row[3],row[5],row[4],"scripted")
	# Trees of sorts: a bent stem, and long leaves that droop from its top.
	for row: Array in [[104,132,172,184],[620,96,172,151],[1010,150,172,184],[1228,110,172,173]]:
		var foot := int(_ground(row[0]))+4
		var head := Vector2(row[0],foot)
		for i: int in range(0,row[1],4):
			head = Vector2(row[0]+sin(float(i)*0.021+row[0])*11.0,foot-i)
			kit.rear(int(head.x)-2,int(head.y)-4,5-int(2.0*i/row[1]),4,row[2])
		for leaf: int in 9:
			var turn := lerpf(-2.9,-0.25,float(leaf)/8.0)
			var at := head
			var way := Vector2.from_angle(turn)
			for i: int in 15:
				kit.rear(int(at.x),int(at.y),4,2+int(3.0*(1.0-i/15.0)),row[3])
				at += way*3.4
				way = (way+Vector2(0.0,0.17)).normalized()
			if leaf%3 == 1: kit.rear(int(at.x),int(at.y),3,4,185)
	for x: int in range(26,1256,9):
		var low := int(_ground(x))
		var wet := BASINS.any(func(b: Array) -> bool: return absf(x-b[0]) < b[1]*0.8)
		if wet: continue
		var kind: int = [184,190,173,151,221][int(_chance(x,71)*5.0)]
		var h := 6+int(_chance(x,72)*19.0)
		kit.rear(x,low-h+2,2,h,kind)
		kit.rear(x+3,low-h*2/3+2,2,h*2/3,kind)
		if _chance(x,73) > 0.80: kit.rear(x,low-h,3,3,185)
	for row: Array in [[372,458,26],[284,456,18],[768,468,30],[862,470,24],[1120,440,16]]: _crystals(kit,row[0],row[1],row[2],183,"scripted",row[0])
	for row: Array in [[84,300],[508,312],[700,262],[1040,300],[958,360]]:
		for k: int in 4: kit.rear(row[0]+k*9,row[1]-3-k%2*3,3,4,185 if k%2 else 183)
	# Far back the cave goes on, with lights of its own.
	kit.rear(0,0,1280,512,101,"background")
	for k: int in 70: kit.rear(int(_chance(k,81)*1270.0),90+int(_chance(k,82)*330.0),2,2,CYAN if k%3 else MAGENTA,"background")
	var out := _finish(kit,"lumen-hollow","Lumen Hollow","P to play, L is the torch. Everything that shines here grew. Look into the pools from both sides.",Vector2(64,int(_ground(64))-16),[180,190,480,270])
	out.actors.append({"model":"luna","x":690.0,"y":332.0})
	out.actors.append({"model":"scrabbler","x":1006.0,"y":float(int(_ground(1030))-22)})
	out.structures.regions = [{"id":"roof","box":[0,0,1280,20],"fixed":true},{"id":"ground","box":[0,484,1280,28],"fixed":true},
		{"id":"west","box":[0,0,18,512],"fixed":true},{"id":"east","box":[1262,0,18,512],"fixed":true}]
	out.lighting = {"relief":1.0,"light":1.0,"shadow":1.0,"ambient":0.5,"mirror":1.0,"foliage":1.0,"surface":1.0,"bloom":0.3,"glow_from":0.5,"haze":0.0,"shafts":0.0,"exposure":1.0}
	out.air = CyberAirPresets.fresh("garden")
	out.air["values"] = {CyberAirPresets.DAY:0.05,"area":0.95,"air":0.30,"motes":0.35,"bounce":1.1,"damp":0.35,"reflect":1.25,"gloss":1.15,"sky":0.5,"tint_r":0.035,"tint_g":0.075,"tint_b":0.13}
	out.air.zones = [{"box":[900,20,360,470],"edge":140.0,"preset":"garden","values":{CyberAirPresets.DAY:0.05,"area":0.95,"air":0.36,"motes":0.45,"bounce":1.1,"damp":0.35,"reflect":1.25,"gloss":1.15,"tint_r":0.09,"tint_g":0.045,"tint_b":0.13}}]
	out.lights = _lamps([
		["Well","key",628,8,"a9c8ff",84.0,{"strength":0.55,"soft":0.25}],
		["Teal cap","panel",152,300,"5ff0d8",90.0,{"length":58.0,"width":8.0,"spread":170.0,"reach":190.0,"strength":0.55,"soft":0.9}],
		["Great cap","panel",470,266,"ff7fd0",90.0,{"length":74.0,"width":8.0,"spread":170.0,"reach":210.0,"strength":0.62,"soft":0.9}],
		["Pool west","panel",330,462,"46e6ff",270.0,{"length":150.0,"width":6.0,"spread":160.0,"reach":170.0,"strength":0.30,"soft":1.0,"pattern":"caustic","drift":0.35,"shadows":false}],
		["Pool deep","panel",812,474,"8f7bff",270.0,{"length":190.0,"width":6.0,"spread":160.0,"reach":190.0,"strength":0.34,"soft":1.0,"pattern":"caustic","drift":0.3,"shadows":false}],
		["Amber cap","panel",940,284,"ffc46a",90.0,{"length":68.0,"width":8.0,"spread":170.0,"reach":200.0,"strength":0.6,"soft":0.9}],
		["Coral","panel",1160,290,"ff8a9c",90.0,{"length":60.0,"width":8.0,"spread":170.0,"reach":180.0,"strength":0.52,"soft":0.9}],
		["Crystal","panel",596,392,"bfe6ff",270.0,{"length":26.0,"width":30.0,"spread":360.0,"reach":130.0,"strength":0.55,"soft":0.7}],
		["Crystal east","panel",1196,388,"d6b8ff",270.0,{"length":30.0,"width":34.0,"spread":360.0,"reach":150.0,"strength":0.6,"soft":0.7}]])
	out.inspection_views = [[180,190,480,270],[560,190,480,270],[780,190,480,270],[20,190,480,270],[400,20,480,270]]
	return out
