extends SceneTree
# Diagnostic-only: isolate whether a stationary loaded peer consumes enough
# fixed native terramechanics work budget to degrade a moving Mammoth on fresh
# Packed Earth. This is not an admission gate and never changes capacity.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const EXTENT := Vector2i(1024,512)
const FLOOR: int = 368
const PACKED_EARTH: int = 56

var invalid: Array[String] = []
var results: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _fresh() -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var ok: bool = runtime.configure({
		"vehicle":"mammoth",
		"architecture":"raycast_virtual",
		"environment":"open_sandbox",
		"extent":EXTENT,
		"workers":2,
		"pressure_consolidation":true,
		"gravity_bounded_berms":true,
		"bearing_redistribution":true,
	})
	if not ok:
		invalid.append("runtime admission: "+runtime.last_error)
		return runtime
	ok = runtime.world.diagnostic_fill_rect(Vector2i.ZERO,EXTENT,0)
	ok = ok and runtime.world.diagnostic_fill_rect(Vector2i(0,FLOOR+16),Vector2i(1024,512-FLOOR-16),58)
	ok = ok and runtime.world.diagnostic_fill_rect(Vector2i(4,FLOOR),Vector2i(1016,16),PACKED_EARTH)
	ok = ok and runtime.world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(4,512),58)
	ok = ok and runtime.world.diagnostic_fill_rect(Vector2i(1020,0),Vector2i(4,512),58)
	ok = ok and runtime._sync_terrain()
	if not ok: invalid.append("terrain construction: "+runtime.last_error)
	return runtime

func _hard_contacts(vehicle: Node) -> int:
	var body: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(vehicle.chassis_body().get_rid())
	return body.get_contact_count() if body!=null else -1

func _summarize(runtime: Node, soil: Dictionary, label: String) -> Dictionary:
	var assemblies: Dictionary = {}
	for row: Dictionary in soil.get("contacts",[]):
		var key: String = str(int(row.get("assembly_id",-1)))
		if not assemblies.has(key):
			assemblies[key] = {
				"contacts":0,"normal_load":0,"examined":0,"removed":0,
				"pressure_moves":0,"shear_moves":0,"bearing_moves":0,
				"work_limited":0,"support_sum":0,"sinkage_sum":0,
				"compaction_sum":0,"velocity_abs_sum":0,"slip_abs_sum":0,
			}
		var a: Dictionary = assemblies[key]
		a.contacts = int(a.contacts)+1
		a.normal_load = int(a.normal_load)+int(row.get("normal_load",0))
		a.examined = int(a.examined)+int(row.get("examined_cells",0))
		a.removed = int(a.removed)+int(row.get("removed_cells",0))
		a.pressure_moves = int(a.pressure_moves)+int(row.get("pressure_moves",0))
		a.shear_moves = int(a.shear_moves)+int(row.get("shear_moves",0))
		a.bearing_moves = int(a.bearing_moves)+int(row.get("bearing_redistribution_moves",0))
		a.work_limited = int(a.work_limited)+(1 if bool(row.get("work_limited",false)) else 0)
		a.support_sum = int(a.support_sum)+int(row.get("support_q8",0))
		a.sinkage_sum = int(a.sinkage_sum)+int(row.get("sinkage_q8",0))
		a.compaction_sum = int(a.compaction_sum)+int(row.get("compaction_q8",0))
		a.velocity_abs_sum = int(a.velocity_abs_sum)+absi(int(row.get("velocity_q8",0)))
		a.slip_abs_sum = int(a.slip_abs_sum)+absi(int(row.get("slip_q8",0)))
		assemblies[key]=a
	var fleet: Array = []
	for member_index: int in range(runtime.fleet.size()):
		var member: Dictionary = runtime.fleet[member_index]
		var observation: Dictionary = member.vehicle.observation()
		fleet.append({
			"id":member.id,
			"selected":member_index==runtime.selected_vehicle,
			"position":observation.get("position",Vector2.ZERO),
			"velocity":observation.get("velocity",Vector2.ZERO),
			"rotation":observation.get("rotation",0.0),
			"angular_velocity":observation.get("angular_velocity",0.0),
			"slip_ratio":observation.get("slip_ratio",0.0),
			"hard_contacts":_hard_contacts(member.vehicle),
			"stations":member.vehicle.raycast_contact_rows(),
		})
	return {
		"label":label,
		"tick":runtime.tick,
		"selected_position":runtime.observation().position,
		"soil":{
			"examined":soil.get("examined_cells",-1),
			"removed":soil.get("removed_cells",-1),
			"bearing_moves":soil.get("bearing_redistribution_moves",-1),
			"work_limited":soil.get("work_limited",false),
			"history_limited":soil.get("history_limited",false),
			"overlap":soil.get("overlapping_station_pairs",-1),
			"history_count":soil.get("history_count",-1),
		},
		"assemblies":assemblies,
		"fleet":fleet,
	}

func _step(runtime: Node, input: Dictionary) -> Dictionary:
	var before: int = runtime.tick
	var physics_before: int = runtime.bridge.manual_step_count()
	var state: Dictionary = runtime.step(input,true)
	var soil: Dictionary = state.get("material",{}).get("terramechanics",{})
	var ok: bool = not runtime.failed and runtime.tick==before+1 \
		and int(state.get("native_tick",-1))==runtime.tick \
		and runtime.bridge.manual_step_count()==physics_before+1 \
		and bool(soil.get("ok",false)) \
		and int(soil.get("lost_cells",1))==0 \
		and int(soil.get("removed_cells",-1))==int(soil.get("deposited_cells",-2)) \
		and int(soil.get("removed_cells",999))<=48 \
		and int(soil.get("examined_cells",99999))<=24576 \
		and str(soil.get("bearing_redistribution_profile",""))=="bearing_redistribution_v4"
	if not ok: invalid.append("invalid semantic step "+str(before)+" "+runtime.last_error)
	return {"ok":ok,"state":state,"soil":soil}

