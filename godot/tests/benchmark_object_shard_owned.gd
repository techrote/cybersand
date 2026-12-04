extends SceneTree

# Actual material consumer. All solver and native time advances remain inside
# the production interval owner; the driver only times its supported methods.
const Owner = preload("res://scripts/object_shard_owned_session.gd")
const SAMPLE_COUNT: int = 48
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


func create_owner() -> RefCounted:
	return Owner.new()


func fixture(count: int, workers: int) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(256,256),"workbench":true,"workers":workers}),"actual native World")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,218),Vector2i(256,4),1),"actual native floor")
	check(world.simulation_tick(),"completed initial native boundary")
	var owner: RefCounted = create_owner()
	var admission: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,256,256))
	check(admission.get("accepted",false),"actual mechanical/native owner admission")
	for index: int in range(count):
		var origin := Vector2i(25 + (index % 4) * 55,30 + (index / 4) * 48)
		for y: int in range(6):
			for x: int in range(15):
				check(world.object_shard_edit_cell(origin + Vector2i(x,y),7,71,0,900).get("ok",false),"actual coherent Wood construction")
	var synchronized: Dictionary = owner.synchronize_population()
	check(synchronized.get("accepted",false) and owner.roster_status().body_ids.size() == count,"exact native material debit and mechanical population")
	return {"view":view,"world":world,"owner":owner,"count":count,"workers":workers,
		"accepted":admission.get("accepted",false) and synchronized.get("accepted",false)}


func population(frame: Dictionary) -> Dictionary:
	var total: int = 0
	var sleeping: int = 0
	var wood: int = int(frame.world_material_counts[7])
	for shard: Dictionary in frame.shards:
		if shard.has_body:
			total += 1
			sleeping += 1 if shard.sleeping else 0
		if shard.owns_inventory:
			for material: int in shard.materials:
				wood += 1 if material == 7 else 0
	return {"total":total,"active":total - sleeping,"sleeping":sleeping,"wood_cells":wood}


