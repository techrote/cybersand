extends "res://tests/measurement_host.gd"

var held_origins: Dictionary = {}
var service_number := 0

func _retain_ticket_bindings(kind: String, observed_usec: int) -> void:
	var surviving: Dictionary = {}
	for stamp: int in _held_flight_times:
		var binding := {"kind":kind,"time_usec":observed_usec,"origin":_callback_origin(),
			"execution_id":service_number if kind == "service_successor" else -1,
			"ticket":_held_flight_ticket.duplicate(true)}
		var record: Dictionary
		if held_origins.has(stamp):
			record = held_origins[stamp]
			if record.bindings.back().ticket != binding.ticket:
				if record.bindings.size() >= 32:
					common_input_error = "held credit ticket-binding capacity exceeded"
					return
				record.bindings.append(binding)
		else:
			record = {"origin":_callback_origin(),"ticket":_held_flight_ticket.duplicate(true),"bindings":[binding]}
		surviving[stamp] = record
	held_origins = surviving

func _hold_flight_callback(snapshot: CyberSimulationSnapshot) -> void:
	if not common_active:
		super._hold_flight_callback(snapshot)
		return
	super._hold_flight_callback(snapshot)
	_retain_ticket_bindings("callback_hold", Time.get_ticks_usec())

func _service_held_flight_callback() -> void:
	if not common_active or _held_flight_times.is_empty():
		super._service_held_flight_callback()
		return
	service_number += 1
	measurement_service = {"execution_id":service_number, "start_usec":Time.get_ticks_usec(),
		"process_frame":Engine.get_process_frames(), "physics_frame":Engine.get_physics_frames(),
		"times_before":_held_flight_times.duplicate(), "ticket":_held_flight_ticket.duplicate(true),
		"before_step":physical_actor_session.tick}
	super._service_held_flight_callback()
	var ended := Time.get_ticks_usec()
	var service := measurement_service
	measurement_service = {}
	_retain_ticket_bindings("service_successor", ended)
	if physical_actor_session.tick == service.before_step: return
	var row := _close_measurement_execution("held_service", service_number, ended)
	if row.is_empty() or not service.has("origin_ticket"):
		common_input_error = "advancing held service lacks one consumed callback/ticket and physical row"
		return
	var origin: Dictionary = service.origin
	var ticket: Dictionary = service.ticket
	append_common({"event":"held_service_execution", "execution_id":service_number,
		"origin_callback_id":origin.callback_id, "origin_callback_start_usec":origin.start_usec,
		"origin_process_frame":origin.process_frame, "origin_physics_frame":origin.physics_frame,
		"start_usec":service.start_usec, "end_usec":ended, "time_usec":ended,
		"process_frame":service.process_frame, "physics_frame":service.physics_frame,
		"step_completed_usec":row.measurement_execution.completed_usec,
		"before_step":service.before_step, "after_step":physical_actor_session.tick,
		"origin_ticket_identity":service.origin_ticket.identity,
		"origin_ticket_commands":service.origin_ticket.commands,
		"executed_ticket_commands":ticket.commands,"ticket_bindings":service.ticket_bindings,
		"executed_ticket_identity":ticket.identity, "origin_held_usec":service.origin_stamp,
		"world_generation":ticket.world_generation, "required_revision":ticket.required_revision,
		"session":ticket.identity.session, "epoch":ticket.identity.epoch,
		"body_sample":ticket.identity.sample, "command_sequence":ticket.identity.sequences[row.measurement_input.actor_slot],
		"command_deadline_tick":ticket.identity.deadlines[row.measurement_input.actor_slot]})

func apply_latest_rigid_body_results(snapshot: CyberSimulationSnapshot = null) -> void:
	if not measurement_service.is_empty():
		# Production removed expired times, then popped exactly one oldest live
		# credit before entering this owner transaction. The surviving suffix
		# identifies the actual popped stamp even if several expired in the call.
		var prior: PackedInt64Array = measurement_service.times_before
		var next_index := prior.size() if _held_flight_times.is_empty() else prior.find(_held_flight_times[0])
		if next_index <= 0 or not held_origins.has(prior[next_index-1]):
			common_input_error = "held service consumed an unobserved or ambiguous callback credit"
		else:
			var stamp: int = prior[next_index-1]
			measurement_service["origin"] = held_origins[stamp].origin
			measurement_service["origin_ticket"] = held_origins[stamp].ticket
			measurement_service["ticket_bindings"] = held_origins[stamp].bindings.duplicate(true)
			measurement_service["origin_stamp"] = stamp
	super.apply_latest_rigid_body_results(snapshot)
