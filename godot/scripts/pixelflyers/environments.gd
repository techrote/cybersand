extends RefCounted

# Sparse authored native-material recipes. Dimensions are width,height here;
# owner-facing labels explicitly display height x width. No dense sky volume,
# per-frame minimap rebuilding or decorative collision substitute is created.
const VERSION := 1
const CanvasLimits = preload("res://scripts/workbench_canvas_limits.gd")
const IDS := ["skyline","stratos","velocity_range","tempest","aerolab","archipelago","relay","canyon_run","thermal_frontier","firewatch","airframe_range","alpine_soaring","canyon_descent","thermal_archipelago","storm_corridor","industrial_airlift","mountain_wave"]
const CANVASES := [Vector2i(512,512),Vector2i(1024,1024),Vector2i(2048,512),
	Vector2i(2048,1024),Vector2i(4096,1024),Vector2i(8192,1024),Vector2i(4096,2048)]
const DEFAULTS := {"skyline":Vector2i(8192,1024),"stratos":Vector2i(4096,2048),
	"velocity_range":Vector2i(2048,512),"tempest":Vector2i(2048,1024),
	"aerolab":Vector2i(512,512),"archipelago":Vector2i(4096,1024),"relay":Vector2i(2048,1024),
	"canyon_run":Vector2i(8192,1024),"thermal_frontier":Vector2i(8192,1024),"firewatch":Vector2i(4096,1024),"airframe_range":Vector2i(1024,1024),
	"alpine_soaring":Vector2i(8192,1024),"canyon_descent":Vector2i(8192,1024),"thermal_archipelago":Vector2i(8192,1024),"storm_corridor":Vector2i(8192,1024),"industrial_airlift":Vector2i(8192,1024),"mountain_wave":Vector2i(4096,2048)}
const TITLES := {"skyline":"SKYLINE — coastal exploration","stratos":"STRATOS — vertical atmosphere",
	"velocity_range":"VELOCITY RANGE — traversal laboratory","tempest":"TEMPEST — weather encounters",
	"aerolab":"AEROLAB — structure and material experiments","archipelago":"ARCHIPELAGO — water operations",
	"relay":"RELAY — environmental logistics","canyon_run":"CANYON RUN — ridge and low routes",
	"thermal_frontier":"THERMAL FRONTIER — soaring expedition","firewatch":"FIREWATCH — water and woodland",
	"airframe_range":"AIRFRAME RANGE — damage and recovery",
	"alpine_soaring":"ALPINE SOARING — ridge soaring","canyon_descent":"CANYON DESCENT — continuous descending route","thermal_archipelago":"THERMAL ARCHIPELAGO — island lift and Water","storm_corridor":"STORM CORRIDOR — gust and shear","industrial_airlift":"INDUSTRIAL AIRLIFT — cargo route","mountain_wave":"MOUNTAIN WAVE — alternating lift and sink"}
const MAX_RECTANGLES := 32768
const WALL := 58
const STONE := 13
const WATER := 3
const SAND := 2
const WOOD := 7
const SMOKE := 4
const STEAM := 22
const DUST := 14
const FIRE := 6
const PLANT := 11
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")

static func catalog() -> Array:
	var result: Array = []
	for id: String in IDS:
		result.append({"id":id,"title":TITLES[id],"extent":DEFAULTS[id]})
	return result

static func canvas_label(extent: Vector2i) -> String:
	return "%d high × %d wide" % [extent.y,extent.x]

