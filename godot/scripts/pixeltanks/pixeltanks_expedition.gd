extends RefCounted
# Construction only: native World owns every cell and all later deformation.
# Surface samples below guide navigation, never collision or soil simulation.
const Engineering = preload("res://scripts/pixeltanks/pixeltanks_engineering_landscapes.gd")
const IDS: Array[String] = ["expedition","quarry_works","floodplain","vertical_frontier","proving_ground","open_sandbox","mountain_excavation","floodplain_works","deep_quarry","swamp_recovery","alpine_expedition","industrial_construction","cargo_route"]
const NAMES: Array[String] = ["Mechanogenesis Expedition","Quarry Works","Floodplain Engineering","Vertical Frontier","Mechanical Proving Ground","Open Sandbox","Mountain Excavation","Floodplain Works","Deep Quarry","Swamp Recovery","Alpine Expedition","Industrial Construction","Long-distance Cargo Route"]
const RECOMMENDED: Array[Vector2i] = [Vector2i(8192,1024),Vector2i(4096,1024),Vector2i(4096,1024),Vector2i(4096,2048),Vector2i(1024,512),Vector2i(2048,1024),Vector2i(8192,1024),Vector2i(4096,1024),Vector2i(4096,1024),Vector2i(4096,1024),Vector2i(8192,1024),Vector2i(4096,1024),Vector2i(8192,1024)]
const PROFILES: Dictionary = {
	"expedition":[0,.72,.045,.72,.10,.68,.16,.59,.21,.64,.28,.79,.33,.79,.39,.61,.46,.65,.51,.81,.56,.81,.63,.47,.69,.47,.76,.65,.82,.69,.88,.62,.95,.69,1,.69],
	"quarry_works":[0,.64,.10,.64,.20,.69,.30,.79,.38,.79,.48,.87,.59,.87,.68,.78,.77,.78,.88,.64,1,.64],
	"floodplain":[0,.69,.09,.69,.18,.81,.26,.83,.35,.73,.42,.73,.52,.84,.62,.84,.72,.72,.80,.72,.90,.81,1,.69],
	"vertical_frontier":[0,.93,.07,.93,.19,.82,.27,.82,.40,.62,.49,.62,.62,.42,.71,.42,.85,.22,.94,.22,1,.16],
}
const REGIONS: Dictionary = {
	"expedition":["Departure works","Foothill traverse","Dune basin","Quarry ridge","Broken viaduct","Flood crossing","Frost shelf","Basalt descent","Far works"],
	"quarry_works":["Loadout depot","Upper borrow bank","Quarry descent","Lower working face","Sorting basin","Haul ramp","Receiving works"],
	"floodplain":["Dry depot","West channel","Sediment bar","Deep channel","Engineering island","East crossing"],
	"vertical_frontier":["Valley depot","First shoulder","Anchor terrace","Middle climb","High shoulder","Summit works"],
	"proving_ground":["Comparison apron","Step ladder","Loose bed","Ice braking strip"],
	"open_sandbox":["Build area","Material bank","Open terrain"],
}
const BRIEFS: Dictionary = {
	"expedition":"Explore the continuous landscape. Prepare routes, excavate loose banks and bring equipment where it is needed.",
	"quarry_works":"Excavate loose matter, carry it up the haul ramp and deposit it in the receiving area. Cargo adds real bucket mass.",
	"floodplain":"Prepare approaches through wet sediment and channels. Use outriggers for work and rated recovery lines for difficult crossings.",
	"vertical_frontier":"Climb the long terraces. Steel posts provide visible anchor surfaces; manage cable length on steep sections.",
	"proving_ground":"Compare acceleration, braking, steps, loose soil and ice. Add another machine to the same World.",
	"open_sandbox":"Paint actual material, place machines and cargo, then operate them. Saves preserve the altered World and cargo.",
}
static func height_at(id: String, u: float) -> float:
	if id in Engineering.IDS: return Engineering.height_at(id,u)
	var profile: Array = PROFILES.get(id,[0,.72,1,.72])
	for i: int in range(2,profile.size(),2):
		if u<=float(profile[i]):
			return lerpf(float(profile[i-1]),float(profile[i+1]),clampf((u-float(profile[i-2]))/maxf(.001,float(profile[i])-float(profile[i-2])),0,1))
	return float(profile[-1])

