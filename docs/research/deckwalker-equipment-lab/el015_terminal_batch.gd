extends SceneTree
# EL015 — finite process completion delivery vs final source damage.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const FEED := Vector2i(77,121)
const OUT := Vector2i(83,121)
const WALL := 58
const STONE := 13
const SAND := 2
const OWNER := 1
var world: Object
var stock: RefCounted
var plant: RefCounted
var checks := 0
var fail := 0
var turns := 0
var arm := ""
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		fail+=1
		push_error("EL015 "+arm+" "+reason)
func paint(p: Vector2i,m: int) -> void:
	world.emit_disc(p.x,p.y,0,m)
func mat(p: Vector2i) -> int:
	return world.stored_material_at(p.x,p.y)
func unit(i: int) -> Dictionary:
	return plant.snapshot().units[i-1]
func step() -> void:
	check(world.simulation_tick(),"native step")
	turns+=1
func advance() -> void:
	plant.advance(1.0/60.0,world,stock,{"actors":[],"suspended":false})
func census() -> Array[int]:
	var a: Array[int] = [0,0]
	for y: int in range(116,126):
		for x: int in range(64,97):
			var m := mat(Vector2i(x,y))
			if m==STONE: a[0]+=1
			if m==SAND: a[1]+=1
	return a
func custody() -> void:
	var a := census()
	check(a[0]==int(mat(FEED)==STONE) and a[1]==int(mat(OUT)==SAND),"bounded native packet sites")
	check(unit(1).stored+a[0]+unit(2).cycles+stock.get_amount(OWNER,STONE)==16,"exact Stone stock + actual conversion ledger")
	check(unit(2).cycles==unit(3).stored+a[1]+stock.get_amount(OWNER,SAND),"exact output Sand packet custody")
	check(unit(2).stock==16-unit(2).cycles,"finite grinder allowance")
	check(unit(2).cycles<=16 and unit(1).cycles<=16 and unit(3).cycles<=unit(2).cycles,"no additional generation")
func setup(cap: int,mode: String = "finite") -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for p: Vector2i in [Vector2i(68,122),Vector2i(80,122),Vector2i(92,122),Vector2i(76,121),Vector2i(76,122),Vector2i(77,122),Vector2i(78,122),Vector2i(82,122),Vector2i(83,122),Vector2i(84,122),Vector2i(84,121)]:
		paint(p,WALL)
	stock=Stock.new()
	var bins := Stock.defaults()
	bins.start={}
	check(stock.install(OWNER,{"mode":"finite","stock":bins},world),"empty finite operator")
	var plan := Machines.fresh()
	plan.next_id=4
	plan.units=[
		Machines.unit(1,"hopper",Vector2i(68,120),{"material":STONE,"mode":"persistent","period":1,"flow":"out","outlet":[9,1],"stored":16,"capacity":16}),
		Machines.unit(2,"stone_grinder",Vector2i(80,120),{"mode":mode,"period":1}),
		Machines.unit(3,"hopper",Vector2i(92,120),{"material":SAND,"mode":"persistent","period":1,"flow":"in","inlet":[-9,1],"capacity":cap,"links":[2],"when":"all"})]
	plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),"actual valid authored plan")
func unload() -> Dictionary:
	return plant.operate("machine_unload",{"actor_id":OWNER,"position":Vector2(92,113),"aim":Vector2.DOWN,"machine_kind":"hopper"},world,stock)
func exercise(kind: String) -> void:
	arm=kind
	setup(15 if kind=="full_final" else 16,"extended" if kind=="nonfinal_control" else "finite")
	var t := 0
	for i: int in 64:
		advance()
		t+=1
		if kind=="nonfinal_control":
			var a:=census()
			check(unit(2).stock==64-unit(2).cycles,"extended allowance")
			check(unit(1).stored+a[0]+unit(2).cycles==16 and unit(2).cycles==unit(3).stored+a[1],"exact extended custody")
		else: custody()
		step()
		if unit(2).cycles==16: break
	check(unit(2).cycles==16 and unit(1).stored==0 and unit(3).stored==15 and mat(OUT)==SAND and unit(2).signal,"actual final successful batch pending next sampled turn")
	var terminal:int=t
	if kind=="damaged_final":
		paint(Vector2i(80,119),0)
	elif kind=="unsupported_final":
		paint(Vector2i(80,122),0)
	advance()
	t+=1
	if kind!="nonfinal_control": custody()
	var next_state: String = unit(3).state
	var src_state: String = unit(2).state
	var held_at_next: int = unit(3).stored
	if kind in ["complete","nonfinal_control"]:
		check(unit(3).stored==16 and mat(OUT)==0 and unit(3).cycles==16,"native last completion delivers exactly one pending packet")
	elif kind=="full_final":
		check(next_state=="full" and unit(3).stored==15 and mat(OUT)==SAND,"full receiver refuses final delivery")
		check(unload().accepted and unit(3).stored==14 and stock.get_amount(OWNER,SAND)==1,"ordinary operator frees one held slot")
	else:
		check(next_state=="disconnected" and unit(3).stored==15 and mat(OUT)==SAND,"physically missing source fails closed, output stays deposited")
	if kind=="complete" or kind=="full_final":
		check(src_state=="exhausted","finite source retired")
	elif kind=="damaged_final":
		check(src_state=="damaged","actual frame cut")
	elif kind=="unsupported_final":
		check(src_state=="unsupported","actual support cut")
	else:
		check(src_state=="blocked_output","extended source checks occupied product before empty feed")
	if kind!="nonfinal_control": custody()
	step()
	for i: int in 8:
		advance()
		t+=1
		if kind=="nonfinal_control":
			check(unit(2).state=="missing_feed" and unit(3).state=="interlocked" and unit(3).stored==16 and mat(OUT)==0,"live low stays interlocked")
		else:
			check(unit(3).state=="disconnected","terminal source no longer publishes")
			custody()
		step()
	# Positive ordinary operator recovery, only actual already received stock.
	if kind=="complete":
		check(unload().accepted and unit(3).stored==15 and stock.get_amount(OWNER,SAND)==1,"actual received packet unload")
		custody()
	print(JSON.stringify({"arm":kind,"final_process_tick":terminal,"first_followup_source":src_state,"first_followup_receiver":next_state,"first_followup_held":held_at_next,"end_source":unit(2).state,"end_receiver":unit(3).state,"cycles":unit(2).cycles,"received":unit(3).cycles,"held":unit(3).stored,"actor":stock.get_amount(OWNER,SAND),"world":census()}))
func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("native World missing");quit(1);return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for k: String in ["complete","damaged_final","unsupported_final","full_final","nonfinal_control"]:
		exercise(k)
	print("EL015 checks=%d failures=%d actual_native_turns=%d" % [checks,fail,turns])
	quit(0 if fail==0 else 1)