static func build(id: String, extent: Vector2i = Vector2i.ZERO, seed: int = 1) -> Dictionary:
	if not id in IDS or seed < 0 or seed > 2147483647: return {}
	if extent == Vector2i.ZERO: extent = DEFAULTS[id]
	if not extent in CANVASES or not CanvasLimits.valid(extent): return {}
	var result := {"version":VERSION,"id":id,"title":TITLES[id],"extent":extent,"seed":seed,
		"edits":[],"landmarks":[],"objectives":[],"spawn":Vector2(0.08*extent.x,0.58*extent.y),
		"weather":"clear","atmosphere":{},"material_regions":[],"depot_regions":[],
		"description":"","construction_cells":0,"volatile_material_cells":0}
	# Thin impervious base and edge posts contain materials without blocking sky.
	_box(result,Rect2i(0,extent.y-6,extent.x,6),WALL)
	_box(result,Rect2i(0,extent.y-80,3,74),WALL)
	_box(result,Rect2i(extent.x-3,extent.y-80,3,74),WALL)
	match id:
		"skyline": _skyline(result)
		"stratos": _stratos(result)
		"velocity_range": _velocity(result)
		"tempest": _tempest(result)
		"aerolab": _aerolab(result)
		"archipelago": _archipelago(result)
		"relay": _relay(result)
		"canyon_run": _canyon(result)
		"thermal_frontier": _frontier(result)
		"firewatch": _firewatch(result)
		"airframe_range": _airframe_range(result)
		"alpine_soaring": _alpine_soaring(result)
		"canyon_descent": _canyon_descent(result)
		"thermal_archipelago": _thermal_archipelago(result)
		"storm_corridor": _storm_corridor(result)
		"industrial_airlift": _industrial_airlift(result)
		"mountain_wave": _mountain_wave(result)
	result.atmosphere = Atmosphere.preset(result.weather,Vector2(extent))
	result.atmosphere.seed = seed
	if id=="thermal_frontier":
		# Navigation must identify the same admitted columns that exert force.
		for primitive: Dictionary in result.atmosphere.get("lab_primitives",[]):
			if str(primitive.kind) not in ["thermal","downdraft"]: continue
			var position := Vector2(float(primitive.center[0]),float(primitive.center[1]))
			result.landmarks.append({"id":str(primitive.id),"label":"Warm rising air / glide departure" if primitive.kind=="thermal" else "Descending air / sink corridor",
				"position":position,"kind":"atmosphere","radius":float(primitive.radius[0])})
	# Analytic thermal positions match terrain landmarks; they are authored
	# updraft approximations, not temperature-derived fluid dynamics.
	if id in ["skyline","stratos"]:
		result.atmosphere.regions = [_thermal("ridge-updraft",Vector2(0.53*extent.x,0.49*extent.y),
			Vector2(maxf(56.0,extent.x*0.06),extent.y*0.43),72.0)]
	# Retain the original reference wind terms. Bounded cloud transport adds
	# presentation and scalars without duplicating aerodynamic wind forces.
	if id in ["skyline","stratos","archipelago","tempest"]:
		var visual := Atmosphere.preset("stratos" if id=="stratos" else "expedition",Vector2(extent))
		result.atmosphere["transport"] = visual.transport.duplicate(true)
	if result.edits.size()>MAX_RECTANGLES: return {}
	result.objectives = _objectives(result.landmarks)
	return result

static func _box(scene: Dictionary, rectangle: Rect2i, material: int) -> void:
	var clipped := rectangle.intersection(Rect2i(Vector2i.ZERO,scene.extent))
	if not clipped.has_area(): return
	scene.edits.append([clipped.position.x,clipped.position.y,clipped.size.x,clipped.size.y,material])
	scene.construction_cells += clipped.get_area()
	if material in [WATER,SAND,SMOKE,STEAM,DUST,FIRE,PLANT]: scene.volatile_material_cells += clipped.get_area()

static func _rect(scene: Dictionary, x: float, y: float, width: float, height: float, material: int) -> void:
	var extent: Vector2i = scene.extent
	_box(scene,Rect2i(roundi(x*extent.x),roundi(y*extent.y),maxi(1,roundi(width*extent.x)),maxi(1,roundi(height*extent.y))),material)

