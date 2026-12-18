extends RefCounted

## Authored recipes for the existing Destruction Laboratory owner. A recipe is
## finite native input, never another simulation or a representation authority.
## The old laboratory indices remain unchanged; these entries begin at 11.
const FIRST_SCENARIO: int = 11
const EXTENT := Vector2i(512,256)
const ENTRIES: Array[Dictionary] = [
	{"key":"masonry-cascade","title":"Masonry Cascade"},
	{"key":"suspension-failure","title":"Suspension Failure"},
	{"key":"industrial-demolition","title":"Industrial Demolition"},
	{"key":"fragmentation-tower","title":"Fragmentation Tower"},
	{"key":"flooded-foundations","title":"Flooded Foundations"},
	{"key":"acid-undercut","title":"Acid Undercut"},
	{"key":"landslide-rubble","title":"Landslide and Rubble"},
	{"key":"impact-cascade","title":"Impact Cascade"},
	{"key":"timber-workshop","title":"Timber Workshop"},
	{"key":"recut-workshop","title":"Recut Workshop"},
	{"key":"loaded-levers","title":"Loaded Levers"},
	{"key":"loaded-compact","title":"Loaded Compact"},
	{"key":"rubble-press","title":"Rubble Press"},
]


static func scenario_for_key(key: String) -> int:
	for index: int in range(ENTRIES.size()):
		if str(ENTRIES[index].key) == key:
			return FIRST_SCENARIO + index
	return -1


static func recipe(scenario: int) -> Dictionary:
	var index: int = scenario - FIRST_SCENARIO
	if index < 0 or index >= ENTRIES.size():
		return {}
	var value: Dictionary = ENTRIES[index].duplicate(true)
	value.merge({"schema":"cybersand.m5.authored-gallery.v1","parts":[],"terrain":[],
		"support_groups":[],"reagent":[],"environment":"dry","gravity":156.0,
		"hold_sources":false,"instructions":"","domain":"",
		"extent":EXTENT,"ordinary_capacity":16})
	match index:
		0: _masonry(value)
		1: _bridge(value)
		2: _industrial(value)
		3: _tower(value)
		4: _flooded(value)
		5: _acid(value)
		6: _landslide(value)
		7: _impact(value)
		8: _timber(value)
		9: _recut(value)
		10: _levers(value)
		11: _loaded_compact(value)
		12: _rubble_press(value)
	value["expected_bodies"] = value.parts.size()
	return value


static func _part(value: Dictionary, name: String, material: int, rectangles: Array[Rect2i]) -> void:
	value.parts.append({"name":name,"material":material,"rectangles":rectangles})


static func _recut(value: Dictionary) -> void:
	value.gravity = 24.0
	value["initial_zoom"] = 4
	value.instructions = "Cut selected; Release compact. Resume, then pause while the fragment is falling or resting on the floor. Inspect its middle neck and choose Cut compact cell. Resume, pause and cut a remaining neck again. Optional clockwise impulse makes a rotating moving example."
	value.domain = "Explicit slow-fall scene (gravity 24). Ambient RedBrick; two free slots per cut. Children keep the exact source frame and occupied subset. Verified World terrain and owned-body contact are allowed; surviving bodies are woken. Foreign contact partners remain refused."
	var rectangles: Array[Rect2i] = []
	for block: int in range(8):
		rectangles.append(Rect2i(80+block*4,40,3,3))
	for neck: int in range(7):
		rectangles.append(Rect2i(83+neck*4,41,1,1))
	_part(value,"Eight-block recut beam",43,rectangles)
	# One native cell of air keeps authored discovery separate from the rooted
	# terrain. The retained half subsequently lands on the real pedestal.
	_terrain(value,Rect2i(80,44,15,180))
	value["recut_recipe"] = {"initial_atoms":79,"first_full_cut":39,"first_compact_children":[19,19],
		"second_compact_children":[9,9],"maximum_active_compacts":3,"spin_direction":4,"spin_strength":60}


# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: does settled native rubble still
# weigh on what holds it? Each Wood lever rests on a RedBrick fulcrum body (a
# body-to-body contact; a lever rocking on a narrow terrain pivot is refused by
# the native raster coupling) and on two removable terrain end caps. A RedBrick
# module on levers 1 and 2 has a 7x8 block centred over the fulcrum and a
# smaller 7x7 block over one arm; cutting its bridge routes the smaller (arm)
# island as moving native rubble (49 carriers) onto that arm. Lever 3 is the unloaded
# control. Removing the cap under a loaded arm lets carried rubble tip the
# lever onto its lower post; weightless rubble leaves it level.
static func _levers(value: Dictionary) -> void:
	value.gravity = 60.0
	value.instructions = "Turn on Debris sleep and pick a Sleeping weight. Select a brick module, Cut selected, then Release moving native; let the rubble settle and fall asleep. Remove the cap under the loaded arm: carried rubble tips the lever onto its lower post, weightless rubble leaves it level."
	value.domain = "Shared acceleration 60 cells/s² for bodies and native rubble. Wood levers rest on RedBrick fulcrum bodies; caps are ordinary removable terrain. Native rubble keeps its existing lattice motion law."
	# One cell of air separates every authored part from terrain and from each
	# other so discovery admits each as its own coherent body.
	for station: int in range(3):
		var x: int = 96 + station * 160
		# Each lever is offset towards the side that keeps its cap, so an
		# unloaded lever rests on that cap when the opposite cap is removed.
		# Full arm rubble (49 x 60 at 7.5 cells from the far fulcrum edge) beats
		# that bias (100 x 60 at 2 cells) by about 1.8x. Lever 2 is the mirror.
		var lever_left: int = x - 23 if station == 1 else x - 26
		_part(value,"Lever %d" % (station+1),7,[Rect2i(lever_left,152,50,2)])
		# One-cell fulcrum top at x: the lever's centre of mass sits one cell
		# beyond the fulcrum edge on its capped side (margin 100 x 60 x 1).
		_part(value,"Fulcrum %d" % (station+1),43,[Rect2i(x,155,1,1),Rect2i(x-1,156,3,1),
			Rect2i(x-2,157,5,1),Rect2i(x-3,158,7,3)])
		_terrain(value,Rect2i(x-6,162,12,62))
		var left_cap: int = lever_left + 1
		var right_cap: int = lever_left + 46
		# The fulcrum settles one cell onto its pedestal (top 156); cap tops
		# match it so the lever rests on fulcrum and caps together.
		_terrain(value,Rect2i(left_cap,162,3,62))
		_terrain(value,Rect2i(right_cap,162,3,62))
		_support(value,"Lever %d left cap" % (station+1),[Rect2i(left_cap,156,3,6)])
		_support(value,"Lever %d right cap" % (station+1),[Rect2i(right_cap,156,3,6)])
		# Cut selected erases the module's middle column, which is the bridge;
		# the smaller island (the 7x7 arm block) is the one routed as rubble.
		if station == 0:
			_part(value,"Lever 1 load (right arm)",43,[Rect2i(x-3,143,7,8),Rect2i(x+5,144,7,7),Rect2i(x+4,147,1,1)])
		elif station == 1:
			_part(value,"Lever 2 load (left arm)",43,[Rect2i(x-11,144,7,7),Rect2i(x-3,143,7,8),Rect2i(x-4,147,1,1)])


# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: sleeping rubble on a compact
# fragment. The lower module's 7x7 arm is released as a compact on a removable
# cap; the upper module's 7x7 arm, on a ledge above it, is released as moving
# native rubble and lands on the compact. Both cuts are made on the fresh
# authored parents, compact first. A second, unloaded lower module is the
# control on its own cap.
static func _loaded_compact(value: Dictionary) -> void:
	value.gravity = 60.0
	value.instructions = "Turn on Debris sleep and pick a Sleeping weight. Cut the lower module and Release compact, then cut the upper module and Release moving native; its rubble settles on the compact. Remove the compact's cap to drop it with its load."
	value.domain = "Shared acceleration 60 cells/s². RedBrick compact receiver; native rubble keeps its lattice law."
	for station: int in range(2):
		var x: int = 96 + station * 200
		_terrain(value,Rect2i(x-12,140,4,84))
		_terrain(value,Rect2i(x-8,177,16,47))
		_part(value,"Lower module %d" % (station+1),43,[Rect2i(x,168,7,8),Rect2i(x+8,169,7,7),Rect2i(x+7,171,1,1)])
		_support(value,"Compact %d cap" % (station+1),[Rect2i(x+8,177,7,4)])
		if station == 0:
			_terrain(value,Rect2i(x-8,159,15,3))
			_part(value,"Upper module",43,[Rect2i(x,150,7,8),Rect2i(x+8,151,7,7),Rect2i(x+7,153,1,1)])


