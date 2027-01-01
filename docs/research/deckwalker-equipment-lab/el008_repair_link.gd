extends SceneTree
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SIZE := Vector2i(256,256)
const WATER := 3
const METAL := 28
const WALL := 58
const DT := 1.0/60.0
const SWITCH := Vector2i(100,100)
const HOPPER := Vector2i(115,110)
const OUT := Vector2i(110,109)
const HOLES := [Vector2i(99,100),Vector2i(101,100)]
var world: Object
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL008 "+label)

func paint(p: Vector2i, mat: int) -> void:
	world.emit_disc(p.x,p.y,0,mat)

func water(rect: Rect2i) -> int:
	return int(world.water_experiment_observation(rect.position,rect.size).water_integer)

func frame_count() -> int:
	var count := 0
	for y: int in range(SWITCH.y-1,SWITCH.y+2):
		for x: int in range(SWITCH.x-2,SWITCH.x+3):
			if world.stored_material_at(x,y)==METAL: count+=1
	return count

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("Missing native World")
		quit(1)
		return
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["finite","poor","occupied","unsupported","creative","norepair","intact","occupied_cleared"]:
		trial(mode)
	print("EL008 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)

func trial(mode: String) -> void:
	check(world.diagnostic_reset({"workers":1,"extent":SIZE}),mode+" reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for y: int in range(OUT.y,OUT.y+12):
		paint(Vector2i(OUT.x-1,y),WALL)
		paint(Vector2i(OUT.x+1,y),WALL)
	for x: int in range(OUT.x-2,OUT.x+3):
		for y: int in range(OUT.y+12,OUT.y+15): paint(Vector2i(x,y),WALL)
	paint(SWITCH+Vector2i(0,2),WALL)
	paint(HOPPER+Vector2i(0,2),WALL)
	var stock = Stock.new()
	var bins: Dictionary=Stock.defaults()
	bins.hold=4
	var initial_metal := 1 if mode=="poor" else 2
	if mode=="creative": initial_metal=0
	bins.start={"28":initial_metal}
	check(stock.install(0,{"mode":"creative" if mode=="creative" else "finite","stock":bins},world),mode+" stock")
	var plan: Dictionary=Machines.fresh()
	plan.units=[
		Machines.unit(1,"switch",SWITCH,{"enabled":true}),
		Machines.unit(2,"hopper",HOPPER,{"outlet":[-5,-1],"flow":"out","material":WATER,"stored":4,"capacity":4,"period":1,"links":[1],"when":"all"})]
	plan.next_id=3
	var plant=Machines.new()
	check(plant.configure(plan,SIZE).is_empty(),mode+" configure")
	var frame := {"actors":[],"suspended":false}
	var pose := {"actor_id":0,"position":Vector2(100.5,95.5),"owner_origin":Vector2(100.5,95.5),"aim":Vector2.DOWN}
	var repaired := false
	var prev_cycles := 0
	var damaged := false
	for turn: int in range(1,25):
		if turn==2 and mode!="intact":
			for p: Vector2i in HOLES: paint(p,0)
			damaged = true
			if mode in ["occupied","occupied_cleared"]: paint(HOLES[1],WALL)
			if mode=="unsupported": paint(SWITCH+Vector2i(0,2),0)
			check(frame_count()==13,mode+" exact two frame cells lost")
		if turn==5 and mode!="norepair" or turn==8 and mode=="occupied_cleared":
			if turn==8: paint(HOLES[1],0)
			var near: Dictionary=plant.nearby(pose,world)
			check(near.get("id",0)==1,mode+" actual repair target")
			var before_stock: int=stock.get_amount(0,METAL)
			var before_count := frame_count()
			var before_water := water(Rect2i(Vector2i.ZERO,SIZE))
			var a: Dictionary=plant.operate("machine_repair",pose,world,stock)
			var reason := "repaired"
			if turn==5:
				match mode:
					"poor": reason="need_metal"
					"occupied","occupied_cleared": reason="clear_damage"
					"unsupported": reason="unsupported"
					"intact": reason="intact"
			check(a.reason==reason,mode+" actual response "+str(a.reason))
			check(a.id==1 and a.generation==1,mode+" identity preserved")
			check(a.accepted==(reason=="repaired"),mode+" accepted only on valid repair")
			if reason=="repaired":
				repaired=true
				damaged=false
				check(a.changed_cells==2 and frame_count()==15,mode+" actual frame restored")
				check(stock.get_amount(0,METAL)==before_stock-(0 if mode=="creative" else 2),mode+" exact repair charge")
				var repeat: Dictionary=plant.operate("machine_repair",pose,world,stock)
				check(not repeat.accepted and repeat.reason=="intact" and repeat.changed_cells==0,mode+" duplicate repair refused")
			else:
				check(a.changed_cells==0 and frame_count()==before_count,mode+" refusal leaves physical frame")
				check(stock.get_amount(0,METAL)==before_stock,mode+" refusal leaves metal")
				if mode in ["occupied","occupied_cleared"]: check(world.stored_material_at(HOLES[1].x,HOLES[1].y)==WALL,mode+" foreign material retained")
			check(water(Rect2i(Vector2i.ZERO,SIZE))==before_water,mode+" repair does not mint Water")
			print(JSON.stringify({"mode":mode,"turn":turn,"repair":a.reason,"before_frame":before_count,"after_frame":frame_count(),"metal":stock.get_amount(0,METAL)}))
		plant.advance(DT,world,stock,frame)
		var units := {}
		for u: Dictionary in plant.snapshot().units: units[u.id]=u
		var sw: Dictionary=units[1]
		var h: Dictionary=units[2]
		check(sw.built and h.built and sw.generation==1 and h.generation==1,mode+" same live machines")
		check(h.links==[1] and h.stored+h.cycles==4,mode+" same link finite storage")
		check(h.cycles-prev_cycles in [0,1],mode+" no spurious batch")
		check(water(Rect2i(Vector2i.ZERO,SIZE))+255*h.stored==1020,mode+" pre-tick Water custody")
		check(water(Rect2i(OUT,Vector2i(1,12)))==255*h.cycles,mode+" pre-tick regional custody")
		check(stock.get_amount(0,WATER)==0,mode+" no actor Water transfer")
		check(frame_count()==(13 if damaged else 15),mode+" measured frame count")
		check(stock.get_amount(0,METAL)==initial_metal-(2 if repaired and mode!="creative" else 0),mode+" material custody")
		if damaged:
			check(h.state=="disconnected" and h.cycles==1,mode+" missing switch fails closed")
		else:
			check(sw.enabled and sw.signal,mode+" live switch")
		if turn==5 and repaired or turn==8 and mode=="occupied_cleared":
			check(h.cycles==2,mode+" real linked resume")
		prev_cycles=h.cycles
		check(world.simulation_tick(),mode+" real tick")
		check(water(Rect2i(Vector2i.ZERO,SIZE))+255*h.stored==1020,mode+" post-tick water custody")
		check(water(Rect2i(OUT,Vector2i(1,12)))==255*h.cycles,mode+" post-tick regional custody")
		print(JSON.stringify({"mode":mode,"turn":turn,"switch":sw.state,"hopper":h.state,"cycles":h.cycles,"stored":h.stored,"world":water(Rect2i(Vector2i.ZERO,SIZE)),"metal":stock.get_amount(0,METAL),"frame":frame_count()}))
	check(int(world.get_tick_index())==24,mode+" real tick count")
	check(prev_cycles==(4 if repaired or mode=="intact" else 1),mode+" terminal expected cycles")