static func _landmark(scene: Dictionary, id: String, label: String, x: float, y: float, kind: String = "destination") -> void:
	var extent: Vector2i = scene.extent
	scene.landmarks.append({"id":id,"label":label,"position":Vector2(x*extent.x,y*extent.y),"kind":kind,
		"radius":maxf(22.0,minf(extent.x,extent.y)*0.045)})

static func _platform(scene: Dictionary, x: float, y: float, width: float) -> void:
	_rect(scene,x,y,width,0.012,WALL)
	_rect(scene,x+0.008,y+0.012,0.004,0.06,WOOD)
	_rect(scene,x+width-0.012,y+0.012,0.004,0.06,WOOD)

static func _mountain(scene: Dictionary, left: float, width: float, peak: float, base: float, steps: int = 28) -> void:
	for index: int in steps:
		var t := (float(index)+0.5)/float(steps)
		var ridge := 1.0-absf(2.0*t-1.0)
		var top := base-(base-peak)*ridge
		_rect(scene,left+width*float(index)/float(steps),top,width/float(steps)+0.002,1.0-top,WALL)

static func _basin(scene: Dictionary, x: float, y: float, width: float, depth: float, label: String) -> void:
	var extent: Vector2i = scene.extent
	var left := roundi(x*extent.x)
	var top := roundi(y*extent.y)
	var size := Vector2i(maxi(12,roundi(width*extent.x)),maxi(8,roundi(depth*extent.y)))
	_box(scene,Rect2i(left-3,top,3,size.y+3),WALL)
	_box(scene,Rect2i(left+size.x,top,3,size.y+3),WALL)
	_box(scene,Rect2i(left-3,top+size.y,size.x+6,3),WALL)
	_box(scene,Rect2i(left,top+2,size.x,size.y-2),WATER)
	scene.material_regions.append({"id":label,"material":WATER,"rect":Rect2i(left,top+2,size.x,size.y-2),"role":"reservoir"})

static func _cloud(scene: Dictionary, x: float, y: float, material: int = STEAM) -> void:
	var extent: Vector2i = scene.extent
	# Bounded actual material patch independent of world dimensions.
	var origin := Vector2i(roundi(x*extent.x),roundi(y*extent.y))
	var region := Rect2i(origin,Vector2i(48,8)).intersection(Rect2i(Vector2i.ZERO,extent))
	_box(scene,region,material)
	scene.material_regions.append({"id":"cloud-%d" % scene.material_regions.size(),"material":material,"rect":region,
		"role":"finite native material cloud"})

static func _skyline(scene: Dictionary) -> void:
	scene.description = "Airfield, industrial coast, reservoir, mountain thermals, vapour layer and remote research island."
	_rect(scene,0.0,0.82,0.20,0.18,WALL)
	_platform(scene,0.03,0.78,0.12)
	for index: int in 4:
		_rect(scene,0.20+float(index)*0.028,0.72-float(index%2)*0.09,0.018,0.28,WALL)
	_cloud(scene,0.265,0.57,SMOKE)
	_basin(scene,0.33,0.84,0.12,0.10,"reservoir")
	_mountain(scene,0.47,0.20,0.35,0.91)
	_cloud(scene,0.64,0.28)
	_cloud(scene,0.72,0.34)
	_basin(scene,0.73,0.85,0.20,0.10,"coastal-water")
	_rect(scene,0.93,0.79,0.07,0.21,WALL)
	_platform(scene,0.94,0.74,0.045)
	scene.weather = "thermals"
	_landmark(scene,"airfield","Flight depot",0.09,0.73,"landing")
	_landmark(scene,"works","Industrial stacks",0.25,0.52)
	_landmark(scene,"reservoir","Reservoir",0.39,0.78,"water")
	_landmark(scene,"summit","Ridge thermal",0.57,0.27,"atmosphere")
	_landmark(scene,"cloud","Vapour layer",0.70,0.30,"atmosphere")
	_landmark(scene,"station","Distant research station",0.96,0.68,"landing")

