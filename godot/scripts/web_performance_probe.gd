extends RefCounted
## Explicit private reference experiment. It never configures the user's World,
## changes the process worker preference, or substitutes for rendered gameplay.
const Benchmark = preload("res://scripts/worker_benchmark.gd")
const SIDES: Array[int] = [480,960]
const THREADED_REQUESTS: Array[int] = [1,2,4,6,0]
const TICKS := 120
const WARMUP := 10


static func worker_requests(threaded: bool) -> Array[int]:
	# Keep both branches typed. A ternary containing the untyped literal [1]
	# can fail only in the single-threaded Web runtime, before any progress.
	if threaded:
		return THREADED_REQUESTS.duplicate()
	var serial: Array[int] = [1]
	return serial


static func run(tree: SceneTree, progress: Callable, cancelled: Callable) -> Dictionary:
	var started_usec := Time.get_ticks_usec()
	var setting_before := int(ProjectSettings.get_setting("cybersand/native_worker_threads",0))
	var threaded := not OS.has_feature("web") or OS.has_feature("threads")
	var counts: Array[int] = worker_requests(threaded)
	var result := {"schema":"cybersand-web-reference-performance-v1", "ok":false,
		"status":"running", "threaded_runtime":threaded, "requested_counts":counts,
		"sides":SIDES, "ticks_per_row":TICKS, "warmup_ticks_per_row":WARMUP,
		"rows":[], "global_setting_before":setting_before,
		"scope":"Fresh private reference Worlds in the launcher; fixed Sand/Water input and equal completed ticks. Native timer excludes renderer, copied statistics and terminal export/hash. Wall rate includes scheduling and copied per-tick readback. Task claimants are not worker utilization or simultaneous execution. Terminal level equality is bounded parity, not a complete replay proof."}
	var hashes: Dictionary = {}
	var actual_counts: Dictionary = {}
	var parity := true
	var readbacks := true
	var settings_unchanged := true
	for requested: int in counts:
		for side: int in SIDES:
			if cancelled.call():
				result["status"] = "cancelled"
				result["error"] = "Reference owner left its original launcher."
				return result
			var tick_progress := func(label: String) -> void:
				progress.call({"status":"running", "completed_rows":result.rows.size(),
					"requested_workers":requested, "side":side, "progress":label})
			var row: Dictionary = await Benchmark.sample(tree,requested,side,TICKS,
				tick_progress,cancelled,WARMUP,true)
			result.rows.append(row)
			progress.call({"status":"row-complete", "completed_rows":result.rows.size(), "row":row})
			if not bool(row.get("ok",false)):
				result["status"] = "cancelled" if row.get("cancelled",false) else "failed"
				result["error"] = row.get("error","Reference sample did not complete")
				return result
			if hashes.has(side) and hashes[side] != row.level_hash:
				parity = false
			hashes[side] = row.level_hash
			actual_counts[int(row.actual_workers)] = true
			readbacks = readbacks and bool(row.readback_consistent)
			settings_unchanged = settings_unchanged and bool(row.global_setting_unchanged)
	var setting_after := int(ProjectSettings.get_setting("cybersand/native_worker_threads",0))
	settings_unchanged = settings_unchanged and setting_before == setting_after
	result["global_setting_after"] = setting_after
	result["global_setting_unchanged"] = settings_unchanged
	result["readback_consistent"] = readbacks
	result["distinct_actual_counts"] = actual_counts.keys()
	result["parity"] = parity if actual_counts.size() > 1 else null
	result["total_wall_ms"] = (Time.get_ticks_usec()-started_usec)/1000.0
	result["ok"] = parity and readbacks and settings_unchanged
	result["status"] = "complete" if result.ok else "failed"
	return result
