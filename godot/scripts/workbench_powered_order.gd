extends RefCounted

# Observes a single named driver's completed steps. The Course owner supplies
# accepted roots and disarms on stage / World changes. No control submission,
# render samples, speed estimates, or references retained to live rigs.
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const MIN_STEPS := 6
const MIN_TRAVEL := 1.0

var _identity := []
var _last := -1
var _pos := Vector2.ZERO
var _sign := 0.0
var _steps := 0
var _travel := 0.0


static func supports(model: String) -> bool:
	return Catalog.Tracked.has_model(model) or StringName(model) in Catalog.Boats.IDS \
		or (Catalog.PixelFlyers.has_model(model) and float(Catalog.PixelFlyers.record(model).get("thrust",0.0)) > 0.0)


func reset() -> void:
	_identity = []
	_last = -1
	_clear_run()


func _clear_run() -> void:
	_sign = 0.0
	_steps = 0
	_travel = 0.0


static func _wait(hint: String) -> Dictionary:
	return {"accepted":false, "hint":hint}


func sample(wb: Control, row: Dictionary, id: int, step: int, pos: Vector2) -> Dictionary:
	var session: Node = wb.host.physical_actor_session
	if not is_instance_valid(session) or not session._active or session.tick != step or step <= 0 \
			or id <= 0 or wb.pilot_id() != id or id != int(row.actor) or not pos.is_finite() \
			or session._suspended or wb.host.paused or session._manipulated_actor >= 0 \
			or not wb.actor_interaction.placement.is_empty() \
			or session._ambient_completed_physics_step != session.bridge.manual_step_count():
		reset()
		return _wait("Resume with the driver free")
	var slot: int = session.slot_for_instance(id)
	if slot < 0 or str(session._definitions[slot].producer) != "human" or session._commands[slot].is_empty() \
			or session._deadlines[slot] < step or not str(session._rigs[slot].fault).is_empty():
		reset()
		return _wait("Release drive, then press again")
	var identity := [session.get_instance_id(), session.epoch, id, session._generations[slot]]
	if identity != _identity:
		reset()
		_identity = identity
	if step == _last: return _wait("Waiting for the next step")
	var continuous := step == _last + 1
	var displacement := pos - _pos
	_last = step
	_pos = pos
	if not continuous:
		_clear_run()
		return _wait("Build up speed")
	# Carry also needs the usual sustained shared travel. This stricter check
	# prevents gaining power credit before the passenger is on board.
	if row.action == "carry" and session.workbench_bearing(int(row.target),id,step).is_empty():
		_clear_run()
		return _wait("Keep #%d aboard" % int(row.target))
	return _drive(session._rigs[slot], str(session._definitions[slot].model), displacement)


func _drive(rig: Node, model: String, displacement: Vector2) -> Dictionary:
	var action: Dictionary = rig._action
	var move: Vector2 = action.get("move",Vector2.ZERO)
	if Catalog.Tracked.has_model(model):
		# Only the tracked rig's impulse omits unrelated forces. Braking and
		# passive rolling can produce traction opposite to the requested drive.
		var impulse: Vector2 = rig._last_impulse
		var heading: Vector2 = rig._transforms[0].x
		if move.y > 0.0 or rig._vehicle.brake_latched or impulse.dot(heading) * move.x <= 0.0:
			impulse = Vector2.ZERO
		return _credit("tracks", "Drive A/D with grip", move.x, impulse, displacement)
	if StringName(model) in Catalog.Boats.IDS:
		var prop: Dictionary = rig._boat_state
		var force := Vector2.ZERO
		if prop.get("valid",false) and float(prop.wetness) > 0.0 and float(prop.throttle) * -move.y > 0.0:
			force = prop.force # Excludes equipment kicks and steering.
		return _credit("propeller", "Hold W/S in water", -move.y, force, displacement)
	if Catalog.PixelFlyers.has_model(model):
		var flight: Dictionary = rig._flight_forces
		var demand := float(action.get("pixelflyers",{}).get("thrust",0.0))
		var thrust := Vector2.ZERO
		if flight.get("valid",false) and flight.powered and float(flight.throttle) * demand > 0.0:
			thrust = flight.thrust # Excludes lift, trim, assistance and gravity.
		return _credit("engine", "Hold W for thrust", demand, thrust, displacement)
	_clear_run()
	return _wait("Driver has no measured drive")


func _credit(channel: String, hint: String, demand: float, drive: Vector2, displacement: Vector2) -> Dictionary:
	var projected := displacement.dot(drive.normalized())
	if not is_finite(demand) or is_zero_approx(demand) or not drive.is_finite() \
			or drive.is_zero_approx() or not is_finite(projected) or projected <= 0.0:
		_clear_run()
		return _wait(hint)
	if signf(demand) != _sign: _clear_run()
	_sign = signf(demand)
	_steps += 1
	_travel += projected
	var ready := _steps >= MIN_STEPS and _travel >= MIN_TRAVEL
	return {"accepted":ready, "hint":"Under power" if ready else "Keep driving",
		"channel":channel, "first_step":_last - _steps + 1, "step":_last,
		"steps":_steps, "projected_cells":_travel, "command":demand,
		"drive":drive, "displacement":displacement}
