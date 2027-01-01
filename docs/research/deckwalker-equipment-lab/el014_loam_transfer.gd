extends SceneTree
# EL014: native recycled nutrient Loam is not equivalent to fresh stock.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const FEED := Vector2i(77,121)
const SCRAP := Vector2i(77,120)
const OUT := Vector2i(83,121)
const RICH := 214
const SPENT := 215
const ASH := 134
const WALL := 58
const OWNER := 1
var world: Object
var stock: RefCounted
var plant: RefCounted
var checks := 0
var failures := 0
var label := ""
var native_ticks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL014 "+label+" "+why)

func paint(p: Vector2i,m: int) -> void:
	world.emit_disc(p.x,p.y,0,m)

func mat(p: Vector2i) -> int:
	return world.stored_material_at(p.x,p.y)

func a(p: Vector2i) -> int:
	return int(world.inspect_pressure_cell(p).get("state_a",-1))

func view() -> Dictionary:
	return plant.snapshot().units[0]

func census() -> Array[int]:
	var result: Array[int] = [0,0,0]
	for y: int in range(115,126):
		for x: int in range(72,90):
			var m := mat(Vector2i(x,y))
			if m == RICH: result[0]+=1
			elif m == SPENT: result[1]+=1
			elif m == ASH: result[2]+=1
	return result

func tick() -> void:
	check(world.simulation_tick(),"actual native turn")
	native_ticks += 1

func advance() -> void:
	plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false})

func custody(expected: Array) -> void:
	check(census()==expected,"bounded actual native Loam/scrap population")
	check(view().stored==0 and stock.get_amount(OWNER,RICH)==0 and stock.get_amount(OWNER,SPENT)==0,"no internal or actor stock creation")

func setup(kind: String = "transfer") -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	paint(Vector2i(80,122),WALL)
	for p: Vector2i in [Vector2i(76,120),Vector2i(76,121),Vector2i(77,119),Vector2i(77,122),Vector2i(82,122),Vector2i(83,122),Vector2i(84,122)]:
		paint(p,WALL)
	stock=Stock.new()
	var bins := Stock.defaults()
	bins.start={}
	check(stock.install(OWNER,{"mode":"finite","stock":bins},world),"finite empty actor")
	var plan := Machines.fresh()
	plan.next_id=2
	plan.units=[Machines.unit(1,kind,Vector2i(80,120),{"material":RICH,"mode":"finite","period":1,"flow":"in"})]
	plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),"authored plan")
	advance()
	check(view().built and view().cycles==0,"actual frame, no feed")
	tick()

func fresh(blocked: bool) -> void:
	label="blocked_fresh" if blocked else "fresh"
	setup()
	paint(FEED,RICH)
	check(mat(FEED)==RICH and a(FEED)==240,"fresh native nutrient charge")
	if blocked:
		paint(OUT,WALL)
		for i: int in 8:
			advance()
			check(view().state=="blocked_output" and view().cycles==0 and mat(FEED)==RICH and a(FEED)==240,"blocked fresh stock untouched")
			custody([1,0,0])
			tick()
		paint(OUT,0)
	advance()
	check(view().state=="transferred" and view().cycles==1,"fresh Loam accepted exactly once")
	check(mat(FEED)==0 and mat(OUT)==RICH and a(OUT)==240,"actual destination preserves fresh A")
	custody([1,0,0])
	tick()
	for i: int in 12:
		advance()
		check(view().cycles==1 and view().stock==15,"no additional transfer")
		tick()
		custody([1,0,0])
	print(JSON.stringify({"arm":label,"cycles":view().cycles,"out_a":a(OUT),"stock":view().stock,"census":census()}))

