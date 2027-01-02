extends "kit.gd"
## Heartwood Mere: a drowned forest about one tree that is older than the ground it stands in. Its
## bole is hollow from the crown to the chambers under its roots, and water goes the same way. The
## host is the lie of the land and nothing else; every tree, cave, root and leaf is a stroke, a run
## or a linked piece that can be taken up again.
const ROCK := 40 | 17 << 16
const FACET := 40 | 16 << 16
const EARTH := 109 | 36 << 16
const LOAM := 214 | 58 << 16
const MOSS := 97 | 22 << 16
const LIGHT := {"relief":1.0,"light":1.0,"shadow":0.9,"ambient":0.42,"mirror":0.9,"foliage":1.0,"surface":1.0,"bloom":0.42,"haze":0.42,"shafts":1.0}
const E := Vector2i(2048,1280)
const OVER := {"overlap":"replace","rear":"replace"}
const LIMB := {"also":[{"brush":"moss","params":{"width":40.0,"density":0.55,"tall":5.0,"vary":0.5},"seed":3},{"brush":"tendrils","params":{"long":110.0,"density":0.5,"space":46.0,"thick":2.0,"curl":0.8,"leaf":0.5,"vary":0.6},"seed":2}]}
# What no root may cross: the fall under the sap, and the mouth of the bole.
const WAYS := [[853,1074,15],[854,1090,16],[855,1106,17],[856,1122,18],[1058,820,44],[1060,850,46],[1060,880,46]]
const TREE := 1060                  # where the old one stands
var noise := FastNoiseLite.new()


# The lie of the land, from left to right: a ridge, a gully, the mere in its bowl, the mound the
# tree has raised, a wet hollow, and cliffs.
func ground(x: float) -> float:
	var y := 700.0
	y -= 150.0*(1.0-smoothstep(120.0,330.0,x))
	y += 92.0*exp(-pow((x-400.0)/74.0,2.0))
	y += 104.0*exp(-pow((x-690.0)/128.0,2.0))-34.0*exp(-pow((x-505.0)/60.0,2.0))
	y -= 78.0*exp(-pow((x-1060.0)/210.0,2.0))
	y += 52.0*exp(-pow((x-1420.0)/100.0,2.0))
	y -= 250.0*smoothstep(1640.0,2000.0,x)
	# Level ground where a tree has to stand.
	for stand: Array in [[190.0,120.0,566.0],[1580.0,100.0,712.0],[1900.0,96.0,520.0]]: y = lerpf(stand[2],y,smoothstep(stand[1]*0.75,stand[1]*1.35,absf(x-stand[0])))
	return y+9.0*sin(x*0.017+0.4)+5.0*sin(x*0.043)+noise.get_noise_2d(x*1.7,3.0)*9.0


func name_last(title: String) -> void:
	var rows: Array = wb.applied.assemblies.duplicate(true)
	rows[-1].title = title
	wb.applied.assemblies = rows


# What each costs of the two layers that hold the most, so that what is spent goes where it is seen.
var spent := [0,0,0]
func count(what: String) -> void:
	var now := ["scripted","background","effects"].map(func(id: String) -> int: return Document.plane(wb.strata._document,id).rectangles.size()) as Array
	if range(3).any(func(i: int) -> bool: return now[i]-spent[i] > 1500): print("KIT + %s %s of %s" % [what,range(3).map(func(i: int) -> int: return now[i]-spent[i]),now])
	spent = now


func grow(title: String, kept: String, points: Array, params := {}, seed_ := 0, more := {}) -> void:
	# Play is flattened when its list of edits gets long, as an author would.
	if wb.applied.edits.size() > 9000: await flatten()
	await _grow(title,kept,points,params,seed_,more)
	count(title)


func _grow(title: String, kept: String, points: Array, params := {}, seed_ := 0, more := {}) -> void:
	if not (await stroke(kept,curve(points),params,seed_,more)).is_empty() and Brush.KINDS[BrushPage.bundled().get(kept,{"brush":kept}).brush][2] not in ["tone","open"]: name_last(title)