static func _terrain(value: Dictionary, rectangle: Rect2i, material: int = 1,
		state_a: int = 0, temperature: int = 200) -> void:
	value.terrain.append({"rectangle":rectangle,"material":material,"state_a":state_a,
		"state_b":0,"temperature":temperature})


static func _support(value: Dictionary, name: String, rectangles: Array[Rect2i]) -> void:
	value.support_groups.append({"name":name,"rectangles":rectangles})
	for rectangle: Rect2i in rectangles:
		_terrain(value,rectangle)


static func _masonry(value: Dictionary) -> void:
	value.instructions = "Resume to settle the three storeys. Remove marked footings, then cut or push a surviving lintel to start a second collapse. Reset replays the authored start."
	value.domain = "Dry RedBrick structures. Native and compact routing use the existing material, geometry and capacity checks."
	for column: int in range(4):
		var x: int = 42 + column * 112
		for level: int in range(3):
			var y: int = 202 - level * 42
			_part(value,"Pier %d / storey %d" % [column+1,level+1],43,
				[Rect2i(x,y,26,2),Rect2i(x,y+2,3,9),Rect2i(x+23,y+2,3,9)])
		_support(value,"Pier %d footings" % (column+1),
			[Rect2i(x,214,3,10),Rect2i(x+23,214,3,10)])


static func _bridge(value: Dictionary) -> void:
	value.instructions = "Six bridge spans rest on native piers. Let the spans settle, remove one marked pier cap, and push the adjacent span sideways. Each span remains a free coherent structure."
	value.domain = "Dry RedBrick bridge spans and actual terrain contact; no cable or joint model is implied."
	for span: int in range(6):
		var x: int = 40 + span * 72
		_part(value,"Bridge span %d" % (span+1),43,
			[Rect2i(x,116,58,2),Rect2i(x+4,112,2,4),Rect2i(x+52,112,2,4)])
		_terrain(value,Rect2i(x+3,125,4,99))
		_terrain(value,Rect2i(x+51,125,4,99))
		_support(value,"Span %d pier caps" % (span+1),
			[Rect2i(x+3,120,4,5),Rect2i(x+51,120,4,5)])
	for tower: int in range(3):
		var x: int = 109 + tower * 144
		_part(value,"Upper falling beam %d" % (tower+1),43,[Rect2i(x,62,22,7)])


static func _industrial(value: Dictionary) -> void:
	value.instructions = "Four steel frames surround separate masonry panels. Let them settle, cut a frame side, then use the native route for an eligible detached piece. Remove the service ledges for another drop."
	value.domain = "SteelPlate and RedBrick retain their native identities. Compact admission remains RedBrick-only and can refuse a mixed-material World."
	for bay: int in range(4):
		var x: int = 46 + bay * 112
		_part(value,"Steel frame %d" % (bay+1),62,
			[Rect2i(x,138,36,2),Rect2i(x,140,2,34),Rect2i(x+34,140,2,34),Rect2i(x,174,36,2)])
		_part(value,"Masonry insert %d" % (bay+1),43,[Rect2i(x+7,146,22,20)])
		_terrain(value,Rect2i(x-3,184,4,40))
		_terrain(value,Rect2i(x+35,184,4,40))
		_support(value,"Bay %d service ledge" % (bay+1),[Rect2i(x-3,179,42,5)])


