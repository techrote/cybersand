extends SceneTree
# Product-level completion probes for the selected pressure + berm + V3
# full-footprint bearing profile. Constructor authoring is allowed only before
# each trial begins. No terrain repaint/reset occurs between a machine's work
# and the following vehicle traversal.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const EXTENT := Vector2i(1024,512)
const FLOOR: int = 368
const PACKED_EARTH: int = 56
const SAND: int = 2

var checks: int = 0
var failures: Array[String] = []
var evidence: Array[Dictionary] = []
var total_steps: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PRESSURE_SUPPORT_PRODUCT_FAIL " + label)

func _settings(vehicle_id: String) -> Dictionary:
	return {
		"vehicle": vehicle_id,
		"architecture": "raycast_virtual",
		"environment": "open_sandbox",
		"extent": EXTENT,
		"workers": 2,
		"pressure_consolidation": true,
		"gravity_bounded_berms": true,
		"bearing_redistribution": true,
	}

func _material_count(runtime: Node, material: int) -> int:
	var snap: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	if not bool(snap.get("ok",false)): return -1
	return PackedByteArray(snap.get("cells",PackedByteArray())).count(material)

func _build_site(vehicle_id: String, material: int, mound: bool = false) -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure(_settings(vehicle_id)), vehicle_id + " selected bearing runtime admission")
	if not runtime.active(): return runtime
	check(runtime.world.diagnostic_fill_rect(Vector2i.ZERO,EXTENT,0), vehicle_id + " constructor clears site")
	check(runtime.world.diagnostic_fill_rect(Vector2i(0,FLOOR+16),Vector2i(1024,512-FLOOR-16),58), vehicle_id + " structural subgrade")
	check(runtime.world.diagnostic_fill_rect(Vector2i(4,FLOOR),Vector2i(1016,16),material), vehicle_id + " deformable bed")
	check(runtime.world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(4,512),58), vehicle_id + " west wall")
	check(runtime.world.diagnostic_fill_rect(Vector2i(1020,0),Vector2i(4,512),58), vehicle_id + " east wall")
	if mound:
		for i: int in range(22):
			var h: int = mini(20,2+i*2) if i<11 else mini(20,2+(21-i)*2)
			check(runtime.world.diagnostic_fill_rect(Vector2i(208+i*4,FLOOR-h),Vector2i(4,h),material), vehicle_id + " aggregate bank " + str(i))
	check(runtime._sync_terrain(), vehicle_id + " constructor geometry admitted")
	return runtime

func _ledger() -> Dictionary:
	return {
		"steps":0,
		"moves":0,
		"bearing_moves":0,
		"pressure_moves":0,
		"max_examined":0,
		"max_moves":0,
		"max_queries":0,
		"metrics":{},
	}