func glow(title: String, at: Vector2i, colour: String, reach: float, strength: float, mirror := false) -> void:
	await put(title,at,{"seat":80,"mirror":mirror,"policy":{"overlap":"replace","rear":"keep"},"change":func(a: Dictionary) -> void:
		for l: Dictionary in a.lights:
			l.colour = colour
			l.reach = reach
			l.strength = strength})


## A tree of the same kind as the others, from the shelf: foot, lengths and crown, each linked.
func tree(x: int, lengths: Array, look := "") -> void:
	var how := {"policy":OVER} if look.is_empty() else {"policy":OVER,"look":look}
	var y := int(ground(x))+18
	await linked("Trunk foot",Vector2i(x-98,y-86),how.duplicate(true))
	y -= 86
	for title: String in lengths:
		var long := Assembly.size_of(piece(title)).x
		await linked(title,Vector2i(x-44,y-long),how.merged({"turns":1}))
		y -= long
	await linked("Trunk crown",Vector2i(x-130,y-190),how.duplicate(true))


func pool(from: int, to: int, top_: int, deep: int) -> void:
	var cells := PackedInt32Array()
	for y: int in range(top_,top_+deep): for x: int in range(from,to): if planes.at("play",Vector2i(x,y)) == 0: cells.append_array([x,y,3])
	await draw(cells,"Water")


func run() -> void:
	await begin()
	noise.seed = 11
	noise.frequency = 0.02
	var play := []
	var back := []
	for x: int in range(0,E.x,4):
		var y := int(ground(x))
		play.append([x,y,4,E.y-y,ROCK])
		var deep := 18+int(13.0*noise.get_noise_2d(x*1.2,10.0)+6.0*sin(x*0.019))
		for k: int in range(0,maxi(8,deep),4): play.append([x,y+k,4,4,MOSS if k < 4 else LOAM if noise.get_noise_2d(x*0.9,k*4.0) > 0.05 else EARTH])
		for bed: Array in [[790,0.02,14],[930,-0.03,20],[1080,0.02,15],[1200,-0.02,20]]:
			var thick: float = (noise.get_noise_2d(x*0.5,bed[0]*3.0)-0.1)*bed[2]*3.0
			if thick > 1.0: play.append([x,int(bed[0]+bed[1]*x+15.0*noise.get_noise_2d(x*0.6,bed[0]*9.0)-thick*0.5),4,int(thick),FACET])
	# Behind: the rock itself. What is further off is the sky's own, and mist.
	for x: int in range(0,E.x,8):
		var y := int(ground(x+4))+6
		back.append([x,y,8,E.y-y,ROCK])
	var doc := blank(E,play,back,0.3,0.05)
	var sheets := []
	for it: Array in [["ridge","sky","16202c",3,0.95,1.0,0.35,0.7,0.0],["ridge","sky","1f3038",8,0.8,0.9,-0.05,0.8,0.0],["mist","background","7f98a8",2,0.5,0.34,0.1,0.55,0.25]]:
		var row: Dictionary = preload("res://scripts/depth/strata_backdrops.gd").fresh(it[0])
		row.merge({"front_of":it[1],"colour":it[2],"seed":it[3],"depth":it[4],"opacity":it[5],"height":it[6],"density":it[7],"drift":it[8]},true)
		sheets.append(row)
	doc.document.presentation.backdrops = sheets
	doc.document.presentation.air = CyberAirPresets.canonical({"version":1,"preset":"garden","values":{"day":0.46,"sky":0.5,"motes":0.9,"living":1.5},"zones":[]})
	doc.document.presentation.lights = Lights.canonical([
		Lights.fresh("spot",Vector2(322,2)).merged({"name":"Moon on the mere","aim":66.0,"spread":22.0,"reach":1200.0,"strength":3.9,"soft":0.5,"falloff":0.3,"colour":"c9dcff"},true),
		Lights.fresh("spot",Vector2(1800,2)).merged({"name":"Moon past the crown","aim":112.0,"spread":26.0,"reach":1100.0,"strength":3.4,"soft":0.5,"falloff":0.4,"colour":"b7ccff"},true),
		Lights.fresh("spot",Vector2(60,2)).merged({"name":"Moon on the ridge","aim":80.0,"spread":30.0,"reach":800.0,"strength":2.2,"soft":0.5,"falloff":0.5,"colour":"a9c0ff"},true)])
	if not await open(doc,"heartwood-mere"): end(); return
	await far_wood()
	await flatten()
	await under()
	await flatten()
	await old_one()
	await flatten()
	await others()
	await flatten()
	await works()
	await lights()
	await dressing()
	await flatten()
	await water()
	await finish("heartwood-mere","Heartwood Mere","A drowned forest about one tree older than its ground. Its bole is hollow down to the chambers under its roots, and the water goes that way too. Every tree, cave and root is a piece: open Worldsmith and take one up.",[700,330,820,462],LIGHT)
	end()


