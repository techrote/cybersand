extends "res://backend_probe_base.gd"

const DT := 1.0 / 60.0
var semantic_steps := 0

func step(dt: float) -> int:
	semantic_steps += 1
	return super.step(dt)

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("Pass one retained result path")
		quit(2)
		return
	config = {"friction":0.0,"restitution":0.0,"can_sleep":false}
	var rows: Array = []
	for mode: String in ["dynamic_equal", "dynamic_heavy"]:
		for fraction: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
			for target_vx: float in [-15000.0, 0.0, 15000.0]:
				for offset: float in [0.0, 100.0]:
					for translation: float in [0.0, 10000.0]:
						for warmup: bool in [false, true]:
							rows.append(specimen(mode, fraction, target_vx, offset, translation, warmup, false, 30000.0, "ordinary"))
	rows.append(specimen("dynamic_equal", 0.5, 0.0, 0.0, 0.0, false, true, 30000.0, "ordinary"))
	rows.append(specimen("dynamic_equal", 0.5, 0.0, 100.0, 0.0, false, true, 30000.0, "ordinary"))
	# A slowly descending target ends on the fast mover's path only after it
	# has passed. The conservative interval certificate below proves no hit.
	for mode: String in ["dynamic_equal", "dynamic_heavy"]:
		for fraction: float in [0.05, 0.1, 0.2]:
			for target_vy: float in [-60.0, -360.0, -600.0]:
				for target_y: float in [85.1, 85.5, 86.0, 86.5, 87.0, 88.0, 90.0]:
					var latest := (500.0 * fraction + 7.0) / 30000.0
					if target_y + target_vy * latest > 85.001:
						var offset := target_y + target_vy * DT * fraction
						rows.append(specimen(mode, fraction, 0.0, offset, 0.0, false, false, target_vy, "endpoint_miss"))
	for variant: String in ["gravity", "force_a", "force_b", "damping_a", "damping_b", "rotation_a", "rotation_b", "exception", "joint", "one_way", "collision_layer", "collision_mask", "disabled_target", "disabled_mover", "multi_colliders"]:
		for offset: float in [0.0, 100.0]:
			for warmup: bool in [false, true]:
				rows.append(specimen("dynamic_equal", 0.5, 0.0, offset, 0.0, warmup, false, 30000.0, variant))
	for warmup: bool in [false, true]:
		rows.append(specimen("dynamic_equal", 0.5, 0.0, 0.0, 0.0, warmup, false, 30000.0, "coupled_force"))
		rows.append(specimen("dynamic_equal", 0.5, 0.0, 120.0, 0.0, warmup, false, 30000.0, "multi_colliders"))
	rows.append(specimen("dynamic_equal", 0.5, 0.0, 0.0, 0.0, false, true, 0.0, "both_bullet_positive"))
	for shape_name: String in ["circle", "box", "mutated_circle"]:
		for half_width: float in [0.5, 2.0]:
			for translation: float in [0.0, 10000.0]:
				for warmup: bool in [false, true]:
					rows.append(thin_wall(shape_name, half_width, translation, warmup))
	var result := {"schema":"rapier-ccd-completion-addon/v1", "rows":rows,
		"failures":failures,"engine":Engine.get_version_info(),
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"thread_environment":OS.get_environment("GODOT_RAPIER_NUM_THREADS"),
		"semantic_steps":semantic_steps,"world_lifetimes":rows.size(),
		"fixture_sha256":FileAccess.get_sha256("res://ccd_completion_probe.gd")}
	var file := FileAccess.open(arguments[0], FileAccess.WRITE)
	if file == null:
		push_error("Cannot retain actual-addon receipt")
		quit(2)
		return
	file.store_string(JSON.stringify(result))
	file.close()
	quit(0 if failures.is_empty() else 1)

func _pose(rid: RID, position: Vector2) -> void:
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, position))

func _velocity(rid: RID, velocity: Vector2) -> void:
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, velocity)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)

