extends RefCounted

# Shared consumer seams, not replacements for vessel/soil/airframe laws.
# Boat and flight adapters consume the original family controller outputs.
# Virtual contact law is the bounded #860 spring/friction calculation expressed
# on one completed owner sample; native terrain still owns material movement.
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
const MAX_CONTACTS: int = 24

static func _body(sample: Dictionary, id: int) -> Dictionary:
	if not sample.get("snapshot") is Dictionary or not sample.get("status") is Dictionary or not sample.get("configuration") is Dictionary:
		return Commands.fail("sample")
	var current: Dictionary = Commands.frame(sample.snapshot, sample.status, sample.configuration)
	if not current.ok:
		return current
	if not current.bodies.has(id) or current.bodies[id].static:
		return Commands.fail("body_identity")
	current["body"] = current.bodies[id]
	return current

static func _close(a: float, b: float) -> bool:
	return absf(a - b) <= 0.0001 + 0.00001 * maxf(absf(a), absf(b))

static func boat(sample: Dictionary, body_id: int, controller: Dictionary,
		propulsor_local: Vector2, world_gravity: Vector2) -> Dictionary:
	var current: Dictionary = _body(sample, body_id)
	if not current.ok:
		return current
	if controller.get("valid", false) != true or not Commands.vector(controller.get("force")) \
		or not Commands.number(controller.get("torque")) or not Commands.number(controller.get("propulsion_torque")) \
		or not Commands.number(controller.get("gravity_multiplier"), 0.0, 4.0) \
		or not Commands.vector(propulsor_local) or not Commands.vector(world_gravity):
		return Commands.fail("boat_controller")
	var body: Dictionary = current.body
	var pose: Transform2D = body.pose
	var offset: Vector2 = pose.basis_xform(propulsor_local)
	var com: Vector2 = pose.basis_xform(Vector2(body.com))
	var moment: float = (offset - com).cross(Vector2(controller.force))
	if not _close(moment, float(controller.propulsion_torque)):
		return Commands.fail("boat_propulsor_origin")
	var gravity_scale: float = 0.0
	for description: Dictionary in sample.configuration.bodies:
		if description.id == body_id:
			gravity_scale = float(description.gravity)
	var gravity_adjustment: Vector2 = world_gravity * float(body.mass) \
		* (float(controller.gravity_multiplier) - gravity_scale)
	var intents: Array[Dictionary] = [
		{"kind": "offset_force", "body_id": body_id, "vector": Vector2(controller.force), "point": offset},
		{"kind": "torque", "body_id": body_id, "torque": float(controller.torque) - moment},
		{"kind": "central_wrench", "body_id": body_id, "vector": gravity_adjustment, "torque": 0.0}]
	return {"ok": true, "reason": "", "intents": intents,
		"propulsor_world": pose.origin + offset, "propulsion_torque": moment,
		"residual_torque": float(controller.torque) - moment,
		"gravity_adjustment": gravity_adjustment,
		"scope": "original vessel control output; native wetness and hydrodynamic reactions remain host-owned"}

static func flight(sample: Dictionary, body_id: int, model: Dictionary) -> Dictionary:
	var current: Dictionary = _body(sample, body_id)
	if not current.ok:
		return current
	if model.get("valid", false) != true or not model.get("forces") is Array \
		or model.forces.size() > 64 or not Commands.number(model.get("control_torque")) \
		or not Commands.number(model.get("total_torque")) or not Commands.vector(model.get("total_force")) \
		or not Commands.vector(model.get("center_of_mass_world_offset")):
		return Commands.fail("flight_model")
	var body: Dictionary = current.body
	var com: Vector2 = Transform2D(body.pose).basis_xform(Vector2(body.com))
	if not com.is_equal_approx(model.center_of_mass_world_offset) \
		or not Commands.number(model.get("mass"), 0.000001) \
		or not Commands.number(model.get("inertia"), 0.000001, 1000000000.0) \
		or not _close(float(model.mass), float(body.mass)) or not _close(float(model.inertia), float(body.inertia)):
		return Commands.fail("flight_property_frontier")
	var intents: Array[Dictionary] = []
	var total_force := Vector2.ZERO
	var moment: float = float(model.control_torque)
	var model_moment: float = float(model.control_torque)
	var model_com: Vector2 = model.center_of_mass_world_offset
	for raw: Variant in model.forces:
		if not raw is Dictionary or not Commands.vector(raw.get("force")) or not Commands.vector(raw.get("offset")):
			return Commands.fail("flight_force")
		var force: Vector2 = raw.force
		var offset: Vector2 = raw.offset
		total_force += force
		moment += (offset - com).cross(force)
		model_moment += (offset - model_com).cross(force)
		intents.append({"kind": "offset_force", "body_id": body_id, "vector": force, "point": offset})
	if not _close(total_force.x, float(model.total_force.x)) \
		or not _close(total_force.y, float(model.total_force.y)) or not _close(model_moment, float(model.total_torque)):
		var refused: Dictionary = Commands.fail("flight_wrench_mismatch")
		refused["computed_force"] = total_force
		refused["computed_torque"] = model_moment
		refused["declared_force"] = model.total_force
		refused["declared_torque"] = model.total_torque
		refused["computed_com"] = com
		refused["declared_com"] = model.center_of_mass_world_offset
		return refused
	# Each distributed force already contributes its COM moment. Only residual
	# control torque is added; using total_torque here would apply it twice.
	intents.append({"kind": "torque", "body_id": body_id, "torque": float(model.control_torque)})
	return {"ok": true, "reason": "", "intents": intents,
		"total_force": total_force, "total_torque": moment,
		# The donor rotates its COM with an angle; the observed float32 rigid
		# basis can differ by rounding. Validate its wrench about its already
		# verified COM, then report the actual captured-basis moment separately.
		# This does not widen the declared-wrench rejection tolerance.
		"model_total_torque": model_moment, "com_roundoff_moment": moment - model_moment,
		"scope": "original cellular flight force output; weather/structure/cargo identities remain host-owned"}