## Trees too far off to reach. On the background, large and dim, each a stroke with its crown.
func far_wood() -> void:
	for it: Array in [[120,640,34,180,3],[310,650,26,250,5],[560,660,44,150,7],[870,650,30,230,9],[1330,660,46,160,11],[1580,640,30,240,13],[1800,560,40,130,15],[1985,520,26,190,17]]:
		await grow("Far tree","roots",[Vector2(it[0],it[1]),Vector2(it[0]+10,lerpf(it[1],it[3],0.5)),Vector2(it[0]-8,it[3])],{"width":it[2],"taper":0.35,"branch":0.55,"long":110.0,"vary":0.35},it[4],{"plane":"background","curves":{"width":[[0.0,1.9],[0.12,1.15],[1.0,0.55]],"shade":[[0.0,0.4],[1.0,0.4]]}})
		await grow("Far crown","canopy",[Vector2(it[0]-130,it[3]+34),Vector2(it[0]-20,it[3]-26),Vector2(it[0]+120,it[3]+22)],{"width":90.0,"density":0.55,"leaf":13.0,"vary":0.7},it[4]+1,{"plane":"background","curves":{"width":[[0.0,0.4],[0.35,1.25],[0.7,0.9],[1.0,0.35]],"shade":[[0.0,0.2],[1.0,0.2]]}})


## The ways first, and then the chambers they lead to: a chamber takes what is inside it, and what
## leads into it stays open.
func under() -> void:
	for it: Array in [["Mere way",[Vector2(1040,880),Vector2(900,850),Vector2(800,880),Vector2(660,884)],[[0.0,1.4],[0.3,0.75],[0.7,0.85],[1.0,1.3]],4],
		["Gully way",[Vector2(640,890),Vector2(520,850),Vector2(440,870),Vector2(330,900)],[[0.0,1.2],[0.5,0.7],[1.0,1.2]],5],
		["Gully mouth",[Vector2(400,780),Vector2(396,830),Vector2(360,890)],[[0.0,1.1],[1.0,0.9]],6],
		["Long fall",[Vector2(610,900),Vector2(590,980),Vector2(660,1070),Vector2(760,1120)],[[0.0,1.1],[0.4,0.75],[1.0,1.35]],7],
		["Vault way",[Vector2(1080,880),Vector2(1200,850),Vector2(1300,900),Vector2(1420,896)],[[0.0,1.3],[0.45,0.75],[1.0,1.3]],8],
		["Hollow mouth",[Vector2(1418,742),Vector2(1440,800),Vector2(1424,880)],[[0.0,1.25],[0.5,0.85],[1.0,1.1]],9],
		["Druse way",[Vector2(1450,920),Vector2(1560,960),Vector2(1600,1050),Vector2(1690,1100)],[[0.0,1.2],[0.5,0.7],[1.0,1.25]],10],
		["Deep way",[Vector2(1680,1130),Vector2(1480,1170),Vector2(1280,1130),Vector2(1040,1140)],[[0.0,1.3],[0.25,0.8],[0.6,1.0],[1.0,1.4]],12]]:
		await grow(it[0],"passage",it[1],{"width":46.0,"wall":11.0,"bare":0.4},it[3],{"curves":{"width":it[2]}})
	for it: Array in [["Heart chamber",[Vector2(960,906),Vector2(1040,886)],196.0,13,0.84],["Heart chamber",[Vector2(1070,884),Vector2(1160,900)],200.0,21,0.84],["Mere chamber",[Vector2(590,910),Vector2(680,896)],156.0,14,0.84],["Gully cave",[Vector2(280,918),Vector2(360,908)],130.0,15,0.8],
		["The under-mere",[Vector2(770,1150),Vector2(890,1134)],216.0,16,0.74],["The under-mere",[Vector2(920,1134),Vector2(1040,1156)],210.0,22,0.72],["Root vault",[Vector2(1370,930),Vector2(1480,910)],190.0,17,0.84],["Druse hall",[Vector2(1660,1130),Vector2(1740,1112)],196.0,18,0.8],["Druse hall",[Vector2(1770,1110),Vector2(1850,1134)],190.0,23,0.8],["High cleft",[Vector2(1700,770),Vector2(1790,720)],130.0,19,0.85]]:
		await grow(it[0],"Root chamber",it[1],{"width":it[2],"flat":it[4],"wall":12.0},it[3])
	await flatten()
	await grow("Cleft way","passage",[Vector2(1470,880),Vector2(1560,840),Vector2(1640,790),Vector2(1730,750)],{"width":44.0,"wall":10.0,"bare":0.3},20,{"curves":{"width":[[0.0,1.2],[0.5,0.7],[1.0,1.2]]}})
	# Where the last way ran through a wall that was there before it.
	await stroke("cutaway",curve([Vector2(1690,768),Vector2(1750,742)]),{"width":40,"torn":0.3,"bars":0},1690)