static func _rubble_press(value: Dictionary) -> void:
	value.gravity = 60.0
	value.instructions = "Select each feeder, Cut selected, then Release native. Resume to fill. Remove the press catches, then the floor. Try Arrest and drag Wake RedBrick over the settled load. Reset to compare Release compact."
	value.domain = "Dry gravity press. Deposited bricks stay solid when the floor opens. Wake RedBrick gives them fresh motion. Jam Off may hold under the plate."
	# The feeder necks span side openings. Only the smaller island
	# crosses into the shaft. Leave a discovery gap above each ledge.
	_part(value,"Left feeder",43,[Rect2i(238,104,7,8),Rect2i(245,107,1,1),Rect2i(246,105,7,7)])
	_part(value,"Right feeder",43,[Rect2i(267,104,7,8),Rect2i(266,107,1,1),Rect2i(259,105,7,7)])
	_part(value,"Press plate",43,[Rect2i(248,79,16,8)])
	for x: int in [240,268]:
		_terrain(value,Rect2i(x,62,4,40))
		_terrain(value,Rect2i(x,113,4,111))
	for x: int in [226,282]:
		_terrain(value,Rect2i(x,62,4,162))
	_terrain(value,Rect2i(230,62,10,4))
	_terrain(value,Rect2i(272,62,10,4))
	_terrain(value,Rect2i(230,113,10,4))
	_terrain(value,Rect2i(272,113,10,4))
	_support(value,"Press catches",[Rect2i(244,88,7,2),Rect2i(261,88,7,2)])
	_support(value,"Discharge floor",[Rect2i(244,166,24,2)])


static func _tower(value: Dictionary) -> void:
	value.instructions = "Sixteen joined modules fill the ordinary body roster. Cut the narrow middle bridge of a module, then choose native or compact release. Resume and repeat on another moving parent."
	value.domain = "Dry RedBrick; each side contains 49 material cells. Four compact slots by default, adjustable on reset. Up to sixteen full bodies."
	for column: int in range(4):
		var x: int = 64 + column * 110
		for level: int in range(4):
			var y: int = 42 + level * 43
			_part(value,"Tower %d / module %d" % [column+1,level+1],43,
				[Rect2i(x,y,7,7),Rect2i(x+8,y,7,7),Rect2i(x+7,y+3,1,1)])
		_support(value,"Tower %d landing shelf" % (column+1),[Rect2i(x-3,200,21,3)])
		_terrain(value,Rect2i(x+6,203,3,21))


static func _flooded(value: Dictionary) -> void:
	value.environment = "water"
	value.instructions = "Resume to bring the masonry into the native Water basin. Remove marked foundation caps to open the next drop. Inspect material and Water motion; wet representation transfers may refuse."
	value.domain = "Coherent structures with existing native Water interaction. This scene does not admit general buoyancy or wet compact/native conversion."
	_terrain(value,Rect2i(30,164,4,60))
	_terrain(value,Rect2i(478,164,4,60))
	for water_span: Vector2i in [Vector2i(34,74),Vector2i(92,178),Vector2i(196,282),Vector2i(300,386),Vector2i(404,478)]:
		_terrain(value,Rect2i(water_span.x,178,water_span.y-water_span.x,4),3)
	for water_span: Vector2i in [Vector2i(34,80),Vector2i(86,184),Vector2i(190,288),Vector2i(294,392),Vector2i(398,478)]:
		_terrain(value,Rect2i(water_span.x,182,water_span.y-water_span.x,42),3)
	for bay: int in range(4):
		var x: int = 63 + bay * 104
		_part(value,"Flooded beam %d" % (bay+1),43,[Rect2i(x,170,40,4)])
		_part(value,"Falling masonry %d" % (bay+1),43,[Rect2i(x+13,120,12,12)])
		_terrain(value,Rect2i(x+17,182,6,42))
		_support(value,"Foundation %d cap" % (bay+1),[Rect2i(x+11,177,18,5)])