static func _stratos(scene: Dictionary) -> void:
	scene.description = "Deep valley, stepped mountain wall, high-altitude platforms and density/wind-shear observation."
	_rect(scene,0.0,0.91,0.23,0.09,WALL)
	_mountain(scene,0.28,0.30,0.22,0.96,40)
	_mountain(scene,0.63,0.26,0.43,0.96,32)
	_platform(scene,0.12,0.70,0.09)
	_platform(scene,0.17,0.46,0.07)
	_platform(scene,0.12,0.20,0.08)
	_platform(scene,0.82,0.12,0.12)
	_basin(scene,0.52,0.88,0.09,0.07,"valley-lake")
	_cloud(scene,0.17,0.34)
	_cloud(scene,0.62,0.18)
	scene.spawn = Vector2(scene.extent.x*0.10,scene.extent.y*0.83)
	scene.weather = "shear"
	_landmark(scene,"valley","Valley departure",0.10,0.85,"landing")
	_landmark(scene,"lower","Lower observation platform",0.16,0.65,"landing")
	_landmark(scene,"middle","Middle platform",0.20,0.40,"landing")
	_landmark(scene,"upper","Upper platform",0.16,0.15,"landing")
	_landmark(scene,"observatory","High observatory",0.88,0.07,"landing")

static func _velocity(scene: Dictionary) -> void:
	scene.description = "Long clear flight corridor, alternating native-material gate towers and marked region crossings."
	_rect(scene,0.0,0.88,1.0,0.12,WALL)
	_platform(scene,0.02,0.80,0.12)
	for index: int in 12:
		var x := 0.17+float(index)*0.065
		var high := 0.70 if index%2==0 else 0.78
		_rect(scene,x,high,0.009,0.18,WALL)
		_landmark(scene,"gate-%02d" % index,"Range gate %d" % (index+1),x+0.0045,0.42+0.10*float(index%2),"gate")
	_platform(scene,0.90,0.76,0.075)
	scene.spawn = Vector2(scene.extent.x*0.06,scene.extent.y*0.43)
	_landmark(scene,"range-end","Range turnaround",0.95,0.45,"destination")

static func _tempest(scene: Dictionary) -> void:
	scene.description = "Finite native steam/smoke/dust clouds, rain water and an analytic gusting turbulent wind field."
	_rect(scene,0.0,0.90,1.0,0.10,WALL)
	_platform(scene,0.025,0.81,0.11)
	_mountain(scene,0.49,0.19,0.53,0.90)
	for index: int in 6:
		_cloud(scene,0.22+float(index)*0.105,0.25+0.09*float(index%3),[STEAM,SMOKE,DUST][index%3])
	for index: int in 16:
		_rect(scene,0.30+float(index)*0.025,0.20+float(index%3)*0.025,0.001,0.009,WATER)
	_basin(scene,0.76,0.82,0.16,0.07,"rain-basin")
	scene.weather = "storm"
	_landmark(scene,"clouds","Mixed material clouds",0.40,0.35,"atmosphere")
	_landmark(scene,"turbulence","Mountain turbulence",0.60,0.40,"atmosphere")
	_landmark(scene,"shelter","Sheltered water basin",0.84,0.75,"water")

static func _aerolab(scene: Dictionary) -> void:
	scene.description = "Open structural observation volume, water basin, payload deposition tray and a native cellular fire witness."
	_rect(scene,0.0,0.92,1.0,0.08,WALL)
	_platform(scene,0.03,0.80,0.18)
	_basin(scene,0.26,0.79,0.23,0.10,"water-lab")
	_rect(scene,0.55,0.85,0.18,0.012,WALL)
	_rect(scene,0.55,0.79,0.006,0.06,WALL)
	_rect(scene,0.724,0.79,0.006,0.06,WALL)
	_rect(scene,0.80,0.86,0.12,0.025,WOOD)
	_rect(scene,0.81,0.84,0.10,0.02,FIRE)
	scene.spawn = Vector2(scene.extent.x*0.18,scene.extent.y*0.64)
	_landmark(scene,"structure","Structure inspection area",0.18,0.66,"lab")
	_landmark(scene,"basin","Water laboratory",0.37,0.73,"water")
	_landmark(scene,"deposition","Material deposition tray",0.64,0.74,"delivery")
	_landmark(scene,"fire","Fire suppression witness",0.86,0.76,"delivery")