func specimen(mode: String, fraction: float, target_vx: float, offset: float, translation: float, warmup: bool, target_bullet: bool, target_vy: float, variant: String) -> Dictionary:
	var first_step := semantic_steps
	make_space(0.0)
	var av := Vector2(60.0 if variant == "both_bullet_positive" else 30000.0, 0.0)
	var bv := Vector2.ZERO if variant == "both_bullet_positive" else Vector2(target_vx, target_vy)
	var ap := Vector2(-500.0 + translation, 0.0)
	var bp := Vector2(ap.x + (av.x - bv.x) * DT * fraction, -bv.y * DT * fraction + offset)
	if variant == "both_bullet_positive":
		bp = ap + Vector2(8.0, 0.0)
	var mass := 1.0 if mode == "dynamic_equal" else 1000000.0
	var ball := circle(5.0)
	var wall := rectangle(Vector2(2.0, 80.0))
	var a := body(ball, ap)
	if variant == "multi_colliders":
		PhysicsServer2D.body_add_shape(a, ball, Transform2D(0.0, Vector2(0.0, 12.0)))
		PhysicsServer2D.body_add_shape(a, ball, Transform2D(0.0, Vector2(0.0, -12.0)))
	var b := body(wall, bp, true, mass)
	var free := body(ball, ap + Vector2(0.0, 100000.0))
	PhysicsServer2D.body_set_collision_layer(free, 0)
	PhysicsServer2D.body_set_collision_mask(free, 0)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(a, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	if target_bullet:
		PhysicsServer2D.body_set_continuous_collision_detection_mode(b, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	_velocity(a, av)
	_velocity(b, bv)
	_velocity(free, av)
	if warmup:
		_pose(a, ap - Vector2(100000.0, 0.0))
		_pose(b, bp + Vector2(100000.0, 0.0))
		step(DT)
		_pose(a, ap)
		_pose(b, bp)
		_pose(free, ap + Vector2(0.0, 100000.0))
		_velocity(a, av)
		_velocity(b, bv)
		_velocity(free, av)
	var auxiliary := RID()
	match variant:
		"gravity": PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 980.0)
		"force_a": PhysicsServer2D.body_set_constant_force(a, Vector2(20000.0, 10000.0))
		"force_b": PhysicsServer2D.body_set_constant_force(b, Vector2(20000.0, 10000.0))
		"damping_a": PhysicsServer2D.body_set_param(a, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 3.0)
		"damping_b": PhysicsServer2D.body_set_param(b, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 3.0)
		"rotation_a": PhysicsServer2D.body_set_state(a, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.2)
		"rotation_b": PhysicsServer2D.body_set_state(b, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.2)
		"exception": PhysicsServer2D.body_add_collision_exception(a, b)
		"collision_layer":
			PhysicsServer2D.body_set_collision_layer(a, 0)
			PhysicsServer2D.body_set_collision_layer(b, 0)
		"collision_mask":
			PhysicsServer2D.body_set_collision_mask(a, 0)
			PhysicsServer2D.body_set_collision_mask(b, 0)
		"disabled_target": PhysicsServer2D.body_set_shape_disabled(b, 0, true)
		"disabled_mover": PhysicsServer2D.body_set_shape_disabled(a, 0, true)
		"coupled_force":
			auxiliary = body(ball, Vector2(0.0, 10000.0), true, 2.0)
			PhysicsServer2D.body_set_collision_layer(auxiliary, 0)
			PhysicsServer2D.body_set_collision_mask(auxiliary, 0)
			PhysicsServer2D.body_set_constant_force(auxiliary, Vector2(0.0, 1000.0))
		"one_way":
			# Reattachment authors the actual collider's MODIFY_SOLVER_CONTACTS
			# hook. The separate late-mutation issue is retained in the evidence.
			PhysicsServer2D.body_set_space(b, RID())
			PhysicsServer2D.body_set_shape_as_one_way_collision(b, 0, true, 1.0)
			PhysicsServer2D.body_set_space(b, space)
			_velocity(b, bv)
		"joint":
			var joint := PhysicsServer2D.joint_create()
			PhysicsServer2D.joint_make_pin(joint, (ap + bp) * 0.5, a, b)
			resources.append(joint)
	var before: Array = [state_of(a), state_of(b), state_of(free)]
	var auxiliary_before: Array = state_of(auxiliary) if auxiliary.is_valid() else []
	var mass_before: Array = [mass_sample(a), mass_sample(b)]
	var trajectory: Array = []
	for index in range(8):
		step(DT)
		trajectory.append({"step":index,"a":state_of(a),"b":state_of(b),"free":state_of(free),
			"auxiliary":state_of(auxiliary) if auxiliary.is_valid() else [],
			"auxiliary_energy":float(ClassDB.class_call_static(SERVER, &"body_get_kinetic_energy", auxiliary)) if auxiliary.is_valid() else 0.0,
			"a_contact":contact_of(a),"b_contact":contact_of(b),
			"energy":float(ClassDB.class_call_static(SERVER, &"body_get_kinetic_energy", a)) + float(ClassDB.class_call_static(SERVER, &"body_get_kinetic_energy", b))})
	cleanup()
	return {"id":"%s-%s-%s-%s-%s-%s-%s-%s-%s" % [mode, fraction, target_vx, offset, translation, warmup, target_bullet, target_vy, variant],
		"mode":mode,"fraction":fraction,"target_vx":target_vx,"offset":offset,"translation":translation,
		"warmup":warmup,"target_bullet":target_bullet,"target_vy":target_vy,"variant":variant,"kind":"relative",
		"required":(not target_bullet and variant in ["ordinary", "endpoint_miss", "multi_colliders", "coupled_force"]) or variant == "both_bullet_positive",
		"preserve_selected":variant not in ["ordinary", "endpoint_miss", "multi_colliders", "coupled_force"] or target_bullet,
		"auxiliary_before":auxiliary_before,
		"before":before,"mass_before":mass_before,"trajectory":trajectory,
		"manual_steps":semantic_steps - first_step,"retired_resources":resources.size(),"retired_space":not space.is_valid()}

func thin_wall(shape_name: String, half_width: float, translation: float, warmup: bool) -> Dictionary:
	var first_step := semantic_steps
	make_space(0.0)
	var extent := 5.0 if shape_name == "box" else 1.0
	var moving_shape := rectangle(Vector2(5.0, 5.0)) if shape_name == "box" else circle(2.0 if shape_name == "mutated_circle" else 1.0)
	var wall_shape := rectangle(Vector2(half_width, 40.0))
	var ap := Vector2(16.0 + translation, 32.0)
	var bp := Vector2(128.0 + translation, 32.0)
	var a := body(moving_shape, ap)
	var b := body(wall_shape, bp, false)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(a, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	if warmup:
		_pose(a, ap - Vector2(100000.0, 0.0))
		step(DT)
		_pose(a, ap)
	if shape_name == "mutated_circle":
		PhysicsServer2D.shape_set_data(moving_shape, 1.0)
	_velocity(a, Vector2(12000.0, 0.0))
	var before: Array = [state_of(a), state_of(b)]
	var trajectory: Array = []
	for index in range(12):
		step(DT)
		trajectory.append({"step":index,"a":state_of(a),"b":state_of(b),"a_contact":contact_of(a),
			"energy":float(ClassDB.class_call_static(SERVER, &"body_get_kinetic_energy", a))})
	cleanup()
	return {"id":"thin-%s-%s-%s-%s" % [shape_name, half_width, translation, warmup],
		"kind":"thin","variant":shape_name,"half_width":half_width,"extent":extent,"translation":translation,
		"warmup":warmup,"required":true,"preserve_selected":false,"before":before,"trajectory":trajectory,
		"manual_steps":semantic_steps - first_step,"retired_resources":resources.size(),"retired_space":not space.is_valid()}