## The old one. Its bole is one drawn way from the crown to the ground, and what holds it up is
## braided root and limb over that.
func old_one() -> void:
	await grow("The bole","passage",[Vector2(TREE,850),Vector2(TREE-4,720),Vector2(TREE-8,590),Vector2(TREE+12,450),Vector2(TREE-8,310),Vector2(TREE+4,200)],{"width":84.0,"wall":24.0,"vary":0.9,"bare":0.15},31,{"curves":{"width":[[0.0,0.95],[0.2,0.66],[0.42,0.95],[0.7,0.72],[1.0,1.0]],"wall":[[0.0,0.6],[0.22,1.0],[0.4,1.4],[1.0,0.9]]}})
	await flatten()
	# What one sees through the hollow is more of it, old and dark, with a few living strands across.
	await grow("Heartwood","roots",[Vector2(TREE,770),Vector2(TREE-4,440),Vector2(TREE,200)],{"width":96.0,"taper":0.95,"branch":0.0,"vary":0.15,"braid":0.9},32,{"plane":"background","curves":{"width":[[0.0,1.5],[0.3,1.1],[1.0,1.15]],"shade":[[0.0,0.25],[1.0,0.25]]}})
	for it: Array in [[[Vector2(TREE-60,640),Vector2(TREE-10,560),Vector2(TREE+44,500)],14.0,37],[[Vector2(TREE+52,420),Vector2(TREE,350),Vector2(TREE-44,300)],12.0,38],[[Vector2(TREE-40,820),Vector2(TREE+10,740),Vector2(TREE+36,690)],11.0,39]]: await grow("Inner strand","roots",it[0],{"width":it[1],"braid":0.6,"branch":0.5,"long":60.0,"taper":0.5},it[2],{"plane":"scripted"})
	# The skin: living strands up both sides, so that no edge of it is a drawn one.
	for it: Array in [[[Vector2(TREE-78,712),Vector2(TREE-74,600),Vector2(TREE-56,470),Vector2(TREE-74,340),Vector2(TREE-62,220)],36.0,46],[[Vector2(TREE+76,718),Vector2(TREE+62,600),Vector2(TREE+78,460),Vector2(TREE+58,330),Vector2(TREE+70,214)],38.0,47]]: await grow("Living bark","Overgrown limb",it[0],{"width":it[1],"braid":0.7,"branch":0.25,"long":60.0,"taper":0.6},it[2],{"also":[]})
	await flatten()
	for it: Array in [["Great buttress",[Vector2(990,560),Vector2(930,640),Vector2(850,690),Vector2(770,742)],44.0,33],["Great buttress",[Vector2(1136,560),Vector2(1200,640),Vector2(1290,700),Vector2(1380,752)],46.0,34],["Buttress",[Vector2(1000,620),Vector2(970,690),Vector2(930,760)],30.0,35],["Buttress",[Vector2(1126,620),Vector2(1160,690),Vector2(1210,770)],30.0,36]]:
		await grow(it[0],"Strangler",it[1],{"width":it[2],"hug":0.25,"braid":0.6,"branch":0.55,"taper":0.3,"long":90.0},it[3])
	await flatten()
	# Limbs one could walk on, and the crowns they carry.
	for it: Array in [["West limb",[Vector2(1010,400),Vector2(900,352),Vector2(760,356),Vector2(620,300),Vector2(520,306)],44.0,41],["East limb",[Vector2(1110,370),Vector2(1240,330),Vector2(1370,340),Vector2(1500,280),Vector2(1620,292)],46.0,42],["Upper west limb",[Vector2(1020,270),Vector2(930,200),Vector2(820,180),Vector2(700,120)],34.0,43],["Upper east limb",[Vector2(1100,250),Vector2(1190,180),Vector2(1310,170),Vector2(1420,104)],34.0,44],["Top",[Vector2(1040,210),Vector2(1000,130),Vector2(1030,50)],30.0,45]]:
		await grow(it[0],"Overgrown limb",it[1],{"width":it[2],"taper":0.25},it[3],LIMB)
		if it[3] in [42,44]: await flatten()
	await flatten()
	for it: Array in [[[Vector2(470,296),Vector2(600,262),Vector2(720,300)],70.0,51,"scripted"],[[Vector2(670,112),Vector2(780,84),Vector2(880,130)],70.0,52,"scripted"],[[Vector2(1260,118),Vector2(1370,74),Vector2(1480,110)],70.0,54,"scripted"],[[Vector2(1420,272),Vector2(1530,240),Vector2(1650,290)],70.0,55,"scripted"],
		[[Vector2(430,262),Vector2(620,206),Vector2(800,270)],96.0,56,"effects"],[[Vector2(620,80),Vector2(790,36),Vector2(950,100)],96.0,57,"effects"],[[Vector2(900,44),Vector2(1060,4),Vector2(1220,54)],96.0,53,"effects"],[[Vector2(1190,86),Vector2(1380,26),Vector2(1540,90)],96.0,58,"effects"],[[Vector2(1340,240),Vector2(1530,190),Vector2(1720,262)],96.0,59,"effects"]]:
		await grow("Crown mass","Sunlit canopy",it[0],{"width":it[1],"leaf":14.0 if it[3] == "effects" else 12.0,"density":0.5 if it[3] == "effects" else 0.7},it[2],{"also":[],"plane":it[3]})
	for it: Array in [[[Vector2(430,250),Vector2(640,190),Vector2(860,240)],61],[[Vector2(780,40),Vector2(1020,-10),Vector2(1280,40)],62],[[Vector2(1260,220),Vector2(1480,160),Vector2(1720,240)],63]]:
		await grow("Crown behind","canopy",it[0],{"width":96.0,"density":0.7,"leaf":14.0,"vary":0.6},it[1],{"plane":"background","curves":{"width":[[0.0,0.5],[0.5,1.6],[1.0,0.5]],"shade":[[0.0,0.3],[1.0,0.3]]}})