static func virtual_contacts(sample: Dictionary, body_id: int, contacts: Array,
		ratings: Dictionary, belt_speed: float) -> Dictionary:
	var current: Dictionary = _body(sample, body_id)
	if not current.ok:
		return current
	if contacts.size() > MAX_CONTACTS or not Commands.number(belt_speed, -1000.0, 1000.0) \
		or not Commands.keys(ratings, ["spring_stiffness", "spring_damping", "traction_stiffness", "traction", "load_limit"]):
		return Commands.fail("contact_capacity_or_ratings")
	for key: String in ratings:
		if not Commands.number(ratings[key], 0.0, 100000.0):
			return Commands.fail("contact_ratings")
	var body: Dictionary = current.body
	var intents: Array[Dictionary] = []
	var rows: Array[Dictionary] = []
	var external := Vector2.ZERO
	var dynamic_roster: bool = bool(sample.status.get("dynamic_roster", false))
	var contact_keys: Array = ["generation", "step", "point", "normal", "compression", "support", "friction", "support_id", "support_velocity", "bearing_suppressed"]
	if dynamic_roster:
		contact_keys.append("roster_revision")
	for raw: Variant in contacts:
		if not raw is Dictionary or not Commands.keys(raw, contact_keys):
			return Commands.fail("contact_schema")
		var hit: Dictionary = raw
		if hit.generation != current.generation or hit.step != current.step \
			or typeof(hit.generation) != TYPE_INT or typeof(hit.step) != TYPE_INT:
			return Commands.fail("stale_contact")
		# A geometry acknowledgement or logical-ID reuse changes the roster
		# without advancing the solver. A fresh command envelope cannot make
		# an old support observation valid for that successor body or shape.
		if dynamic_roster and (typeof(hit.roster_revision) != TYPE_INT \
				or hit.roster_revision != sample.status.roster_revision):
			return Commands.fail("stale_contact_roster")
		if not Commands.vector(hit.point) or not Commands.vector(hit.normal) \
			or not _close(Vector2(hit.normal).length_squared(), 1.0) \
			or not Commands.vector(hit.support_velocity) or typeof(hit.support_id) != TYPE_INT \
			or hit.support_id < 0 or hit.support_id == body_id or typeof(hit.bearing_suppressed) != TYPE_BOOL \
			or not Commands.number(hit.compression, -4096.0, 4096.0) \
			or not Commands.number(hit.support, 0.0, 1.0) or not Commands.number(hit.friction, 0.0, 2.0):
			return Commands.fail("contact_values")
		if hit.support_id > 0 and not current.bodies.has(hit.support_id):
			return Commands.fail("support_identity")
		var point: Vector2 = hit.point
		var normal: Vector2 = hit.normal
		var support_velocity: Vector2 = hit.support_velocity
		var reciprocal: bool = false
		if hit.support_id > 0:
			var support_body: Dictionary = current.bodies[hit.support_id]
			support_velocity = Commands.point_velocity(support_body, point)
			reciprocal = not support_body.static
		var relative: Vector2 = Commands.point_velocity(body, point) - support_velocity
		var spring: float = float(ratings.spring_stiffness) * float(hit.support) * float(hit.compression)
		var damping: float = -float(ratings.spring_damping) * relative.dot(normal)
		var load: float = 0.0 if hit.bearing_suppressed else clampf(spring + damping, 0.0, float(ratings.load_limit))
		var tangent := Vector2(-normal.y, normal.x)
		if tangent.dot(Transform2D(body.pose).x) < 0.0:
			tangent = -tangent
		var slip: float = belt_speed - relative.dot(tangent)
		var limit: float = float(ratings.traction) * float(hit.friction) * load
		var traction: float = clampf(slip * float(ratings.traction_stiffness), -limit, limit)
		var impulse: Vector2 = (normal * load + tangent * traction) * float(current.segment_delta)
		if impulse != Vector2.ZERO:
			intents.append({"kind": "point_impulse", "body_id": body_id, "vector": impulse, "point": point})
			if reciprocal:
				intents.append({"kind": "point_impulse", "body_id": hit.support_id, "vector": -impulse, "point": point})
			else:
				external -= impulse
		rows.append({"point": point, "normal_load": load, "traction_force": traction,
			"slip_speed": slip, "impulse": impulse, "dynamic_support": reciprocal,
			"support_id": hit.support_id, "external_reaction": Vector2.ZERO if reciprocal else -impulse})
	return {"ok": true, "reason": "", "intents": intents, "contacts": rows,
		"external_impulse": external, "segment_delta": current.segment_delta,
		"scope": "bounded virtual suspension/traction; external native reactions are reported, not fictitious body commands"}
