extends SceneTree
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const WATER := 3
const WALL := 58
const DT := 1.0/60.0
const SWITCH := Vector2i(100,100)
const LEFT := Vector2i(90,109)
const RIGHT := Vector2i(110,109)
var world: Object
var checks := 0
var failures := 0
func _init() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL007 "+label)
func paint(p: Vector2i, mat: int) -> void:
	world.emit_disc(p.x,p.y,0,mat)
func quantity(p: Vector2i) -> int:
	var d: Dictionary = world.inspect_pressure_cell(p)
	return int(d.get("state_a",0))+int(d.get("overfill",0)) if int(d.get("material",0))==WATER else 0
func amount(p: Vector2i) -> int:
	return int(world.water_experiment_observation(p,Vector2i(1,12)).water_integer)
func census() -> int:
	return int(world.water_experiment_observation(Vector2i.ZERO,SIZE).water_integer)
func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("Missing native World")
		quit(1)
		return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["switch","blocked","unblock","frozen","empty","damaged","unchanged"]:
		trial(mode)
	print("EL007 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)
func trial(mode: String) -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for p: Vector2i in [LEFT,RIGHT]:
		for y: int in range(p.y,p.y+12):
			paint(Vector2i(p.x-1,y),WALL)
			paint(Vector2i(p.x+1,y),WALL)
		for x: int in range(p.x-2,p.x+3):
			for y: int in range(p.y+12,p.y+15): paint(Vector2i(x,y),WALL)
	for center: Vector2i in [SWITCH,Vector2i(85,110),Vector2i(115,110)]:
		paint(center+Vector2i(0,2),WALL)
	if mode in ["blocked","unblock"]: paint(RIGHT,WALL)
	var stock = Stock.new()
	var bins: Dictionary=Stock.defaults()
	bins.hold=3
	bins.start={}
	check(stock.install(0,{"mode":"finite","stock":bins},world),"finite actor stock")
	var right_stock := 0 if mode=="empty" else 3
	var plan: Dictionary=Machines.fresh()
	plan.units=[
		Machines.unit(1,"switch",SWITCH,{"enabled":true}),
		Machines.unit(2,"hopper",Vector2i(85,110),{"outlet":[5,-1],"flow":"out","material":WATER,"stored":3,"capacity":3,"period":1,"links":[1],"when":"all"}),
		Machines.unit(3,"hopper",Vector2i(115,110),{"outlet":[-5,-1],"flow":"out","material":WATER,"stored":right_stock,"capacity":3,"period":1,"links":[1],"when":"none"})]
	plan.next_id=4
	var plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),"configure")
	var frame := {"actors":[],"suspended":false}
	var pose := {"actor_id":0,"position":Vector2(100.5,95.5),"owner_origin":Vector2(100.5,95.5),"aim":Vector2.DOWN}
	var prev_left := 0
	var prev_right := 0
	var initial := (3+right_stock)*255
	for turn: int in range(1,25):
		if turn==2 and mode not in ["unchanged","damaged"] or turn==13 and mode not in ["unchanged","damaged"]:
			var near: Dictionary=plant.nearby(pose,world)
			check(near.get("id",0)==1,"actual switch target")
			var a: Dictionary=plant.operate("machine_use",pose,world,stock)
			check(a.accepted and a.id==1 and a.reason==("disabled" if turn==2 else "enabled"),"actual switch flip")
		if turn==2 and mode=="damaged": paint(SWITCH,0)
		if turn==8 and mode=="unblock": paint(RIGHT,0)
		var left_before := amount(LEFT)
		var right_before := amount(RIGHT)
		var before := census()
		plant.advance(DT,world,stock,frame)
		var by_id := {}
		for u: Dictionary in plant.snapshot().units: by_id[u.id]=u
		var l: Dictionary=by_id[2]
		var r: Dictionary=by_id[3]
		var sw: Dictionary=by_id[1]
		check(l.built and r.built and l.damage==0 and r.damage==0,"intact hopper frames")
		check(l.stored+l.cycles==3 and r.stored+r.cycles==right_stock,"finite slot count")
		check(census()+255*(l.stored+r.stored)==initial,"world + stored before native tick")
		check(amount(LEFT)==255*l.cycles and amount(RIGHT)==255*r.cycles,"compartment custody")
		check(stock.get_amount(0,WATER)==0,"no actor stock transfer")
		check(l.cycles-prev_left in [0,1] and r.cycles-prev_right in [0,1],"at most one packet each")
		check(not (l.cycles>prev_left and r.cycles>prev_right),"exclusive branches")
		if l.cycles>prev_left: check(amount(LEFT)-left_before==255 and sw.enabled,"actual left unit transfer")
		if r.cycles>prev_right: check(amount(RIGHT)-right_before==255 and not sw.enabled,"actual right unit transfer")
		if mode=="unblock" and turn==8: check(r.cycles==1 and r.state=="dispensed","unblocked selected branch resumes at same turn")
		if mode=="damaged" and turn>=2: check(l.state=="disconnected" and r.state=="disconnected","damaged switch fails both branches closed")
		if (mode=="blocked" and turn>=2 and turn<13) or (mode=="unblock" and turn>=2 and turn<8): check(r.state=="blocked_output" and r.stored==right_stock,"blocked output retains stock")
		if mode=="empty" and turn>=2 and turn<13: check(r.state=="empty" and r.stored==0,"empty branch refusal")
		if mode=="unchanged": check(r.state=="interlocked" and r.cycles==0,"untoggled branch stays isolated")
		prev_left=l.cycles
		prev_right=r.cycles
		if mode!="frozen": check(world.simulation_tick(),"actual tick")
		check(census()+255*(l.stored+r.stored)==initial,"post tick quantity")
		check(amount(LEFT)==255*l.cycles and amount(RIGHT)==255*r.cycles,"post tick compartment custody")
		print(JSON.stringify({"mode":mode,"turn":turn,"switch":sw.state,"left":l.state,"right":r.state,"left_cycles":l.cycles,"right_cycles":r.cycles,"left_units":amount(LEFT),"right_units":amount(RIGHT),"left_outlet":quantity(LEFT),"right_outlet":quantity(RIGHT),"left_bottom":quantity(LEFT+Vector2i(0,11)),"right_bottom":quantity(RIGHT+Vector2i(0,11)),"total":census()}))
	check(int(world.get_tick_index())==(0 if mode=="frozen" else 24),"native tick count")
	if mode in ["switch","unblock"]: check(prev_left==3 and prev_right==3,"both selected branches discharge completely")
	if mode=="blocked": check(prev_left==3 and prev_right==0,"blocked branch preserves all slots")
	if mode=="frozen": check(prev_left==1 and prev_right==1,"frozen outputs only one unit each")
	if mode in ["empty","unchanged"]: check(prev_left==3 and prev_right==0,"empty/unchanged control")
	if mode=="damaged": check(prev_left>0 and prev_left<=3 and prev_right==0,"damaged switch no inverted discharge")
	if mode!="frozen":
		check(quantity(LEFT+Vector2i(0,11))==255,"actual left material reaches bottom")
		if prev_right>0: check(quantity(RIGHT+Vector2i(0,11))==255,"actual right material reaches bottom")