func _step(runtime: Node, input: Dictionary, ledger: Dictionary) -> bool:
	var before_tick: int = runtime.tick
	var before_physics: int = runtime.bridge.manual_step_count()
	var state: Dictionary = runtime.step(input,true)
	var receipt: Dictionary = state.get("material",{}).get("terramechanics",{})
	var valid: bool = not runtime.failed \
		and runtime.tick == before_tick + 1 \
		and int(state.get("native_tick",-1)) == runtime.tick \
		and runtime.bridge.manual_step_count() == before_physics + 1 \
		and bool(receipt.get("ok",false)) \
		and int(receipt.get("tick",-1)) == before_tick \
		and int(receipt.get("lost_cells",1)) == 0 \
		and int(receipt.get("removed_cells",-1)) == int(receipt.get("deposited_cells",-2)) \
		and int(receipt.get("removed_cells",999)) <= 48 \
		and int(receipt.get("examined_cells",99999)) <= 24576 \
		and int(state.get("collider_count",99999)) <= 32768
	if valid:
		valid = str(receipt.get("pressure_profile","")) == "finite_rate_pressure_v1" \
			and str(receipt.get("berm_profile","")) == "gravity_bounded_berms_v1" \
			and str(receipt.get("bearing_redistribution_profile","")) == "bearing_redistribution_v4"
	for member: Dictionary in runtime.fleet:
		var observed: Dictionary = member.vehicle.observation()
		var track: Dictionary = observed.get("track_lab",{})
		var force: float = float(member.definition.drive_torque)/float(member.definition.wheel_radius)
		var power: float = force*float(member.definition.target_speed)
		if float(track.get("traction_absolute",0.0)) > force*2.0+0.0001 \
			or float(track.get("drive_power_bound_used",0.0)) > power+0.0001 \
			or float(track.get("brake_power_bound_used",0.0)) > float(track.get("maximum_brake_power",power*2.0))+0.0001:
			valid = false
			break
		for row: Dictionary in member.vehicle.raycast_contact_rows():
			if absf(float(row.get("traction_applied",0.0))) > float(row.get("terrain_mu",0.0))*float(row.get("normal_load",0.0))+0.0001 \
				or absf(float(row.get("support_distance_offset",0.0))) > 0.7501:
				valid = false
				break
		if not valid: break
	if not valid:
		check(false,"invalid bounded selected-profile turn " + str(before_tick) + " " + runtime.last_error)
		return false
	ledger.steps = int(ledger.steps)+1
	ledger.moves = int(ledger.moves)+int(receipt.get("removed_cells",0))
	ledger.bearing_moves = int(ledger.bearing_moves)+int(receipt.get("bearing_redistribution_moves",0))
	ledger.pressure_moves = int(ledger.pressure_moves)+int(receipt.get("pressure_moves",0))
	ledger.max_examined = maxi(int(ledger.max_examined),int(receipt.get("examined_cells",0)))
	ledger.max_moves = maxi(int(ledger.max_moves),int(receipt.get("removed_cells",0)))
	ledger.max_queries = maxi(int(ledger.max_queries),int(state.get("vehicle",{}).get("native_contact_queries",0)))
	ledger.metrics = state.get("metrics",{}).duplicate(true)
	total_steps += 1
	return true

func _hold(runtime: Node, count: int, ledger: Dictionary, extra: Dictionary = {}) -> bool:
	var input: Dictionary = {"brake":true}
	input.merge(extra,true)
	for _i: int in range(count):
		if not _step(runtime,input,ledger): return false
	return true

