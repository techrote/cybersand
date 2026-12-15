extends SceneTree
# The persistent brake must reach the existing wet propulsor as well as tracks.
# Uses the ordinary successful Amphibian course and its actual FreeMass default.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
var checks:int=0
var failures:Array[String]=[]
var samples:Array=[]
func _initialize()->void:call_deferred("_run")
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures.append(message);printerr("OWNER_WET_BRAKE_FAIL "+message)
func _run()->void:
	var runtime:Node=Runtime.new();root.add_child(runtime)
	check(runtime.configure({"vehicle":"amphibian","architecture":"raycast_virtual","environment":"amphibious","extent":Vector2i(1024,512),"workers":1}),"ordinary selected Amphibian admits")
	if not runtime.active():runtime.free();quit(1);return
	var water_before:String=str(runtime.world.get_wave_flow_status().water_quantity)
	for turn:int in range(1200):
		var before:int=runtime.tick;runtime.step({} if turn<180 else {"drive":1.0},true)
		if runtime.failed or runtime.tick!=before+1:break
	var driven:Dictionary=runtime.observation()
	check(runtime.tick==1200 and not runtime.failed,"force-driven native entry completes")
	check(driven.vehicle.contact_count==0 and float(driven.vehicle.water.get("propulsor_wetness",0))>0.5,"actual wet propulsion with no ground support")
	check(float(driven.vehicle.water.get("relative_speed",0))>10.0,"successful comparator moves through Water")
	runtime.vehicle.set_brake_latched(true)
	var braked:Dictionary=runtime.step({"drive":1.0},true)
	check(float(braked.vehicle.water.get("thrust_force",0))<0.0,"latched brake opposes forward motion despite drive input")
	for turn:int in range(119):runtime.step({"drive":1.0},true)
	braked=runtime.observation()
	check(absf(float(braked.vehicle.water.get("relative_speed",99)))<1.0,"existing bounded wet brake physically slows the hull")
	runtime.vehicle.set_brake_latched(false)
	for turn:int in range(120):runtime.step({"drive":1.0},true)
	var released:Dictionary=runtime.observation()
	check(float(released.vehicle.water.get("relative_speed",0))>10.0,"intentional release restores ordinary wet drive")
	check(runtime.tick==1440 and int(runtime.world.get_tick_index())==1440 and runtime.bridge.manual_step_count()==1440 and not runtime.failed,"native and mechanical clocks stay aligned")
	check(str(runtime.world.get_wave_flow_status().water_quantity)==water_before,"complete native Water inventory conserved")
	for row:Dictionary in [driven,braked,released]:samples.append({"tick":row.tick,"position":row.position,"pitch":row.vehicle.rotation,"brake_latched":row.vehicle.brake_latched,"water":row.vehicle.water})
	runtime.close();runtime.free()
	print("OWNER_BRAKE_WATER "+JSON.stringify({"checks":checks,"failures":failures,"samples":samples,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)
