extends "kit.gd"
## Rustleaf Hollow: a wood put together from the kit. The host is a pond in a dip with uplands far
## behind it.
const ROCK := 100
const MOSS := 97 | 22 << 16
const DARK := 40 | 17 << 16


func run() -> void:
	await begin()
	var spires := Document.read_path(OS.get_environment("WORLDSMITH_SOURCES")+"/temp/x/setup-Tempest_Spires_R02.json")
	var e := Vector2i(2048,1024)
	var play := []
	# A dip with an uneven rim, drawn a few cells at a time, and a pond that lies in it.
	for x: int in range(0,e.x,4):
		var t := (x-1060.0)/1060.0
		var y := 936.0-54.0*pow(absf(t),1.6)-7.0*sin(x*0.021)*minf(1.0,absf(t)*4.0)-4.0*sin(x*0.057+1.0)*minf(1.0,absf(t)*5.0)
		var deep := clampf(1.0-absf(x-1060.0)/230.0,0.0,1.0)
		var top := roundi(y+46.0*smoothstep(0.0,0.55,deep)+5.0*sin(x*0.07)*deep)
		play.append([x,top,4,e.y-top,ROCK])
		if deep <= 0.06: play.append([x,top,4,5+int(3.0*absf(sin(x*0.13))),MOSS])
		if x%52 < 20: play.append([x,top+16+x%7,4,mini(26+x%23,e.y-top-16-x%7),DARK])
		if top > 944: play.append([x,944,4,top-944,3])
	var doc := blank(e,play,backdrop(spires,e,Vector2i.ZERO,true),0.17,0.045)
	doc.document.presentation.lights = Lights.canonical([
		Lights.fresh("spot",Vector2(420,6)).merged({"name":"Gap in the crown","aim":74.0,"spread":40.0,"reach":980.0,"strength":1.5,"soft":0.5,"colour":"ffd9b0"},true),
		Lights.fresh("spot",Vector2(1120,4)).merged({"name":"Clearing","aim":96.0,"spread":46.0,"reach":1000.0,"strength":1.3,"soft":0.5,"colour":"cfd8f2"},true),
		Lights.fresh("spot",Vector2(1990,40)).merged({"name":"Low sun","aim":146.0,"spread":36.0,"reach":1100.0,"strength":1.6,"soft":0.45,"colour":"ffb98a"},true)])
	if not await open(doc,"rustleaf-hollow"): end(); return
	var over := {"overlap":"replace","rear":"replace"}
	var behind := {"overlap":"keep","rear":"keep"}
	# The ground first: crags either side, lobes between.
	await put("High crag",Vector2i(0,621),{"mirror":true,"policy":over})
	await put("Mossy crag",Vector2i(1633,690),{"mirror":true,"policy":over})
	await put("Stone shoulder",Vector2i(440,801),{"mirror":true,"policy":over})
	await put("Rock lobe",Vector2i(1470,826),{"policy":over})
	# Trees: one whole, trunk and crown; one leaning in from the right.
	await put("Spreading crown",Vector2i(0,40),{"mirror":true,"policy":over})
	await put("Buttress trunk",Vector2i(522,300),{"mirror":true,"policy":over})
	await put("Orchard arch",Vector2i(1053,0),{"mirror":true,"policy":behind})
	await put("Long canopy",Vector2i(1510,0),{"policy":over})
	# What grows on them.
	await put("Root curtain",Vector2i(1236,92),{"modules":3,"policy":behind})
	await put("Lantern pod",Vector2i(1400,120),{"policy":over})
	await put("Small pod",Vector2i(1270,112),{"policy":over})
	await put("Small pod",Vector2i(330,236),{"mirror":true,"policy":over})
	await put("Lantern pod",Vector2i(930,258),{"mirror":true,"policy":over})
	await put("Sprig",Vector2i(1560,210),{"policy":over})
	await put("Trailing sprig",Vector2i(640,560),{"policy":over})
	# Undergrowth.
	await put("Fern bank",Vector2i(700,812),{"policy":over})
	await put("Upland ferns",Vector2i(300,700),{"mirror":true,"policy":over})
	await put("Rosewort",Vector2i(1790,480),{"policy":over})
	await put("Broadleaf",Vector2i(1380,800),{"policy":over})
	await put("Litter ferns",Vector2i(1250,826),{"policy":over})
	await put("Broadleaf",Vector2i(480,760),{"mirror":true,"policy":over})
	await put("Litter ferns",Vector2i(560,836),{"mirror":true,"policy":over})
	await put("Canopy shelf",Vector2i(1762,226),{"policy":over})
	await put("Trailing sprig",Vector2i(1690,330),{"policy":over})
	await put("Creeping root",Vector2i(806,918),{"modules":4,"policy":behind})
	await finish("rustleaf-hollow","Rustleaf Hollow","A wood built from Worldsmith pieces. Everything in it can be taken, turned and grown again.",[0,0,2048,1024],{"relief":1.0,"light":1.0,"shadow":0.85,"ambient":0.56,"mirror":0.85,"foliage":1.0,"surface":1.0,"bloom":0.35,"haze":0.24,"shafts":0.9})
	end()