## Its children: the same pieces from the shelf, in the colours of where they stand, and one that
## fell across the gully and is hollow still.
func others() -> void:
	await tree(190,["Hollow trunk","Hollow trunk, knothole"],"Silvered wood")
	await tree(1580,["Hollow trunk, twisted","Hollow trunk, short"],"Tarred wood")
	await flatten()
	await tree(1900,["Hollow trunk, short"],"Autumn")
	var fallen := await lay("trunk",[Vector2i(286,640),Vector2i(596,640)],{"title":"Fallen trunk","seed":3,"ends":false},{"policy":OVER})
	if fallen.is_empty(): return
	await grow("On the fallen trunk","Forest floor",[Vector2(290,592),Vector2(600,592)],{"width":40.0},64)
	# What was left of two that stood where the water is now.
	for it: Array in [[[Vector2(618,790),Vector2(622,700),Vector2(610,612)],26.0,65],[[Vector2(742,800),Vector2(738,720),Vector2(752,664)],20.0,66]]: await grow("Drowned tree","roots",it[0],{"width":it[1],"taper":0.35,"braid":0.4,"branch":0.5,"long":46.0},it[2],{"also":[on_top("lichen",{"width":40.0,"density":0.5},5)]})


## Two things that work. Sap water is held over the under-mere by one plug of wood; and a seed pod
## hangs by one tie in the hollow of the tree, over the long fall to its heart.
func works() -> void:
	await grow("Sap hall","Root chamber",[Vector2(826,962),Vector2(876,960)],{"width":120.0,"flat":0.75,"wall":10.0,"bare":0.2},71)
	await mech("drain",Vector2i(776,930),{"width":132,"tall":60,"level":85,"plug":10},{},{"look":"Living heartwood","policy":OVER.merged({"any_support":true})})
	await grow("Sap shaft","passage",[Vector2(850,1018),Vector2(852,1046),Vector2(854,1080)],{"width":18.0,"wall":6.0,"vary":0.3,"bare":0.0},72)
	# The pod, between the walls of the bole. A bar of its own wood holds it, grown from side to side.
	await stroke("cutaway",curve([Vector2(TREE+2,320),Vector2(TREE+4,420),Vector2(TREE-2,560),Vector2(TREE,760)]),{"width":78,"torn":0.15,"bars":0},73)
	await mech("carrier",Vector2i(TREE-36,300),{"width":56,"drop":60,"tall":22},{"Load":2.0},{"look":"Living heartwood","policy":OVER.merged({"any_support":true}),"change":func(a: Dictionary) -> void:
		# Nothing to come down on: it falls as far as the tree is hollow.
		a.structures.regions = a.structures.regions.filter(func(r: Dictionary) -> bool: return r.id != "catch")
		var foot: int = int(a.size[1])-9
		a.play.cells = a.play.cells.filter(func(r: Array) -> bool: return int(r[1]) < foot)
		a.recipe.erase("frame")})


