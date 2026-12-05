extends RefCounted
# Authored initial conditions only; the native World owns all later changes.
const IDS: Array[String] = ["mountain_excavation","floodplain_works","deep_quarry","swamp_recovery","alpine_expedition","industrial_construction","cargo_route"]
const NAMES: Array[String] = ["Mountain Excavation","Floodplain Works","Deep Quarry","Swamp Recovery","Alpine Expedition","Industrial Construction","Long-distance Cargo Route"]
const RECOMMENDED: Array[Vector2i] = [Vector2i(8192,1024),Vector2i(4096,1024),Vector2i(4096,1024),Vector2i(4096,1024),Vector2i(8192,1024),Vector2i(4096,1024),Vector2i(8192,1024)]
const SAND: int = 2
const WATER: int = 3
const ICE: int = 9
const STONE: int = 13
const SANDSTONE: int = 39
const GRANITE: int = 40
const PACKED_EARTH: int = 56
const CONCRETE: int = 58
const STEEL: int = 62
const CLAY: int = 103
const SNOW: int = 105
# Horizontal fraction, vertical fraction. First plateau admits large machines.
const ROUTES: Dictionary = {
	"mountain_excavation":[0,.77,.12,.77,.24,.66,.34,.66,.46,.52,.57,.52,.69,.39,.78,.39,.90,.31,1,.31],
	"floodplain_works":[0,.68,.12,.68,.22,.83,.32,.83,.41,.72,.49,.72,.60,.86,.69,.86,.79,.69,.88,.69,1,.73],
	"deep_quarry":[0,.56,.12,.56,.28,.72,.37,.72,.48,.88,.62,.88,.72,.76,.82,.76,.94,.57,1,.57],
	"swamp_recovery":[0,.71,.12,.71,.23,.80,.34,.80,.44,.76,.52,.76,.62,.83,.76,.83,.87,.70,1,.70],
	"alpine_expedition":[0,.81,.12,.81,.24,.68,.32,.68,.45,.49,.54,.49,.67,.35,.75,.35,.88,.57,1,.57],
	"industrial_construction":[0,.70,.14,.70,.23,.66,.34,.66,.45,.74,.57,.74,.65,.70,.79,.70,.90,.65,1,.65],
	"cargo_route":[0,.71,.12,.71,.24,.63,.34,.63,.46,.79,.57,.79,.68,.60,.78,.60,.89,.70,1,.70],
}
const REGIONS: Dictionary = {
	"mountain_excavation":["Valley staging","Lower borrow bank","Bench cut","Mid-level haul road","Upper aggregate bench","Summit delivery"],
	"floodplain_works":["Dry depot","West drainage basin","Sediment bar","Deep channel","East construction island","High receiving ground"],
	"deep_quarry":["Headworks","Upper working bench","Lower ramp","Deep extraction floor","Return ramp","Aggregate receiving yard"],
	"swamp_recovery":["Recovery depot","Wet sand approach","Clay shoulder","Soft crossing","Recovery ramp","Dry safe zone"],
	"alpine_expedition":["Valley depot","Snow line","First terrace","High snowfield","Pass","Descent refuge"],
	"industrial_construction":["Materials depot","Grading apron","Borrow area","Foundation basin","Assembly platform","Receiving works"],
	"cargo_route":["Departure terminal","First climb","Aggregate stop","Low basin","Long uphill haul","Far terminal"],
}
const BRIEFS: Dictionary = {
	"mountain_excavation":"Excavate the benches and carry loose material uphill to the summit. Use recovery lines if required.",
	"floodplain_works":"Grade approaches, recover sediment from the basins and carry it to higher ground.",
	"deep_quarry":"Descend the haul road, excavate loose deposits and carry them out of the quarry.",
	"swamp_recovery":"Cross wet sand and clay shoulders with amphibious and recovery equipment.",
	"alpine_expedition":"Traverse snow-covered terraces and manage braking on the descent.",
	"industrial_construction":"Collect from the aggregate banks, grade the apron and fill the foundation basin.",
	"cargo_route":"Move cargo from departure to the far terminal across a continuous 8192-cell route.",
}

static func height_at(id: String, u: float) -> float:
	var profile: Array = ROUTES[id]
	var fraction: float = clampf(u,0.0,1.0)
	for index: int in range(2,profile.size(),2):
		if fraction<=float(profile[index]):
			var t: float=(fraction-float(profile[index-2]))/(float(profile[index])-float(profile[index-2]))
			return lerpf(float(profile[index-1]),float(profile[index+1]),t)
	return float(profile[-1])

static func _surface(id: String,extent: Vector2i,x: int) -> int:
	return clampi(roundi(height_at(id,float(x)/float(extent.x))*extent.y),64,extent.y-48)

static func _rect(rows: Array[Dictionary],extent: Vector2i,rect: Rect2i,material: int) -> void:
	var clipped: Rect2i=rect.intersection(Rect2i(Vector2i.ZERO,extent))
	if clipped.size.x>0 and clipped.size.y>0:
		rows.append({"origin":clipped.position,"size":clipped.size,"material":material})

