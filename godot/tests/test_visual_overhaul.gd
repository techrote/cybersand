extends SceneTree
# Machine art covers the roster and matches its real parts; World-driven equipment links; every shipped map is a valid start.
const Art = preload("res://scripts/actor_art.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Equipment = preload("res://scripts/workbench_liquid_equipment.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var faults := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		push_error(what)

# Just enough World for the device owner: cells, a lamp level and the ordinary disc edit.
class Tank extends RefCounted:
	var cells := {}
	var lamp := 0
	func has_failed() -> bool: return false
	func material_at(x: int, y: int) -> int: return cells.get(Vector2i(x,y),0)
	func rigid_body_id_at(_x: int, _y: int) -> int: return 0
	func inspect_pressure_cell(p: Vector2i) -> Dictionary: return {"material":cells.get(p,0),"state_a":lamp if cells.get(p,0) == 231 else 255,"overfill":0}
	func emit_disc(x: int, y: int, _r: int, m: int) -> void:
		if m == 0: cells.erase(Vector2i(x,y))
		else: cells[Vector2i(x,y)] = m

func links() -> void:
	var size := Vector2i(512,512)
	var good := {"version":1,"valves":[[40,40,2,8]],"drain":[60,60,8,2,8],"nozzle":[100,30,90.0,1.0,4],"supply":0,"pump":true,"pipe_capacity":1000,
		"links":[{"when":"lit","at":[10,10,3,3],"do":"drain"},{"when":"dry","at":[60,56,8,2],"do":"valve 0"},{"when":"wet","at":[90,80,4,4],"do":"nozzle"}]}
	check(Equipment.validate(good,size).is_empty(),"a linked block is accepted: "+Equipment.validate(good,size))
	check(Equipment.canonical(good).links == good.links,"links survive the canonical form a save uses")
	var round_trip: Dictionary = JSON.parse_string(JSON.stringify(Equipment.canonical(good)))
	check(Equipment.validate(round_trip,size).is_empty() and Equipment.canonical(round_trip) == Equipment.canonical(good),"links survive a save and reopen")
	var plain := good.duplicate(true)
	plain.erase("links")
	check(Equipment.validate(plain,size).is_empty() and not Equipment.canonical(plain).has("links"),"a block without links keeps exactly its old form")
	for bad: Dictionary in [{"when":"soon","at":[1,1,1,1],"do":"drain"},{"when":"lit","at":[1,1,1,1],"do":"valve 1"},{"when":"lit","at":[1,1,1,1],"do":"valve 00"},{"when":"lit","at":[1,1,20,20],"do":"drain"},{"when":"dry","at":[510,1,4,1],"do":"drain"},{"when":"lit","at":[1,1,1,1]},{"when":"lit","at":[1,1,1,1],"do":"drain","also":1}]:
		var broken := good.duplicate(true)
		broken.links = [bad]
		check(not Equipment.validate(broken,size).is_empty(),"refused: "+str(bad))
	# The devices follow the cells, once, and never the other way round.
	var world := Tank.new()
	world.cells[Vector2i(11,11)] = 231
	for y: int in range(40,48): for x: int in [40,41]: world.cells[Vector2i(x,y)] = Equipment.GATE
	for x: int in range(60,68): for y: int in [56,57]: world.cells[Vector2i(x,y)] = 3
	var device := Equipment.new()
	device._configure(world,Equipment.canonical(good),size,1)
	var run := func(ticks: int) -> void:
		for i: int in ticks: device._ticks += 1; if device._ticks%Equipment.LINK_EVERY == 0: device._step_links(world)
	run.call(300)
	check(not device._drain_open and not device._nozzle_on and not device._valves[0].open,"dark lamp, wet sill, empty gauge: nothing moves by itself")
	world.lamp = 100
	run.call(12)
	check(not device._drain_open,"a flash is not enough")
	run.call(60)
	check(device._drain_open and not device._valves[0].open,"a lit lamp starts the drain only")
	for x: int in range(60,68): for y: int in [56,57]: world.cells.erase(Vector2i(x,y))
	run.call(60)
	check(device._valves[0].open and not device._nozzle_on,"a dry sill opens its door")
	for x: int in range(90,94): for y: int in range(80,84): world.cells[Vector2i(x,y)] = 3
	run.call(60)
	check(device._nozzle_on,"a full gauge line starts the nozzle")
	device._drain_open = false
	run.call(120)
	check(not device._drain_open,"a hand command wins afterwards")
	check(device.receipt().links.all(func(l: Dictionary) -> bool: return l.done),"the receipt says which links have worked")
	device._configure(world,Equipment.canonical(good),size,2)
	check(device.receipt().links.all(func(l: Dictionary) -> bool: return not l.done) and not device._valves[0].open,"a restored World starts with every link waiting")

func art() -> void:
	check(Art.ready_art(),"the sheet loads and its hash holds")
	var painted := 0
	for id: String in Catalog.ids(true):
		var ok := Art.paints(id)
		check(ok,"every selectable machine has a skin: "+id)
		if not ok: continue
		painted += 1
		var look: Dictionary = Art._data.models[id]
		var names: Array = Catalog.definition(id).get("parts",[]).map(func(p: Dictionary) -> String: return str(p.id))
		for row: Array in look.skin:
			check(Art._data.regions.has(row[1]),id+" uses a sprite that exists: "+str(row[1]))
			check(str(row[0]) in names or str(row[0]) in ["*craft","equipment"],id+" dresses a real part: "+str(row[0]))
		for row: Array in look.get("links",[]): check(Art._data.regions.has(row[4]) and str(row[0]) in names and str(row[2]) in names,id+" joins real parts")
	check(painted >= 92,"the whole roster is painted: %d" % painted)
	check(not Art.paints("nothing-like-this"),"an unknown machine falls back to its shapes")

# The construction studies start in Observer. Keep the roster requirement
# for every other map, even if a broken export drops all of its actors.
const OBSERVER_STARTS := ["caldera","bunker","tower","caldera-l","caldera-xl",
	"bunker-l","bunker-xl","tower-l","tower-xl","foundry3","foundry2","foundry","stockworks","kiln","quenchbay","shutter","shelterlit",
	"greenglass","growladder","instrumentwells","matterworks","livingmachine","tailrace-yard","rustleaf-hollow","rootlight-labyrinth","verdigris-shaft","heartwood-mere"]

func maps() -> void:
	var policy: PackedInt32Array = PackedInt32Array()
	for map: Array in Maps.MAPS:
		var id := str(map[0])
		var row: Dictionary = Maps.read(id)
		check(not row.has("error"),id+" opens: "+str(row.get("error","")))
		if row.has("error"): continue
		var made: Dictionary = Maps.make(row,policy)
		if id in OBSERVER_STARTS:
			check(row.actors.is_empty() and made.setup.actors.is_empty() and made.setup.selected == 0 \
				and made.setup.get("start_pilot",0) == 0 and row.route.is_empty() and row.rides.is_empty(),id+" starts in Observer")
		elif id == "pressure":
			# The campaign augments the two authored machines with real flight
			# pads and three opponents when Setup is constructed.
			var actors: Array = made.setup.actors
			var campaign: Dictionary = made.setup.deckwalker.get("pressure", {})
			check(row.actors.size() == 2 and actors.size() == 10, "pressure has both authored machines and eight campaign additions")
			var models: Array = actors.map(func(a: Dictionary) -> String: return str(a.model))
			var ids: Array = actors.map(func(a: Dictionary) -> int: return int(a.id))
			check(models == ["acrobat","cw_pure","midge","needle","kestrel","midge","acrobat","acrobat","acrobat","pxf_helix"] and ids == [1,2,3,4,5,6,7,8,9,10], "pressure preserves exact model and instance order")
			for i: int in mini(2, mini(row.actors.size(), actors.size())):
				check(str(actors[i].model) == str(row.actors[i].model) and Vector2(actors[i].spawn[0], actors[i].spawn[1]) == Vector2(row.actors[i].x, row.actors[i].y), "pressure preserves authored machine %d" % (i+1))
			var fleet: Array = campaign.get("fleet", {}).get("units", [])
			var threats: Array = campaign.get("threats", {}).get("units", [])
			check(fleet.map(func(a: Dictionary) -> int: return int(a.id)) == [3,4,5,6,10] and threats.map(func(a: Dictionary) -> int: return int(a.id)) == [7,8,9], "pressure accounts for every campaign-added instance")
			check(preload("res://scripts/pressure_campaign.gd").problem(campaign,made.setup).is_empty(), "pressure campaign additions have valid roster and equipment authorities")
		else:
			check(made.setup.actors.size() == row.actors.size() and not made.setup.actors.is_empty(),id+" has its machines")
		if row.has("equipment"): check(Equipment.validate(made.setup.equipment,Vector2i(int(row.extent[0]),int(row.extent[1]))).is_empty(),id+" has valid equipment")
		for ride: Array in row.get("rides",[]): check(Catalog.supports(str(ride[0]),"human") and Art.paints(str(ride[0])),id+" offers a ride that exists: "+str(ride[0]))
		for step: Dictionary in row.route: check(int(step.actor) <= row.actors.size() and int(step.target) <= row.actors.size(),id+" course names machines it has")
	var crate: Dictionary = Maps.make(Maps.read("overhang"),policy).setup.actors[0]
	check(str(crate.model) == "gyrocrate" and int(crate.control.usable_index) == -1,"the crate arrives without a tool to trip over")
	# Every flyer has a place to fly.
	var air: Array = Maps.read("updraft").rides.map(func(r: Array) -> String: return str(r[0]))
	air.append(str(Maps.read("updraft").actors[0].model))
	for id: String in Catalog.ids(true):
		if id.begins_with("pxf_") or id.begins_with("4ly_") or Catalog.Fleet.index_for_id(id) >= 0: check(id in air,"flyer on the annex list: "+id)

func _initialize() -> void:
	links()
	art()
	maps()
	print("VISUAL OVERHAUL %d checks, %d failures" % [checks,faults])
	quit(mini(faults,1))
