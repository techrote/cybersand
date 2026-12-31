extends SceneTree

const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const District = preload("res://scripts/pressure_district.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const Machines = preload("res://scripts/industry_machines.gd")
const SIZE := District.SIZE
var checks := 0
var failures := 0
var world: Object
var stock := Stock.new()
var equipment := District.Equipment.new()
var plant := Machines.new()


func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		push_error("PRESSURE DISTRICT "+message)
		failures += 1
	return ok


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var row := Maps.read("pressure")
	if not check(not row.has("error"),str(row.get("error",""))):
		quit(1)
		return
	var start := Maps.make(row,bridge.default_liquid_policy())
	var error := Maps.Setup.validate(start.setup)
	check(error=="","editable start "+error)
	error = Maps.Document.validate(start.document)
	check(error=="","layers "+error)
	error = District.Structures.problem(row.structures,SIZE,Maps.Setup._stamp_material)
	check(error=="","structures "+error)
	print("PRESSURE DISTRICT ",row.baseline.sha256," surfaces ",row.structures.foreground.size())
	for lift: Array in District.LIFTS:
		check(access(row.cells,lift),"shaft blocked at "+str(lift))
	native(row,bridge.default_liquid_policy())
	print("PRESSURE DISTRICT ",checks," checks ",failures," failures")
	quit(1 if failures else 0)


func step(count: int) -> bool:
	for i: int in count:
		equipment.before_tick(world)
		plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false},equipment)
		if not world.simulation_tick(): return check(false,"native tick refused")
	return true


func use(x: int, y: int, action := "machine_use") -> bool:
	var pose := {"actor_id":0,"position":Vector2(x,y),"aim":Vector2.RIGHT}
	return plant.operate(action,pose,world,stock).accepted


func unit(id: int) -> Dictionary:
	for u: Dictionary in plant.snapshot().units:
		if u.id==id: return u
	return {}


func native(row: Dictionary, policy: PackedInt32Array) -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world.diagnostic_reset({"workers":1,"extent":SIZE,"wave_flow":true,
			"liquid_policy":policy}),"native World"): return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for box: Array in District.changes().stamps:
		if not world.diagnostic_fill_rect(Vector2i(box[0],box[1]),Vector2i(box[2],box[3]),box[4]):
			check(false,"World refused "+str(box))
			return
	var bins := Stock.defaults()
	bins.start = {}
	if not check(stock.install(0,{"mode":"finite","stock":bins},world),"finite inventory"): return
	equipment.command(world,{"command":"configure","config":row.equipment,"serial":1},SIZE)
	if not check(equipment.configured and plant.configure(District.plant(),SIZE)=="","install controls"): return

	if not step(10): return
	check(unit(3).stored==36 and unit(6).stored==0,"dormant feed")
	check(use(486,328,"machine_unload") and stock.get_amount(0,146)==1,"recover Synaptech")
	check(not use(486,328,"machine_unload") and stock.get_amount(0,146)==1,"no second access part")
	check(use(1450,540) and use(788,770),"line and pump controls")
	check(use(512,236) and use(1486,236),"open salvage closets")
	check(world.material_at(1514,744)==58 and world.material_at(1403,683)==58,"closed transit")
	if not step(148): return
	var saved := equipment.receipt()
	print("PUMP ",saved.drain," PRODUCT ",unit(6).stored)
	check(saved.valves[4].open and saved.valves[5].open and not saved.valves[2].open and not saved.valves[3].open,
		"stores and flight relays have independent gates")
	check(saved.drain.drained_water>780*saved.water_unit,"lower the waterline")
	check(unit(6).stored>=3 and unit(4).cycles==unit(5).cycles,"Glass through Sand to Concrete")
	check(saved.nozzle.emitted==0 and world.material_at(1431,781)==0,"dry discharge")
	for index: int in [0,1]:
		equipment.command(world,{"command":"valve","index":index,"open":true,"serial":1},SIZE)
	if not step(156): return
	var release := equipment.receipt()
	print("DISCHARGE ",release.nozzle.emitted)
	check(release.valves[0].opened_cells==58 and release.valves[1].opened_cells==24,"two actual valve apertures")
	check(release.nozzle.emitted>0,"water reaches the sensor and trips the pump")


func access(cells: PackedByteArray, lift: Array) -> bool:
	# Leave four extra cells on either side of each ladder for the
	# shoulders, the active equipment body and a dismount above the lip.
	var width: int = lift[5] if lift.size()>5 else 6
	for y: int in range(lift[1]-19,lift[3]):
		for x: int in range(lift[4]-4,lift[4]+width+4):
			if cells.decode_u16((y*SIZE.x+x)*3)!=0: return false
	return true