func recycled(mode: String) -> void:
	label=mode
	setup()
	paint(FEED,SPENT)
	var source_stock := int(view().stock)
	check(mat(FEED)==SPENT,"native SpentLoam source")
	if mode!="no_scrap":
		paint(SCRAP,ASH)
		check(mat(SCRAP)==ASH,"actual scrap deposited, not state edit")
		custody([0,1,1])
	else: custody([0,1,0])
	var turns := 0
	for i: int in 128:
		tick()
		turns+=1
		if mat(FEED)==RICH: break
	if mode=="no_scrap":
		check(mat(FEED)==SPENT,"without scrap no recharge")
		for i: int in 16:
			advance()
			check(view().state=="missing_feed" and view().cycles==0 and view().stock==source_stock,"material identity refusal")
			check(mat(FEED)==SPENT and mat(OUT)==0,"spent source untouched")
			custody([0,1,0])
			tick()
	else:
		check(mat(FEED)==RICH and a(FEED)==72 and mat(SCRAP)==0,"actual native partial recharge consumes only scrap")
		custody([1,0,0])
		if mode=="recycled_blocked": paint(OUT,WALL)
		for i: int in 24:
			var blocked:=mode=="recycled_blocked" and i<8
			if mode=="recycled_blocked" and i==8: paint(OUT,0)
			advance()
			check(view().state==("blocked_output" if blocked else "used_living_cell") and view().cycles==0 and view().stock==source_stock,"non-fresh state is rejected after outlet clear")
			check(mat(FEED)==RICH and a(FEED)==72 and mat(OUT)==(WALL if blocked else 0),"retained partial nutrient and output")
			custody([1,0,0])
			tick()
	print(JSON.stringify({"arm":label,"native_recharge_turns":turns,"source":mat(FEED),"source_a":a(FEED),"out":mat(OUT),"cycles":view().cycles,"stock":view().stock,"census":census(),"state":view().state}))

func actor_action(action: String) -> Dictionary:
	return plant.operate("machine_"+action,{"actor_id":OWNER,"position":Vector2(80,113),"aim":Vector2.DOWN,"machine_kind":"hopper"},world,stock)

func hopper(fresh_stock: bool) -> void:
	label="fresh_hopper" if fresh_stock else "recycled_hopper"
	setup("hopper")
	if fresh_stock:
		paint(FEED,RICH)
	else:
		paint(FEED,SPENT)
		paint(SCRAP,ASH)
		for i: int in 128:
			tick()
			if mat(FEED)==RICH: break
	check(mat(FEED)==RICH and a(FEED)==(240 if fresh_stock else 72),"actual source nutrient state")
	advance()
	if fresh_stock:
		check(view().state=="stored" and view().stored==1 and view().cycles==1 and view().stock==15,"native intake one packet")
		check(mat(FEED)==0 and census()==[0,0,0] and stock.get_amount(OWNER,RICH)==0,"world-to-buffer custody")
		tick()
		check(actor_action("unload").accepted and view().stored==0 and stock.get_amount(OWNER,RICH)==1,"actual owner bin receives one fresh packet")
		check(actor_action("unload").reason=="empty","second unload refused")
		check(actor_action("load").accepted and view().stored==1 and stock.get_amount(OWNER,RICH)==0,"same packet returns to module")
		check(actor_action("load").reason=="no_stock","second load refused")
		for i: int in 12:
			advance()
			check(view().stored==1 and view().cycles==1 and view().stock==15 and stock.get_amount(OWNER,RICH)==0 and census()==[0,0,0],"sealed custody continues with no second native input")
			tick()
	else:
		for i: int in 12:
			check(view().state=="used_living_cell" and view().stored==0 and view().cycles==0 and view().stock==16,"recycled source cannot enter finite inventory")
			check(mat(FEED)==RICH and a(FEED)==72 and stock.get_amount(OWNER,RICH)==0 and census()==[1,0,0],"native nutrient source remains72")
			check(actor_action("unload").reason=="empty" and actor_action("load").reason=="no_stock","no phantom inventory can be withdrawn")
			tick()
			advance()
	print(JSON.stringify({"arm":label,"source":mat(FEED),"source_a":a(FEED),"cycles":view().cycles,"stock":view().stock,"stored":view().stored,"actor":stock.get_amount(OWNER,RICH),"census":census(),"state":view().state}))

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL014 native World absent")
		quit(1)
		return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	fresh(false)
	fresh(true)
	for mode: String in ["no_scrap","recycled","recycled_blocked"]: recycled(mode)
	hopper(true)
	hopper(false)
	print("EL014 checks=%d failures=%d native_ticks=%d" % [checks,failures,native_ticks])
	quit(0 if failures==0 else 1)
