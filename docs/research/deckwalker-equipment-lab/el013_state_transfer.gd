extends SceneTree
# EL013: actual state-aware powder transfer; all quantities are game cells.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const WALL := 58
const SAND := 2
const WATER := 3
const INLET := Vector2i(77,121)
const OUTLET := Vector2i(83,121)
const WITNESS := Vector2i(77,120)
var world: Object
var stock: RefCounted
var plant: RefCounted
var checks := 0
var failures := 0
var label := ""
var water_expected := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL013 "+label+" "+why)

func paint(p: Vector2i, material: int) -> void:
	world.emit_disc(p.x,p.y,0,material)

func at(p: Vector2i) -> int:
	return int(world.stored_material_at(p.x,p.y))

func wet(p: Vector2i) -> int:
	return int(world.inspect_pressure_cell(p).get("state_a",-1)) & 255

func view() -> Dictionary:
	return plant.snapshot().units[0]

func tick() -> void:
	check(world.simulation_tick(),"actual native tick")

func census() -> void:
	check(int(world.diagnostic_snapshot(Vector2i.ZERO,SIZE).counts[SAND]) == 1,"one native Sand cell")
	check(stock.get_amount(1,SAND)==0 and view().stored==0,"no actor or machine stock creation")
	check(int(world.water_experiment_observation(Vector2i.ZERO,SIZE).water_integer)==water_expected,"exact authored Water custody")

func machine() -> void:
	plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false})
	census()

func setup(wet_enabled: bool) -> void:
	water_expected=0
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	check(world.set_sand_wetting_enabled(wet_enabled),"absorption toggle")
	for x:int in range(70,91):
		paint(Vector2i(x,122),WALL)
	for y:int in range(117,122):
		paint(Vector2i(76,y),WALL)
		paint(Vector2i(84,y),WALL)
	paint(Vector2i(77,119),WALL)
	stock=Stock.new()
	var bins:=Stock.defaults()
	bins.hold=1
	bins.start={}
	check(stock.install(1,{"mode":"finite","stock":bins},world),"empty finite actor")
	plant=Machines.new()
	var plan:=Machines.fresh()
	plan.next_id=2
	plan.units=[Machines.unit(1,"transfer",Vector2i(80,120),{"material":SAND,"period":1,"mode":"persistent"})]
	check(plant.configure(plan,SIZE).is_empty(),"native transfer configuration")
	plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false})
	check(view().built and view().inlet==INLET and view().outlet==OUTLET,"real frame and ports")
	paint(INLET,SAND)
	check(at(INLET)==SAND and wet(INLET)==0,"fresh real Sand")
	census()

func trial(mode: String) -> void:
	label=mode
	setup(mode!="disabled")
	var soak := mode not in ["dry","blocked"]
	if soak:
		paint(WITNESS,WATER)
		water_expected=255
		check(at(WITNESS)==WATER,"actual Water witness")
		for i:int in 48:
			tick()
		check(at(INLET)==SAND and at(WITNESS)==WATER,"source remains physically retained")
		census()
	var initial := wet(INLET)
	var expected_wet := soak and mode!="disabled"
	check((initial>0)==expected_wet,"native wetness from actual adjacency")
	if mode=="blocked":
		paint(OUTLET,WALL)
		machine()
		check(view().state=="blocked_output" and at(INLET)==SAND and view().cycles==0,"dry obstructed output refusal")
		paint(OUTLET,0)
	if mode in ["pause_wetting","pause_wetting_hold"]:
		check(world.set_sand_wetting_enabled(false),"pause native wetting")
	var paused_state := wet(INLET)
	if mode=="pause_wetting_hold":
		check(paused_state==initial and paused_state>0,"paused state retained")
		for i:int in 12:
			tick()
			census()
		check(at(INLET)==SAND and wet(INLET)==paused_state and at(OUTLET)==0 and view().cycles==0,"paused native witness remains without any owner transfer")
		print(JSON.stringify({"arm":mode,"initial":initial,"before_owner":paused_state,"final_inlet":at(INLET),"final_outlet":at(OUTLET),"final_wetness":wet(INLET),"cycles":view().cycles,"t":world.get_tick_index(),"water":water_expected}))
		return
	if mode=="pause_wetting": check(paused_state==initial and paused_state>0,"active wetness remains before transfer despite pause")
	machine()
	var reason: String = view().state
	if mode in ["wet_hold","drying"]:
		check(reason=="damp_powder" and at(INLET)==SAND and at(OUTLET)==0 and view().cycles==0,"state-aware refusal")
		check(wet(INLET)==initial,"machine refused without rewriting native state")
		for i:int in 12:
			tick()
			check(at(INLET)==SAND and wet(INLET)>0,"still damp")
			machine()
			check(view().state=="damp_powder" and view().cycles==0,"repeated native wet refusal")
		if mode=="drying":
			paint(WITNESS,0)
			water_expected=0
			check(at(WITNESS)==0,"authored removal of wetness source")
			var dry_turn := -1
			var last_nonzero := wet(INLET)
			for i:int in 6001:
				tick()
				var wet_before := wet(INLET)
				machine()
				if view().cycles==1:
					check(wet_before==0 and at(OUTLET)==SAND and at(INLET)==0,"first admitted transfer only once native wetness reaches zero")
					dry_turn=i+1
					break
				check(view().state=="damp_powder" and at(INLET)==SAND and at(OUTLET)==0,"nonzero state still refused")
				last_nonzero=wet_before
			check(dry_turn>0,"natural dry and resume")
			print(JSON.stringify({"arm":mode,"dry_turn":dry_turn,"last_nonzero":last_nonzero,"initial_wetness":initial}))
		else:
			check(at(INLET)==SAND and wet(INLET)>0 and view().cycles==0,"matched wet hold no transfer")
	else:
		check(reason=="transferred" and at(INLET)==0 and at(OUTLET)==SAND and view().cycles==1,"dry/disabled transfer advances one actual cell")
		check(wet(OUTLET)==0,"destination created fresh")
	print(JSON.stringify({"arm":mode,"initial":initial,"before_owner":paused_state,"first_reason":reason,"final_inlet":at(INLET),"final_outlet":at(OUTLET),"final_wetness":wet(INLET) if at(INLET)==SAND else wet(OUTLET),"cycles":view().cycles,"t":world.get_tick_index(),"water":water_expected}))

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL013 native World absent")
		quit(1)
		return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode:String in ["dry","disabled","wet_hold","drying","blocked","pause_wetting","pause_wetting_hold"]:
		trial(mode)
	print("EL013 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)
