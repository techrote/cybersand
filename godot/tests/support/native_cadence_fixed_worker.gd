extends "res://scripts/simulation_worker.gd"

# Companion observer only. The actual Main, publication path and native worker
# remain in use. At the exact requested completed native tick the exclusive
# owner sets its ordinary retirement predicate, then completes publication.
# This test-only terminal fence is identical for every compared implementation.
# It does not change any production fixture or pacing/backlog policy.
var _fixed_target_tick := -1
var _fixed_first_tick := -1
var _fixed_warmup_ticks := 0
var _fixed_rows: Array[Dictionary] = []
var _fixed_result: Dictionary = {}
var _fixed_initial_hash := ""
var _fixed_world_generation := -1
var _fixed_trace_generation := -1
var _fixed_thread_begin: Dictionary = {}

func fixed_thread_accounting() -> Dictionary:
	if ClassDB.class_exists(&"CyberNativeCadenceWait"):
		var result: Dictionary = ClassDB.class_call_static(&"CyberNativeCadenceWait",&"observe_thread")
		result["observed_godot_usec"] = Time.get_ticks_usec()
		return result
	return {"valid":false,"reason":"accounting_binding_unavailable","observed_godot_usec":Time.get_ticks_usec()}

func arm_fixed_work(before_tick: int, expected_world_generation: int, warmup_ticks: int, measured_ticks: int) -> bool:
	_mutex.lock()
	var accepted := _running and _paused and _fixed_target_tick < 0 \
		and _render_cadence_trace_active and expected_world_generation > 0 \
		and before_tick >= 0 and warmup_ticks >= 2 and measured_ticks >= 2
	if accepted:
		_fixed_first_tick = before_tick+1
		_fixed_target_tick = before_tick+warmup_ticks+measured_ticks
		_fixed_warmup_ticks = warmup_ticks
		_fixed_world_generation = expected_world_generation
		_fixed_trace_generation = _render_cadence_trace_generation
		_fixed_rows = []
		_fixed_result = {}
	_mutex.unlock()
	return accepted

func fixed_work_result() -> Dictionary:
	_mutex.lock()
	var result := _fixed_result.duplicate(true)
	_mutex.unlock()
	return result

func fixed_work_thread_begin() -> Dictionary:
	# Optional external tracing reads only this copied accounting witness.
	_mutex.lock()
	var result := _fixed_thread_begin.duplicate(true)
	_mutex.unlock()
	return result

func _append_render_cadence_event_locked(event: Dictionary, generation: int) -> void:
	super._append_render_cadence_event_locked(event,generation)
	if _fixed_target_tick < 0 or not _fixed_result.is_empty() \
			or event.get("kind","") != "native_tick": return
	# This virtual hook is called under the existing owner mutex after the real
	# simulation_tick. Only this native-owner thread accesses its live World.
	var tick := int(event.tick_index)
	if generation != _fixed_trace_generation or int(event.world_generation) != _fixed_world_generation \
			or tick != _fixed_first_tick+_fixed_rows.size():
		_fixed_result = {"error":"generation_or_contiguous_native_tick_refused","event":event.duplicate(true)}
		_running = false
		return
	_fixed_rows.append(event.duplicate(true))
	if tick == _fixed_first_tick+_fixed_warmup_ticks-1:
		_fixed_thread_begin = fixed_thread_accounting()
	if tick == _fixed_first_tick:
		# Hash cost belongs to warmup; the measured interval starts later.
		_fixed_initial_hash = str(_world.get_physical_state_hash())
	if tick >= _fixed_target_tick:
		var thread_end := fixed_thread_accounting()
		var hash_started := Time.get_ticks_usec()
		var physical_hash: String = str(_world.get_physical_state_hash())
		_fixed_result = {"target_tick":_fixed_target_tick,"first_tick":_fixed_first_tick,
			"actual_last_tick":tick,"warmup_ticks":_fixed_warmup_ticks,
			"world_generation":_fixed_world_generation,"trace_generation":_fixed_trace_generation,
			"thread_accounting_begin":_fixed_thread_begin,"thread_accounting_end":thread_end,
			"physical_hash_after_first_tick":_fixed_initial_hash,
			"physical_hash_after_last_tick":physical_hash,
			"physical_hash_version":int(_world.get_physical_state_hash_version()),
			"final_hash_cost_usec":Time.get_ticks_usec()-hash_started,
			"events":_fixed_rows,"native_failed":_simulation_failed,
			"terminal_fence":"exclusive_owner_running_false_after_exact_completed_tick",
			"production_acceptance":false}
		_running = false
