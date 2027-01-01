extends SceneTree
# EL011: finite closed-loop Water custody in an isolated native game fixture.
const Liquid = preload("res://scripts/workbench_liquid_equipment.gd")
const SIZE := Vector2i(256,256)
const WHOLE := Rect2i(Vector2i.ZERO,SIZE)
const INLET := Vector2i(50,50)
const MOUTH := Vector2i(101,60)
const NEXT := Vector2i(102,60)
const ROOF := Vector2i(101,59)
const SOURCE := Rect2i(45,45,11,11)
const RECEIVER := Rect2i(94,50,17,24)
const WALL := 58
const WATER := 3
const FULL := 255
var world: Object
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL011 " + label)

func paint(p: Vector2i, material: int) -> void:
	world.emit_disc(p.x,p.y,0,material)

func water(rect: Rect2i) -> int:
	return int(world.water_experiment_observation(rect.position,rect.size).water_integer)

func seed_water(p: Vector2i, qty: int, label: String) -> void:
	check(world.stored_material_at(p.x,p.y)==0,label+" seed in Empty")
	check(world.water_experiment_fill_rect(p,Vector2i.ONE,qty,0),label+" native seed accepted")
	check(water(Rect2i(p,Vector2i.ONE))==qty,label+" native seed exact")

func box_walls(a: Vector2i,b: Vector2i) -> void:
	for x: int in range(a.x,b.x+1):
		paint(Vector2i(x,a.y),WALL)
		paint(Vector2i(x,b.y),WALL)
	for y: int in range(a.y,b.y+1):
		paint(Vector2i(a.x,y),WALL)
		paint(Vector2i(b.x,y),WALL)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL011 native World unavailable")
		quit(1)
		return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["recover","blocked","open","short","topup","topup_hold","empty"]:
		trial(mode)
	print("EL011 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)

func trial(mode: String) -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),mode+" native reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	box_walls(INLET-Vector2i.ONE,INLET+Vector2i.ONE)
	box_walls(RECEIVER.position,RECEIVER.end-Vector2i.ONE)
	var topup := mode.begins_with("topup")
	if topup:
		box_walls(MOUTH-Vector2i.ONE,MOUTH+Vector2i.ONE)
	elif mode!="open":
		paint(MOUTH,WALL)
		paint(NEXT,WALL)
	var initial := 0
	if mode!="empty":
		initial=128 if topup else 127
		seed_water(INLET,initial,mode)
	if topup:
		seed_water(MOUTH,127,mode)
		initial+=127
	var config: Dictionary=Liquid.empty_config()
	config.drain=[INLET.x,INLET.y,1,1,1]
	config.nozzle=[100,60,0.0,3.0,1]
	config.pump=true
	config.supply=0
	config.pipe_capacity=1
	check(Liquid.validate(config,SIZE).is_empty(),mode+" authored geometry")
	var device=Liquid.new()
	device.command(world,{"command":"configure","serial":1,"config":config},SIZE)
	device.command(world,{"command":"drain","serial":1,"open":true},SIZE)
	device.command(world,{"command":"nozzle","serial":1,"on":true},SIZE)
	var initial_receipt: Dictionary=device.receipt()
	check(initial_receipt.nozzle_mode=="cells at rest" and not initial_receipt.whole_cell_water and initial_receipt.drain.open and initial_receipt.nozzle.on,mode+" fractional resting-cell route")
	var total := initial
	var previous_drained := 0
	var previous_injected := 0
	for turn: int in range(1,21):
		if turn==5 and mode not in ["short","topup_hold","empty"]:
			var packet := 127 if topup else 128
			seed_water(INLET,packet,mode+" live packet")
			total+=packet
		if turn==8 and mode in ["recover","blocked","topup"]:
			var packet := 128 if topup else 255
			seed_water(INLET,packet,mode+" second packet")
			total+=packet
		if turn==12 and mode=="recover":
			paint(MOUTH,0)
			paint(NEXT,0)
		if turn==12 and mode=="topup":
			paint(ROOF,0)
		var before_source := water(SOURCE)
		var before_receiver := water(RECEIVER)
		device.before_tick(world)
		var r: Dictionary=device.receipt()
		var stored := int(r.pipe.stock)
		var drained := int(r.drain.drained_water)
		var injected := int(r.nozzle.injected_water)
		var new_drained := drained-previous_drained
		var new_injected := injected-previous_injected
		check(r.configured and r.serial==1 and r.water_unit==FULL and r.pipe.capacity==FULL and r.pipe.supplied==0,mode+" finite same generation")
		check(stored>=0 and stored<=FULL and stored==drained-injected,mode+" bounded pipe custody "+str(turn))
		check(water(SOURCE)==before_source-new_drained,mode+" actual inlet quantity "+str(turn))
		check(water(RECEIVER)==before_receiver+new_injected,mode+" actual receiver quantity "+str(turn))
		check(water(WHOLE)+stored==total,mode+" whole pre-step custody "+str(turn))
		check(world.simulation_tick(),mode+" native step")
		check(water(WHOLE)+stored==total,mode+" whole post-step custody "+str(turn))
		check(water(SOURCE)+water(RECEIVER)+stored==total,mode+" local post-step custody "+str(turn))
		if turn==1 and mode!="empty":
			check(injected==0 and stored==(128 if topup else 127) and int(r.nozzle.refused.get("empty",0))==1,mode+" partial stock refused before muzzle treatment")
		if turn==5 and topup and mode!="topup_hold":
			check(injected==128 and stored==127 and int(r.nozzle.topped_up)==1 and water(Rect2i(MOUTH,Vector2i.ONE))==255,mode+" exact native topup leaves pipe remainder")
		if turn==8 and mode in ["recover","blocked"]:
			check(stored==FULL and water(SOURCE)==FULL and int(r.drain.pipe_full)>0 and injected==0,mode+" upstream stock preserved at capacity")
		if turn==12 and mode=="recover":
			check(new_drained==0 and new_injected==FULL and stored==0 and water(SOURCE)==FULL,mode+" drain runs before nozzle frees capacity")
		if turn==13 and mode=="recover":
			check(new_drained==FULL and new_injected==FULL and stored==0 and water(SOURCE)==0,mode+" live drain resumes next turn")
		if turn==8 and mode=="topup":
			check(stored==FULL and injected==128 and int(r.nozzle.refused.get("muzzle_blocked",0))>0,mode+" full receiver and blocked route preserve remaining stock")
		if turn==12 and mode=="topup":
			check(stored==0 and injected==383 and int(r.nozzle.column_injections)==1,mode+" opening roof releases other full packet")
		if turn in [1,5,8,12,13,20]:
			print(JSON.stringify({"mode":mode,"turn":turn,"stock":stored,"source":water(SOURCE),"receiver":water(RECEIVER),"world":water(WHOLE),"total":total,"drained":drained,"injected":injected,"empty":r.nozzle.refused.get("empty",0),"blocked":r.nozzle.refused.get("muzzle_blocked",0),"full":r.drain.pipe_full,"topups":r.nozzle.topped_up,"columns":r.nozzle.column_injections}))
		previous_drained=drained
		previous_injected=injected
	var r: Dictionary=device.receipt()
	var expected: Dictionary={"recover":[0,0,510],"blocked":[255,255,0],"open":[0,0,255],"short":[127,0,0],"topup":[0,0,510],"topup_hold":[128,0,127],"empty":[0,0,0]}
	check([int(r.pipe.stock),water(SOURCE),water(RECEIVER)]==expected[mode],mode+" final exact disjoint ledger")
	check(int(world.get_tick_index())==20,mode+" native turn identity")