static func _archipelago(scene: Dictionary) -> void:
	scene.description = "Three linked native-water basins, island airstrips and a sheltered collection harbour."
	_basin(scene,0.02,0.84,0.29,0.10,"western-sea")
	_basin(scene,0.34,0.84,0.28,0.10,"central-sea")
	_basin(scene,0.66,0.84,0.31,0.10,"eastern-sea")
	for island: Array in [[0.06,0.12],[0.43,0.09],[0.82,0.10]]:
		_rect(scene,island[0],0.77,island[1],0.18,WALL)
		_platform(scene,island[0]+0.01,0.73,island[1]-0.02)
	_cloud(scene,0.59,0.31)
	scene.weather = "crosswind"
	_landmark(scene,"west","Western island depot",0.12,0.67,"landing")
	_landmark(scene,"harbour","Collection harbour",0.28,0.76,"water")
	_landmark(scene,"central","Central island",0.48,0.67,"landing")
	_landmark(scene,"east","Eastern island",0.87,0.67,"landing")

static func _relay(scene: Dictionary) -> void:
	scene.description = "Water and sand depots, collecting basin, deposition pit and actual cellular woodland fire."
	_rect(scene,0.0,0.90,1.0,0.10,WALL)
	_platform(scene,0.02,0.79,0.12)
	_basin(scene,0.18,0.78,0.14,0.10,"collection-depot")
	_rect(scene,0.36,0.82,0.09,0.07,SAND)
	_rect(scene,0.52,0.87,0.16,0.012,WALL)
	_rect(scene,0.52,0.80,0.006,0.07,WALL)
	_rect(scene,0.674,0.80,0.006,0.07,WALL)
	for index: int in 6:
		var x := 0.76+float(index)*0.028
		_rect(scene,x,0.79,0.006,0.11,WOOD)
		_rect(scene,x-0.005,0.76,0.018,0.045,PLANT)
	_rect(scene,0.77,0.86,0.12,0.015,FIRE)
	scene.depot_regions = [{"material":WATER,"rect":Rect2i(roundi(scene.extent.x*0.18),roundi(scene.extent.y*0.78),roundi(scene.extent.x*0.14),roundi(scene.extent.y*0.10))},
		{"material":SAND,"rect":Rect2i(roundi(scene.extent.x*0.36),roundi(scene.extent.y*0.82),roundi(scene.extent.x*0.09),roundi(scene.extent.y*0.07))}]
	_landmark(scene,"base","Logistics depot",0.08,0.73,"landing")
	_landmark(scene,"load-water","Water collection",0.25,0.72,"water")
	_landmark(scene,"load-sand","Sand depot",0.405,0.76,"delivery")
	_landmark(scene,"pit","Delivery pit",0.60,0.74,"delivery")
	_landmark(scene,"woodland","Woodland fire",0.84,0.69,"delivery")

static func _tree(scene: Dictionary, x: float, ground: float, height: float = 0.045) -> void:
	var extent: Vector2i = scene.extent
	var px := roundi(x*extent.x)
	var bottom := roundi(ground*extent.y)
	var tall := maxi(12,roundi(height*extent.y))
	_box(scene,Rect2i(px,bottom-tall,3,tall),WOOD)
	_box(scene,Rect2i(px-7,bottom-tall-5,17,10),PLANT)
	_box(scene,Rect2i(px-4,bottom-tall-10,11,6),PLANT)

