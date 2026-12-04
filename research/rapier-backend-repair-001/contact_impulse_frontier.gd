extends "res://backend_probe_base.gd"

const DT := 1.0 / 60.0

func pair(value: Vector2) -> Array:
	return [value.x, value.y]

func impulses(subject: RID, wall: RID) -> Dictionary:
	return {
		"total": pair(ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", subject)),
		"pair": pair(ClassDB.class_call_static(SERVER, &"bodies_get_contact_impulse", subject, wall)),
		"maximum": ClassDB.class_call_static(SERVER, &"body_get_max_contact_impulse", subject),
		"friction": ClassDB.class_call_static(SERVER, &"body_get_total_friction_impulse", subject)}

func specimen(speed: float, mass: float, reported: int, treatment: String) -> Dictionary:
	config = {"friction":0.0,"restitution":0.0,"can_sleep":false}
	make_space(0.0)
	var wall := body(rectangle(Vector2(0.5, 16.0)), Vector2(128.0, 0.0), false)
	var subject := body(rectangle(Vector2.ONE), Vector2(16.0 if speed > 1000.0 else 125.0, 0.0), true, mass)
	PhysicsServer2D.body_set_max_contacts_reported(subject, reported)
	PhysicsServer2D.body_set_max_contacts_reported(wall, 0)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(subject, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(speed, 0.0))
	if treatment == "missing_wall":
		PhysicsServer2D.body_set_collision_layer(wall, 0)
		PhysicsServer2D.body_set_collision_mask(wall, 0)
	var manager := make_manager()
	var rows: Array = []
	for tick in range(6):
		var before := state_of(subject)
		if treatment != "omit_step":
			ClassDB.class_call_static(SERVER, &"space_step", space, DT)
		var completed := state_of(subject)
		var aggregate_before_flush := impulses(subject, wall)
		ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
		var snapshot_before := export_bytes(manager) if treatment != "omit_step" else PackedByteArray()
		var aggregate_after_flush := impulses(subject, wall)
		var repeated := impulses(subject, wall)
		var contacts: Array = []
		var direct := PhysicsServer2D.body_get_direct_state(subject)
		for index in range(direct.get_contact_count()):
			contacts.append({"impulse":pair(direct.get_contact_impulse(index)),
				"normal":pair(direct.get_contact_local_normal(index)),
				"other_matches_wall":direct.get_contact_collider(index) == wall})
		var snapshot_after := export_bytes(manager) if treatment != "omit_step" else PackedByteArray()
		rows.append({"tick":tick,"before":before,"completed":completed,"after_reads":state_of(subject),
			"delta_momentum":[mass*(completed[3]-before[3]),mass*(completed[4]-before[4])],
			"before_flush":aggregate_before_flush,"after_flush":aggregate_after_flush,"repeat":repeated,
			"contacts":contacts,"snapshot_unchanged":snapshot_before == snapshot_after,
			"snapshot_bytes":snapshot_before.size()})
	manager.get_parent().free()
	cleanup()
	return {"speed":speed,"mass":mass,"reported_contacts":reported,"treatment":treatment,
		"manual_steps":0 if treatment == "omit_step" else 6,"rows":rows,
		"retired_resources":resources.size(),"retired_space":not space.is_valid()}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not ClassDB.class_exists(SERVER):
		push_error("Pass one output path with the selected Rapier addon")
		quit(2)
		return
	var results: Array = []
	for speed in [120.0, 12000.0]:
		for mass in [1.0, 2.0]:
			for reported in [0, 32]:
				results.append(specimen(speed, mass, reported, "normal"))
	for treatment in ["missing_wall", "omit_step"]:
		results.append(specimen(12000.0, 1.0, 32, treatment))
	var result := {"schema":"rapier-contact-impulse-frontier/v1","cases":results,"failures":failures,
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),"godot":Engine.get_version_info()}
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		push_error("Cannot write contact frontier result")
		quit(2)
		return
	file.store_string(JSON.stringify(result))
	file.close()
	print("CONTACT_IMPULSE_FRONTIER ", JSON.stringify({"cases":results.size(),"failures":failures}))
	quit(0 if failures.is_empty() else 1)
