extends RefCounted

# Additive preflight: combine the three existing #886 force translators at
# ONE prepared completed frontier. This is not a second owner or a vehicle
# framework. The caller must deliver once through MechanicalConsumerAdapter.
const Forces = preload("res://scripts/mechanical_environmental_forces.gd")
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")

static func compose(sample: Dictionary, marine: Dictionary, tracked: Dictionary, aerial: Dictionary) -> Dictionary:
	if not sample.get("ok", false) or not sample.get("bodies") is Dictionary:
		return Commands.fail("mixed_sample")
	# The selected aircraft law retains its original 1/600..1/20-second domain.
	# An owner can admit sixteen segments while this mixed consumer cannot.
	# Refuse the entire value batch before translating or queueing any force.
	if not Commands.number(sample.get("segment_delta"), 1.0 / 600.0, 1.0 / 20.0):
		return Commands.fail("mixed_segment_delta")
	var ids: Array[int] = []
	for request: Dictionary in [marine, tracked, aerial]:
		var id: Variant = request.get("id")
		if typeof(id) != TYPE_INT or not sample.bodies.has(id) or ids.has(id):
			return Commands.fail("mixed_vehicle_identity")
		ids.append(id)
	if not marine.get("controller") is Dictionary or not Commands.vector(marine.get("mount")) \
		or not Commands.vector(marine.get("gravity")) or not tracked.get("contacts") is Array \
		or not tracked.get("ratings") is Dictionary or not Commands.number(tracked.get("belt"), -1000.0, 1000.0) \
		or not aerial.get("model") is Dictionary:
		return Commands.fail("mixed_request")
	var boat: Dictionary = Forces.boat(sample, ids[0], marine.controller, marine.mount, marine.gravity)
	var tracks: Dictionary = Forces.virtual_contacts(sample, ids[1], tracked.contacts, tracked.ratings, float(tracked.belt))
	var flight: Dictionary = Forces.flight(sample, ids[2], aerial.model)
	for plan: Dictionary in [boat, tracks, flight]:
		if not plan.get("ok", false):
			return plan
	var intents: Array = []
	for plan: Dictionary in [boat, tracks, flight]:
		intents.append_array(plan.intents)
	# Validate total capacity and transformed commands before handing the single
	# batch back to the live adapter. The adapter re-authenticates the frontier.
	var checked: Dictionary = Commands.build(sample.snapshot, sample.status, sample.configuration, intents)
	if not checked.get("ok", false):
		return checked
	return {"ok": true, "intents": intents, "marine": boat, "tracked": tracks, "aerial": flight,
		"body_ids": ids, "segment_delta": float(sample.segment_delta), "command_count": checked.command_count,
		"scope": "one shared prepared mechanical frontier; no native material ownership or advancement"}