static func _cap(id: String,u: float) -> Vector2i:
	# x: thickness; y: existing material ID, never a new material.
	if u<.13 or u>.95: return Vector2i(0,SAND)
	match id:
		"mountain_excavation": return Vector2i(18,SAND if u<.58 else STONE)
		"floodplain_works": return Vector2i(14,SAND)
		"deep_quarry": return Vector2i(24,SAND if u<.65 else STONE)
		"swamp_recovery": return Vector2i(18,SAND if u<.8 else CLAY)
		"alpine_expedition": return Vector2i(12,SNOW if u>.28 else STONE)
		"industrial_construction": return Vector2i(16,SAND if u<.63 else STONE)
		"cargo_route": return Vector2i(10,STONE if u<.36 or u>.70 else SAND)
	return Vector2i.ZERO

static func _waterline(id: String,u: float,extent: Vector2i) -> int:
	if id=="floodplain_works" and u>.14 and u<.80: return roundi(extent.y*.79)
	if id=="swamp_recovery" and u>.15 and u<.86: return roundi(extent.y*.77)
	return 0

static func _bank(rows: Array[Dictionary],id: String,extent: Vector2i,u: float,material: int) -> void:
	var center: int=roundi(extent.x*u)
	var half_width: int=mini(48,extent.x/24)
	for dx: int in range(-half_width,half_width,4):
		var x: int=center+dx
		var h: int=maxi(1,roundi(19.0*(1.0-absf(float(dx))/maxi(1,half_width))))
		var y: int=_surface(id,extent,x)
		_rect(rows,extent,Rect2i(x,y-h,4,h),material)

static func definition(id: String,extent: Vector2i) -> Dictionary:
	if id not in IDS or extent.x<512 or extent.y<512: return {}
	var rows: Array[Dictionary]=[]
	var landmarks: Array[Dictionary]=[]
	var surface:=PackedVector2Array()
	for x: int in range(4,extent.x-4,4):
		var u: float=float(x)/extent.x
		var y: int=_surface(id,extent,x)
		var cap: Vector2i=_cap(id,u)
		var rock: int=GRANITE if id in ["mountain_excavation","deep_quarry","alpine_expedition"] else PACKED_EARTH
		if id=="deep_quarry" and u>.3 and u<.7: rock=SANDSTONE
		if id=="industrial_construction": rock=CONCRETE
		if id=="swamp_recovery" and u>.33 and u<.56: rock=CLAY
		# The loaded Mammoth grounded on its own early PackedEarth ruts at
		# the departure terminal. Build a flush structural loading apron across
		# the whole original flat approach; the graded/soft route beyond it is
		# unchanged. No additional bearing force or altered vehicle rating.
		var apron_depth: int=16 if id=="cargo_route" and u<.12 else 0
		if apron_depth>0:
			_rect(rows,extent,Rect2i(x,y,4,apron_depth),CONCRETE)
			_rect(rows,extent,Rect2i(x,y+apron_depth,4,extent.y-y-apron_depth-8),rock)
		else:
			_rect(rows,extent,Rect2i(x,y+cap.x,4,extent.y-y-cap.x-8),rock)
		if cap.x>0: _rect(rows,extent,Rect2i(x,y,4,cap.x),cap.y)
		var waterline: int=_waterline(id,u,extent)
		if waterline>0 and y>waterline: _rect(rows,extent,Rect2i(x,waterline,4,y-waterline),WATER)
		if x%32==4: surface.append(Vector2(x,y))
	_rect(rows,extent,Rect2i(0,extent.y-8,extent.x,8),CONCRETE)
	_rect(rows,extent,Rect2i(0,0,4,extent.y),CONCRETE)
	_rect(rows,extent,Rect2i(extent.x-4,0,4,extent.y),CONCRETE)
	var spawn_x: int=mini(160,extent.x/5)
	var spawn_y: int=_surface(id,extent,spawn_x)
	var spawn:=Vector2(spawn_x,spawn_y-46)
	var regions: Array=REGIONS[id]
	for index: int in range(regions.size()):
		var u: float=.06+.88*float(index)/float(regions.size()-1)
		var x: int=roundi(u*extent.x)
		landmarks.append({"name":regions[index],"position":Vector2(x,_surface(id,extent,x)),"brief":BRIEFS[id],"region":index})
	landmarks[0]["position"]=Vector2(spawn_x,spawn_y)
	for u: float in [.24,.59]:
		if _waterline(id,u,extent)==0: _bank(rows,id,extent,u,SAND if u<.5 else STONE)
	for u: float in [.10,.50,.90]:
		if _waterline(id,u,extent)>0: continue
		var x: int=roundi(u*extent.x)
		_rect(rows,extent,Rect2i(x-12,_surface(id,extent,x)+1,24,5),STEEL)
	if id=="alpine_expedition":
		var x: int=roundi(extent.x*.69)
		_rect(rows,extent,Rect2i(x,_surface(id,extent,x)-2,mini(72,extent.x/24),2),ICE)
	return {"id":id,"extent":extent,"spawn":spawn,"rectangles":rows,"landmarks":landmarks,
		"title":NAMES[IDS.find(id)],"seed":841002,"surface_profile":surface,
		"recommended_extent":RECOMMENDED[IDS.find(id)],"brief":BRIEFS[id],
		"edition":"mechanogenesis-001","engineering_edition":"mechanical-002"}
