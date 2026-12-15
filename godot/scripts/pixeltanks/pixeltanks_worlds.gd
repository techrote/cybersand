class_name CyberPixelTanksWorlds
extends RefCounted
const Expedition = preload("res://scripts/pixeltanks/pixeltanks_expedition.gd")
const AmphibiousCourse = preload("res://scripts/pixeltanks/pixeltanks_amphibious_course.gd")

# UI dimensions are height x width; Vector2i remains width,height.
const CANVASES: Array[Vector2i] = [Vector2i(512,512),Vector2i(1024,512),
	Vector2i(2048,512),Vector2i(2048,1024),Vector2i(4096,1024),
	Vector2i(8192,1024),Vector2i(4096,2048),Vector2i(8192,2048)]
const ENVIRONMENTS: Array[String] = ["suspension","traction","granular","constraints",
	"excavation","articulation","traverse","ascent","amphibious","mechanogenesis","expedition","quarry_works","floodplain","vertical_frontier","proving_ground","open_sandbox","mountain_excavation","floodplain_works","deep_quarry","swamp_recovery","alpine_expedition","industrial_construction","cargo_route","owner_workyard"]
const NAMES: Array[String] = ["Suspension Laboratory","Traction Laboratory","Granular Laboratory",
	"Constraint Laboratory","Excavation Laboratory","Articulation Laboratory","The Traverse","The Ascent","Amphibious Transition Laboratory","Mechanogenesis Tracked Excavation","Mechanogenesis Expedition","Quarry Works","Floodplain Engineering","Vertical Frontier","Mechanical Proving Ground","Open Sandbox","Mountain Excavation","Floodplain Works","Deep Quarry","Swamp Recovery","Alpine Expedition","Industrial Construction","Long-distance Cargo Route","Owner Workyard"]
const CONCRETE: int = 58 # Existing ReinforcedConcrete; native Wall is material 1.
const SAND: int = 2
const WATER: int = 3

static func canvas_label(extent: Vector2i) -> String:
	return "%d h × %d w" % [extent.y,extent.x]

static func valid_extent(extent: Vector2i) -> bool:
	return extent in CANVASES

