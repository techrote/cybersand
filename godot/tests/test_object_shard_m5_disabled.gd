extends SceneTree

# Disabled-mode native regression. The comparison World is an independent
# fixture control, never a second authority in the integrated destruction scene.
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func make_world(workers: int) -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world != null and world.diagnostic_reset({"extent":Vector2i(128,128),
		"workbench":true,"workers":workers}),"ordinary native World admitted"):
		return null
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,100),Vector2i(128,4),1),"ordinary terrain authored")
	check(world.diagnostic_fill_rect(Vector2i(30,20),Vector2i(8,4),43),"ordinary RedBrick authored")
	check(world.diagnostic_fill_rect(Vector2i(60,16),Vector2i(16,8),2),"ordinary Sand authored")
	return world


func material_counts(world: Object) -> Array[int]:
	var result: Array[int] = []
	result.resize(256)
	result.fill(0)
	for y: int in range(128):
		for x: int in range(128):
			var material: int = world.stored_material_at(x,y)
			if material != 0:
				result[material] += 1
	return result


func disabled_case(workers: int) -> void:
	var candidate: Object = make_world(workers)
	var control: Object = make_world(workers)
	if candidate == null or control == null:
		return
	check(not candidate.object_shard_status().get("attached",true),"Structures remain unattached by default")
	check(not candidate.mechanical_interval_status().get("owner_bound",true),"No default mechanical owner installed")
	var status: Dictionary = candidate.object_shard_m5_status()
	check(status.get("enabled",true) == false,"M5 destination remains disabled by default")
	check(candidate.get_physical_state_hash() == control.get_physical_state_hash(),"matched ordinary initial physical state")
	var initial: Array[int] = material_counts(candidate)
	var before: String = candidate.get_physical_state_hash()
	var refused: Dictionary = candidate.object_shard_m5_action("prepare",{},null,[])
	check(refused.get("accepted",true) == false and refused.get("ok",true) == false,
		"Unowned experimental request refuses before admission")
	check(candidate.get_physical_state_hash() == before and candidate.get_tick_index() == 0,
		"Disabled request changes no material or semantic time")
	var frontier_hashes: Array[String] = []
	var control_hashes: Array[String] = []
	for index: int in range(24):
		check(candidate.simulation_tick() and control.simulation_tick(),"ordinary native progression remains available")
		check(candidate.get_tick_index() == index+1 and control.get_tick_index() == index+1,
			"ordinary native frontier advances exactly once")
		var observed: String = candidate.get_physical_state_hash()
		check(observed == control.get_physical_state_hash(),"M5 disabled path matches untouched ordinary control")
		frontier_hashes.append(observed)
		control_hashes.append(control.get_physical_state_hash())
		check(not candidate.object_shard_status().get("attached",true)
			and candidate.object_shard_m5_status().get("enabled",true) == false,
			"ordinary progression installs no structural or debris authority")
	var final: Array[int] = material_counts(candidate)
	check(final == initial and final == material_counts(control),"complete ordinary per-material census preserved")
	check(final[1] == 512 and final[2] == 128 and final[43] == 32,"authored ordinary material populations exact")
	var worker_status: Dictionary = candidate.get_wave_flow_status()
	records.append({"case_id":"synthesis-disabled-native-w%d" % workers,
		"native_intervals":24,"requested_workers":workers,
		"configured_workers":candidate.get_worker_threads(),
		"last_native_interval_workers_observed":worker_status.get("workers_observed",-1),
		"initial_material_counts":initial,"final_material_counts":final,
		"physical_frontier_hashes":frontier_hashes,"control_frontier_hashes":control_hashes,
		"disabled_request":refused,
		"structures_attached":candidate.object_shard_status().get("attached",true),
		"m5_enabled":candidate.object_shard_m5_status().get("enabled",true),
		"scope":"actual native disabled-mode comparison; ordinary Workbench presentation not exercised"})


func run() -> void:
	for workers: int in [1,2,4,6]:
		disabled_case(workers)
	print("M5_SYNTHESIS_DISABLED ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual default native and M5 disabled paths",
		"canonical_405_matched_cases":"NOT_RUN","disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
