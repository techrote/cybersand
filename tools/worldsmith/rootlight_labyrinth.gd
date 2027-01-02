extends "kit.gd"
## Rootlight Labyrinth: caves torn out of rock with the Cutaway brush, joined by Root passage
## runs, dressed with the organic brushes and lit by what grows there. The host is a block of
## rock with a worn top. Every stroke and run stays a piece that can be taken up again.
const ROCK := 40 | 17 << 16
const FACET := 40 | 16 << 16
const EARTH := 109 | 36 << 16
const LOAM := 214 | 58 << 16
const MOSS := 97 | 22 << 16
const LIGHT := {"relief":1.0,"light":1.0,"shadow":0.9,"ambient":0.46,"mirror":0.85,"foliage":1.0,"surface":1.0,"bloom":0.4,"haze":0.3,"shafts":1.0}
# The plan below was drawn with less sky. All of it lies this much deeper.
const D := 96
const OVER := {"policy":{"overlap":"replace","rear":"replace"}}
var noise := FastNoiseLite.new()


func top(x: float) -> int: return roundi(128.0+16.0*sin(x*0.0061+0.6)+7.0*sin(x*0.019)+3.0*sin(x*0.047)-30.0*exp(-pow((x-1250.0)/260.0,2.0)))


func stroke(kept: String, path: Array, params := {}, seed_ := 0, more := {}) -> Dictionary:
	return await super(kept,path.map(func(p: Variant) -> Variant: return Vector2i(p.x,p.y+D) if p is Vector2i else [p[0],p[1]+D,p[2]]),params,seed_,more)


func lay(name_: String, points: Array, options: Dictionary = {}, how: Dictionary = {}) -> Dictionary:
	options = options.duplicate(true)
	options.tees = options.get("tees",[]).map(func(p: Vector2i) -> Vector2i: return p+Vector2i(0,D))
	return await super(name_,points.map(func(p: Vector2i) -> Vector2i: return p+Vector2i(0,D)),options,OVER)


## Something that carries a light, in its own colour, on the nearest floor.
func glow(title: String, at: Vector2i, colour: String, reach: float, strength: float, mirror := false) -> void:
	await put(title,at+Vector2i(0,D),{"seat":70,"mirror":mirror,"policy":{"overlap":"replace","rear":"keep"},"change":func(a: Dictionary) -> void:
		for l: Dictionary in a.lights:
			l.colour = colour
			l.reach = reach
			l.strength = strength})


func way(title: String, points: Array, widths: Array, seed_: int) -> void:
	await stroke("passage",curve(points),{"width":44},seed_,{"ramps":{"width":widths}})
	var rows: Array = wb.applied.assemblies.duplicate(true)
	rows[-1].title = title
	wb.applied.assemblies = rows


## What no root may close: the middle of every way between the caves.
func clear_ways() -> Array:
	var out := []
	for line: Array in [[Vector2(300,430),Vector2(300,600)],[Vector2(790,368),Vector2(846,440),Vector2(960,470)],[Vector2(850,836),Vector2(930,866),Vector2(1060,866)],[Vector2(1440,500),Vector2(1540,504),Vector2(1584,576),Vector2(1664,640)],[Vector2(1546,846),Vector2(1380,872)],[Vector2(520,650),Vector2(640,652)]]: for p: Vector2i in curve(line,6): out.append([p.x,p.y+D,15])
	return out


func tear(points: Array, width: int, seed_: int) -> void: await stroke("cutaway",curve(points),{"width":width,"torn":0.8,"bars":0},seed_)


