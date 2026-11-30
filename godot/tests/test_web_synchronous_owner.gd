extends SceneTree

# Exercise the production Web owner on the real native adapter. The independent
# native control receives the same empty-world setup, edits and fixed ticks.
# This is a semantic owner regression, not a claim of browser qualification.
const Worker = preload("res://scripts/simulation_worker.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WEB_SYNCHRONOUS_OWNER: " + label)

func _initialize() -> void:
	_run.call_deferred()

func frame(worker: RefCounted, paused: bool) -> void:
	worker.set_frame_state(0.0,false,paused,Vector2i(64,64),Vector2i.ZERO,
		Vector2i(128,128),0,0,true,false,true)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		check(false,"source-matched native adapter is required")
		finish()
		return
	var worker := Worker.new(false,true)
	var control: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var config := {"extent":Vector2i(128,128),"workers":1}
	check(worker._world.diagnostic_reset(config),"owner fixture reconstructs a bounded native World")
	check(control.diagnostic_reset(config),"independent control reconstructs the same native World")
	frame(worker,true)
	check(worker.start_worker(Vector2(48,20)) == OK,"synchronous owner starts")
	# Fixture is explicitly actor-free. The production Main tests separately
	# retain the ordinary sampled/physical actor owners and their fences.
	worker._sampled_character_enabled = false
	check(worker.is_synchronous_owner(),"explicit synchronous execution is active")
	check(not worker.execution_owner_status().thread_started,"no Godot pacing Thread was created")
	check(not worker.set_lockstep_coupling(true),"a running synchronous owner refuses pacing reconfiguration")
	check(worker.advance_synchronous(),"paused owner services one turn")
	var paused_snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	check(not paused_snapshot.simulation_failed,"native owner remains healthy: " + worker._world.get_last_tick_error())
	if paused_snapshot.simulation_failed:
		worker.stop_worker()
		finish()
		return
	check(paused_snapshot.paused and paused_snapshot.tick_index == 0,"paused service advances no native tick")
	check(worker.queue_emit_disc(40,20,3,1),"ordinary brush command is admitted while paused")
	control.emit_disc(40,20,3,1,0)
	worker.advance_synchronous()
	check(worker._world.get_physical_state_hash() == control.get_physical_state_hash(),
		"paused brush preserves exact native physical state against independent control")
	var retained: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	var retained_tick := retained.tick_index
	var retained_serial := retained.serial
	frame(worker,false)
	Worker.apply_world_execution_settings(control,false,true,false,true,Vector2i(64,64),
		Vector2i.ZERO,Vector2i(128,128),0,0)
	for index: int in range(12):
		check(worker.advance_synchronous(),"running turn %d returns" % index)
		control.prepare_rigid_body_coupling(PackedFloat32Array(),true)
		check(control.simulation_tick(),"independent fixed tick %d completes" % index)
		var snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
		check(snapshot.tick_index == index+1,"one callback grants exactly one native tick %d" % index)
		check(worker._world.get_physical_state_hash() == control.get_physical_state_hash(),
			"native physical state agrees after tick %d" % index)
	check(retained.tick_index == retained_tick and retained.serial == retained_serial,
		"retained immutable snapshot identity survives later publications")
	frame(worker,true)
	worker.advance_synchronous()
	check(worker.take_latest_snapshot(-1).tick_index == 12,"pause does not create a hidden extra tick")
	var costs := worker.execution_owner_status()
	check(costs.synchronous_turn_last_ms >= 0.0 and costs.synchronous_turn_max_ms >= costs.synchronous_turn_last_ms,
		"synchronous owner measures whole-turn wall cost separately from native ticks")
	check(costs.synchronous_turn_total_ms >= costs.synchronous_turn_max_ms and costs.synchronous_turns == 15,
		"whole-turn accounting includes paused command/publication turns without inventing ticks")
	var before_stop: int = worker.execution_owner_status().synchronous_turns
	worker.stop_worker()
	check(not worker.advance_synchronous(),"stopped owner refuses service")
	check(worker.execution_owner_status().synchronous_turns == before_stop,"stop preserves completed turn count")
	check(worker.execution_owner_status().synchronous_turn_total_ms == costs.synchronous_turn_total_ms,
		"refused service after stop adds no measured owner work")
	check(not worker.execution_owner_status().running,"owner lifetime closes")
	worker = null
	control = null
	finish()

func finish() -> void:
	print("WEB_SYNCHRONOUS_OWNER: %d assertions; %d failures" % [checks,failures.size()])
	print("WEB_SYNCHRONOUS_OWNER ",JSON.stringify({"checks":checks,"failures":failures,
		"scope":"real native synchronous owner; browser execution separately required"}))
	quit(0 if failures.is_empty() else 1)