static func _acid(value: Dictionary) -> void:
	value.environment = "acid"
	value.instructions = "Resume to settle the counterweighted structures on their real left foundations. Add marked Acid charges and resume: corrosion severs the narrow cantilever neck and the unsupported end falls. Refill a clear inlet to expose surviving material again."
	value.domain = "Native Acid acts on Wood, RedBrick and SteelPlate under ordinary gravity 156. Every structure is physically supported; no source is suspended or held. Stateful or transformed debris stays with its native owner when transfer eligibility refuses."
	for bay: int in range(3):
		var x: int = 89 + bay * 144
		var material: int = [7,43,62][bay]
		# The 108-cell left counterweight puts the intact COM above the nine-
		# cell-wide foundation. The 49-cell right arm has no underlying support.
		# One cell of air admits ordinary discovery before the load settles.
		_part(value,["Timber cantilever","Masonry cantilever","Steel cantilever"][bay],material,
			[Rect2i(x,160,9,12),Rect2i(x+12,165,7,7),Rect2i(x+9,168,3,1)])
		_terrain(value,Rect2i(x,173,9,51))
		_terrain(value,Rect2i(x-10,158,21,1))
		_terrain(value,Rect2i(x-10,159,2,65))
		value.reagent.append({"position":Vector2i(x+10,167),"material":12,
			"state_a":255,"state_b":0,"temperature":200})


static func _landslide(value: Dictionary) -> void:
	value.environment = "granular"
	value.instructions = "Resume to settle native Sand beneath eight masonry pieces. Remove a retaining ledge, cut a surviving block, or paint more Sand to explore the changing contact surface."
	value.domain = "Coherent RedBrick with native granular terrain. Broad compact-active granular interaction and exact trajectory equivalence remain unqualified."
	_terrain(value,Rect2i(25,164,4,60))
	_terrain(value,Rect2i(483,164,4,60))
	_terrain(value,Rect2i(25,176,462,3))
	for row: int in range(36):
		_terrain(value,Rect2i(50+row*3,188+row,386-row*6,1),2)
	for block: int in range(8):
		var x: int = 63 + block * 52
		_part(value,"Rubble block %d" % (block+1),43,
			[Rect2i(x,129+(block%2)*20,7,7),Rect2i(x+8,129+(block%2)*20,7,7),Rect2i(x+7,132+(block%2)*20,1,1)])
	for shelf: int in range(3):
		_support(value,"Retaining ledge %d" % (shelf+1),[Rect2i(91+shelf*126,176,38,3)])


static func _impact(value: Dictionary) -> void:
	value.instructions = "Resume to drop the high blocks onto the masonry row. Push a selected column sideways to continue the cascade, then cut and route a surviving disconnected piece."
	value.domain = "Dry selected-backend contact at bounded scene velocities; no general CCD or finite-element fracture claim."
	for column: int in range(10):
		var x: int = 94 + column * 32
		_part(value,"Impact column %d" % (column+1),43,[Rect2i(x,187,6,35)])
	_part(value,"Left impact block",43,[Rect2i(85,125,20,12)])
	_part(value,"Right impact block",43,[Rect2i(340,95,22,14)])
	_support(value,"Left impact shelf",[Rect2i(82,142,26,3)])
	_support(value,"Right impact shelf",[Rect2i(337,114,28,3)])
	_terrain(value,Rect2i(82,145,3,79))
	_terrain(value,Rect2i(362,117,3,107))


static func _timber(value: Dictionary) -> void:
	value.environment = "thermal"
	value.instructions = "Three pre-scorched Wood joints finish their existing burn countdown when you resume. Watch the supported loads fall as actual timber cells burn away. Inspect a hot joint, ignite more Wood, or remove a footing for another failure."
	value.domain = "Existing Wood combustion with explicit authored burn state 16 and temperature 650 at each sacrificial joint. Fire/Smoke and lost Wood are accounted reactions. Hot/stateful M5 transfer remains unsupported."
	for bay: int in range(3):
		var x: int = 42 + bay*144
		_part(value,"Timber cantilever %d" % (bay+1),7,
			[Rect2i(x-4,214,48,6),Rect2i(x,162,4,52),Rect2i(x,158,12,4),
			Rect2i(x+12,159,1,1),Rect2i(x+13,158,27,4)])
		value.parts[-1]["state_overrides"] = [{"position":Vector2i(x+12,159),"state_a":0,"state_b":16,"temperature":650}]
		_part(value,"Supported load %d" % (bay+1),62 if bay==1 else 43,[Rect2i(x+22,148,10,7)])
		_support(value,"Timber bay %d footing" % (bay+1),[Rect2i(x-4,221,48,3)])
	value["thermal_joints"] = [Vector2i(54,159),Vector2i(198,159),Vector2i(342,159)]
	value["thermal_load_origins"] = [Vector2i(64,148),Vector2i(208,148),Vector2i(352,148)]