static func _rolling_ground(scene: Dictionary, heights: Array, stone_cap: bool = true) -> void:
	var steps := 160
	var extent: Vector2i = scene.extent
	for index: int in steps:
		var progress := float(index)/float(steps-1)*float(heights.size()-1)
		var segment := mini(int(progress),heights.size()-2)
		var t := smoothstep(0.0,1.0,progress-float(segment))
		var top := lerpf(float(heights[segment]),float(heights[segment+1]),t)
		var x0 := floori(float(index)*extent.x/steps)
		var x1 := ceili(float(index+1)*extent.x/steps)
		var y := roundi(top*extent.y)
		_box(scene,Rect2i(x0,y,x1-x0,extent.y-y),WALL)
		if stone_cap: _box(scene,Rect2i(x0,y,x1-x0,2),STONE)

static func _canyon(scene: Dictionary) -> void:
	scene.description = "A continuous expedition through open valleys, narrow rock gates and a high bypass. Ridge lift and lee turbulence reward route choice; sheltered airstrips offer recovery points."
	scene.weather = "canyon"
	_rolling_ground(scene,[0.85,0.85,0.93,0.79,0.90,0.72,0.92,0.68,0.89,0.83,0.91,0.84])
	_platform(scene,0.025,0.81,0.09)
	for route: Array in [[0.22,0.60,0.055],[0.39,0.46,0.07],[0.60,0.56,0.06],[0.78,0.41,0.075]]:
		_rect(scene,route[0],route[1],0.008,0.94-route[1],WALL)
		_rect(scene,route[0]+route[2],route[1],0.008,0.94-route[1],WALL)
		_rect(scene,route[0],route[1],route[2]+0.008,0.014,WALL)
		_landmark(scene,"arch-%d" % scene.landmarks.size(),"Rock arch: lower passage / upper bypass",route[0]+route[2]*0.5,route[1]+0.12,"gate")
	_basin(scene,0.47,0.88,0.075,0.05,"canyon-river")
	_platform(scene,0.32,0.72,0.06)
	_platform(scene,0.90,0.77,0.075)
	for index: int in 12: _tree(scene,0.03+index*0.006,0.85,0.025)
	scene.spawn = Vector2(scene.extent.x*0.065,scene.extent.y*0.66)
	_landmark(scene,"depot","Canyon departure",0.065,0.75,"landing")
	_landmark(scene,"refuge","Valley refuge",0.35,0.66,"landing")
	_landmark(scene,"river","River collection inlet",0.50,0.82,"water")
	_landmark(scene,"finish","Eastern ridge airstrip",0.94,0.70,"landing")

static func _frontier(scene: Dictionary) -> void:
	scene.description = "Long rolling ridges and broad basins make room to climb and glide. Follow the marked warm columns, cross the sink corridors, and choose one of four landing areas."
	scene.weather = "thermal_frontier"
	_rolling_ground(scene,[0.86,0.86,0.94,0.72,0.84,0.91,0.61,0.80,0.94,0.75,0.86,0.86])
	for landing: Array in [[0.025,0.81,0.10],[0.28,0.70,0.07],[0.58,0.57,0.07],[0.90,0.81,0.075]]:
		_platform(scene,landing[0],landing[1],landing[2])
		_landmark(scene,"strip-%d" % scene.landmarks.size(),"Ridge landing area",landing[0]+landing[2]*0.5,landing[1]-0.05,"landing")
	_basin(scene,0.43,0.88,0.08,0.06,"frontier-lake")
	for index: int in 18: _tree(scene,0.022+index*0.004,0.86,0.025+float(index%3)*0.008)
	scene.spawn = Vector2(scene.extent.x*0.065,scene.extent.y*0.56)

static func _firewatch(scene: Dictionary) -> void:
	_relay(scene)
	scene.description = "A continuous lowland Water-supply route to actual burning woodland. Collect whole Water cells, carry their mass, then release above the fire through the native transfer contract."
	scene.weather = "expedition"
	for index: int in 24: _tree(scene,0.74+float(index)*0.008,0.90,0.03+float(index%4)*0.012)
	_platform(scene,0.65,0.76,0.06)
	_landmark(scene,"firewatch","Forward observation strip",0.68,0.69,"landing")