static func definition(id: String, extent: Vector2i) -> Dictionary:
	if id in Engineering.IDS: return Engineering.definition(id,extent)
	if id not in IDS: return {}
	var rows: Array[Dictionary] = []
	var landmarks: Array[Dictionary] = []
	var surface := PackedVector2Array()
	for x: int in range(4,extent.x-4,4):
		var u: float = float(x)/extent.x
		var y: int = clampi(roundi(height_at(id,u)*extent.y),64,extent.y-24)
		var band: int = mini(7,int(u*8))
		var rock: int = [56,39,39,40,103,40,100,56][band]
		if id=="quarry_works": rock=39 if band%2==0 else 40
		elif id=="floodplain": rock=103 if band%3==1 else 56
		elif id=="vertical_frontier": rock=40 if band<5 else 100
		elif id in ["proving_ground","open_sandbox"]: rock=58
		var cap: int = _cap(id,u)
		var top_material: int = 2
		if (id=="expedition" and u>.63 and u<.70) or (id=="vertical_frontier" and u>.73): top_material=105
		elif id=="expedition" and u>.37 and u<.45: top_material=13
		_rect(rows,extent,Rect2i(x,y+cap,4,extent.y-y-cap-8),rock)
		if cap>0: _rect(rows,extent,Rect2i(x,y,4,cap),top_material)
		var waterline: int = int(extent.y*.775) if id=="floodplain" and u>.10 else int(extent.y*.785) if id=="expedition" and u>.49 and u<.56 else 0
		if waterline>0 and y>waterline: _rect(rows,extent,Rect2i(x,waterline,4,y-waterline),3)
		if x%32==4: surface.append(Vector2(x,y))
	_rect(rows,extent,Rect2i(0,extent.y-8,extent.x,8),40)
	_rect(rows,extent,Rect2i(0,0,4,extent.y),40)
	_rect(rows,extent,Rect2i(extent.x-4,0,4,extent.y),40)
	var depot_x: int = mini(160,extent.x/5)
	var depot_y: int = roundi(height_at(id,float(depot_x)/extent.x)*extent.y)
	var spawn := Vector2(depot_x,depot_y-34)
	if id=="quarry_works": spawn=Vector2(220,height_at(id,220.0/extent.x)*extent.y-48)
	_rect(rows,extent,Rect2i(24,depot_y+3,mini(260,extent.x-40),8),58)
	if id!="open_sandbox": _shed(rows,extent,Vector2i(34,depot_y))
	var names: Array = REGIONS[id]
	for i: int in range(names.size()):
		var u: float = .06+float(i)/maxi(1,names.size()-1)*.88
		landmarks.append({"name":names[i],"position":Vector2(u*extent.x,height_at(id,u)*extent.y),"brief":BRIEFS[id],"region":i})
	landmarks[0]["position"]=Vector2(depot_x,depot_y)
	if id in ["expedition","quarry_works"]:
		var bank_x: int = mini(380,extent.x-160)
		var bank_y: int = roundi(height_at(id,float(bank_x)/extent.x)*extent.y)
		_mound(rows,extent,bank_x,bank_y,88,18,2)
		landmarks.insert(1,{"name":"Borrow pit","position":Vector2(bank_x,bank_y),"brief":"Lower the bucket into the bank. M collects; N deposits at the mouth.","region":0})
		_bridge(rows,extent,int(extent.x*.46),roundi(height_at(id,.46)*extent.y)-42,mini(220,extent.x/16))
		for u: float in [.29,.76]: _mound(rows,extent,int(extent.x*u),roundi(height_at(id,u)*extent.y),80,20,2)
		if id=="quarry_works": landmarks.insert(2,{"name":"Working face","position":Vector2(655,height_at(id,655.0/extent.x)*extent.y),"brief":"Brake on approach. Deploy supports, lower the cutting mouth and collect native matter.","region":0})
	elif id=="proving_ground":
		for i: int in range(5): _rect(rows,extent,Rect2i(300+i*18,depot_y-3*(i+1),18,3*(i+1)),58)
		_mound(rows,extent,extent.x*3/5,depot_y,84,15,2)
		_rect(rows,extent,Rect2i(extent.x*4/5,depot_y-2,90,2),9)
	elif id=="vertical_frontier":
		for u: float in [.24,.48,.70,.90]:
			var x: int = int(extent.x*u)
			var y: int = roundi(height_at(id,u)*extent.y)
			_rect(rows,extent,Rect2i(x,y-42,7,42),62)
			_rect(rows,extent,Rect2i(x-4,y-42,15,5),76)
	return {"id":id,"extent":extent,"spawn":spawn,"rectangles":rows,"landmarks":landmarks,"title":NAMES[IDS.find(id)],"seed":841,"surface_profile":surface,"recommended_extent":RECOMMENDED[IDS.find(id)],"brief":BRIEFS[id],"edition":"mechanogenesis-001"}

static func _cap(id: String,u: float) -> int:
	if u<.04: return 0
	match id:
		"expedition":
			if u>.20 and u<.35: return 18
			if u>.37 and u<.45: return 8
			if u>.49 and u<.56: return 10
			if u>.63 and u<.70: return 6
			if u>.74 and u<.85: return 12
		"quarry_works": return 18 if u>.16 and u<.67 else 0
		"floodplain": return 10 if u>.12 and u<.95 else 0
		"vertical_frontier": return 6 if u>.73 else (10 if u>.30 and u<.42 else 0)
		"proving_ground": return 10 if u>.48 and u<.70 else 0
		"open_sandbox": return 16 if u>.35 and u<.75 else 0
	return 0

static func _rect(rows: Array[Dictionary],extent: Vector2i,rect: Rect2i,material: int) -> void:
	var clipped: Rect2i = rect.intersection(Rect2i(Vector2i.ZERO,extent))
	if clipped.size.x>0 and clipped.size.y>0: rows.append({"origin":clipped.position,"size":clipped.size,"material":material})

static func _mound(rows: Array[Dictionary],extent: Vector2i,x: int,y: int,width: int,height: int,material: int) -> void:
	for offset: int in range(0,width,4):
		var h: int = maxi(1,int(height*(1.0-absf(2.0*offset/maxi(1,width)-1.0))))
		_rect(rows,extent,Rect2i(x+offset,y-h,4,h),material)

static func _shed(rows: Array[Dictionary],extent: Vector2i,at: Vector2i) -> void:
	_rect(rows,extent,Rect2i(at.x,at.y-32,4,32),57)
	_rect(rows,extent,Rect2i(at.x+42,at.y-32,4,32),57)
	_rect(rows,extent,Rect2i(at.x-5,at.y-36,56,4),64)
	_rect(rows,extent,Rect2i(at.x+8,at.y-28,30,2),77)
	_rect(rows,extent,Rect2i(at.x,at.y-3,46,3),58)

static func _bridge(rows: Array[Dictionary],extent: Vector2i,x: int,y: int,width: int) -> void:
	_rect(rows,extent,Rect2i(x,y,width,6),62)
	for offset: int in [0,width/2,width-8]: _rect(rows,extent,Rect2i(x+offset,y+6,8,42),58)
	_rect(rows,extent,Rect2i(x,y-2,width,2),76)
