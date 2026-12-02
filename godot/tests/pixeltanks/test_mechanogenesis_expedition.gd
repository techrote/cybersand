extends SceneTree
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
var checks: int = 0
var failures: Array[String] = []
var data: Dictionary = {}

func _initialize() -> void: call_deferred("_run")
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("MECHANOGENESIS_EXPEDITION_FAIL: "+label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for index: int in range(Worlds.Expedition.IDS.size()):
		var id: String = Worlds.Expedition.IDS[index]
		var extent: Vector2i = Worlds.Expedition.RECOMMENDED[index]
		var layout: Dictionary = Worlds.definition(id,extent)
		check(not layout.is_empty() and layout.landmarks.size()>=3,"authored landscape "+id)
		check(layout.rectangles.size()<32768,"bounded construction geometry "+id)
		check(Rect2(Vector2.ZERO,Vector2(extent)).has_point(layout.spawn),"spawn inside "+id)
	var runtime := Runtime.new()
	root.add_child(runtime)
	var construction: int = Time.get_ticks_usec()
	check(runtime.configure({"vehicle":"scout","architecture":"raycast_virtual","environment":"expedition",
		"extent":Vector2i(8192,1024),"workers":1}),"full Expedition admitted")
	data["activation_ms"] = (Time.get_ticks_usec()-construction)/1000.0
	if not runtime.active():
		runtime.free()
		_finish(started)
		return
	check(runtime.config.extent==Vector2i(8192,1024) and bool(runtime.world.mechanical_terrain_snapshot(Vector2i(8188,1020),Vector2i(4,4)).get("ok",false)),"one authoritative full-size World")
	var start: Vector2 = runtime.observation().position
	var maximum_contacts: int = 0
	var projected: int = 0
	var supported: int = 0
	var over_boundary: int = 0
	var maximum_history: int = 0
	var timings: Array[float] = []
	for i: int in range(900):
		var before: int = runtime.tick
		var state: Dictionary = runtime.step({"drive":0.8 if i>=90 else 0.0,"brake":i<90},true)
		if runtime.failed or runtime.tick!=before+1:
			check(false,"complete native/Rapier turn "+runtime.last_error)
			break
		var receipt: Dictionary = state.material.get("terramechanics",{})
		if not bool(receipt.get("ok",false)) or int(receipt.get("tick",-1))!=before:
			check(false,"terrain receipt corresponds to exact native turn")
			break
		if int(receipt.examined_cells)>24576 or int(receipt.removed_cells)>48 or int(receipt.lost_cells)!=0 or int(receipt.removed_cells)!=int(receipt.deposited_cells):
			check(false,"native conservation and bounded work in landscape")
			break
		maximum_contacts = maxi(maximum_contacts,int(receipt.projected_contacts))
		maximum_history = maxi(maximum_history,int(receipt.history_count))
		if int(receipt.projected_contacts)>0: projected+=1
		if int(state.vehicle.get("contact_count",0))>0: supported+=1
		if state.position.x>300 and int(receipt.projected_contacts)>0: over_boundary+=1
		timings.append(float(state.step_ms))
		if i%60==0: await process_frame
	var finish: Vector2 = runtime.observation().position
	data.merge({"start":[start.x,start.y],"finish":[finish.x,finish.y],"steps":runtime.tick,
		"projected_turns":projected,"supported_turns":supported,"beyond_preflight_region":over_boundary,"maximum_contacts":maximum_contacts,"maximum_history":maximum_history})
	check(runtime.tick==900,"900 uninterrupted coupled steps")
	var measured: Dictionary=runtime.observation().metrics
	check(int(measured.native_ticks)==900 and int(measured.rapier_steps)==900 and int(measured.coupled_steps)==900,"independent completed-stage counters match actual clocks")
	check(float(measured.step.p99)>=float(measured.step.median) and float(measured.step.median)>0,"bounded complete-step cost distribution")
	data["measured_progress"]=measured
	check(finish.x-start.x>180,"actual tracked landscape traversal")
	check(over_boundary>30,"contact continues beyond old fixed region")
	check(maximum_contacts>0 and supported>700,"selected traction admitted throughout travel")
	timings.sort()
	if not timings.is_empty():
		data["step_ms"]={"median":timings[timings.size()/2],"p95":timings[mini(timings.size()-1,int(timings.size()*.95))],"p99":timings[mini(timings.size()-1,int(timings.size()*.99))]}
	var x: float = 1100.0
	var y: float = Worlds.Expedition.height_at("expedition",x/8192.0)*1024.0-48.0
	check(runtime.spawn_vehicle(Definitions.entry("excavator","raycast_virtual"),Vector2(x,y)),"second powered machine admitted to same World")
	var fleet_turns: int = 0
	for i: int in range(120):
		var state: Dictionary = runtime.step({"brake":true},true)
		if runtime.failed: break
		var receipt: Dictionary = state.material.get("terramechanics",{})
		if int(receipt.get("assemblies",0))==2: fleet_turns+=1
	check(runtime.fleet.size()==2 and fleet_turns==120,"two assemblies share one bounded native contact transaction")
	var captured: Dictionary = runtime.capture_state()
	check(bool(captured.get("ok",false)),"long-world continuation captured")
	if bool(captured.get("ok",false)):
		var soil: PackedByteArray = captured.terramechanics
		var native_bytes: PackedByteArray = captured.native
		var restore_started: int = Time.get_ticks_usec()
		check(runtime.restore_state(captured),"long-world continuation reconstructs: "+runtime.last_error)
		data["restore_ms"]=(Time.get_ticks_usec()-restore_started)/1000.0
		check(runtime.fleet.size()==2,"fleet retained after reconstruction")
		check(runtime.world.mechanical_terramechanics_save()==soil,"sparse soil continuation remains byte-identical")
		var persistence: Object = ClassDB.instantiate(&"CyberDemoBridge")
		check(persistence.export_physical_state(runtime.world)==native_bytes,"authoritative serialized native cells remain identical")
		check(runtime.step({"brake":true},true).tick==1021 and not runtime.failed,"complete coupled continuation after long-world restore")
	data["fleet_turns"]=fleet_turns
	data["body_count"]=runtime.observation().body_count
	runtime.close()
	check(not runtime.active() and runtime.fleet.is_empty(),"complete long-world retirement")
	runtime.free()
	_finish(started)

func _finish(started: int) -> void:
	print("PIXELTANKS_MECHANOGENESIS_EXPEDITION "+JSON.stringify({"checks":checks,"failures":failures,"data":data,
		"godot":Engine.get_version_info().string,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)