func run() -> void:
	await begin()
	var e := Vector2i(1792,1088)
	noise.seed = 7
	noise.frequency = 0.02
	var play := [[0,0,e.x,e.y,ROCK]]
	for x: int in range(0,e.x,4):
		var y := top(x)+D
		play.append([x,0,4,y,0])
		var deep := 22+int(12.0*noise.get_noise_2d(x*1.4,10.0)+6.0*sin(x*0.021))
		for k: int in range(0,deep,4): play.append([x,y+k,4,4,MOSS if k < 4+int(4.0*absf(noise.get_noise_2d(x*3.0,50.0))) else LOAM if noise.get_noise_2d(x*0.9,k*4.0) > 0.08 else EARTH])
		# Lenses of lighter stone. They run out to nothing at both ends.
		for bed: Array in [[330,0.03,13],[600,-0.04,17],[830,0.02,12],[1000,-0.03,20]]:
			var thick: float = (noise.get_noise_2d(x*0.55,bed[0]*3.0)-0.12)*bed[2]*3.0
			if thick > 1.0: play.append([x,int(bed[0]+bed[1]*x+14.0*noise.get_noise_2d(x*0.6,bed[0]*9.0)-thick*0.5),4,int(thick),FACET])
	var doc := blank(e,play,[[0,128+D,e.x,e.y-128-D,ROCK]],0.2,0.03)
	doc.document.presentation.lights = Lights.canonical([
		Lights.fresh("spot",Vector2(1262,2)).merged({"name":"The way out","aim":91.0,"spread":21.0,"reach":1300.0,"strength":3.6,"soft":0.4,"falloff":0.25,"colour":"d3e2ff"},true),
		Lights.fresh("spot",Vector2(250,2)).merged({"name":"Moon over the mouth","aim":104.0,"spread":46.0,"reach":700.0,"strength":1.5,"soft":0.5,"falloff":0.5,"colour":"a9c0ff"},true)])
	if not await open(doc,"rootlight-labyrinth"): end(); return
	# 1. The caves. Wide torn strokes over one another, and nothing level.
	for hall: Array in [[Vector2(930,410),Vector2(1090,372),Vector2(1280,350),Vector2(1430,398)],[Vector2(900,478),Vector2(1080,452),Vector2(1290,440),Vector2(1470,470)],[Vector2(920,548),Vector2(1100,540),Vector2(1300,526),Vector2(1450,545)],[Vector2(1005,606),Vector2(1075,630),Vector2(1165,606)]]: await tear(hall,96,int(hall[0].y))
	# What was left standing between the strokes, but for a ledge or two.
	for gap: Array in [[Vector2(960,446),Vector2(1100,414),Vector2(1290,396),Vector2(1410,436)],[Vector2(1010,512),Vector2(1100,496),Vector2(1290,484),Vector2(1440,508)],[Vector2(1020,584),Vector2(1080,590),Vector2(1130,580)],[Vector2(290,600),Vector2(400,580),Vector2(530,606)],[Vector2(310,664),Vector2(390,666),Vector2(470,668)],[Vector2(1050,836),Vector2(1180,820),Vector2(1350,836)],[Vector2(1090,896),Vector2(1180,900),Vector2(1290,892)]]: await stroke("cutaway",curve(gap),{"width":56,"torn":0.25,"bars":0},int(gap[0].y))
	await tear([Vector2(1236,70),Vector2(1262,190),Vector2(1262,350)],96,5)
	await tear([Vector2(1280,76),Vector2(1290,180),Vector2(1278,300)],72,6)
	for cave: Array in [[Vector2(250,566),Vector2(390,536),Vector2(540,570)],[Vector2(236,632),Vector2(400,622),Vector2(560,644)],[Vector2(290,694),Vector2(380,706),Vector2(470,690)]]: await tear(cave,96,int(cave[0].y))
	for gallery: Array in [[Vector2(1020,804),Vector2(1180,774),Vector2(1350,806)],[Vector2(1000,866),Vector2(1180,864),Vector2(1380,862)],[Vector2(1085,922),Vector2(1180,934),Vector2(1290,920)]]: await tear(gallery,96,int(gallery[0].y))
	for loft: Array in [[Vector2(1560,262),Vector2(1640,232),Vector2(1726,270)],[Vector2(1580,300),Vector2(1650,304),Vector2(1700,296)]]: await tear(loft,76,int(loft[0].y))
	# 2. The ways between them: runs of one family, with its own bends and forks. Short legs, so that none is straight for long.
	var mouth := await lay("root passage",[Vector2i(470,236),Vector2i(250,236),Vector2i(250,100)],{"title":"West mouth","seed":6,"ends":false,"tees":[Vector2i(402,300)]})
	await lay("root passage",[Vector2i(402,290),Vector2i(402,400),Vector2i(300,400),Vector2i(300,540)],{"title":"Drop to the grotto","seed":5,"ends":false})
	# The long ways are drawn: no two stretches as wide, and none straight for long. The first goes on from the run's own socket.
	var on := tip(mouth,"right")-Vector2(0,D)
	await way("Upper way",[on,Vector2(560,238),Vector2(640,296),Vector2(706,356),Vector2(790,368),Vector2(846,440),Vector2(930,470)],[1.0,0.72,1.35],3)
	await way("Lower way",[Vector2(540,650),Vector2(636,652),Vector2(700,730),Vector2(796,764),Vector2(850,836),Vector2(930,866),Vector2(1020,866)],[1.3,0.75,1.2],8)
	await way("East way",[Vector2(1450,500),Vector2(1540,504),Vector2(1584,576),Vector2(1664,640),Vector2(1700,724),Vector2(1644,800),Vector2(1546,846),Vector2(1380,872)],[1.3,0.8,1.15],11)
	# Where the walls gave way: pockets, a fall through to the next level, the climb to the loft.
	await tear([Vector2(690,330),Vector2(726,384),Vector2(700,430)],66,31)
	await tear([Vector2(470,250),Vector2(520,292),Vector2(560,300)],58,32)
	await tear([Vector2(760,770),Vector2(776,820),Vector2(740,850)],62,33)
	await tear([Vector2(1650,330),Vector2(1668,420),Vector2(1630,520),Vector2(1640,620)],50,34)
	await tear([Vector2(1560,820),Vector2(1610,860),Vector2(1600,900)],60,35)
	await flatten()
	# 3. Great wood through the hall: arches one can walk under, and the same far behind.
	await stroke("Gate of roots",[Vector2i(950,575),Vector2i(1165,600)],{"width":30,"bow":0.62},4)
	await stroke("Gate of roots",[Vector2i(1310,560),Vector2i(1462,560)],{"width":26,"bow":0.8},9,{"plane":"scripted"})
	await stroke("Great root",curve([Vector2(930,372),Vector2(1020,352),Vector2(1110,372),Vector2(1200,330)]),{"width":30,"long":130},6,{"also":[on_top("moss",{"width":40,"density":0.6},3),on_top("curtain",{"long":54,"density":0.35},5)]})
	await stroke("Great root",curve([Vector2(1440,372),Vector2(1390,350),Vector2(1340,372)]),{"width":22,"long":90},13,{"also":[on_top("moss",{"width":30,"density":0.5},3),on_top("curtain",{"long":40,"density":0.4},7)]})
	await stroke("Great root",curve([Vector2(1196,90),Vector2(1204,190),Vector2(1186,300),Vector2(1204,372)]),{"width":18,"long":70},3)
	await stroke("arch",[Vector2i(900,560),Vector2i(1290,560)],{"width":44,"bow":0.5,"vary":0.7},12,{"plane":"background"})
	await stroke("arch",[Vector2i(1120,560),Vector2i(1470,560)],{"width":30,"bow":0.62,"vary":0.7},15,{"plane":"background"})
	await stroke("roots",curve([Vector2(880,392),Vector2(1060,345),Vector2(1240,352),Vector2(1420,420)]),{"width":22,"long":130,"branch":0.9},17,{"plane":"background"})
	await stroke("Creeping rootlets",curve([Vector2(930,590),Vector2(1040,604),Vector2(1180,596)]),{"hug":0.8},5,{"plane":"scripted"})
	await stroke("roots",curve([Vector2(240,548),Vector2(360,500),Vector2(470,520),Vector2(560,590)]),{"width":18,"long":90},21,{"also":[on_top("moss",{"width":30,"density":0.5},4),on_top("curtain",{"long":36,"density":0.5},8)]})
	await stroke("arch",[Vector2i(300,700),Vector2i(470,700)],{"width":22,"bow":0.7},23,{"plane":"scripted"})
	await stroke("arch",[Vector2i(240,660),Vector2i(560,660)],{"width":30,"bow":0.36},24,{"plane":"background"})
	await stroke("roots",curve([Vector2(1010,772),Vector2(1120,742),Vector2(1240,760),Vector2(1370,760)]),{"width":20,"long":90},25,{"also":[on_top("curtain",{"long":44,"density":0.4},9)]})
	await stroke("arch",[Vector2i(1060,930),Vector2i(1320,930)],{"width":30,"bow":0.5},27,{"plane":"background"})
	await stroke("Gate of roots",[Vector2i(1300,900),Vector2i(1390,880)],{"width":20,"bow":0.9},28,{"plane":"scripted"})
	await stroke("roots",curve([Vector2(1560,240),Vector2(1640,206),Vector2(1730,250)]),{"width":16,"long":80},29)
	# Roots that run over the passages from outside, so that no wall is quite the next one's.
	for over: Array in [[Vector2(560,318),Vector2(650,306),Vector2(760,330),Vector2(830,420)],[Vector2(820,820),Vector2(880,816),Vector2(960,836)],[Vector2(1500,470),Vector2(1590,520),Vector2(1600,600)],[Vector2(330,196),Vector2(430,188),Vector2(540,214)]]: await stroke("roots",curve(over),{"width":15,"long":90,"branch":0.9,"hug":0.5},int(over[0].x),{"avoid":clear_ways()})
	await flatten()
	# Where wood grew across a way, the way is cut again. A labyrinth one cannot walk is a picture.
	for way: Array in [[Vector2(1668,296),Vector2(1670,340),Vector2(1662,400)],[Vector2(300,500),Vector2(302,560),Vector2(300,610)],[Vector2(980,866),Vector2(1030,864),Vector2(1080,862)],[Vector2(1320,856),Vector2(1370,868),Vector2(1420,872)],[Vector2(1420,500),Vector2(1456,500),Vector2(1500,500)],[Vector2(900,474),Vector2(930,472),Vector2(970,470)],[Vector2(520,646),Vector2(560,650),Vector2(600,650)],[Vector2(1630,560),Vector2(1640,610),Vector2(1640,646)],
		[Vector2(820,764),Vector2(850,800),Vector2(852,856),Vector2(980,866)],[Vector2(1480,500),Vector2(1552,506),Vector2(1562,560),Vector2(1566,630)],[Vector2(1580,640),Vector2(1676,646),Vector2(1690,700),Vector2(1684,790)],[Vector2(1680,800),Vector2(1546,806),Vector2(1530,856),Vector2(1430,872)]]: await stroke("cutaway",curve(way),{"width":42,"torn":0.3,"bars":0},int(way[0].x))
	await flatten()
	# 4. Fallen stone and earth under the way out, and veins where the rock was torn.
	await stroke("sediment",curve([Vector2(1205,560),Vector2(1262,540),Vector2(1315,565)]),{"width":34,"steep":26},3)
	await stroke("Fallen stone",curve([Vector2(1180,590),Vector2(1230,590)]),{"width":30},3)
	await stroke("Fallen stone",curve([Vector2(1400,570),Vector2(1460,570)]),{"width":26},5)
	await stroke("Fallen stone",curve([Vector2(246,660),Vector2(310,690)]),{"width":26},6)
	await stroke("Fallen stone",curve([Vector2(480,690),Vector2(560,660)]),{"width":22},7)
	await stroke("Fallen stone",curve([Vector2(1010,890),Vector2(1070,910)]),{"width":30},8)
	await stroke("Fallen stone",curve([Vector2(1590,310),Vector2(1700,310)]),{"width":22},9)
	for vein: Array in [[Vector2(860,640),Vector2(980,690),Vector2(1120,712),Vector2(1290,668)],[Vector2(1490,400),Vector2(1540,370),Vector2(1610,400)],[Vector2(150,500),Vector2(200,440),Vector2(260,470)],[Vector2(560,560),Vector2(680,590),Vector2(800,570)],[Vector2(980,742),Vector2(1180,714),Vector2(1420,752)]]: await stroke("Pale veins",curve(vein),{"width":56},int(vein[0].x))
	# 5. What hangs, what creeps, what shelters.
	await stroke("Heavy curtain",curve([Vector2(930,420),Vector2(1040,400),Vector2(1180,390)]),{"long":120},8)
	await stroke("Thin curtain",curve([Vector2(1310,400),Vector2(1380,400),Vector2(1470,430)]),{"long":90},4)
	await stroke("Thin curtain",curve([Vector2(250,560),Vector2(400,540),Vector2(550,560)]),{"long":74,"density":0.5},6)
	await stroke("Heavy curtain",curve([Vector2(1030,810),Vector2(1180,800),Vector2(1370,810)]),{"long":84,"density":0.5},5)
	await stroke("Thin curtain",curve([Vector2(1570,262),Vector2(1640,240),Vector2(1720,270)]),{"long":46,"density":0.6},9)
	await stroke("Thin curtain",curve([Vector2(700,350),Vector2(740,360),Vector2(800,350)]),{"long":30,"density":0.7},10)
	for moss: Array in [[Vector2(910,560),Vector2(1090,620),Vector2(1200,590)],[Vector2(1300,560),Vector2(1470,570)],[Vector2(236,650),Vector2(400,720),Vector2(570,660)],[Vector2(1000,880),Vector2(1180,940),Vector2(1380,880)],[Vector2(930,350),Vector2(1060,350),Vector2(1190,330)],[Vector2(1570,310),Vector2(1710,310)]]: await stroke("Seepage moss",curve(moss),{"width":30},int(moss[0].x))
	for fern: Array in [[Vector2(910,540),Vector2(1010,560)],[Vector2(1385,545),Vector2(1470,545)],[Vector2(240,660),Vector2(330,690)],[Vector2(470,680),Vector2(560,660)],[Vector2(1010,880),Vector2(1080,920)],[Vector2(1310,880),Vector2(1385,870)],[Vector2(1570,310),Vector2(1700,300)]]: await stroke("Sheltered ferns",curve(fern),{"roof":170,"density":0.8},int(fern[0].x))
	# 6. Above ground: one old tree, its crown in clusters with the sky between them, and the rims of the two openings.
	await stroke("roots",curve([Vector2(700,140),Vector2(706,60),Vector2(690,-10),Vector2(712,-70)]),{"width":40,"taper":0.3,"branch":0.95,"long":150,"vary":0.4},41,{"plane":"scripted"})
	await stroke("arch",[Vector2i(640,120),Vector2i(770,120)],{"width":20,"bow":0.35,"foot":2.4},42,{"plane":"scripted"})
	for crown: Array in [[Vector2(540,-20),Vector2(610,-52),Vector2(690,-60)],[Vector2(700,-66),Vector2(790,-48),Vector2(880,-8)],[Vector2(600,12),Vector2(660,-8)]]: await stroke("Broken canopy",curve(crown),{"width":64,"density":0.6},int(crown[0].x))
	await stroke("Broken canopy",curve([Vector2(1090,122),Vector2(1150,92),Vector2(1196,100)]),{"width":50},5)
	await stroke("Broken canopy",curve([Vector2(1330,100),Vector2(1390,86),Vector2(1480,120)]),{"width":54},9)
	await stroke("Broken canopy",curve([Vector2(90,116),Vector2(160,86),Vector2(214,104)]),{"width":46},12)
	await stroke("Creeping rootlets",curve([Vector2(1322,90),Vector2(1420,104),Vector2(1530,122)]),{},14,{"plane":"scripted"})
	# What came later: tendrils along the roofs, pale rings on old wood, stone that grew in the loft,
	# and a floor to the wood above.
	for creep: Array in [[Vector2(930,392),Vector2(1060,372),Vector2(1190,360)],[Vector2(1030,800),Vector2(1180,784),Vector2(1350,800)],[Vector2(250,556),Vector2(400,530),Vector2(540,556)]]: await stroke("Climbing tendrils",curve(creep),{"long":80,"density":0.6},int(creep[0].x))
	await stroke("Old lichen",curve([Vector2(970,520),Vector2(1040,440),Vector2(1120,470)]),{"width":70},14)
	await stroke("Druse",curve([Vector2(1590,300),Vector2(1650,306),Vector2(1706,296)]),{"long":20,"thick":6},15)
	for floor_: Array in [[Vector2(20,110),Vector2(110,112),Vector2(210,112)],[Vector2(790,104),Vector2(980,92),Vector2(1170,84)],[Vector2(1340,96),Vector2(1560,104),Vector2(1770,120)]]: await stroke("Forest floor",curve(floor_),{"tall":9,"density":0.5},int(floor_[0].x))
	# 7. Light that grows here. Few, and each where it is needed.
	await glow("Lantern caps",Vector2i(930,530),"ffcf86",330.0,2.3)
	await glow("Lantern caps",Vector2i(1424,520),"9fe8c4",270.0,1.9,true)
	await glow("Lantern caps",Vector2i(270,650),"ffc98c",330.0,2.3)
	await glow("Lantern caps",Vector2i(520,640),"8fe6d4",240.0,1.7,true)
	await glow("Lantern caps",Vector2i(1030,880),"ffd28e",330.0,2.3)
	await glow("Lantern caps",Vector2i(1340,856),"96e4ff",280.0,1.9)
	await glow("Lantern caps",Vector2i(684,350),"ffc07a",240.0,1.9)
	await glow("Lantern caps",Vector2i(520,290),"9ff0c0",230.0,1.7)
	await glow("Lantern caps",Vector2i(740,830),"ffc98c",240.0,1.9,true)
	await glow("Lantern caps",Vector2i(340,390),"ffcf86",200.0,1.6)
	await glow("Lantern caps",Vector2i(1600,620),"ffcf86",230.0,1.8)
	await glow("Lantern caps",Vector2i(1580,890),"9fe8c4",230.0,1.7,true)
	await glow("Lantern caps",Vector2i(1628,290),"b8a4ff",300.0,2.1)
	# 8. Water where it would gather.
	for pool: Array in [[980,1190,636],[280,490,716],[1060,1320,934]]:
		var cells := PackedInt32Array()
		for y: int in range(pool[2]+D,mini(pool[2]+D+60,e.y)): for x: int in range(pool[0],pool[1]): if planes.at("play",Vector2i(x,y)) == 0: cells.append_array([x,y,3])
		await draw(cells,"Water")
	await finish("rootlight-labyrinth","Rootlight Labyrinth","Caves joined by living roots. Every passage is a run, every root a stroke: open Worldsmith, pick one, and take it up again.",[820,380,760,428],LIGHT)
	end()
