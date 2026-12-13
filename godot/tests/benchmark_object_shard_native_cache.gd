extends "res://tests/benchmark_object_shard_owned.gd"

# A matched actual-World/selected-Rapier control. Only the private cached native
# record differs; the existing inclusive interval measurements stay unchanged.
class OriginalCopyOwner:
	extends "res://scripts/object_shard_owned_session.gd"
	func _cached_native_identity(shard: Dictionary) -> Dictionary:
		return shard.duplicate(true)

var original_copy := false
var trace: Array[String] = []

func create_owner() -> RefCounted:
	return OriginalCopyOwner.new() if original_copy else Owner.new()

func semantic(value: Dictionary) -> String:
	var frame: Dictionary = value.owner.material_snapshot()
	var shards: Array = frame.shards.duplicate(true)
	for shard: Dictionary in shards:
		shard.erase("session") # Fresh native owner identity; all material/state fields remain.
	return JSON.stringify({"world_hash":value.world.get_physical_state_hash(),
		"tick":frame.tick,"world_material_counts":frame.world_material_counts,
		"accounting":frame.accounting,"shards":shards}).sha256_text()

func measured_interval(value: Dictionary, segments: int, commands: Array[Dictionary] = []) -> Dictionary:
	var result: Dictionary = super.measured_interval(value,segments,commands)
	if result.get("accepted",false): trace.append(semantic(value))
	return result

func matched(count: int, workers: int, segments: int) -> void:
	var original_trace: Array[String] = []
	for mode: bool in [true,false,false,true]:
		original_copy = mode
		trace = []
		var value: Dictionary = fixture(count,workers)
		if not check(value.accepted,"matched actual material population admitted"):
			value.owner.shutdown()
			value.view.free()
			return
		for index: int in range(96):
			if not check(value.owner.run_material_interval(segments).get("accepted",false),"matched contact warmup"):
				break
		var measured: Dictionary = phase(value,segments,"matched_settled",48)
		var changed: Dictionary = mutate(value,segments)
		if mode and original_trace.is_empty(): original_trace = trace.duplicate()
		check(trace == original_trace,"all complete native/material/physical observations equal original-copy control")
		if not mode:
			for record: Dictionary in value.owner._material_bodies.values():
				check(record.native.size()==7 and not record.native.has("materials"),"private cache retains only seven scalar custody values")
		var row := {"original_copy":mode,"body_count":count,"workers":workers,"segments":segments,
			"phase":measured,"mutation":changed,"trace_sha256":JSON.stringify(trace).sha256_text(),
			"trace_frames":trace.size(),"native_ticks":value.world.get_tick_index(),
			"mechanical_segments":value.owner.manual_step_count()}
		value.owner.shutdown()
		check(value.owner._material_bodies.is_empty() and value.owner._material_world_custody == null,"matched material custody retires")
		value.view.free()
		records.append(row)
		print("OBJECT_SHARD_CACHE_ROW ",JSON.stringify(row))

func interleaved(count: int) -> void:
	# Keep all four actual Worlds alive and interleave complete intervals. This
	# diagnoses temporal host contention without removing any measured phase.
	var modes: Array[bool] = [true,false,false,true]
	var fixtures: Array[Dictionary] = []
	var sample_sets: Array = []
	var trace_sets: Array = []
	for mode: bool in modes:
		original_copy = mode
		fixtures.append(fixture(count,1))
		var samples: Array[Dictionary] = []
		sample_sets.append(samples)
		var state_trace: Array[String] = []
		trace_sets.append(state_trace)
	for index: int in range(96):
		for value: Dictionary in fixtures:
			check(value.owner.run_material_interval(4).get("accepted",false),"interleaved actual contact warmup")
	for index: int in range(64):
		var hashes: Array[String] = ["","","",""]
		var order: Array[int] = [0,1,2,3]
		if index % 2 != 0: order.reverse()
		for slot: int in order:
			var result: Dictionary = measured_interval(fixtures[slot],4)
			if check(result.get("accepted",false),"interleaved complete actual interval"):
				sample_sets[slot].append(result.sample)
				hashes[slot] = trace.back()
				trace_sets[slot].append(hashes[slot])
		check(not hashes[0].is_empty() and hashes.all(func(value: String) -> bool: return value == hashes[0]),
			"interleaved full native/material/physical states remain identical")
	for slot: int in range(4):
		var row := {"interleaved":true,"original_copy":modes[slot],"body_count":count,"workers":1,"segments":4,
			"phase":{"durations_usec":statistics(sample_sets[slot]),"sample_count":sample_sets[slot].size(),
				"timing_samples_usec":sample_sets[slot]},"state_trace":trace_sets[slot]}
		fixtures[slot].owner.shutdown()
		check(fixtures[slot].owner._material_bodies.is_empty() and fixtures[slot].owner._material_world_custody == null,
			"interleaved owner custody retires")
		fixtures[slot].view.free()
		records.append(row)
		print("OBJECT_SHARD_CACHE_ROW ",JSON.stringify(row))

func run() -> void:
	if OS.get_cmdline_user_args().has("--cache-interleaved"):
		interleaved(4)
		interleaved(16)
	elif OS.get_cmdline_user_args().has("--cache-capacity-repeat"):
		matched(16,1,4)
	else:
		for count: int in [0,1,4,8,12,16]: matched(count,1,4)
		matched(4,4,4)
		matched(4,1,16)
	check((get_meta(Owner.LEASES_META,{}) as Dictionary).is_empty(),"all actual owner leases released")
	print("OBJECT_SHARD_CACHE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records.size(),"capacity_repeat":OS.get_cmdline_user_args().has("--cache-capacity-repeat"),
		"interleaved":OS.get_cmdline_user_args().has("--cache-interleaved"),
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"owner_sha256":FileAccess.get_sha256("res://scripts/object_shard_owned_session.gd"),
		"benchmark_sha256":FileAccess.get_sha256("res://tests/benchmark_object_shard_native_cache.gd"),
		"base_benchmark_sha256":FileAccess.get_sha256("res://tests/benchmark_object_shard_owned.gd"),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so" \
			if OS.get_name() != "Windows" else "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"scope":"ABBA actual coherent-material intervals and progressive mutation; no general owned/legacy or graphical throughput claim"}))
	quit(0 if failures.is_empty() else 1)
