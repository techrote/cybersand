extends "res://tests/probe_native_cadence_step_boundaries.gd"

# Additive observer only. It captures the original gallery predicate at the
# first Main observation after acknowledgement, before image hashing can give
# another ordinary owner turn time to hide the immediate boundary.
func step_main_state() -> Dictionary:
	var observed_usec: int = Time.get_ticks_usec()
	var copied: Dictionary = step_worker.paint_state()
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var boundary := {"observed_usec":observed_usec,"host_paused":host.paused,
		"paint_paused":bool(copied.get("paused",false)),"paint_error":str(copied.get("error","")),
		"snapshot_paused":snapshot.paused,"snapshot_lab_paused":bool(snapshot.lab_context.get("paused",false)),
		"snapshot_serial":snapshot.serial,"generation":snapshot.physics_world_generation,"tick":snapshot.tick_index,
		"paint_generation":int(copied.get("generation",-1)),"paint_tick":int(copied.get("tick",-1)),
		"paint_revision":int(copied.get("revision",-1)),"simulation_revision":snapshot.simulation_world_revision,
		"step_pending":panel.step_pending,"step_serial":panel.step_serial,
		"pause_ack":int(snapshot.lab_context.get("workbench_pause_ack_serial",-1)),
		"completion_ticket":copied.get("paused_step_completion_ready",{}).duplicate(true),
		"quiescence":snapshot.lab_context.get("paused_step_quiescence",{}).duplicate(true),
		"native_started_usec":snapshot.last_native_tick_started_usec,
		"native_completed_usec":snapshot.last_native_tick_completed_usec,
		"native_generation":snapshot.last_native_tick_world_generation,
		"publication_usec":snapshot.published_usec,"handoff_usec":snapshot.worker_handoff_usec}
	var result: Dictionary = super.step_main_state()
	result["gallery_boundary"] = boundary
	return result

func boundary_step(label: String, index: int, moving: bool, before: Dictionary) -> Dictionary:
	var result: Dictionary = await super.boundary_step(label,index,moving,before)
	if result.is_empty(): return result
	var observed: Dictionary = result.observed.gallery_boundary
	if OS.get_environment("CYBERSAND_NATIVE_STEP_QUIESCENCE") == "1":
		require(observed.host_paused and observed.paint_paused and observed.snapshot_paused \
			and observed.snapshot_lab_paused and not observed.step_pending,
			label+" first acknowledged observation has a genuine quiescent owner boundary")
		require(observed.paint_generation==observed.generation and observed.paint_tick==observed.tick \
			and observed.paint_revision==observed.simulation_revision and observed.paint_error.is_empty(),
			label+" quiescent paint context preserves exact completed identity")
		# A normal paused publication may replace the immediate successor before
		# Main observes it. The retained initial transition is checked separately
		# by the owner-side controlled protocol, never invented from later state.
		if not observed.quiescence.is_empty():
			require(observed.quiescence.completed_publication==result.publication.snapshot_serial \
				and observed.quiescence.publication_serial==observed.snapshot_serial \
				and observed.pause_ack==result.before.gallery_boundary.pause_ack,
				label+" quiescent successor names exact ticking predecessor without advancing pause ACK")
	return result
