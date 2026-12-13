extends SceneTree

# Diagnostic reduction of the machinery projectile observation failure. This
# never changes the acceptance fixture's original contact oracle or thresholds.
# Compare translated identical pairs, direct reads and integration callbacks.
const Context = preload("res://qualification/rapier_adversarial/lab_context.gd")
var _options: Dictionary = {}
var _callback_rows: Dictionary = {}


func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--") and argument.contains("="):
			var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
			_options[parts[0]] = parts[1]
	call_deferred("_run")


func _callback(state: PhysicsDirectBodyState2D, id: String) -> void:
	var row: Dictionary = _callback_rows[id]
	var contacts: int = state.get_contact_count()
	row.calls += 1
	row.sum_contacts += contacts
	row.max_contacts = maxi(int(row.max_contacts), contacts)
	if contacts > 0 and row.first_contact.is_empty():
		row.first_contact = {"callback": row.calls, "contacts": contacts,
			"position": state.transform.origin, "velocity": state.linear_velocity}


func _run() -> void:
	var bodies: int = int(_options.get("bodies", "4"))
	var ccd: bool = str(_options.get("ccd", "true")) == "true"
	var callbacks: bool = str(_options.get("callbacks", "true")) == "true"
	var origin_x: float = float(_options.get("origin", "64"))
	var output: String = str(_options.get("receipt", ""))
	if bodies < 2 or bodies > 256 or bodies % 2 != 0 or output.is_empty():
		push_error("Contact diagnostic requires an even 2..256 body count and an absolute receipt path")
		quit(2)
		return
	ProjectSettings.set_setting("physics/2d/default_gravity", 156.0)
	ProjectSettings.set_setting("physics/2d/default_linear_damp", 0.0)
	ProjectSettings.set_setting("physics/2d/default_angular_damp", 0.0)
	var lab = Context.new()
	lab.setup(self, {"capacity": bodies, "adapter": "direct"})
	if not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Real Rapier backend required")
		lab.teardown()
		quit(2)
		return
	var pairs: Array[Dictionary] = []
	var direct_rows: Dictionary = {}
	for index: int in range(floori(float(bodies) / 2.0)):
		var target: String = "target_%04d" % index
		var projectile: String = "projectile_%04d" % index
		var x: float = origin_x + float(index) * 160.0
		lab.check(lab.add_body(target, {"position": Vector2(x, 50), "mass": 4.0,
			"gravity_scale": 0.0, "ccd": ccd,
			"shapes": [{"kind": "box", "size": Vector2(12, 12)}]}), "probe_body_created")
		lab.check(lab.add_body(projectile, {"position": Vector2(x - 45, 50), "mass": 0.25,
			"gravity_scale": 0.0, "ccd": ccd, "velocity": Vector2(180, 0),
			"shapes": [{"kind": "circle", "radius": 1.0}]}), "probe_body_created")
		pairs.append({"target": target, "projectile": projectile, "initial_target_x": x,
			"first_momentum_response": {}, "max_momentum_error": 0.0})
	for id: String in lab.body_ids():
		_callback_rows[id] = {"calls": 0, "sum_contacts": 0, "max_contacts": 0, "first_contact": {}}
		direct_rows[id] = {"sum_contacts": 0, "max_contacts": 0, "context_sum_contacts": 0,
			"immediate_context_mismatches": 0, "first_contact": {}}
		if callbacks:
			PhysicsServer2D.body_set_force_integration_callback(lab._bodies[id].get_rid(), _callback.bind(id))
	for tick: int in range(120):
		lab.advance()
		for id: String in lab.body_ids():
			var rid: RID = lab._bodies[id].get_rid()
			var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
			var count: int = direct.get_contact_count()
			var state: Dictionary = lab.state(id)
			var row: Dictionary = direct_rows[id]
			row.sum_contacts += count
			row.context_sum_contacts += int(state.contacts)
			row.max_contacts = maxi(int(row.max_contacts), count)
			row.immediate_context_mismatches += int(count != int(state.contacts))
			if count > 0 and row.first_contact.is_empty():
				row.first_contact = {"tick": tick, "contacts": count,
					"position": state.position, "velocity": state.velocity}
		for pair: Dictionary in pairs:
			var target: Dictionary = lab.state(str(pair.target))
			var projectile: Dictionary = lab.state(str(pair.projectile))
			var momentum: Vector2 = Vector2(target.velocity) * float(target.mass) \
				+ Vector2(projectile.velocity) * float(projectile.mass)
			pair.max_momentum_error = maxf(float(pair.max_momentum_error), momentum.distance_to(Vector2(45, 0)))
			if float(target.velocity.x) > 0.05 and pair.first_momentum_response.is_empty():
				pair.first_momentum_response = {"tick": tick, "target_position": target.position,
					"projectile_position": projectile.position, "target_velocity": target.velocity,
					"projectile_velocity": projectile.velocity, "target_contacts": target.contacts,
					"projectile_contacts": projectile.contacts, "momentum": momentum}
	var record: Dictionary = {"schema": "cybersand.rapier-adversarial.machinery-contact-probe.v1",
		"scope": "observer diagnostic only; does not replace fixture qualification",
		"bodies": bodies, "steps": 120, "ccd": ccd, "integration_callbacks": callbacks,
		"origin_x": origin_x, "godot_version": Engine.get_version_info(),
		"direct_readback": direct_rows, "integration_callback_readback": _callback_rows,
		"pairs": pairs, "checks": lab.checks}
	lab.teardown()
	var handle: FileAccess = FileAccess.open(output, FileAccess.WRITE)
	if handle == null:
		push_error("Cannot write contact diagnostic: " + output)
		quit(2)
		return
	handle.store_string(JSON.stringify(lab._json_value(record), "  ") + "\n")
	handle.close()
	print("MACHINERY_CONTACT_PROBE ", JSON.stringify({"receipt": output, "bodies": bodies,
		"ccd": ccd, "callbacks": callbacks, "origin_x": origin_x}))
	quit(0)