static func _airframe_range(scene: Dictionary) -> void:
	_aerolab(scene)
	scene.description = "An integrated proving ground: approach the two native impact barriers, modify linkage or engine supports, recover the surviving aircraft and inspect continuing fragments. Impact damage starts enabled."
	_rect(scene,0.53,0.38,0.012,0.28,WALL)
	_rect(scene,0.71,0.28,0.012,0.36,WALL)
	_platform(scene,0.05,0.72,0.19)
	_landmark(scene,"impact-low","Low impact barrier",0.53,0.35,"lab")
	_landmark(scene,"impact-high","High impact barrier",0.71,0.23,"lab")
	scene.spawn = Vector2(scene.extent.x*0.16,scene.extent.y*0.48)

# Renaissance routes retain the bounded native rectangle writer.
static func _alpine_soaring(scene: Dictionary) -> void:
	scene.description = "Three ridge systems, marked windward lift and valley glides, with open landing approaches."
	scene.weather = "alpine_soaring"
	_rolling_ground(scene,[0.88,0.88,0.93,0.90,0.93,0.88,0.94,0.89,0.87])
	for ridge: Array in [[0.16,0.18,0.44],[0.40,0.22,0.32],[0.70,0.18,0.48]]:
		_mountain(scene,ridge[0],ridge[1],ridge[2],0.92,48)
		_landmark(scene,"ridge-%d" % scene.landmarks.size(),"Windward ridge",ridge[0]+ridge[1]*0.30,ridge[2]-0.09,"atmosphere")
	_platform(scene,0.025,0.80,0.10)
	_platform(scene,0.90,0.79,0.075)
	scene.spawn = Vector2(scene.extent)*Vector2(0.075,0.40)
	_landmark(scene,"destination","Eastern glider strip",0.94,0.73,"landing")

static func _canyon_descent(scene: Dictionary) -> void:
	scene.description = "Continuous descending rock corridor with progressively lower terraces and a sheltered eastern recovery strip."
	scene.weather = "canyon_descent"
	_rolling_ground(scene,[0.40,0.44,0.49,0.55,0.52,0.62,0.66,0.72,0.78,0.83,0.89,0.93])
	for gate: Array in [[0.24,0.37],[0.48,0.48],[0.73,0.62]]:
		_rect(scene,gate[0],gate[1],0.016,0.07,WALL)
		_landmark(scene,"terrace-%d" % scene.landmarks.size(),"Descending terrace",gate[0],gate[1]-0.07,"gate")
	_platform(scene,0.025,0.34,0.10)
	_platform(scene,0.89,0.83,0.08)
	scene.spawn = Vector2(scene.extent)*Vector2(0.075,0.22)
	_landmark(scene,"destination","Low canyon airstrip",0.93,0.77,"landing")

static func _thermal_archipelago(scene: Dictionary) -> void:
	scene.description = "Four coastal islands with native Water basins, island thermals and sea-breeze corridors."
	scene.weather = "thermal_archipelago"
	for island: Array in [[0.04,0.11],[0.27,0.13],[0.53,0.12],[0.80,0.15]]:
		_rect(scene,island[0],0.80,island[1],0.20,WALL)
		_platform(scene,island[0]+0.01,0.75,island[1]-0.02)
		_landmark(scene,"island-%d" % scene.landmarks.size(),"Island airstrip",island[0]+island[1]*0.5,0.69,"landing")
	for inlet: Array in [[0.16,0.10],[0.41,0.11],[0.66,0.13]]:
		_basin(scene,inlet[0],0.86,inlet[1],0.10,"sea-%d" % scene.material_regions.size())
		_landmark(scene,"sea-%d" % scene.landmarks.size(),"Water approach",inlet[0]+inlet[1]*0.5,0.81,"water")
	scene.spawn = Vector2(scene.extent)*Vector2(0.09,0.52)