static func payloads(value: Dictionary) -> Dictionary:
	## Expand once during authored-start preparation. Duplicate coordinates are
	## rejected across owners/materials; overlapping rectangles within one part
	## are deduplicated before any native write.
	var result: Array[Dictionary] = []
	var occupied: Dictionary = {}
	var errors: Array[String] = []
	var part_index: int = 0
	for part: Dictionary in value.get("parts",[]):
		var local: Dictionary = {}
		for rectangle: Rect2i in part.rectangles:
			for y: int in range(rectangle.position.y,rectangle.end.y):
				for x: int in range(rectangle.position.x,rectangle.end.x):
					local[Vector2i(x,y)] = true
		var states: Dictionary = {}
		for state: Dictionary in part.get("state_overrides",[]):
			var point: Vector2i = state.get("position",Vector2i(-1,-1))
			if not local.has(point) or states.has(point) or int(state.get("state_a",0))<0 or int(state.get("state_a",0))>65535 \
				or int(state.get("state_b",0))<0 or int(state.get("state_b",0))>255 \
				or int(state.get("temperature",200))<-32768 or int(state.get("temperature",200))>32767:
				errors.append("invalid or repeated authored state override at %s" % point)
				continue
			states[point] = state
		for point: Vector2i in local:
			var state: Dictionary = states.get(point,{})
			_append_payload(result,occupied,errors,point,int(part.material),int(state.get("state_a",0)),
				int(state.get("state_b",0)),int(state.get("temperature",200)),"part:%d" % part_index)
		part_index += 1
	for terrain: Dictionary in value.get("terrain",[]):
		var rectangle: Rect2i = terrain.rectangle
		for y: int in range(rectangle.position.y,rectangle.end.y):
			for x: int in range(rectangle.position.x,rectangle.end.x):
				_append_payload(result,occupied,errors,Vector2i(x,y),int(terrain.material),
					int(terrain.state_a),int(terrain.state_b),int(terrain.temperature),"native")
	return {"accepted":errors.is_empty(),"cells":result,"errors":errors}


static func _append_payload(result: Array[Dictionary], occupied: Dictionary, errors: Array[String],
		point: Vector2i, material: int, state_a: int, state_b: int, temperature: int, owner: String) -> void:
	if not Rect2i(Vector2i.ZERO,EXTENT).has_point(point) or point.y >= 224:
		errors.append("authored point outside gallery area: %s" % point)
		return
	var identity: Array = [owner,material,state_a,state_b,temperature]
	if occupied.has(point):
		if occupied[point] == identity:
			return
		errors.append("overlapping authored owners at %s: %s / %s" % [point,occupied[point],identity])
		return
	occupied[point] = identity
	result.append({"position":point,"material":material,"state_a":state_a,
		"state_b":state_b,"temperature":temperature,"authored_owner":owner})


static func support_cells(value: Dictionary, group: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var groups: Array = value.get("support_groups",[])
	if group < 0 or group >= groups.size():
		return cells
	var seen: Dictionary = {}
	for rectangle: Rect2i in groups[group].rectangles:
		for y: int in range(rectangle.position.y,rectangle.end.y):
			for x: int in range(rectangle.position.x,rectangle.end.x):
				var point := Vector2i(x,y)
				if not seen.has(point):
					seen[point] = true
					cells.append(point)
	return cells
