extends "res://tests/support/native_cadence_fixed_worker.gd"

# Separate observer only. The inherited frozen application hook performs all
# native work, records its terminal hash and retires the worker. This additional
# read occurs once, in that same owner hook and under its existing mutex.
var _population_terminal: Dictionary = {}

func population_terminal() -> Dictionary:
	_mutex.lock()
	var result := _population_terminal.duplicate(true)
	_mutex.unlock()
	return result

func _append_render_cadence_event_locked(event: Dictionary, generation: int) -> void:
	super._append_render_cadence_event_locked(event,generation)
	if not _population_terminal.is_empty() or _fixed_result.is_empty() \
			or _fixed_result.has("error") or event.get("kind","") != "native_tick" \
			or int(event.tick_index) != _fixed_target_tick: return
	var started := Time.get_ticks_usec()
	if _running or _backend_name != "native-phased" \
			or not _world.has_method(&"get_worker_threads") \
			or not _world.has_method(&"get_wave_flow_status") \
			or not ClassDB.class_exists(&"CyberDemoBridge"):
		_population_terminal = {"error":"actual_native_terminal_owner_unavailable"}
		return
	var bridge: RefCounted = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null or not bridge.has_method(&"inspect_statistics"):
		_population_terminal = {"error":"actual_native_statistics_unavailable"}
		return
	var capacity := int(_world.get_worker_threads())
	var wave: Dictionary = _world.get_wave_flow_status().duplicate(true)
	var statistics: Dictionary = bridge.inspect_statistics(_world).duplicate(true)
	var account: Dictionary = fixed_thread_accounting()
	_population_terminal = {
		"schema":"cybersand.006b.actual-worker-population-terminal.v1",
		"collection_count":1,"collection_started_usec":started,
		"collection_completed_usec":Time.get_ticks_usec(),
		"accounting":account,"backend":_backend_name,
		"world_instance_id":str(_world.get_instance_id()),
		"world_generation":_world_generation,"trace_generation":generation,
		"completed_tick":int(event.tick_index),"actual_worker_capacity":capacity,
		"physical_hash":str(_fixed_result.physical_hash_after_last_tick),
		"physical_hash_version":int(_fixed_result.physical_hash_version),
		"retirement_requested":not _running,"wave":wave,"statistics":statistics,
		"scope":"One copied terminal read by the native owner after the fixed-work terminal fence and physical hash; observed participants are neither utilization nor proof every configured worker claimed work"}
