extends "kit.gd"
## Verdigris Shaft: a tall works cut into old masonry. Five levels of deck, a frame, a water main
## that really feeds its chamber, and things that hang. Everything is a run, a mechanism made to
## measure or a stroke, on a host that is only the hull.
const HULL := 40 | 17 << 16
const SOOT := 58 | 1 << 16
const SEAM := 58 | 118 << 16
const OIL := 58 | 117 << 16
const BOARDS := 58 | 4 << 16
const LIGHT := {"relief":1.0,"light":1.0,"shadow":0.9,"ambient":0.44,"mirror":0.9,"foliage":0.8,"surface":1.0,"bloom":0.4,"haze":0.24,"shafts":0.9}
const OVER := {"policy":{"overlap":"replace","rear":"replace"}}


func lamp(title: String, at: Vector2i, how := {}) -> void:
	how.seat = 40
	how.policy = {"overlap":"replace","rear":"keep"}
	await put(title,at,how)


func run() -> void:
	await begin()
	var e := Vector2i(1152,1344)
	# The hull: masonry that steps in and out, a floor with a sump in it, and a roof with a skylight.
	var play := [[0,0,e.x,e.y,SOOT],[72,64,1008,1200,0],[500,0,190,64,0]]
	for step: Array in [[72,64,56,250],[1020,64,60,180],[72,560,36,190],[1040,600,40,240],[72,980,64,284],[1000,1040,80,224]]: play.append([step[0],step[1],step[2],step[3],SOOT])
	for y: int in range(64,1264,48): play.append_array([[0,y,72,2,SEAM],[1080,y,72,2,SEAM]])
	play.append_array([[0,0,e.x,20,HULL],[0,1312,e.x,32,HULL],[500,0,190,64,0],[596,1264,270,44,0],[596,1280,270,28,3]])
	var back := [[0,0,e.x,e.y,BOARDS],[500,0,190,64,0]]
	# Bays behind: pilasters, string courses, and stains under them.
	for n: int in 7: back.append_array([[120+n*150,64,30,1240,SEAM],[120+n*150,64,3,1240,OIL],[147+n*150,64,3,1240,SOOT]])
	for n: int in 8: back.append_array([[72,150+n*152,1008,16,SEAM],[72,166+n*152,1008,4,SOOT]])
	var doc := blank(e,play,back,0.16,0.03)
	doc.document.presentation.lights = Lights.canonical([
		Lights.fresh("spot",Vector2(596,2)).merged({"name":"Skylight","aim":95.0,"spread":22.0,"reach":1700.0,"strength":3.6,"soft":0.35,"falloff":0.2,"colour":"c4d8ee"},true)])
	if not await open(doc,"verdigris-shaft"): end(); return
	# 1. Old skin behind everything: brick where it has held, sheets where it has not.
	for brick: Array in [[Vector2(150,330),Vector2(300,320),Vector2(450,340)],[Vector2(700,820),Vector2(860,800),Vector2(1010,830)],[Vector2(160,1190),Vector2(300,1170),Vector2(470,1200)]]: await stroke("masonry",curve(brick),{"width":96,"torn":0.75,"bars":0.5},int(brick[0].y),{"plane":"background"})
	for skin: Array in [[Vector2(150,120),Vector2(260,130),Vector2(380,120)],[Vector2(160,630),Vector2(300,620),Vector2(470,640)],[Vector2(820,420),Vector2(920,410),Vector2(1050,430)],[Vector2(880,1120),Vector2(940,1110),Vector2(980,1130)]]: await stroke("Old sheeting",curve(skin),{},int(skin[0].x))
	await stroke("tiles",curve([Vector2(590,1200),Vector2(720,1190),Vector2(880,1204)]),{"width":96,"tile":12,"density":0.75},5,{"plane":"background"})
	await stroke("tiles",curve([Vector2(140,1010),Vector2(300,1004),Vector2(480,1014)]),{"width":70,"tile":10,"density":0.7},9,{"plane":"background"})
	# 2. The frame, from wall to floor.
	await lay("girder",[Vector2i(128,232),Vector2i(456,232),Vector2i(456,414)],{"title":"West frame","seed":3,"ends":false},OVER)
	await lay("girder",[Vector2i(1019,330),Vector2i(800,330),Vector2i(800,514)],{"title":"East frame","seed":5,"ends":false},OVER)
	await lay("girder",[Vector2i(108,566),Vector2i(360,566),Vector2i(360,734)],{"title":"Middle frame","seed":6,"ends":false},OVER)
	await lay("girder",[Vector2i(108,920),Vector2i(500,920),Vector2i(500,1084)],{"title":"Low frame","seed":7,"ends":false},OVER)
	await lay("girder",[Vector2i(1039,972),Vector2i(760,972)],{"title":"Crane beam","seed":9,"ends":false},OVER)
	# 3. Decks, a run to a level, and ladders through them.
	await lay("deck",[Vector2i(128,446),Vector2i(570,446)],{"title":"Gallery 1","seed":3,"every":3},OVER)
	await lay("deck",[Vector2i(620,546),Vector2i(1079,546)],{"title":"Gallery 2","seed":4,"every":4},OVER)
	await lay("deck",[Vector2i(108,766),Vector2i(600,766)],{"title":"Gallery 3","seed":6,"every":3},OVER)
	await lay("deck",[Vector2i(540,906),Vector2i(1039,906)],{"title":"Gallery 4","seed":8,"every":4},OVER)
	await lay("deck",[Vector2i(136,1116),Vector2i(540,1116)],{"title":"Gallery 5","seed":10,"every":3},OVER)
	for way: Array in [[548,416,738],[566,736,878],[300,1086,1264],[1010,516,640]]: await lay("ladder",[Vector2i(way[0],way[1]),Vector2i(way[0],way[2])],{"title":"Ladder","ends":false},OVER)
	await flatten()
	# 4. Water: a header tank under the roof, a main down through two galleries, a chamber, and a sump. Each plug holds back the next.
	await mech("drain",Vector2i(852,64),{"width":200,"tall":72,"level":100,"plug":10},{},OVER.merged({"change":func(a: Dictionary) -> void: a.title = "Header tank"}))
	await lay("main",[Vector2i(960,178),Vector2i(960,270),Vector2i(690,270),Vector2i(690,620)],{"title":"Falling main","seed":4,"every":3,"ends":false},OVER)
	await mech("drain",Vector2i(612,640),{"width":140,"tall":76,"level":35,"plug":12},{},OVER.merged({"change":func(a: Dictionary) -> void: a.title = "Settling chamber"}))
	await lay("main",[Vector2i(690,758),Vector2i(690,1240)],{"title":"Waste main","seed":6,"every":3,"ends":false},OVER)
	# The old vent, bent by hand round everything else, and wider where it takes the air in.
	await stroke("pipe",curve([Vector2(134,92),Vector2(230,92),Vector2(300,128),Vector2(372,176),Vector2(478,178)]),{"width":26,"wall":4,"space":44,"rust":0.5},7,{"ramps":{"width":[1.35,1.0,0.7]}})
	# 5. What hangs. Two carriers alike but for one link, a gate over the way out, a weight over a slab, a slung deck.
	await mech("carrier",Vector2i(150,248),{"width":92,"drop":60},{},OVER)
	await mech("carrier",Vector2i(296,248),{"width":92,"drop":60},{"Spare linked":1.0},OVER)
	await mech("weight",Vector2i(836,988),{"width":136,"drop":74,"slab":8},{},OVER)
	await mech("deck",Vector2i(118,800),{"width":220,"drop":56},{},OVER)
	await mech("gate",Vector2i(880,1154),{"width":88,"tall":40},{},OVER)
	await flatten()
	# 6. Services, behind what is already there, and lines slung across the open shaft.
	var behind := {"policy":{"overlap":"replace","rear":"keep"}}
	await lay("conduit",[Vector2i(150,508),Vector2i(420,508),Vector2i(420,720)],{"title":"Service riser","seed":3,"every":3,"tees":[Vector2i(270,560)]},behind)
	await lay("conduit",[Vector2i(1050,300),Vector2i(1050,500)],{"title":"Tank feed","seed":4,"every":2},behind)
	await lay("conduit",[Vector2i(772,940),Vector2i(772,1220)],{"title":"Pump feed","seed":5,"every":3},behind)
	await lay("conduit",[Vector2i(150,990),Vector2i(470,990)],{"title":"Low feed","seed":6,"every":3},behind)
	for line: Array in [[Vector2(462,286),Vector2(620,320),Vector2(794,372)],[Vector2(364,604),Vector2(490,620),Vector2(606,664)],[Vector2(506,972),Vector2(600,1000),Vector2(760,1000)]]: await stroke("Service bundle",curve(line),{"sag":14,"space":64},int(line[0].x))
	await stroke("ribs",curve([Vector2(590,980),Vector2(590,1240)]),{"width":60,"space":40},4,{"plane":"background"})
	# 7. The hull has given way in two places. What rusts, rusts from its joints down.
	await stroke("cutaway",curve([Vector2(84,590),Vector2(92,660),Vector2(86,730)]),{"width":56,"torn":0.8,"bars":0.9},5)
	await stroke("cutaway",curve([Vector2(1100,360),Vector2(1094,420),Vector2(1102,490)]),{"width":50,"torn":0.8,"bars":0.9},7)
	for worn: Array in [[Vector2(140,236),Vector2(300,230),Vector2(450,240),Vector2(456,400)],[Vector2(140,450),Vector2(330,446),Vector2(560,452)],[Vector2(630,552),Vector2(850,540),Vector2(1070,552)],[Vector2(120,770),Vector2(350,766),Vector2(590,772)],[Vector2(560,910),Vector2(800,906),Vector2(1030,912)],[Vector2(690,290),Vector2(690,450),Vector2(690,600)],[Vector2(150,1120),Vector2(330,1116),Vector2(530,1120)]]: await stroke("Damp and rust",curve(worn),{"width":70,"density":0.42,"runs":30},int(worn[0].x+worn[0].y))
	await stroke("Seepage moss",curve([Vector2(150,1250),Vector2(320,1250),Vector2(580,1250)]),{"density":0.3},3)
	await flatten()
	# A truss behind the skylight, where it takes no light from what is below; a duct hung from the second
	# gallery; and the edges of the hull picked out where people pass.
	await stroke("Roof truss",curve([Vector2(480,104),Vector2(596,104),Vector2(712,104)]),{"width":34},12,{"plane":"scripted"})
	await stroke("Plant-room duct",curve([Vector2(776,690),Vector2(880,690),Vector2(1020,700)]),{"width":24,"hang":150},13)
	for edge: Array in [[Vector2(1040,604),Vector2(1040,836)],[Vector2(128,70),Vector2(128,310)],[Vector2(1000,1046),Vector2(1000,1256)]]: await stroke("Worked edges",edge.map(func(p: Vector2) -> Vector2i: return Vector2i(p)),{"width":34,"deep":4},int(edge[0].x))
	# 8. Light: under each gallery, at each landing, and on the two things worth watching.
	for at: Array in [[210,462],[420,462],[640,562],[470,782],[620,922],[960,922],[200,1132],[470,1132]]: await lamp("Cage lamp",Vector2i(at[0],at[1]))
	for at: Array in [[76,380,false],[1000,170,true],[140,1210,false],[980,1100,true],[1020,700,true]]: await lamp("Bulkhead lamp",Vector2i(at[0],at[1]),{"mirror":at[2]})
	await mech("lamps",Vector2i(852,562),{"count":3,"apart":72,"warm":30},{},{"seat":40,"policy":{"overlap":"replace","rear":"keep"}})
	await finish("verdigris-shaft","Verdigris Shaft","An old vertical works of runs, mechanisms and strokes. Cut a tie, open a plug, or take a gallery with you.",[300,300,720,405],LIGHT)
	end()