static func _storm_corridor(scene: Dictionary) -> void:
	scene.description = "Exposed passage with moving gust fronts, local sink regions and shelter platforms."
	scene.weather = "storm_corridor"
	_rolling_ground(scene,[0.91,0.91,0.88,0.83,0.93,0.92,0.78,0.89,0.92])
	for shelter: Array in [[0.04,0.84],[0.39,0.81],[0.68,0.75],[0.89,0.84]]:
		_platform(scene,shelter[0],shelter[1],0.07)
		_landmark(scene,"shelter-%d" % scene.landmarks.size(),"Weather refuge",shelter[0]+0.035,shelter[1]-0.06,"landing")
	for sink: float in [0.33,0.62,0.79]:
		_landmark(scene,"sink-%d" % scene.landmarks.size(),"Local sink region",sink,0.44,"atmosphere")
	scene.spawn = Vector2(scene.extent)*Vector2(0.075,0.46)

static func _industrial_airlift(scene: Dictionary) -> void:
	scene.description = "Heavy-lift route with a native Water basin, Sand depot, industrial towers and deposition tray."
	scene.weather = "industrial_airlift"
	_rect(scene,0.0,0.95,1.0,0.05,WALL)
	_platform(scene,0.025,0.80,0.12)
	_basin(scene,0.17,0.83,0.12,0.10,"airlift-water")
	_rect(scene,0.32,0.89,0.07,0.05,SAND)
	for tower: Array in [[0.43,0.65],[0.56,0.54],[0.70,0.69]]:
		_rect(scene,tower[0],tower[1],0.018,0.95-tower[1],WALL)
		_landmark(scene,"tower-%d" % scene.landmarks.size(),"Industrial clearance",tower[0],tower[1]-0.10,"gate")
	_rect(scene,0.82,0.89,0.13,0.012,WALL)
	_rect(scene,0.82,0.82,0.006,0.07,WALL)
	_rect(scene,0.944,0.82,0.006,0.07,WALL)
	_platform(scene,0.87,0.74,0.08)
	_landmark(scene,"water","Water collection",0.23,0.77,"water")
	_landmark(scene,"sand","Sand loading",0.355,0.82,"delivery")
	_landmark(scene,"tray","Cargo deposition tray",0.885,0.78,"delivery")
	scene.spawn = Vector2(scene.extent)*Vector2(0.085,0.57)

static func _mountain_wave(scene: Dictionary) -> void:
	scene.description = "Vertical expedition above two mountains into alternating high-altitude rising and descending bands."
	scene.weather = "mountain_wave"
	_rolling_ground(scene,[0.94,0.94,0.90,0.94,0.92,0.94,0.91,0.94])
	_mountain(scene,0.18,0.30,0.44,0.94,64)
	_mountain(scene,0.60,0.26,0.56,0.94,64)
	_platform(scene,0.025,0.86,0.10)
	_platform(scene,0.87,0.22,0.09)
	for index: int in 4:
		_landmark(scene,"wave-%d" % index,"Wave lift / sink crossing",0.24+0.18*index,0.25,"atmosphere")
	_landmark(scene,"station","High research station",0.92,0.17,"landing")
	scene.spawn = Vector2(scene.extent)*Vector2(0.075,0.38)

static func _thermal(id: String, center: Vector2, radius: Vector2, updraft: float) -> Dictionary:
	return {"id":id,"center":[center.x,center.y],"radius":[radius.x,radius.y],
		"wind":[0.0,0.0],"updraft":updraft,"density_multiplier":0.96}

static func _objectives(landmarks: Array) -> Array:
	var result: Array = []
	for landmark: Dictionary in landmarks:
		result.append({"id":landmark.id,"label":landmark.label,"position":landmark.position,"radius":landmark.radius,
			"kind":"visit","required":false})
	return result
