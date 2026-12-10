extends "res://tests/support/native_cadence_step_worker.gd"

# External value-only measurement around the frozen production helper. Both
# disabled and enabled branches use the same clock/copy instrumentation.
var _quiescence_cost_rows: Array[Dictionary] = []
var _quiescence_cost_errors: Array[String] = []

func begin_step_boundary_phase(label: String, expected_generation: int,
		before_tick: int, first_serial: int, count: int) -> bool:
	var accepted: bool = super.begin_step_boundary_phase(label,expected_generation,before_tick,first_serial,count)
	if accepted:
		_mutex.lock()
		_quiescence_cost_rows = []
		_quiescence_cost_errors = []
		_mutex.unlock()
	return accepted

func quiescence_helper_costs() -> Dictionary:
	_mutex.lock()
	var result := {"rows":_quiescence_cost_rows.duplicate(true),"errors":_quiescence_cost_errors.duplicate(),
		"scope":"Actual owner helper entry/return while the original mailbox mutex is held; includes OS preemption, excludes added sidecar packing and final caller publication/unlock; no new native getter or tick"}
	_mutex.unlock()
	return result

func _paused_step_quiescent_successor_locked(snapshot: CyberSimulationSnapshot,
		completion_cell_only: bool) -> CyberSimulationSnapshot:
	var started_usec: int = Time.get_ticks_usec()
	var result: CyberSimulationSnapshot = super._paused_step_quiescent_successor_locked(snapshot,completion_cell_only)
	var completed_usec: int = Time.get_ticks_usec()
	if _step_boundary_phase.is_empty() or not completion_cell_only or snapshot.simulation_failed:
		return result
	var serial: int = int(snapshot.lab_context.get("workbench_step_serial",-1))
	var expected_serial: int = int(_step_boundary_phase.first_serial)+_quiescence_cost_rows.size()
	if serial<expected_serial or _quiescence_cost_rows.size()>=int(_step_boundary_phase.count): return result
	if serial!=expected_serial or snapshot.physics_world_generation!=int(_step_boundary_phase.generation):
		_quiescence_cost_errors.append("noncontiguous_helper_step_or_generation")
		return result
	var copy_started_usec: int = Time.get_ticks_usec()
	var row := {"step_serial":serial,"generation":snapshot.physics_world_generation,"tick":snapshot.tick_index,
		"started_usec":started_usec,"completed_usec":completed_usec,"elapsed_usec":completed_usec-started_usec,
		"published_successor":result!=snapshot,"completed_publication":snapshot.serial,"returned_publication":result.serial,
		"completed_native_started_usec":snapshot.last_native_tick_started_usec,
		"completed_native_completed_usec":snapshot.last_native_tick_completed_usec,
		"returned_native_started_usec":result.last_native_tick_started_usec,
		"returned_native_completed_usec":result.last_native_tick_completed_usec,
		"completed_pause_ack":int(snapshot.lab_context.get("workbench_pause_ack_serial",-1)),
		"returned_pause_ack":int(result.lab_context.get("workbench_pause_ack_serial",-1)),
		"completed_render_serial":snapshot.render_snapshot_serial,"returned_render_serial":result.render_snapshot_serial,
		"completed_world_revision":snapshot.simulation_world_revision,"returned_world_revision":result.simulation_world_revision,
		"returned_paused":result.paused,"returned_proof":result.lab_context.get("paused_step_quiescence",{}).duplicate(true),
		"sidecar_copy_usec":0}
	_quiescence_cost_rows.append(row)
	row.sidecar_copy_usec = Time.get_ticks_usec()-copy_started_usec
	return result