static func definition(id: String, extent: Vector2i) -> Dictionary:
	if id not in ENVIRONMENTS or not valid_extent(extent): return {}
	if id in Expedition.IDS: return Expedition.definition(id,extent)
	if id=="amphibious": return AmphibiousCourse.definition(extent)
	var rows: Array[Dictionary] = []
	var landmarks: Array[Dictionary] = []
	var floor_y: int = int(extent.y * 0.70)
	var spawn := Vector2(84,floor_y - 30)
	_add(rows,extent,0,extent.y-8,extent.x,8,CONCRETE)
	_add(rows,extent,0,0,4,extent.y,CONCRETE)
	_add(rows,extent,extent.x-4,0,4,extent.y,CONCRETE)
	if id == "traverse":
		var names: Array[String] = ["Depot","Sand beds","Rock garden","Sediment marsh",
			"Granular slopes","Quarry","River crossing","Industrial yard",
			"Mountain approach","Ravine","Recovery climb","Far station"]
		var span: int = maxi(64,int(extent.x / 12))
		for i: int in range(12):
			var x: int = i*span
			var y: int = floor_y
			if i in [4,8,10]: y -= mini(extent.y/5,span/3)
			if i in [6,9]: y += mini(extent.y/8,span/4)
			landmarks.append({"name":names[i],"position":Vector2(x+span/2,y)})
			for sx: int in range(x,mini(x+span+8,extent.x-4),8):
				var rise: int = 0
				if i in [4,8,10]: rise = int((sx-x)*float(floor_y-y)/maxi(span,1))
				elif i in [6,9]: rise = -int((sx-x)*float(y-floor_y)/maxi(span,1))
				var ground: int = floor_y-rise
				_add(rows,extent,sx,ground,8,extent.y-ground-8,CONCRETE)
			if i in [1,4,5]: _add(rows,extent,x+span/5,y-20,span*3/5,20,SAND)
			if i == 3:
				_add(rows,extent,x+span/5,y-16,span*3/5,16,103)
				_add(rows,extent,x+span/5,y-28,span*3/5,12,WATER)
			if i == 6: _add(rows,extent,x+span/4,floor_y+4,span/2,maxi(4,y-floor_y-8),WATER)
			if i in [2,7]:
				for k: int in range(5):
					_add(rows,extent,x+span/5+k*maxi(18,span/8),floor_y-8-k*4,12,8+k*4,CONCRETE)
		_add(rows,extent,4,floor_y,mini(180,extent.x-8),extent.y-floor_y-8,CONCRETE)
	elif id == "ascent":
		var low: int = extent.y-96
		spawn = Vector2(84,low-30)
		for x: int in range(4,extent.x-4,8):
			var y: int = _ascent_surface(x,extent)
			# Lower approach is firm; upper shoulders retain excavatable Sand.
			var cap: int = 20 if x>1024 and (x/256)%2==0 else 0
			_add(rows,extent,x,y+cap,8,extent.y-y-cap-8,CONCRETE)
			if cap>0: _add(rows,extent,x,y,8,cap,SAND)
			if x>1100 and x%192==4: _add(rows,extent,x,y-10,56,10,SAND)
		for i: int in range(8):
			var x: int = 80+i*(extent.x-160)/7
			var y: int = _ascent_surface(x,extent)
			landmarks.append({"name":"Ascent terrace %d" % (i+1),"position":Vector2(x,y)})
	else:
		_add(rows,extent,4,floor_y,extent.x-8,extent.y-floor_y-8,CONCRETE)
		landmarks.append({"name":"Start","position":spawn})
		match id:
			"owner_workyard":
				# Ordinary, constructor-authored service route: firm work pad,
				# reachable native borrow bank, then repeatable ascending AND
				# descending small steps. Original lab cliffs remain unchanged.
				for i: int in range(22):
					var h: int = mini(20,2+i*2) if i<11 else mini(20,2+(21-i)*2)
					_add(rows,extent,240+i*4,floor_y-h,4,h,SAND)
				for i: int in range(12):
					var h: int = 3*(i+1) if i<6 else 3*(12-i)
					_add(rows,extent,460+i*20,floor_y-h,20,h,CONCRETE)
				_add(rows,extent,760,floor_y-12,136,12,SAND)
				landmarks.append({"name":"Receiver / brake and supports","position":Vector2(100,floor_y),"brief":"H latches the ordinary brake. O deploys supports; Foot friction changes the actual feet. Deposit here with N."})
				landmarks.append({"name":"Borrow bank / loaded work","position":Vector2(264,floor_y-20),"brief":"Approach with Carry pose; stop near x=200. Latch H, deploy O, choose Cut and hold M. Carry lifts; stow O and release H before returning."})
				landmarks.append({"name":"Ascending / descending steps","position":Vector2(580,floor_y-18),"brief":"Compare slow and ordinary approach speeds; watch trailing support and pitch on the descent."})
				landmarks.append({"name":"Loose bearing bed","position":Vector2(828,floor_y-12),"brief":"Compare Scout, Mammoth and Centipede at the same throttle; soil movement remains native-owned."})
			"suspension":
				for k: int in range(7): _add(rows,extent,180+k*24,floor_y-4*(k+1),24,4*(k+1),CONCRETE)
				_add(rows,extent,420,floor_y-50,42,8,CONCRETE)
			"traction":
				for k: int in range(20): _add(rows,extent,210+k*10,floor_y-2*(k+1),10,2*(k+1),CONCRETE)
				_add(rows,extent,120,floor_y-3,64,3,9)
			"granular":
				_add(rows,extent,150,floor_y-18,mini(300,extent.x-174),18,SAND)
				_add(rows,extent,220,floor_y-35,84,17,SAND)
			"constraints":
				_add(rows,extent,190,floor_y-44,20,44,CONCRETE)
				_add(rows,extent,330,floor_y-72,16,72,CONCRETE)
				_add(rows,extent,260,floor_y-6,40,6,SAND)
			"mechanogenesis":
				# Low sand bed under the four raycast stations and reachable
				# cutting face ahead of the powered bucket. Firm base, no water.
				_add(rows,extent,24,floor_y-12,232,12,SAND)
				_add(rows,extent,126,floor_y-21,48,9,SAND)
				landmarks.append({"name":"Bounded soil / powered bucket","position":Vector2(144,floor_y-21)})
			"excavation":
				_add(rows,extent,155,floor_y-42,170,42,SAND)
				_add(rows,extent,350,floor_y-24,80,24,WATER)
				_add(rows,extent,340,floor_y-28,6,28,CONCRETE)
				_add(rows,extent,430,floor_y-28,6,28,CONCRETE)
				# A conserved powder gate can be collected to drain the reservoir.
				_add(rows,extent,338,floor_y-11,12,1,CONCRETE)
				_add(rows,extent,340,floor_y-12,6,1,SAND)
				landmarks.append({"name":"Excavatable drainage gate","position":Vector2(343,floor_y-12)})
			"articulation":
				_add(rows,extent,220,floor_y-16,40,16,CONCRETE)
				_add(rows,extent,310,floor_y-32,40,32,CONCRETE)
				_add(rows,extent,390,floor_y-24,48,24,SAND)
		landmarks.append({"name":"Experiment bed","position":Vector2(240,floor_y-24)})
	return {"id":id,"extent":extent,"spawn":spawn,"rectangles":rows,"landmarks":landmarks,
		"title":NAMES[ENVIRONMENTS.find(id)],"seed":0}

static func _ascent_surface(x: int, extent: Vector2i) -> int:
	# A measured-access lower ramp leads to the more demanding upper mountain.
	var run: float = maxf(1.0,extent.x-360.0)
	var climb: float = maxf(1.0,extent.y-240.0)
	var distance: float = clampf(x-180.0,0.0,run)
	var gentle_run: float = minf(800.0,run*0.45)
	var gentle_rise: float = minf(climb*0.35,gentle_run*0.2)
	var rise: float = distance*gentle_rise/maxf(1.0,gentle_run) if distance<=gentle_run else 		gentle_rise+(distance-gentle_run)*(climb-gentle_rise)/maxf(1.0,run-gentle_run)
	return extent.y-96-int(rise)

static func _add(rows: Array[Dictionary], extent: Vector2i, x: int, y: int, w: int, h: int, material: int) -> void:
	var r := Rect2i(x,y,w,h).intersection(Rect2i(Vector2i.ZERO,extent))
	if r.size.x > 0 and r.size.y > 0:
		rows.append({"origin":r.position,"size":r.size,"material":material})

static func build(world: Object, definition_value: Dictionary) -> bool:
	for row: Dictionary in definition_value.get("rectangles",[]):
		if not world.diagnostic_fill_rect(row.origin,row.size,row.material): return false
	return true