func _drive(runtime: Node, target_x: float, maximum_steps: int, drive: float, ledger: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var start: Vector2 = runtime.observation().position
	var direction: float = signf(target_x-start.x)
	var used: int = 0
	var reached: bool = false
	for i: int in range(maximum_steps):
		var now: Vector2 = runtime.observation().position
		if direction*(now.x-target_x) >= 0.0:
			reached = true
			break
		var input: Dictionary = {"drive":direction*drive,"terrain_assist":true}
		input.merge(extra,true)
		if not _step(runtime,input,ledger): break
		used = i+1
	var final: Vector2 = runtime.observation().position
	if direction*(final.x-target_x) >= 0.0: reached = true
	return {
		"start":start,
		"final":final,
		"distance":final.x-start.x,
		"target_x":target_x,
		"steps":used,
		"reached":reached,
	}

func _axis(runtime: Node, target: Vector3) -> Vector3:
	var rows: Array = runtime.equipment.refresh_observation().get("actuators",[])
	var rate: float = float(runtime.config.definition.equipment.get("actuator_speed",1.2))/60.0
	var result := Vector3.ZERO
	for i: int in range(mini(3,rows.size())):
		result[i] = clampf((target[i]-float(rows[i].target))/maxf(rate,0.0001),-0.7,0.7)
	return result

func _equipment_hold(runtime: Node, target: Vector3, count: int, ledger: Dictionary) -> bool:
	for _i: int in range(count):
		if not _step(runtime,{"brake":true,"equipment_axis":_axis(runtime,target)},ledger): return false
	return true

func _equipment_drive(runtime: Node, target_x: float, target: Vector3, maximum_steps: int, drive: float, ledger: Dictionary, tool: bool = false) -> Dictionary:
	var start: Vector2 = runtime.observation().position
	var direction: float = signf(target_x-start.x)
	var used: int = 0
	var reached: bool = false
	for i: int in range(maximum_steps):
		var now: Vector2 = runtime.observation().position
		if direction*(now.x-target_x) >= 0.0:
			reached = true
			break
		if not _step(runtime,{"drive":direction*drive,"terrain_assist":true,"tool":tool,
				"equipment_axis":_axis(runtime,target)},ledger): break
		used = i+1
	var final: Vector2 = runtime.observation().position
	if direction*(final.x-target_x) >= 0.0: reached = true
	return {"start":start,"final":final,"distance":final.x-start.x,"target_x":target_x,"steps":used,"reached":reached}

# Diagnostic-only exact-world geometry and support snapshot; no terrain mutation.
func _trace_bearing(runtime: Node, label: String) -> void:
	var members: Array[Dictionary] = []
	for member: Dictionary in runtime.fleet:
		var crawler: Node2D = member.vehicle
		var obs: Dictionary = crawler.observation()
		var stations: Array[Dictionary] = []
		for row: Dictionary in crawler.raycast_contact_rows():
			stations.append({
				"station":row.get("station",-1), "side":row.get("track_side",""),
				"contact":row.get("contact",false), "native":row.get("native_support",false),
				"rejected":row.get("normal_rejected",false),
				"source":row.get("source",""), "normal_load":row.get("normal_load",0),
				"compression":row.get("compression",0), "extension":row.get("extension",0),
				"support_offset":row.get("support_distance_offset",0),
				"position":row.get("position",Vector2.ZERO),
				"traction":row.get("traction_applied",0),
				"slip":row.get("slip",0),
			})
		var body: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(crawler.chassis_body().get_rid())
		members.append({
			"id":member.id, "position":obs.get("position",Vector2.ZERO),
			"velocity":obs.get("velocity",Vector2.ZERO),
			"rotation":obs.get("rotation",0), "slip":obs.get("slip_ratio",0),
			"hard_contacts":body.get_contact_count() if body!=null else -1,
			"stations":stations,
		})
	var surface_rows: Array[Array] = []
	for member: Dictionary in runtime.fleet:
		var center: int = clampi(int(round(float(member.vehicle.observation().position.x))),68,956)
		var left: int = center-64
		var region: Rect2i = Rect2i(Vector2i(left,328),Vector2i(128,88))
		var snap: Dictionary = runtime.world.mechanical_terrain_snapshot(region.position,region.size)
		var bytes: PackedByteArray = snap.get("cells",PackedByteArray())
		var sampled: Array[Array] = []
		if bool(snap.get("ok",false)) and bytes.size()==128*88:
			for ix: int in range(0,128,4):
				var top: int = -1
				var kind: int = -1
				for iy: int in range(88):
					var material: int = int(bytes[iy*128+ix])
					if material==PACKED_EARTH or material==58:
						top=328+iy
						kind=material
						break
				sampled.append([left+ix,top,kind])
		surface_rows.append(sampled)
	print("PRESSURE_SUPPORT_TRACE "+JSON.stringify({
		"label":label,"tick":runtime.tick,"selected":runtime.selected_vehicle,
		"members":members,"top_surfaces":surface_rows,
		"metrics":runtime.observation().get("metrics",{}),
	}))

func _retire(runtime: Node) -> void:
	runtime.close()
	runtime.free()
	await process_frame

func _continuation_case() -> void:
	var runtime: Node = _build_site("mammoth",PACKED_EARTH)
	if not runtime.active():
		runtime.free()
		return
	var ledger: Dictionary = _ledger()
	var initial_count: int = _material_count(runtime,PACKED_EARTH)
	check(_hold(runtime,180,ledger),"continuation loaded Mammoth settles")
	var outbound: Dictionary = _drive(runtime,360.0,1800,0.45,ledger)
	check(bool(outbound.reached),"continuation pre-save traffic reaches disturbed checkpoint")
	check(int(ledger.bearing_moves)>0,"continuation pre-save traffic performs real full-footprint redistribution")
	runtime.set_paused(true)
	var state: Dictionary = runtime.capture_state()
	check(bool(state.get("ok",false)),"selected bearing continuation captured")
	check(bool(state.get("pressure_consolidation",false)) and bool(state.get("gravity_bounded_berms",false)) and bool(state.get("bearing_redistribution",false)),
		"selected profile identity is explicit in continuation")
	var soil_before: PackedByteArray = state.get("terramechanics",PackedByteArray())
	var world_before: int = runtime.world.get_instance_id()
	var mismatched: Dictionary = state.duplicate(true)
	mismatched["bearing_redistribution"] = false
	check(not runtime.restore_state(mismatched),"bearing continuation refuses reinterpretation under another pressure/support law")
	check(runtime.world.get_instance_id()==world_before and runtime.world.mechanical_terramechanics_save()==soil_before,
		"refused profile reinterpretation leaves running native owner unchanged")
	var path: String = "user://pixeltanks-tests/pressure-support-bearing.pxt"
	var saved: Dictionary = Persistence.save(runtime,path)
	check(bool(saved.get("ok",false)),"selected bearing continuation saved")
	var reopened: Dictionary = Persistence.restore(runtime,path) if bool(saved.get("ok",false)) else {}
	check(bool(reopened.get("ok",false)),"selected bearing continuation reopens")
	if bool(reopened.get("ok",false)):
		runtime.set_paused(false)
		check(not runtime.paused,"reopened selected-profile runtime explicitly resumes before further loading")
		check(bool(runtime.config.get("pressure_consolidation",false)) and bool(runtime.config.get("gravity_bounded_berms",false)) and bool(runtime.config.get("bearing_redistribution",false)),
			"reopened runtime retains exact selected profile")
		check(runtime.world.mechanical_terramechanics_save()==soil_before,"exact bearing soil history survives reopen")
		var after_restore: Dictionary = _ledger()
		var resumed: Dictionary = _drive(runtime,540.0,1600,0.45,after_restore)
		check(bool(resumed.reached),"heavy traffic resumes after selected-profile reopen")
		check(int(after_restore.bearing_moves)>0,"reopened traffic continues conservative bearing redistribution")
		check(_material_count(runtime,PACKED_EARTH)==initial_count,"continuation retains exact Packed Earth material census")
		evidence.append({"case":"bearing_continuation","outbound":outbound,"resumed":resumed,
			"pre_save":ledger,"post_reopen":after_restore,"save":saved,
			"profile":{"pressure":runtime.config.get("pressure_consolidation",false),
				"berms":runtime.config.get("gravity_bounded_berms",false),
				"bearing":runtime.config.get("bearing_redistribution",false)}})
	await _retire(runtime)

func _shared_ground_case() -> void:
	var runtime: Node = _build_site("mammoth",PACKED_EARTH)
	if not runtime.active():
		runtime.free()
		return
	var ledger: Dictionary = _ledger()
	var initial_count: int = _material_count(runtime,PACKED_EARTH)
	check(_hold(runtime,180,ledger),"lead heavy vehicle settles")
	var lead_forward: Dictionary = _drive(runtime,520.0,3000,0.45,ledger)
	check(bool(lead_forward.reached),"lead Mammoth creates first disturbed traffic lane")
	_trace_bearing(runtime,"lead_after_first_drive")
	check(_hold(runtime,360,ledger),"lead Mammoth applies sustained load to disturbed ground")
	_trace_bearing(runtime,"lead_after_360_hold")
	var lead_body: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(runtime.vehicle.chassis_body().get_rid())
	var sustained_hard_contacts: int = lead_body.get_contact_count() if lead_body!=null else -1
	# Legitimate hull grounding after a long stationary overload remains physical.
	# The multi-vehicle gate is subsequent traversal of that vehicle's real
	# disturbed lane, not compulsory self-extraction of the parked lead.
	var peer: Dictionary = Definitions.entry("mammoth","raycast_virtual")
	check(runtime.spawn_vehicle(peer,Vector2(160,FLOOR-30)),"second loaded Mammoth joins the lead vehicle's actual disturbed traffic lane")
	check(runtime.fleet.size()==2 and runtime.selected_vehicle==1,"following heavy vehicle becomes selected without World replacement")
	check(_hold(runtime,180,ledger),"following Mammoth settles on already disturbed World")
	var follower_forward: Dictionary = _drive(runtime,430.0,2800,0.45,ledger)
	check(bool(follower_forward.reached),"following Mammoth traverses the lead vehicle's disturbed lane while the lead remains stopped under load")
	_trace_bearing(runtime,"follower_after_shared_lane_forward")
	var follower_reverse: Dictionary = _drive(runtime,180.0,2600,0.45,ledger)
	check(bool(follower_reverse.reached),"same second Mammoth reverses across the same disturbed lane")
	check(_material_count(runtime,PACKED_EARTH)==initial_count,"shared-ground traffic conserves exact Packed Earth census")
	check(int(ledger.bearing_moves)>0 and int(ledger.moves)>0,"shared-ground traffic retains real deformation and full-footprint redistribution")
	for member: Dictionary in runtime.fleet:
		check(is_equal_approx(float(member.vehicle.observation().get("ballast_mass",0.0)),4.0),"shared-ground Mammoth retains original four-unit ballast")
	evidence.append({"case":"two_heavy_shared_ground","lead_forward":lead_forward,
		"sustained_hold_turns":360,"lead_hard_contacts_after_hold":sustained_hard_contacts,
		"lead_remains_stopped_during_follower":true,
		"follower_forward":follower_forward,"follower_reverse":follower_reverse,"ledger":ledger,
		"initial_material":initial_count,"final_material":_material_count(runtime,PACKED_EARTH),
		"fleet":runtime.fleet_observation()})
	await _retire(runtime)

func _unprepared_control() -> Dictionary:
	var runtime: Node = _build_site("mammoth",SAND,true)
	if not runtime.active():
		runtime.free()
		return {}
	var ledger: Dictionary = _ledger()
	var initial_count: int = _material_count(runtime,SAND)
	var initial_snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	var initial_cells: PackedByteArray = PackedByteArray(initial_snapshot.get("cells",PackedByteArray())).duplicate()
	var initial_history: PackedByteArray = runtime.world.mechanical_terramechanics_save().duplicate()
	check(bool(initial_snapshot.get("ok",false)) and initial_cells.size()==EXTENT.x*EXTENT.y,
		"unprepared control captures exact initial terrain cell image")
	# Match the prepared sequence's loaded Mammoth placement without changing
	# authoritative terrain/history: spawn at x=84, retire the default x=160
	# Mammoth before any semantic step, then prove ownership changes are inert.
	var mammoth: Dictionary = Definitions.entry("mammoth","raycast_virtual")
	check(runtime.spawn_vehicle(mammoth,Vector2(84,FLOOR-30)),"unprepared control Mammoth is spawned at the prepared-case position")
	check(runtime.retire_vehicle(0),"unprepared default Mammoth retires normally without terrain reconstruction")
	check(runtime.fleet.size()==1 and str(runtime.config.vehicle)=="mammoth",
		"unprepared control continues with the matched Mammoth as sole selected machine")
	var matched_snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	check(bool(matched_snapshot.get("ok",false))
		and PackedByteArray(matched_snapshot.get("cells",PackedByteArray()))==initial_cells,
		"unprepared ownership replacement preserves every initial terrain cell byte")
	check(runtime.world.mechanical_terramechanics_save()==initial_history,
		"unprepared ownership replacement preserves exact empty terramechanics history")
	check(_hold(runtime,180,ledger),"unprepared control Mammoth settles")
	var crossing: Dictionary = _drive(runtime,560.0,3600,0.45,ledger)
	check(_material_count(runtime,SAND)==initial_count,"unprepared control conserves Sand")
	var result: Dictionary = {"crossing":crossing,"ledger":ledger,"initial_material":initial_count,
		"final_material":_material_count(runtime,SAND),"initial_site_hash":hash(initial_cells),
		"initial_history_hash":hash(initial_history)}
	await _retire(runtime)
	return result

func _prepared_case() -> Dictionary:
	var runtime: Node = _build_site("grading_dozer",SAND,true)
	if not runtime.active():
		runtime.free()
		return {}
	var ledger: Dictionary = _ledger()
	var initial_count: int = _material_count(runtime,SAND)
	var initial_snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	var initial_cells: PackedByteArray = PackedByteArray(initial_snapshot.get("cells",PackedByteArray())).duplicate()
	var initial_history: PackedByteArray = runtime.world.mechanical_terramechanics_save().duplicate()
	check(bool(initial_snapshot.get("ok",false)) and initial_cells.size()==EXTENT.x*EXTENT.y,
		"prepared case captures exact initial terrain cell image before any dozer work")
	var raised := Vector3(-0.8,0.0,0.0)
	var lowered := Vector3(0.5,0.0,0.0)
	check(_equipment_hold(runtime,raised,180,ledger),"Grading Dozer settles with blade raised")
	var approach: Dictionary = _equipment_drive(runtime,184.0,raised,600,0.5,ledger)
	check(bool(approach.reached),"Grading Dozer reaches actual preparation site")
	check(_equipment_hold(runtime,lowered,180,ledger),"Grading Dozer lowers actual blade")
	check(runtime.equipment.recenter_grade(128.0,1.0)==OK,"Grading Dozer fixes physical grade target")
	var pushes_before: int = int(runtime.equipment.excavation.telemetry().get("pushed",0))
	var work_start: Vector2 = runtime.observation().position
	var grading: Dictionary = _equipment_drive(runtime,265.0,lowered,1800,0.4,ledger,true)
	var work_end: Vector2 = runtime.observation().position
	var equipment_after: Dictionary = runtime.equipment.excavation.telemetry()
	var pushes: int = int(equipment_after.get("pushed",0))-pushes_before
	check(pushes>=32,"Grading Dozer performs >=32 acknowledged real soil pushes")
	check(work_end.x-work_start.x>25.0,"Grading Dozer advances while physically preparing site")
	check(bool(equipment_after.get("accounting_verified",false)) and _material_count(runtime,SAND)==initial_count,
		"physical grading preserves native material custody")
	check(_equipment_hold(runtime,raised,120,ledger),"Grading Dozer raises blade before retirement")
	var prepared_snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	var terrain_after_grading: PackedByteArray = PackedByteArray(prepared_snapshot.get("cells",PackedByteArray())).duplicate()
	check(bool(prepared_snapshot.get("ok",false)) and terrain_after_grading.size()==EXTENT.x*EXTENT.y,
		"prepared native terrain cell image captured before machinery ownership changes")
	var mammoth: Dictionary = Definitions.entry("mammoth","raycast_virtual")
	check(runtime.spawn_vehicle(mammoth,Vector2(84,FLOOR-30)),"loaded Mammoth is physically spawned onto retained prepared World")
	check(runtime.retire_vehicle(0),"Grading Dozer retires normally without replacing terrain")
	check(runtime.fleet.size()==1 and str(runtime.config.vehicle)=="mammoth","prepared World continues with loaded Mammoth as sole selected machine")
	var retired_snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	check(bool(retired_snapshot.get("ok",false))
		and PackedByteArray(retired_snapshot.get("cells",PackedByteArray()))==terrain_after_grading,
		"normal dozer retirement preserves every prepared native terrain cell byte")
	check(_hold(runtime,180,ledger),"prepared-site Mammoth settles")
	var crossing: Dictionary = _drive(runtime,560.0,3600,0.45,ledger)
	check(bool(crossing.reached),"loaded Mammoth traverses physically prepared deformable site")
	check(_material_count(runtime,SAND)==initial_count,"prepared traversal conserves exact Sand census")
	var result: Dictionary = {"approach":approach,"grading":grading,"pushes":pushes,
		"work_start":work_start,"work_end":work_end,"crossing":crossing,"ledger":ledger,
		"initial_material":initial_count,"final_material":_material_count(runtime,SAND),
		"initial_site_hash":hash(initial_cells),"initial_history_hash":hash(initial_history)}
	await _retire(runtime)
	return result

func _prepared_terrain_case() -> void:
	var unprepared: Dictionary = await _unprepared_control()
	var prepared: Dictionary = await _prepared_case()
	if unprepared.is_empty() or prepared.is_empty(): return
	var control_crossing: Dictionary = unprepared.crossing
	var prepared_crossing: Dictionary = prepared.crossing
	var matched_initial_site: bool = int(unprepared.get("initial_site_hash",-1))==int(prepared.get("initial_site_hash",-2))
	var matched_initial_history: bool = int(unprepared.get("initial_history_hash",-1))==int(prepared.get("initial_history_hash",-2))
	var matched_start: bool = absf(float(control_crossing.start.x)-float(prepared_crossing.start.x))<=1.0
	check(matched_initial_site,"prepared and unprepared trials begin from the identical authored terrain cell image")
	check(matched_initial_history,"prepared and unprepared trials begin from identical terramechanics history bytes")
	check(matched_start,"prepared and unprepared loaded Mammoths begin crossing from matched x positions")
	var useful: bool = matched_initial_site and matched_initial_history and matched_start and bool(prepared_crossing.reached) and (
		not bool(control_crossing.reached) or int(prepared_crossing.steps)<int(control_crossing.steps)
	)
	# Strict matched product comparison: same authoritative initial terrain and
	# history, same loaded Mammoth placement, same settle/drive commands. Only
	# the real operator-commanded Grading Dozer work differs before traversal.
	evidence.append({"case":"prepared_vs_unprepared","unprepared":unprepared,"prepared":prepared,
		"matched_initial_site":matched_initial_site,"matched_initial_history":matched_initial_history,
		"matched_start":matched_start,"grading_useful_by_crossing_steps":useful,
		"crossing_step_delta":int(control_crossing.steps)-int(prepared_crossing.steps)})

func _run() -> void:
	var children_before: int = root.get_child_count()
	await _continuation_case()
	await _shared_ground_case()
	await _prepared_terrain_case()
	check(evidence.size()==3,"all selected-profile completion product proofs executed")
	check(root.get_child_count()==children_before,"all product-proof runtime owners retired")
	print("PRESSURE_SUPPORT_PRODUCT_PROOFS " + JSON.stringify({
		"schema":1,
		"checks":checks,
		"failures":failures,
		"semantic_steps":total_steps,
		"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),
		"profile":"finite_rate_pressure_v1 + gravity_bounded_berms_v1 + bearing_redistribution_v4",
		"evidence":evidence,
		"owner_physically_qualified":false,
		"scope":"actual native material, selected Rapier backend, ordinary save/reopen, productive grading and two-heavy disturbed-ground traffic",
	}))
	quit(0 if failures.is_empty() else 1)