## What lies, hangs, creeps and shelters, place by place.
func dressing() -> void:
	# Great wood through the chambers, near and far.
	for it: Array in [["Arch",[Vector2(930,960),Vector2(1190,960)],30.0,0.5,81,"effects"],["Arch behind",[Vector2(960,976),Vector2(1150,976)],40.0,0.7,82,"background"],["Arch behind",[Vector2(700,1214),Vector2(1100,1214)],46.0,0.34,83,"effects"],["Arch",[Vector2(1330,980),Vector2(1530,980)],26.0,0.6,84,"effects"],["Arch",[Vector2(560,960),Vector2(720,956)],20.0,0.6,86,"effects"]]:
		await grow(it[0],"arch",it[1],{"width":it[2],"bow":it[3],"vary":0.7},it[4],{"plane":it[5]})
	for it: Array in [[[Vector2(900,826),Vector2(1000,860),Vector2(1090,830),Vector2(1210,864)],20.0,87],[[Vector2(690,1082),Vector2(820,1110),Vector2(960,1076),Vector2(1120,1110)],22.0,88],[[Vector2(1300,870),Vector2(1410,852),Vector2(1540,880)],18.0,89]]: await grow("Crossing root","Strangler",it[0],{"width":it[1],"hug":0.2},it[2],{"avoid":WAYS,"also":[on_top("moss",{"width":26.0,"density":0.6},3),on_top("curtain",{"long":46.0,"density":0.4},4)]})
	await flatten()
	# Stone.
	for it: Array in [[[Vector2(1640,1180),Vector2(1760,1196),Vector2(1880,1180)],52.0,91],[[Vector2(1630,1050),Vector2(1750,1022),Vector2(1870,1050)],34.0,92]]: await grow("Druse","Druse",it[0],{"long":it[1]},it[2])
	for it: Array in [[Vector2(930,970),Vector2(1020,980)],[Vector2(1100,980),Vector2(1190,960)],[Vector2(1330,990),Vector2(1400,1000)],[Vector2(300,970),Vector2(380,968)],[Vector2(560,970),Vector2(620,980)]]: await grow("Fallen stone","Fallen stone",it,{"width":26.0},int(it[0].x))
	await grow("Silt","sediment",[Vector2(1030,1222),Vector2(1120,1212),Vector2(1200,1180)],{"width":30.0,"steep":20.0},94)
	for it: Array in [[[Vector2(1240,1000),Vector2(1400,1060),Vector2(1560,1010)],96],[[Vector2(180,980),Vector2(330,1040),Vector2(480,1000)],97],[[Vector2(1700,880),Vector2(1830,930),Vector2(1990,860)],98]]: await stroke("Pale veins",curve(it[0]),{"width":60.0},it[1])
	await flatten()
	# What grows on the ground, in the open and under it.
	for it: Array in [[[Vector2(20,540),Vector2(110,545),Vector2(300,600)],12.0,101],[[Vector2(470,650),Vector2(560,690)],9.0,102],[[Vector2(820,660),Vector2(930,610),Vector2(980,600)],13.0,103],[[Vector2(1140,600),Vector2(1260,640),Vector2(1380,710)],13.0,104],[[Vector2(1470,700),Vector2(1680,690)],11.0,105],[[Vector2(1720,620),Vector2(1830,500),Vector2(2030,480)],12.0,106]]: await grow("Forest floor","Forest floor",it[0],{"tall":it[1],"density":0.5},it[2])
	for it: Array in [[[Vector2(930,960),Vector2(1190,960)],107],[[Vector2(700,1210),Vector2(820,1224)],108],[[Vector2(1320,980),Vector2(1540,970)],109],[[Vector2(560,960),Vector2(740,960)],110],[[Vector2(250,960),Vector2(400,960)],111],[[Vector2(1680,820),Vector2(1830,780)],112]]:
		await grow("Seepage moss","Seepage moss",it[0],{"width":34.0,"tall":4.0},it[1])
		await grow("Sheltered ferns","Sheltered ferns",it[0],{"roof":180.0,"density":0.6,"space":30.0,"tall":30.0},it[1]+20)
	# What hangs from the limbs, and winds about them.
	for it: Array in [[[Vector2(520,330),Vector2(760,390),Vector2(960,400)],120.0,113],[[Vector2(1150,380),Vector2(1380,370),Vector2(1600,320)],130.0,114],[[Vector2(720,140),Vector2(940,230)],70.0,115],[[Vector2(1190,210),Vector2(1400,130)],80.0,116]]:
		await grow("Hanging roots","Thin curtain",it[0],{"long":it[1],"density":0.3,"space":16.0},it[2])
	for it: Array in [[[Vector2(900,840),Vector2(1060,820),Vector2(1210,850)],90.0,117],[[Vector2(700,1060),Vector2(900,1040),Vector2(1110,1070)],96.0,118],[[Vector2(1310,860),Vector2(1520,850)],80.0,119],[[Vector2(540,850),Vector2(720,836)],60.0,120],[[Vector2(1620,1050),Vector2(1870,1050)],50.0,121]]: await grow("Cave roots","Heavy curtain",it[0],{"long":it[1],"density":0.5},it[2])
	for it: Array in [[Vector2(190,520),Vector2(240,400)],[Vector2(330,690),Vector2(560,690)]]: await stroke("Old lichen",curve(it),{"width":70.0},int(it[0].x))


