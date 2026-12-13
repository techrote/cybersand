extends SceneTree

const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const SIZE := Vector2(9, 9)
var checks: int = 0
var failures: Array[String] = []
var cases: Array[Dictionary] = []

class Rig extends RefCounted:
	var body: RigidBody2D
	var rectangles: Array = [{"center":Vector2.ZERO, "size":Vector2(9, 9)}]
	var body_rows: Array = []
	var on_bodies: Callable
	var on_rectangles: Callable
	func bodies() -> Array:
		if on_bodies.is_valid(): on_bodies.call()
		return body_rows if not body_rows.is_empty() else [body]
	func collision_rects(_part: int) -> Array:
		if on_rectangles.is_valid(): on_rectangles.call()
		return rectangles

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("NATIVE_ROSTER: " + label)
	return value

func retained(bridge: RefCounted) -> Dictionary:
	return {"members":bridge._members.duplicate(true), "rects":bridge._rects.duplicate(true),
		"geometry":bridge._geometry.duplicate(), "offsets":bridge._actor_body_offsets.duplicate(),
		"counts":bridge._actor_body_counts.duplicate(), "ids":bridge._actor_instance_ids.duplicate(),
		"history":bridge._history.duplicate(true), "accepted":bridge._accepted_samples.duplicate(),
		"session":bridge._session, "epoch":bridge._epoch, "response":bridge._response,
		"serial":bridge._serial, "lease":bridge.generation(), "steps":bridge.manual_step_count()}