func quantiles(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {}
	values.sort()
	var result: Dictionary = {"samples":values.size(),"worst":values[-1]}
	for pair: Array in [["p50",0.5],["p95",0.95],["p99",0.99]]:
		result[pair[0]] = values[clampi(ceili(float(values.size()) * float(pair[1])) - 1,0,values.size() - 1)]
	return result


func statistics(samples: Array[Dictionary]) -> Dictionary:
	var columns: Dictionary = {}
	for row: Dictionary in samples:
		for key: String in row:
			if not columns.has(key):
				var empty: Array[float] = []
				columns[key] = empty
			columns[key].append(float(row[key]))
	var result: Dictionary = {}
	for key: String in columns:
		result[key] = quantiles(columns[key])
	return result


func measured_interval(value: Dictionary, segments: int, commands: Array[Dictionary] = []) -> Dictionary:
	var owner: RefCounted = value.owner
	var before: Dictionary = owner.material_snapshot()
	var sample: Dictionary = {"native_preparation_usec":0,"segment_delivery_observation_native_commit_usec":0,
		"solver_usec":0.0,"query_flush_usec":0.0,"completed_observation_flattening_usec":0}
	var total_start: int = Time.get_ticks_usec()
	var started: int = total_start
	var result: Dictionary = owner.synchronize_population()
	sample["population_synchronization_usec"] = Time.get_ticks_usec() - started
	if not check(result.get("accepted",false),"measured population synchronization"):
		return {"accepted":false,"stage":"synchronization","result":result}
	if not commands.is_empty():
		started = Time.get_ticks_usec()
		var command_status: Dictionary = owner.command_status()
		var envelope: Dictionary = {"generation":owner.generation(),"roster_revision":owner.roster_status().roster_revision,
			"sequence":int(command_status.accepted_sequence) + 1,"target_step":owner.next_step(),"commands":commands}
		sample["command_construction_usec"] = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		result = owner.submit_commands(envelope)
		sample["command_submission_usec"] = Time.get_ticks_usec() - started
		if not check(result.get("accepted",false),"measured finite command admitted"):
			return {"accepted":false,"stage":"command","result":result}
	result = owner.begin_interval(segments)
	if not check(result.get("accepted",false),"measured interval begins"):
		return {"accepted":false,"stage":"begin","result":result}
	for segment: int in range(segments):
		started = Time.get_ticks_usec()
		result = owner.prepare_segment()
		sample.native_preparation_usec += Time.get_ticks_usec() - started
		if not check(result.get("accepted",false),"measured actual native preparation"):
			return {"accepted":false,"stage":"prepare","result":result}
		started = Time.get_ticks_usec()
		result = owner.advance_segment()
		sample.segment_delivery_observation_native_commit_usec += Time.get_ticks_usec() - started
		if not check(result.get("accepted",false),"measured actual owner solver/native segment"):
			return {"accepted":false,"stage":"segment","result":result}
		sample.solver_usec += owner.last_step_time_ms() * 1000.0
		sample.query_flush_usec += owner.last_flush_time_ms() * 1000.0
		sample.completed_observation_flattening_usec += int(owner.observation_statistics().last_flattening_usec)
	started = Time.get_ticks_usec()
	result = owner.complete_interval()
	sample["native_tick_completion_readback_usec"] = Time.get_ticks_usec() - started
	if not check(result.get("accepted",false),"measured actual native semantic completion"):
		return {"accepted":false,"stage":"completion","result":result}
	started = Time.get_ticks_usec()
	var synchronized: Dictionary = owner.synchronize_population()
	sample.population_synchronization_usec += Time.get_ticks_usec() - started
	sample["total_interval_usec"] = Time.get_ticks_usec() - total_start
	if not check(synchronized.get("accepted",false),"measured post-step geometry/roster reconciliation"):
		return {"accepted":false,"stage":"post_synchronization","result":synchronized}
	var after: Dictionary = owner.material_snapshot()
	check(int(after.tick) == int(before.tick) + 1 and result.completed_segments == segments,
		"measured native/mechanical clock relationship retained")
	check(absf(float(result.consumed_delta) - 1.0 / 60.0) < 1e-12,"measured exact aggregate interval duration")
	for key: String in ["occupancy","contact","chemistry","terrain","discovery"]:
		sample["native_" + key + "_usec"] = float(int(after.metrics[key + "_ns"]) - int(before.metrics[key + "_ns"])) / 1000.0
	return {"accepted":true,"sample":sample,"population":population(after)}


func phase(value: Dictionary, segments: int, name: String, count: int) -> Dictionary:
	var samples: Array[Dictionary] = []
	var populations: Array[Dictionary] = []
	for index: int in range(count):
		var result: Dictionary = measured_interval(value,segments)
		if not result.accepted:
			return {"phase":name,"accepted":false,"completed_samples":samples.size(),"failure":result}
		samples.append(result.sample)
		populations.append(result.population)
	var stats: Dictionary = statistics(samples)
	var median_usec: float = float(stats.total_interval_usec.p50)
	return {"phase":name,"accepted":true,"sample_count":samples.size(),"durations_usec":stats,
		"median_interval_semantic_ticks_per_second":1000000.0 / maxf(1.0,median_usec),
		"median_interval_solver_segments_per_second":float(segments) * 1000000.0 / maxf(1.0,median_usec),
		"population_first":populations.front(),"population_last":populations.back(),"population_samples":populations,
		"timing_samples_usec":samples}


func mutate(value: Dictionary, segments: int) -> Dictionary:
	var owner: RefCounted = value.owner
	var before: Dictionary = owner.material_snapshot()
	var selected: Dictionary = {}
	for shard: Dictionary in before.shards:
		if shard.has_body:
			selected = shard
			break
	if selected.is_empty():
		return {"accepted":true,"operation_count":0,"reason":"empty_cohort"}
	var id: int = int(selected.id)
	var width: int = int(selected.width)
	var samples: Array[Dictionary] = []
	for y: int in range(int(selected.height)):
		var live: Dictionary = {}
		for shard: Dictionary in owner.material_snapshot().shards:
			if int(shard.id) == id:
				live = shard
		var cell: int = y * width + width / 2
		if live.is_empty() or cell >= live.roles.size() or live.roles[cell] != 1:
			continue
		var started: int = Time.get_ticks_usec()
		var edited: Dictionary = owner.request_material_action(id,cell,"erase")
		var action_usec: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		var installed: Dictionary = owner.synchronize_population(false)
		var sync_usec: int = Time.get_ticks_usec() - started
		if not check(edited.get("ok",false) and installed.get("accepted",false),"actual progressive mutation and installed geometry"):
			return {"accepted":false,"action":edited,"installation":installed}
		var diagnostics: Dictionary = owner.material_diagnostics()
		samples.append({"native_witnessed_edit_usec":action_usec,"population_synchronization_usec":sync_usec,
			"mechanical_geometry_install_usec":diagnostics.geometry_usec,"last_terrain_reconciliation_usec":diagnostics.terrain_usec})
	var admitted: Dictionary = owner.synchronize_population()
	check(admitted.get("accepted",false),"new structural fragment admitted through actual native contract")
	var after: Dictionary = owner.material_snapshot()
	check(int(population(after).wood_cells) == int(population(before).wood_cells) - samples.size(),"exact mutation material accounting")
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":Vector2(0,-18.0 * float(owner._material_bodies[id].native.mass)),"torque":0.0}]
	var wake: Dictionary = measured_interval(value,segments,commands)
	var continuation: Dictionary = phase(value,segments,"post_mutation",32) if wake.accepted else {}
	return {"accepted":admitted.get("accepted",false) and wake.accepted and continuation.get("accepted",false),
		"operation_count":samples.size(),"durations_usec":statistics(samples),"timing_samples_usec":samples,
		"population_before":population(before),"population_after":population(after),
		"wake_command_interval":wake,"continuation":continuation}


func profile(count: int, workers: int, segments: int) -> void:
	var started: int = Time.get_ticks_usec()
	var value: Dictionary = fixture(count,workers)
	var owner: RefCounted = value.owner
	var row: Dictionary = {"body_count":count,"native_workers":workers,"segments":segments,"interval_delta":1.0 / 60.0,
		"native_extent":"256x256","cells_per_authored_body":90,"accepted":value.accepted,
		"session_construction_and_population_admission_usec":Time.get_ticks_usec() - started}
	if value.accepted:
		row["cold_falling"] = phase(value,segments,"cold_falling",SAMPLE_COUNT)
		var settled: bool = row.cold_falling.accepted
		if settled:
			for interval: int in range(180 - SAMPLE_COUNT):
				if not check(owner.run_material_interval(segments).get("accepted",false),"ordinary gravity/contact settling"):
					settled = false
					break
		row["settling_completed"] = settled
		if settled:
			row["settled"] = phase(value,segments,"settled",SAMPLE_COUNT)
			if row.settled.accepted:
				row["mutation"] = mutate(value,segments)
		var final: Dictionary = owner.material_snapshot()
		row["native_accounted_storage_bytes"] = {"live":final.metrics.live_bytes,"retained":final.metrics.retained_bytes,
			"peak":final.metrics.peak_bytes,"scope":final.metrics.memory_scope}
		row["native_occupancy_scope"] = final.metrics.occupancy_timing_scope
		row["final_population"] = population(final)
		row["actual_native_ticks"] = value.world.get_tick_index()
		row["actual_solver_segments"] = owner.manual_step_count()
		row["godot_tracked_static_memory_bytes"] = OS.get_static_memory_usage()
		row["accepted"] = settled and row.get("settled",{}).get("accepted",false) and row.get("mutation",{}).get("accepted",false)
	owner.shutdown()
	check(owner._material_world_custody == null and owner._material_bodies.is_empty(),"explicit native/material resource retirement")
	value.view.free()
	records.append(row)
	print("OBJECT_SHARD_OWNED_PERFORMANCE_ROW ",JSON.stringify(row))


func run() -> void:
	if OS.get_cmdline_user_args().has("--material-performance-quick"):
		profile(0,1,4)
		profile(4,1,4)
	else:
		for workers: int in [1,2,4,6]:
			for count: int in [0,1,2,4,6,8,12]:
				profile(count,workers,4)
		for segments: int in [1,2,8,16]:
			profile(4,1,segments)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all measured owner generations retired")
	var native_path: String = "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	var backend_path: String = "res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
	if OS.get_name() == "Windows":
		native_path = "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
		backend_path = "res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
	print("OBJECT_SHARD_OWNED_PERFORMANCE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"profiles":records.size(),"engine":Engine.get_version_info(),"platform":OS.get_name(),
		"cpu":OS.get_processor_name(),"logical_processors":OS.get_processor_count(),"process_id":OS.get_process_id(),
		"native_sha256":FileAccess.get_sha256(native_path),"backend_sha256":FileAccess.get_sha256(backend_path),
		"owner_sha256":FileAccess.get_sha256("res://scripts/rapier_owned_session.gd"),
		"interval_sha256":FileAccess.get_sha256("res://scripts/mechanical_interval_session.gd"),
		"material_owner_sha256":FileAccess.get_sha256("res://scripts/object_shard_owned_session.gd"),
		"benchmark_sha256":FileAccess.get_sha256("res://tests/benchmark_object_shard_owned.gd"),
		"scope":"instrumented actual owner/native operations; external diagnostic snapshots excluded from interval cost; no graphical FPS or legacy ratio claim",
		"cold_scope":"fresh native World/population in a reused process; process startup and library loading excluded",
		"timing_nesting":"solver, query flush and observation flattening are within segment delivery; native contact capture is within occupancy; geometry/terrain installation is within population synchronization; do not add nested counters",
		"native_geometry_rebuild_timing":"unavailable separately on same-World attached route; native edit and completion methods measured inclusively",
		"native_world_tick_timing":"completion includes actual World tick, chemistry and readback; standalone world_ns does not cover attached route",
		"mechanical_workers":"selected addon configuration retained independently of selected native workers",
		"quantiles":"empirical nearest-rank; phase sample counts retained; p99 can equal worst at these sample sizes"}))
	quit(0 if failures.is_empty() else 1)
