extends SceneTree
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const Liquid = preload("res://scripts/workbench_liquid_equipment.gd")
const SIZE := Vector2i(256,256)
const WHOLE := Rect2i(Vector2i.ZERO,SIZE)
const BASIN := Rect2i(70,89,1,36)
const LAMP := Vector2i(95,98)
const BRINE := Vector2i(94,96)
const SENSOR := Vector2i(99,100)
const DT := 1.0/60.0
var world: Object
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL010 "+label)

func paint(p: Vector2i, mat: int) -> void:
	world.emit_disc(p.x,p.y,0,mat)

func water(rect: Rect2i) -> int:
	return int(world.water_experiment_observation(rect.position,rect.size).water_integer)

func lamp_level(p: Vector2i) -> int:
	return int(world.inspect_pressure_cell(p).get("state_a",0)) if world.stored_material_at(p.x,p.y)==231 else 0

func feed() -> void:
	for y: int in range(101,109):
		check(world.stored_material_at(70,y)==0,"feed does not overwrite prior stock")
		paint(Vector2i(70,y),3)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["level","level_fade","latched","level_cut","latched_cut","dry","gap"]:
		trial(mode)
	print("EL010 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)

func trial(mode: String) -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),mode+" native reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for y: int in range(88,126):
		for dx: int in range(1,5):
			for x: int in [70-dx,70+dx]: paint(Vector2i(x,y),58)
	for y: int in [88,125]:
		for x: int in range(66,75): paint(Vector2i(x,y),58)
	feed()
	# Identical physical socket geometry to the existing foundry-cell fixture.
	check(world.diagnostic_fill_rect(Vector2i(93,95),Vector2i(3,3),1),mode+" socket")
	paint(BRINE,0)
	paint(Vector2i(94,97),287)
	var actual_lamp := LAMP+Vector2i(3,0) if mode=="gap" else LAMP
	paint(actual_lamp,231)
	paint(SENSOR+Vector2i(0,2),58)
	var stock = Stock.new()
	var bins: Dictionary = Stock.defaults()
	bins.start={}
	check(stock.install(0,{"mode":"finite","stock":bins},world),mode+" empty finite pack")
	var liquid = Liquid.new()
	var conf: Dictionary = Liquid.empty_config()
	conf.drain=[70,89,1,36,1]
	var latched := mode.begins_with("latched")
	if latched: conf.links=[{"when":"lit","at":[LAMP.x,LAMP.y,1,1],"do":"drain"}]
	check(Liquid.validate(conf,SIZE).is_empty(),mode+" drain config")
	liquid.command(world,{"command":"configure","serial":1,"config":conf},SIZE)
	check(liquid.configured,mode+" native drain configured")
	var plan: Dictionary = Machines.fresh()
	if not latched:
		plan.units=[Machines.unit(1,"sensor",SENSOR,{"sensor":"lamp","inlet":[-4,-2],"drive":"drain"})]
		plan.next_id=2
	var plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),mode+" Industry configuration")
	var total := 2040
	check(water(WHOLE)==total and water(BASIN)==total,mode+" seed exact native Water")
	var frame := {"actors":[],"suspended":false}
	var prior_open := false
	var done := false
	var held := 0
	var drained := 0
	var first_on := -1
	var first_off := -1
	var peak := 0
	var afterglow_ticks := 0
	var at_180 := -1
	var at_199 := -1
	var cut := mode.ends_with("_cut")
	for turn: int in range(1,261):
		if turn==4 and mode!="dry": paint(BRINE,24)
		if turn==13 and cut: paint(LAMP,0)
		if turn==61: paint(BRINE,0)
		if turn==(170 if mode=="level_fade" else 160) or turn==200:
			feed()
			total+=2040
		if turn==190 and latched:
			liquid.command(world,{"command":"drain","serial":1,"open":false},SIZE)
			prior_open=false
		if turn==205 and not cut and mode!="dry": paint(BRINE,24)
		if turn==241: paint(BRINE,0)
		var level := lamp_level(LAMP)
		var actual := lamp_level(actual_lamp)
		peak=maxi(peak,level)
		var high := level>=48
		if mode=="gap" or mode=="dry": check(not high,mode+" unlit watch")
		if turn>=61 and turn<205 and high: afterglow_ticks+=1
		# Device step precedes Industry sampling; installed latched links
		# instead sample during device work, before actual native sink work.
		var expected_device := prior_open
		if latched and turn%6==0 and not done:
			held=held+1 if high else 0
			if held>=5:
				done=true
				expected_device=true
		liquid.before_tick(world)
		var pre: Dictionary = liquid.receipt()
		check(pre.drain.open==expected_device,mode+" device stage")
		if latched:
			check(pre.links[0].done==done and pre.links[0].held==held,mode+" sampled hold")
		check(pre.drain.drained_water>=drained,mode+" monotone sink ledger")
		if not expected_device: check(pre.drain.drained_water==drained,mode+" closed drain does no work")
		check(water(WHOLE)+pre.drain.drained_water==total,mode+" native exact custody after device")
		plant.advance(DT,world,stock,frame,liquid)
		var post: Dictionary = liquid.receipt()
		if not latched:
			var u: Dictionary = plant.snapshot().units[0]
			check(u.signal==high and u.generation==1 and u.built,mode+" native lamp drives same sensor")
			check(post.drain.open==high,mode+" exact level command")
		else:
			check(post.drain.open==expected_device,mode+" no competing Industry driver")
		check(post.drain.drained_water==pre.drain.drained_water,mode+" no sink work on Industry command")
		check(stock.get_amount(0,3)==0 and post.nozzle.injected_water==0,mode+" no invented Water")
		if post.drain.open and first_on<0: first_on=turn
		if not post.drain.open and first_on>=0 and first_off<0: first_off=turn
		check(world.simulation_tick(),mode+" actual native tick")
		check(water(WHOLE)==water(BASIN) and water(WHOLE)+post.drain.drained_water==total,mode+" native local and whole custody")
		if turn==180: at_180=post.drain.drained_water
		if turn==199: at_199=post.drain.drained_water
		if turn in [1,4,6,12,13,18,30,36,60,61,75,90,120,159,160,161,170,180,190,199,200,205,215,240,260] or turn==first_on or turn==first_off:
			print(JSON.stringify({"mode":mode,"turn":turn,"lamp":level,"actual_lamp":actual,"brine":world.stored_material_at(BRINE.x,BRINE.y),"previous":prior_open,"device_open":pre.drain.open,"next_open":post.drain.open,"held":held,"done":done,"water":water(WHOLE),"drained":post.drain.drained_water}))
		prior_open=post.drain.open
		drained=post.drain.drained_water
	check(int(world.get_tick_index())==260,mode+" native turn count")
	if mode in ["level","level_fade"]:
		check(first_on>0 and first_off>61 and afterglow_ticks>0 and peak>=48,mode+" actual transient and afterglow")
		var expected_refill_drain := 2550 if mode=="level" else 2040
		check(at_180==expected_refill_drain and at_199==expected_refill_drain,mode+" early refill drains precisely two cells; postfade retains all")
		check(drained==6120,mode+" repeatable second activation drains all authored stock")
	elif mode=="latched":
		check(done and first_on>0 and first_off==190 and peak>=48,mode+" single qualifying latch")
		check(at_180==4080 and at_199==4080 and drained==4080,mode+" drains refill after lamp fades then manual close wins despite rewet")
	elif mode=="level_cut":
		check(first_on>0 and first_off==13 and drained>0 and drained<=2040,mode+" short actual pulse, cut immediately stops")
	else:
		check(first_on<0 and drained==0,mode+" unqualified or wrong/dark watch does not drain")
	print(JSON.stringify({"summary":mode,"first_on":first_on,"first_off":first_off,"peak":peak,"afterglow_ticks":afterglow_ticks,"drained_180":at_180,"drained_199":at_199,"terminal_drained":drained,"terminal_water":water(WHOLE),"done":done}))

