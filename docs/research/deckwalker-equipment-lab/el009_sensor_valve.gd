extends SceneTree
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const Liquid = preload("res://scripts/workbench_liquid_equipment.gd")
const SIZE := Vector2i(256,256)
const WATER := 3
const METAL := 28
const WALL := 58
const DT := 1.0/60.0
const SENSOR := Vector2i(100,100)
const MARKER := Vector2i(96,98)
const GATE := Vector2i(70,109)
const UPPER := Rect2i(70,89,1,20)
const LOWER := Rect2i(70,110,1,15)
const WHOLE := Rect2i(Vector2i.ZERO,SIZE)
var world: Object
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL009 "+label)

func paint(p: Vector2i, mat: int) -> void:
	world.emit_disc(p.x,p.y,0,mat)

func water(rect: Rect2i) -> int:
	return int(world.water_experiment_observation(rect.position,rect.size).water_integer)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("Missing native World")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["sensor","disabled","wrong_material","wrong_position","removed_support","support_lost_live","thin_liner"]:
		trial(mode)
	print("EL009 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)

func trial(mode: String) -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),mode+" reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	var liner := 1 if mode=="thin_liner" else 4
	for y: int in range(89,126):
		for dx: int in range(1,liner+1):
			for x: int in [70-dx,70+dx]: paint(Vector2i(x,y),WALL)
	for y: int in [88,125]:
		for x: int in range(70-liner,71+liner): paint(Vector2i(x,y),WALL)
	paint(GATE,WALL)
	for y: int in range(101,109): paint(Vector2i(70,y),WATER)
	paint(SENSOR+Vector2i(0,2),WALL)
	var stock = Stock.new()
	var bins: Dictionary = Stock.defaults()
	bins.start={}
	check(stock.install(0,{"mode":"finite","stock":bins},world),mode+" finite empty stock")
	var liquid = Liquid.new()
	var conf: Dictionary=Liquid.empty_config()
	conf.valves=[[GATE.x,GATE.y,1,1]]
	conf.drain=[70,122,1,3,1]
	check(Liquid.validate(conf,SIZE).is_empty(),mode+" liquid config")
	liquid.command(world,{"command":"configure","serial":1,"config":conf},SIZE)
	check(liquid.configured,mode+" actual configuration")
	liquid.command(world,{"command":"drain","serial":1,"open":true},SIZE)
	var plan: Dictionary=Machines.fresh()
	plan.units=[Machines.unit(1,"sensor",SENSOR,{"enabled":mode!="disabled","material":METAL,"inlet":[-4,-2],"drive":"valve:0"})]
	plan.next_id=2
	var plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),mode+" sensor configure")
	var frame := {"actors":[],"suspended":false}
	var total := water(WHOLE)
	check(total==8*255,mode+" initial actual native Water")
	var drained := 0
	var trim := 0
	var previous := false
	var expected := false
	for turn: int in range(1,81):
		if turn==4:
			if mode=="removed_support": paint(SENSOR+Vector2i(0,2),0)
			paint(MARKER+Vector2i.RIGHT if mode=="wrong_position" else MARKER,WALL if mode=="wrong_material" else METAL)
		if turn==8:
			if mode=="support_lost_live": paint(SENSOR+Vector2i(0,2),0)
			else: paint(MARKER+Vector2i.RIGHT if mode=="wrong_position" else MARKER,0)
		if turn==36:
			if mode=="support_lost_live": paint(SENSOR+Vector2i(0,2),WALL)
			paint(MARKER+Vector2i.RIGHT if mode=="wrong_position" else MARKER,WALL if mode=="wrong_material" else METAL)
		if turn==62:
			paint(MARKER+Vector2i.RIGHT if mode=="wrong_position" else MARKER,0)
		expected = mode in ["sensor","support_lost_live","thin_liner"] and ((turn>=4 and turn<8) or (turn>=36 and turn<62))
		# Runtime executes device work before machine sampling. A sensor edge
		# only commands the valve; the next device step changes actual cells.
		liquid.before_tick(world)
		var pre: Dictionary=liquid.receipt()
		var pre_v: Dictionary=pre.valves[0]
		var gate_material: int=world.stored_material_at(GATE.x,GATE.y)
		check(pre_v.open==previous,mode+" prior command applied")
		check(pre_v.waiting==0,mode+" gate not blocked")
		check((gate_material!=WALL)==previous,mode+" real gate material")
		check(water(WHOLE)+pre.drain.drained_water+pre_v.trimmed_water==total,mode+" after device custody")
		check(pre.drain.drained_water>=drained and pre_v.trimmed_water>=trim,mode+" monotonic ledgers")
		plant.advance(DT,world,stock,frame,liquid)
		var units: Array=plant.snapshot().units
		var s: Dictionary=units[0]
		var post: Dictionary=liquid.receipt()
		var v: Dictionary=post.valves[0]
		check(s.signal==expected and v.open==expected,mode+" live sensor commands expected")
		check(world.stored_material_at(GATE.x,GATE.y)==gate_material,mode+" command does not edit aperture early")
		check(s.generation==1 and s.built,mode+" same sensor")
		check(stock.get_amount(0,WATER)==0 and post.nozzle.injected_water==0,mode+" no invented Water")
		check(world.simulation_tick(),mode+" real tick")
		check(water(WHOLE)+post.drain.drained_water+v.trimmed_water==total,mode+" after native tick custody")
		var up := water(UPPER)
		var low := water(LOWER)
		var gate_water := water(Rect2i(GATE,Vector2i.ONE))
		var outside := water(Rect2i(0,0,70,256))+water(Rect2i(71,0,185,256))+water(Rect2i(70,0,1,89))+water(Rect2i(70,125,1,131))
		check(up+low+gate_water+outside==water(WHOLE),mode+" exact disjoint regional partition")
		check(outside==(255 if mode=="thin_liner" and turn>=9 else 0),mode+" displacement outside channel")
		if mode not in ["sensor","support_lost_live","thin_liner"]:
			check(up==total and low==0 and gate_water==0 and post.drain.drained_water==0 and v.trimmed_water==0,mode+" no flow under disconnected control")
		if mode in ["sensor","support_lost_live","thin_liner"] and turn==9:
			check(up>0 and gate_water==0 and v.state=="closed",mode+" first closure retains actual upper water")
		if mode in ["sensor","support_lost_live","thin_liner"] and turn==35:
			check(up>0 and low==0 and gate_water==0 and post.drain.drained_water<total,mode+" closed aperture preserves remaining head")
		if turn in [1,3,4,5,7,8,9,12,23,35,36,37,61,62,63,80]:
			print(JSON.stringify({"mode":mode,"turn":turn,"sensor":s.state,"signal":s.signal,"gate_before":gate_material,"desired":v.open,"state":v.state,"opened":v.opened_cells,"closed":v.closed_cells,"upper":up,"lower":low,"gate_water":gate_water,"outside":outside,"displaced":v.displaced_cells,"drained":post.drain.drained_water,"trimmed":v.trimmed_water}))
		drained=post.drain.drained_water
		trim=v.trimmed_water
		previous=expected
	check(int(world.get_tick_index())==80,mode+" native tick count")
	var last: Dictionary=liquid.receipt()
	if mode in ["sensor","support_lost_live","thin_liner"]:
		check(last.valves[0].opened_cells==2 and last.valves[0].closed_cells==2,mode+" two native open/close episodes")
		check(last.drain.drained_water+last.valves[0].trimmed_water+water(WHOLE)==total,mode+" exact terminal sink plus trim custody")
		check(water(WHOLE)==(255 if mode=="thin_liner" else 0),mode+" terminal external residue")
		check(last.valves[0].displaced_cells==1,mode+" exact full-cell displacement")
	else:
		check(last.valves[0].opened_cells==0 and drained==0,mode+" never opened")

