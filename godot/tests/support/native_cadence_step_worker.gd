extends "res://scripts/simulation_worker.gd"

# Additive companion observer. The inherited worker retains all tick, Step,
# pause, deadline, publication and retirement authority. Only this exclusive
# owner reads the live native physical hash, outside measured Step requests.
var _step_boundary_phase: Dictionary = {}
var _step_boundary_rows: Array[Dictionary] = []
var _step_boundary_errors: Array[String] = []
var _step_boundary_hash_sequence: int = 0
var _step_boundary_hash_request: Dictionary = {}
var _step_boundary_hash_result: Dictionary = {}

func begin_step_boundary_phase(label: String, expected_generation: int,
		before_tick: int, first_serial: int, count: int) -> bool:
	_mutex.lock()
	var accepted: bool = _running and _paused and _frame_command_paused \
		and _paused_step_intent.is_empty() and _lab_request.is_empty() \
		and not _reset_requested and not _world_change_inflight \
		and _published_snapshot != null \
		and _published_snapshot.physics_world_generation==expected_generation \
		and _published_snapshot.tick_index==before_tick and first_serial>0 \
		and count>0 and count<=128 and _step_boundary_hash_request.is_empty()
	if accepted:
		_step_boundary_phase = {"label":label,"generation":expected_generation,
			"before_tick":before_tick,"first_serial":first_serial,"count":count}
		_step_boundary_rows = []
		_step_boundary_errors = []
	_mutex.unlock()
	return accepted

func step_boundary_publications() -> Dictionary:
	_mutex.lock()
	var result := {"phase":_step_boundary_phase.duplicate(true),
		"rows":_step_boundary_rows.duplicate(true),"errors":_step_boundary_errors.duplicate()}
	_mutex.unlock()
	return result

func request_step_boundary_hash(expected_generation: int, expected_tick: int) -> int:
	_mutex.lock()
	var token := 0
	if _running and _paused and _frame_command_paused and _step_boundary_hash_request.is_empty() \
			and _lab_request.is_empty() and _paused_step_intent.is_empty() \
			and not _reset_requested and not _world_change_inflight:
		_step_boundary_hash_sequence += 1
		token = _step_boundary_hash_sequence
		_step_boundary_hash_request = {"token":token,"generation":expected_generation,"tick":expected_tick}
		_step_boundary_hash_result = {}
	_mutex.unlock()
	return token

func step_boundary_hash_result(token: int) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _step_boundary_hash_result.duplicate(true) \
		if _step_boundary_hash_result.get("token",-1)==token else {}
	_mutex.unlock()
	return result

func _publish_paused_step_locked(snapshot: CyberSimulationSnapshot, completion_cell_only: bool = false) -> void:
	super._publish_paused_step_locked(snapshot,completion_cell_only)
	# The original publication mutex is still held. Copy values only; no
	# mutable snapshot, World or native pointer escapes through this observer.
	if _step_boundary_phase.is_empty() or snapshot.simulation_failed: return
	var serial: int = int(snapshot.lab_context.get("workbench_step_serial",-1))
	var expected_serial: int = int(_step_boundary_phase.first_serial)+_step_boundary_rows.size()
	if serial<expected_serial: return
	if _step_boundary_rows.size()>=int(_step_boundary_phase.count): return
	var began: int = Time.get_ticks_usec()
	var expected_tick: int = int(_step_boundary_phase.before_tick)+_step_boundary_rows.size()+1
	if serial!=expected_serial or snapshot.physics_world_generation!=int(_step_boundary_phase.generation) \
			or snapshot.tick_index!=expected_tick or snapshot.last_native_tick_world_generation!=snapshot.physics_world_generation:
		_step_boundary_errors.append("noncontiguous_step_or_generation")
		return
	var disposition: Dictionary = snapshot.lab_context.get("paused_step_disposition",{})
	var row := {"step_serial":serial,"generation":snapshot.physics_world_generation,"tick":snapshot.tick_index,
		"snapshot_serial":snapshot.serial,"native_start_usec":snapshot.last_native_tick_started_usec,
		"native_completed_usec":snapshot.last_native_tick_completed_usec,
		"worker_handoff_usec":snapshot.worker_handoff_usec,
		"simulation_revision":snapshot.simulation_world_revision,"render_revision":snapshot.world_revision,
		"render_generation":snapshot.render_world_generation,"render_serial":snapshot.render_snapshot_serial,
		"render_tick":snapshot.render_tick_index,"render_generated_usec":snapshot.render_generated_usec,
		"native_work_usec_reported":roundi(snapshot.simulation_time_ms*1000.0),
		"worker_turn_usec_reported":roundi(snapshot.worker_step_time_ms*1000.0),
		"moves":snapshot.moves_last_tick,"scanned":snapshot.scanned_last_tick,
		"scheduled_jobs":snapshot.scheduler_jobs_last_tick,"workers_capacity":snapshot.scheduler_thread_capacity_hint,
		"disposition":disposition.duplicate(true),"observer_copy_usec":0}
	row.observer_copy_usec = Time.get_ticks_usec()-began
	_step_boundary_rows.append(row)

func _notify_workbench_completion(rigid_body_epoch: int) -> void:
	super._notify_workbench_completion(rigid_body_epoch)
	# This existing hook is after immutable publication, on the same exclusive
	# owner. Hash requests are submitted only between measured Step phases.
	_mutex.lock()
	var request: Dictionary = _step_boundary_hash_request.duplicate(true)
	var permitted: bool = _running and _paused and _frame_command_paused \
		and _lab_request.is_empty() and _paused_step_intent.is_empty() \
		and not _reset_requested and not _world_change_inflight
	_mutex.unlock()
	if request.is_empty(): return
	var result: Dictionary = request.duplicate(true)
	result["ok"] = permitted and not _simulation_failed and _world_generation==int(request.generation) \
		and int(_world.tick_index)==int(request.tick)
	result["owner_cpu_before"] = _step_boundary_thread_accounting()
	if result.ok:
		var began: int = Time.get_ticks_usec()
		result["physical_hash"] = str(_world.get_physical_state_hash())
		result["physical_hash_version"] = int(_world.get_physical_state_hash_version())
		result["hash_cost_usec"] = Time.get_ticks_usec()-began
		result["ok"] = not _world.has_failed()
	else:
		result["reason"] = "paused_hash_owner_fence_changed"
	result["owner_cpu_after"] = _step_boundary_thread_accounting()
	result["observed_usec"] = Time.get_ticks_usec()
	_mutex.lock()
	if _step_boundary_hash_request.get("token",-1)==request.token:
		_step_boundary_hash_result = result
		_step_boundary_hash_request = {}
	_mutex.unlock()

func _step_boundary_thread_accounting() -> Dictionary:
	if ClassDB.class_exists(&"CyberNativeCadenceWait"):
		var result: Dictionary = ClassDB.class_call_static(&"CyberNativeCadenceWait",&"observe_thread")
		result["observed_godot_usec"] = Time.get_ticks_usec()
		return result
	return {"valid":false,"reason":"accounting_binding_unavailable","observed_godot_usec":Time.get_ticks_usec()}
