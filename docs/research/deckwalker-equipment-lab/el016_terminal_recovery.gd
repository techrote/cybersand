extends SceneTree
# EL016 — finite process completion delivery vs final source damage.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const FEED := Vector2i(77,121)
const OUT := Vector2i(83,121)
const WALL := 58
const STONE := 13
const SAND := 2
const OWNER := 1
const BYPASS := Vector2i(83,109)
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
		push_error("EL016 "+arm+" "+reason)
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
	check(unit(2).cycles==unit(3).stored+unit(4).stored+a[1]+stock.get_amount(OWNER,SAND),"exact output Sand packet custody")
	check(unit(2).stock==16-unit(2).cycles,"finite grinder allowance")
	check(unit(2).cycles<=16 and unit(1).cycles<=16 and unit(3).cycles<=unit(2).cycles,"no additional generation")
func setup(cap: int,mode: String = "finite") -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for p: Vector2i in [Vector2i(68,122),Vector2i(80,122),Vector2i(92,122),Vector2i(76,121),Vector2i(76,122),Vector2i(77,122),Vector2i(78,122),Vector2i(82,122),Vector2i(83,122),Vector2i(84,122),Vector2i(84,121),BYPASS+Vector2i(0,2)]:
		paint(p,WALL)
	stock=Stock.new()
	var bins := Stock.defaults()
	bins.start={}
	check(stock.install(OWNER,{"mode":"finite","stock":bins},world),"empty finite operator")
	var plan := Machines.fresh()
	plan.next_id=5
	plan.units=[
		Machines.unit(1,"hopper",Vector2i(68,120),{"material":STONE,"mode":"persistent","period":1,"flow":"out","outlet":[9,1],"stored":16,"capacity":16}),
		Machines.unit(2,"stone_grinder",Vector2i(80,120),{"mode":mode,"period":1}),
		Machines.unit(3,"hopper",Vector2i(92,120),{"material":SAND,"mode":"persistent","period":1,"flow":"in","inlet":[-9,1],"capacity":cap,"links":[2],"when":"all"}),
		Machines.unit(4,"hopper",BYPASS,{"material":SAND,"mode":"persistent","period":1,"flow":"in","inlet":[0,12],"capacity":1,"enabled":false})]
	plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),"actual valid authored plan")
func unload() -> Dictionary:
	return plant.operate("machine_unload",{"actor_id":OWNER,"position":Vector2(92,113),"aim":Vector2.DOWN,"machine_kind":"hopper"},world,stock)
func toggle_bypass() -> Dictionary:
	return plant.operate("machine_use",{"actor_id":OWNER,"position":Vector2(83,102),"aim":Vector2.DOWN,"machine_kind":"hopper"},world,stock)
func unload_bypass() -> Dictionary:
	return plant.operate("machine_unload",{"actor_id":OWNER,"position":Vector2(83,102),"aim":Vector2.DOWN,"machine_kind":"hopper"},world,stock)
func exercise(kind: String) -> void:
	arm=kind
	setup(15 if kind!="normal" else 16)
	for i: int in 64:
		advance()
		custody()
		step()
		if unit(2).cycles==16: break
	check(unit(2).cycles==16 and unit(1).stored==0 and unit(3).stored==15 and mat(OUT)==SAND and unit(2).signal,"actual final completion")
	advance()
	custody()
	var source := str(unit(2).state)
	var receiver := str(unit(3).state)
	step()
	advance()
	custody()
	step()
	check(unit(2).state=="exhausted" and unit(3).state=="disconnected","finite retirement disconnect")
	if kind=="normal":
		check(unit(3).stored==16 and mat(OUT)==0,"regular linked delivery")
	else:
		check(unit(3).stored==15 and mat(OUT)==SAND,"missed terminal product persists")
	if kind=="bypass":
		var r := toggle_bypass()
		check(r.accepted and r.id==4,"operator enables independent bypass")
	elif kind=="full_bypass":
		# Deliberately pre-fill the independent hopper from actual operator stock:
		# one of the previous 15 collected packets, not a new authored product.
		var u := unload()
		check(u.accepted and u.id==3,"withdraw one previously received packet")
		var r: Dictionary = plant.operate("machine_load",{"actor_id":OWNER,"position":Vector2(83,102),"aim":Vector2.DOWN},world,stock)
		check(r.accepted and r.id==4,"load bypass using actor-held stock")
		check(toggle_bypass().accepted,"enable full bypass")
	for i: int in 3:
		advance()
		custody()
		step()
	if kind=="bypass":
		check(unit(4).stored==1 and unit(4).cycles==1 and mat(OUT)==0,"independent hopper collects exactly once")
		check(unload_bypass().accepted and stock.get_amount(OWNER,SAND)==1,"ordinary actor recovery")
		advance()
		custody()
		step()
		check(unit(4).stored==0 and unit(4).cycles==1,"no repeated output")
	elif kind=="full_bypass":
		check(unit(4).stored==1 and unit(4).cycles==0 and mat(OUT)==SAND,"full independent hopper refuses without loss")
		check(unload_bypass().accepted,"free one actual held slot")
		advance()
		custody()
		step()
		check(unit(4).stored==1 and unit(4).cycles==1 and mat(OUT)==0,"real physical pickup on free slot")
	elif kind=="disabled":
		check(unit(4).stored==0 and unit(4).cycles==0 and mat(OUT)==SAND,"disabled bypass leaves residue")
	custody()
	print(JSON.stringify({"arm":kind,"first_followup_source":source,"first_followup_receiver":receiver,"source_cycles":unit(2).cycles,"linked_held":unit(3).stored,"bypass_cycles":unit(4).cycles,"bypass_held":unit(4).stored,"actor":stock.get_amount(OWNER,SAND),"world":census()}))
func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("native World missing");quit(1);return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for k: String in ["normal","disabled","bypass","full_bypass"]:
		exercise(k)
	print("EL016 checks=%d failures=%d actual_native_turns=%d" % [checks,fail,turns])
	quit(0 if fail==0 else 1)
