extends "res://tests/pubpres_sustained_original.gd"

# Additive investigation only. The inherited 300-second workload, all actions,
# native work, physical callbacks and finite-canvas refusal remain unchanged.
const MAX_DIAGNOSTIC_ROWS := 1024
var diagnostic_rows := 0
var diagnostic_last_second := -1
var diagnostic_prior := ""
var diagnostic_header_written := false

func _initialize() -> void:
	super._initialize()
	process_frame.connect(_diagnose_pause)

func _append_diagnostic(row: Dictionary) -> void:
	if diagnostic_rows >= MAX_DIAGNOSTIC_ROWS: return
	var path: String = receipt_path.get_base_dir()+"/pause-diagnostic.jsonl"
	var file := FileAccess.open(path,FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		push_error("Pause diagnostic file unavailable; inherited workload continues")
		return
	file.seek_end();file.store_line(JSON.stringify(row));file.close()
	diagnostic_rows += 1

func _diagnose_pause() -> void:
	if app == null or app.latest_snapshot == null or app.shared_workbench == null: return
	if not diagnostic_header_written:
		diagnostic_header_written = true
		var files: Dictionary = {}
		for path: String in ["res://scripts/main.gd","res://scripts/simulation_worker.gd",
				"res://scripts/physical_actor_session.gd","res://scripts/shared_workbench.gd",
				"res://tests/pubpres_sustained_original.gd","res://tests/pubpres_sustained_owner.gd"]:
			files[path] = FileAccess.get_sha256(path)
		_append_diagnostic({"event":"identity","source_label":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"process_id":OS.get_process_id(),"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
			"files_sha256":files,"maximum_rows":MAX_DIAGNOSTIC_ROWS,
			"scope":"Copied immutable snapshots and main-owned body getters only; no new samples, commands or gameplay policy. Current file hashes do not prove mapped-module/script execution identity."})
	var snapshot: Variant = app.latest_snapshot
	var reason: String = str(snapshot.lab_context.get("workbench_refusal",""))
	var signature := str([app.paused,reason,app.microscenario_error,app._workbench_frame_error])
	var second: int = int(Time.get_ticks_usec()/1000000)
	if signature == diagnostic_prior and second == diagnostic_last_second: return
	diagnostic_last_second = second;diagnostic_prior = signature
	var poses: Array = []
	if app.physical_actor_session != null:
		for body: RigidBody2D in app.physical_actor_session.bodies():
			poses.append({"xy":[body.position.x,body.position.y],"velocity":[body.linear_velocity.x,body.linear_velocity.y],
				"angle":body.rotation,"body_instance":body.get_instance_id()})
	_append_diagnostic({"event":"state","time_usec":Time.get_ticks_usec(),"paused":app.paused,"native_tick":snapshot.tick_index,
		"step":app.physical_actor_session.tick if app.physical_actor_session != null else -1,
		"native_refusal":reason,"snapshot_failed":snapshot.simulation_failed,"frame_error":app._workbench_frame_error,
		"microscenario_error":app.microscenario_error,"message":app.shared_workbench.message,"bodies":poses,
		"native_worker_capacity":snapshot.scheduler_thread_capacity_hint})