func _hold(runtime: Node, turns: int, samples: Array, prefix: String) -> bool:
	for i: int in range(turns):
		var q: Dictionary = _step(runtime,{"brake":true})
		if not bool(q.ok): return false
		if i in [0,29,89,179,359] or i==turns-1:
			samples.append(_summarize(runtime,q.soil,prefix+"-"+str(i+1)))
	return true

func _drive(runtime: Node, target_x: float, turns: int, samples: Array, prefix: String) -> Dictionary:
	var start: Vector2 = runtime.observation().position
	var direction: float = signf(target_x-start.x)
	var used: int = 0
	var reached: bool = false
	for i: int in range(turns):
		var position: Vector2 = runtime.observation().position
		if direction*(position.x-target_x)>=0.0:
			reached=true
			break
		var q: Dictionary = _step(runtime,{"drive":direction*0.45,"terrain_assist":true})
		if not bool(q.ok): break
		used=i+1
		if i%300==299 or i==0:
			samples.append(_summarize(runtime,q.soil,prefix+"-"+str(i+1)))
	var final: Vector2 = runtime.observation().position
	if direction*(final.x-target_x)>=0.0: reached=true
	return {"start":start,"final":final,"distance":final.x-start.x,"turns":used,"reached":reached}

func _trial(with_peer: bool) -> void:
	var runtime: Node = _fresh()
	if not runtime.active():
		runtime.free()
		return
	var samples: Array = []
	if with_peer:
		var peer: Dictionary = Definitions.entry("mammoth","raycast_virtual")
		if not runtime.spawn_vehicle(peer,Vector2(700,FLOOR-30)):
			invalid.append("stationary peer spawn: "+runtime.last_error)
		else:
			runtime.select_vehicle(0)
	if not _hold(runtime,180,samples,"settle"):
		runtime.close();runtime.free();await process_frame
		return
	var movement: Dictionary = _drive(runtime,360.0,1800,samples,"drive")
	results.append({
		"case":"moving_mammoth_with_stationary_peer" if with_peer else "single_moving_mammoth",
		"movement":movement,
		"samples":samples,
		"metrics":runtime.observation().get("metrics",{}),
		"fleet_size":runtime.fleet.size(),
	})
	runtime.close()
	runtime.free()
	await process_frame


func _single_spawn_x84() -> void:
	var runtime: Node = _fresh()
	if not runtime.active():
		runtime.free()
		return
	var samples: Array = []
	var mammoth: Dictionary = Definitions.entry("mammoth","raycast_virtual")
	if not runtime.spawn_vehicle(mammoth,Vector2(84,FLOOR-30)):
		invalid.append("x84 Mammoth spawn: "+runtime.last_error)
	elif not runtime.retire_vehicle(0):
		invalid.append("x84 default Mammoth retirement: "+runtime.last_error)
	else:
		_hold(runtime,180,samples,"x84-settle")
		var movement: Dictionary = _drive(runtime,360.0,2400,samples,"x84-drive")
		results.append({
			"case":"single_mammoth_spawn_x84",
			"movement":movement,
			"samples":samples,
			"metrics":runtime.observation().get("metrics",{}),
			"fleet_size":runtime.fleet.size(),
		})
	runtime.close()
	runtime.free()
	await process_frame

func _sustained_and_following() -> void:
	var runtime: Node = _fresh()
	if not runtime.active():
		runtime.free()
		return
	var samples: Array = []
	_hold(runtime,180,samples,"lead-settle")
	var lead_forward: Dictionary = _drive(runtime,520.0,2800,samples,"lead-forward")
	_hold(runtime,360,samples,"lead-static")
	var lead_clear_probe: Dictionary = _drive(runtime,620.0,1200,samples,"lead-clear-probe")
	# The clear probe is diagnostic only: return the lead to braking at its
	# achieved position, then place the follower on the actual earlier lane.
	_hold(runtime,30,samples,"lead-rebrake")
	var mammoth: Dictionary = Definitions.entry("mammoth","raycast_virtual")
	var follower_forward: Dictionary = {}
	var follower_reverse: Dictionary = {}
	if not runtime.spawn_vehicle(mammoth,Vector2(160,FLOOR-30)):
		invalid.append("following Mammoth x160 spawn: "+runtime.last_error)
	else:
		_hold(runtime,180,samples,"follower-settle")
		follower_forward = _drive(runtime,430.0,2800,samples,"follower-forward")
		follower_reverse = _drive(runtime,180.0,2600,samples,"follower-reverse")
	results.append({
		"case":"sustained_lead_and_following_shared_lane",
		"lead_forward":lead_forward,
		"lead_clear_probe":lead_clear_probe,
		"follower_forward":follower_forward,
		"follower_reverse":follower_reverse,
		"samples":samples,
		"metrics":runtime.observation().get("metrics",{}),
		"fleet_size":runtime.fleet.size(),
	})
	runtime.close()
	runtime.free()
	await process_frame

func _run() -> void:
	await _trial(false)
	await _trial(true)
	await _single_spawn_x84()
	await _sustained_and_following()
	print("FLEET_BEARING_PROBE "+JSON.stringify({
		"schema":1,
		"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),
		"profile":"finite_rate_pressure_v1 + gravity_bounded_berms_v1 + bearing_redistribution_v4",
		"diagnostic_only":true,
		"invalid":invalid,
		"results":results,
	}))
	quit(0 if invalid.is_empty() else 1)