func water() -> void:
	await flatten()
	await pool(540,870,730,76)
	await flatten()
	await pool(690,1130,1196,60)
	await pool(1340,1520,996,40)


## Few lights, each of something that grows where it stands.
func lights() -> void:
	for it: Array in [["Lantern caps",960,930,"ffcf86",360.0,2.3],["Lantern caps",1140,920,"9fe8c4",300.0,2.0],["Lantern caps",740,1170,"8fd8ff",360.0,2.3],["Lantern caps",1080,1180,"ffc98c",320.0,2.1],["Lantern caps",1400,960,"ffd28e",320.0,2.2],["Lantern caps",1500,940,"9fe8c4",240.0,1.7],["Lantern caps",1700,1160,"b8a4ff",360.0,2.4],["Lantern caps",1850,1150,"8fd8ff",300.0,2.0],["Lantern caps",620,930,"ffcf86",290.0,2.1],["Lantern caps",330,940,"9fe8c4",270.0,1.9],["Lantern caps",1760,780,"ffc07a",270.0,2.0],["Lantern caps",890,630,"ffd9a0",230.0,1.6],["Lantern caps",1300,660,"a8f0d0",250.0,1.7],["Lantern caps",560,660,"ffcf86",200.0,1.5],["Lantern caps",1530,690,"ffc98c",210.0,1.5]]: await glow(it[0],Vector2i(it[1],it[2]),it[3],it[4],it[5],it[1]%3 == 0)