func specimen(treatment: String, owned: bool) -> void:
	var label := treatment + "/owned" + str(owned)
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var bodies: Array[RigidBody2D] = []
	var rigs: Array = []
	var definitions: Array = []
	for index: int in range(2):
		var body := RigidBody2D.new()
		body.position = Vector2(50.5 + index * 40, 50.5)
		body.mass = 2.0
		body.inertia = 27.0
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.gravity_scale = 0.0
		body.can_sleep = false
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		var shape := RectangleShape2D.new()
		shape.size = SIZE
		var collision := CollisionShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		view.add_child(body)
		bodies.append(body)
		var rig := Rig.new()
		rig.body = body
		rigs.append(rig)
		definitions.append({"instance_id":73 + index,
			"workbench_options":{"response":"LA-SELECTIVE", "budget":20.0}})
	var bridge: RefCounted = Bridge.new()
	var drives: Array[bool] = [false, false]
	bridge.production_owned_requested = owned
	check(bridge.initialize(view.world_2d.space, bodies, PackedVector2Array([SIZE, SIZE])) == OK,
		label + ": actual owner initializes")
	var before: Dictionary = retained(bridge)
	var serial_before: int = int(get_meta(Bridge.SESSION_META, 0))
	var retained_rigs: Array = rigs.duplicate()
	var callouts: Dictionary = {"count":0, "nested":-1}
	if treatment == "callout_definition":
		rigs[0].on_bodies = func() -> void:
			callouts.count += 1
			definitions[0].instance_id = 700
	elif treatment == "callout_rigs":
		rigs[0].on_bodies = func() -> void:
			callouts.count += 1
			rigs[1] = rigs[0]
	elif treatment == "callout_bodies":
		rigs[0].body_rows = [bodies[0]]
		rigs[0].on_rectangles = func() -> void:
			callouts.count += 1
			rigs[0].body_rows[0] = bodies[1]
	elif treatment == "callout_reentrant":
		rigs[0].on_bodies = func() -> void:
			callouts.count += 1
			rigs[0].on_bodies = Callable()
			callouts.nested = bridge.configure_instances(definitions, rigs, 1)
	var malformed: Array = definitions.duplicate(true)
	var epoch: int = 1
	match treatment:
		"late_geometry": rigs[1].rectangles = []
		"late_body": rigs[1].body = bodies[0]
		"zero_size": rigs[1].rectangles[0].size = Vector2.ZERO
		"duplicate_id": malformed[1].instance_id = malformed[0].instance_id
		"mixed_response": malformed[1].workbench_options.response = "LA"
		"nonfinite_budget": malformed[1].workbench_options.budget = NAN
		"zero_epoch": epoch = 0
	var refused: int = -1
	if treatment != "retained_values" and not treatment.begins_with("callout_"):
		refused = bridge.configure_instances(malformed, rigs, epoch)
		check(refused == ERR_INVALID_DATA, label + ": malformed complete roster refuses")
		check(retained(bridge) == before and int(get_meta(Bridge.SESSION_META, 0)) == serial_before,
			label + ": refusal preserves every private roster and global session field")
		check(bridge.pack_sample(drives).is_empty(), label + ": refused preparation grants no sample authority")
	rigs[1].body = bodies[1]
	rigs[1].rectangles = [{"center":Vector2.ZERO, "size":SIZE}]
	var retried: int = bridge.configure_instances(definitions, rigs, 1)
	check(retried == OK and bridge._members.size() == 2 and bridge._actor_body_counts.size() == 2,
		label + ": corrected roster can retry without duplicated prefix members")
	if treatment.begins_with("callout_"):
		check(callouts.count > 0, label + ": actual rig callback executes")
		check(bridge._actor_instance_ids == PackedInt64Array([73, 74])
			and int(get_meta(Bridge.SESSION_META, 0)) == serial_before + 1,
			label + ": callback cannot rewrite input identity or consume an extra session")
		if treatment == "callout_reentrant":
			check(callouts.nested == ERR_BUSY, label + ": nested roster admission explicitly refuses")
	if retried == OK and bridge._members.size() == 2:
		# A caller still owns its authoring Array. Admission keeps detached values.
		rigs[1].rectangles[0].center = Vector2(20, 0)
		var sampled: Dictionary = bridge.pack_sample(drives)
		check(not sampled.is_empty() and sampled.bodies.size() == 2 and sampled.states.size() == 34
			and sampled.geometry == PackedFloat64Array([0,0,9,9,0,0,9,9]),
			label + ": authoritative sample retains detached admitted geometry")
		if not sampled.is_empty():
			var native = ClassDB.instantiate(&"CyberNativeCellWorld")
			check(native.diagnostic_reset({"workbench":true,"extent":Vector2i(128,128),"workers":1,
				"displacement":0.0,"boundary":0.19,"contact":0.0,"cap":3.0}), label + ": native World initializes")
			for index: int in range(2):
				check(native.diagnostic_fill_rect(Vector2i(53 + index * 40, 55), Vector2i.ONE, 3, 7),
					label + ": native Water contact authored")
			check(native.prepare_workbench_coupling(sampled.states, sampled.geometry, sampled.bodies,
				sampled.session, sampled.epoch, true), label + ": native admission accepts corrected roster")
			var packet: Dictionary = native.workbench_coupling_results()
			check(bridge.apply_packet(1, packet) == 2, label + ": both corrected members receive actual native response")
			bridge.step()
			check(bridge.manual_step_count() == 1 and bodies.all(func(body: RigidBody2D) -> bool:
				return Vector2(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).length() > 0.001),
				label + ": retry continues through one actual mechanical turn")
	cases.append({"case":label, "refused":refused, "retry":retried,
		"members":bridge._members.size(), "steps":bridge.manual_step_count()})
	for rig: RefCounted in retained_rigs:
		rig.on_bodies = Callable()
		rig.on_rectangles = Callable()
	bridge.shutdown()
	view.free()

func run() -> void:
	for owned: bool in [false, true]:
		for treatment: String in ["late_geometry", "late_body", "zero_size", "duplicate_id",
			"mixed_response", "nonfinite_budget", "zero_epoch", "retained_values",
			"callout_definition", "callout_rigs", "callout_bodies", "callout_reentrant"]:
			specimen(treatment, owned)
	await process_frame
	check((get_meta(Bridge.LEASES_META, {}) as Dictionary).is_empty(), "all refused/retried roster leases retire")
	print("RAPIER_NATIVE_ROSTER_ADMISSION ", JSON.stringify({"ok":failures.is_empty(),
		"checks":checks, "failures":failures, "cases":cases}))
	quit(0 if failures.is_empty() else 1)
