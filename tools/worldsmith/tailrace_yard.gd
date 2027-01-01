extends "kit.gd"
## Tailrace Yard: an industrial district put together from the kit, piece by piece, through the
## ordinary transaction. The host has a hull, floors and a wall behind, and nothing else.
const HULL := 1
const DECK := 62 | 5 << 16


func tube(x: int, y: int, length: int, colour: String, strength: float, reach: float = 210.0) -> Dictionary:
	return Lights.starter(0,Vector2(x,y)).merged({"name":"Deck tube","length":float(length),"colour":colour,"strength":strength,"reach":reach},true)


func run() -> void:
	await begin()
	var vault := Document.read_path(OS.get_environment("WORLDSMITH_SOURCES")+"/hush/x/setup-HushVault-v18.json")
	var e := Vector2i(1536,768)
	var play := [[0,0,e.x,14,HULL],[0,e.y-16,e.x,16,HULL],[0,0,12,e.y,HULL],[e.x-12,0,12,e.y,HULL],[820,262,704,9,HULL],[820,526,704,9,HULL]]
	for post: Array in [[814,14,416],[508,430,135]]: play.append([post[0],post[1],8,post[2],DECK])
	# Hush Vault cleared this stretch of its wall for the repair gallery. Board it up again.
	var wall := backdrop(vault,e,Vector2i(260,120),true)
	wall.append([226,242,324,96,40 | 17 << 16])
	for x: int in range(236,548,16): wall.append([x,242,2,96,62 | 6 << 16])
	for y: int in [242,336]: wall.append([226,y,324,2,62 | 5 << 16])
	var doc := blank(e,play,wall,0.14,0.06)
	doc.document.presentation.lights = Lights.canonical([tube(1400,30,70,"ffe2b8",1.5),tube(1260,286,60,"d6efff",1.5),tube(1420,552,80,"ffe2b8",1.5),tube(420,440,80,"d6efff",1.5),
		tube(660,584,80,"ffe2b8",1.6),tube(120,600,80,"ffe2b8",1.5),tube(900,552,70,"d6efff",1.5)])
	if not await open(doc,"tailrace-yard"): end(); return
	# Water above, and something to catch it: the spout meets the inlet.
	await put("Sluice hopper",Vector2i(20,20))
	await put("Settling basin",Vector2i(133,180),{"policy":{"rear":"replace"}})
	await put("Slung platform",Vector2i(440,18),{"policy":{"overlap":"keep"}})
	# One deck, as long as each floor needs.
	for floor_: Array in [[12,390,796],[12,548,490],[468,300,346],[516,556,304]]:
		var length := piece("Railed deck")
		var period := int(length.fit.to)-int(length.fit.from)
		await put("Railed deck",Vector2i(floor_[0],floor_[1]),{"modules":1+maxi(0,(floor_[2]-int(length.size[0]))/period),"policy":{"overlap":"keep","rear":"keep"}})
	# The same carrier twice. One hangs by its one tie; on the other the spare is linked too.
	await put("Inspection carrier",Vector2i(496,210))
	await put("Inspection carrier",Vector2i(660,210),{"mirror":true,"change":func(a: Dictionary) -> void:
		a.structures.foreground[0].joins = a.structures.joins.map(func(j: Dictionary) -> String: return j.id)})
	# The same bay twice. The second slab is made to take the blow.
	await put("Drop test bay",Vector2i(840,24))
	await put("Drop test bay",Vector2i(1082,24),{"skip":["lights"],"change":func(a: Dictionary) -> void:
		for r: Dictionary in a.structures.regions: if r.has("impact_threshold"): r.impact_threshold = 400.0})
	await put("Winding drum",Vector2i(1318,182),{"skip":["play"]})
	await put("Shutter damper",Vector2i(834,272),{"skip":["lights"]})
	await put("Twin gate",Vector2i(1168,382),{"skip":["effects"]})
	await put("Algae tank",Vector2i(1348,290))
	await put("Algae tank",Vector2i(1348,408),{"mirror":true})
	await put("Quench furnace",Vector2i(24,452))
	await put("Quench furnace",Vector2i(182,452),{"mirror":true,"skip":["lights"]})
	await put("Winding drum",Vector2i(330,498),{"skip":["play"],"policy":{"rear":"keep"}})
	# Below: a second sluice the other way round over its own basin, and stores.
	await put("Settling basin",Vector2i(1262,538),{"mirror":true,"skip":["lights"],"policy":{"rear":"replace"}})
	await put("Sluice hopper",Vector2i(836,560),{"mirror":true})
	await put("Algae tank",Vector2i(40,628))
	await put("Algae tank",Vector2i(200,628),{"mirror":true})
	await put("Winding drum",Vector2i(360,674),{"skip":["play"]})
	await put("Quench furnace",Vector2i(590,668),{"skip":["lights"]})
	await finish("tailrace-yard","Tailrace Yard","Built from Worldsmith pieces. Cut a tie, break a gate, or take a piece with you.",[0,0,1536,768],LIGHT)
	end()


const LIGHT := {"relief":1.0,"light":1.0,"shadow":0.85,"ambient":0.5,"mirror":0.85,"foliage":0.8,"surface":1.0,"bloom":0.35,"haze":0.18,"shafts":0.8}
