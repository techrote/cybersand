extends SceneTree

# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: what the selected Rapier backend
# actually does with a persistent constant force and torque, under the same
# manual segmented stepping the material owner uses. No ObjectShard code runs.
#  1. free body: delta-v and delta-omega per interval for 1/4/8 segments;
#  2. resting body: does a constant downward force prevent sleep, and does
#     re-setting an unchanged value wake it;
#  3. a sleeping body under constant force: is the force applied while asleep;
#  4. a lever on a pivot: does a constant torque tip it as expected.

const SERVER: StringName = &"RapierPhysicsServer2D"
var checks: int = 0
var failures: Array[String] = []
var rows: Dictionary = {}


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _initialize() -> void:
	run.call_deferred()


func _space() -> RID:
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 60.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, Vector2.DOWN)
	return space


func _box(space: RID, mode: int, position: Vector2, half: Vector2, mass: float) -> RID:
	var body: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, mode)
	PhysicsServer2D.body_set_space(body, space)
	var shape: RID = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, half)
	PhysicsServer2D.body_add_shape(body, shape)
	if mode == PhysicsServer2D.BODY_MODE_RIGID:
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_MASS, mass)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, position))
	return body


func _step(space: RID, segments: int, intervals: int = 1) -> void:
	for interval: int in range(intervals):
		for s: int in range(segments):
			ClassDB.class_call_static(SERVER, &"space_step", space, 1.0 / 60.0 / float(segments))
			ClassDB.class_call_static(SERVER, &"space_flush_queries", space)


func _free_body(segments: int) -> Dictionary:
	var space: RID = _space()
	var body: RID = _box(space, PhysicsServer2D.BODY_MODE_RIGID, Vector2(0, 0), Vector2(4, 1.5), 24.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
	var inertia: float = float(PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_INERTIA))
	PhysicsServer2D.body_set_constant_force(body, Vector2(0, 600.0))
	PhysicsServer2D.body_set_constant_torque(body, 1200.0)
	_step(space, segments)
	# Rapier derives inertia from the shape; it is readable after the first step.
	inertia = 24.0 * (8.0 * 8.0 + 3.0 * 3.0) / 12.0
	var v: Vector2 = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var w: float = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var row: Dictionary = {"segments":segments,"dv":v.y,"expected_dv":600.0 / 24.0 / 60.0,
		"dw":w,"expected_dw":1200.0 / inertia / 60.0,"inertia":inertia}
	check(absf(v.y - row.expected_dv) <= 0.01 * row.expected_dv, "free body: constant force integrates actual segment time (%d)" % segments)
	check(absf(w - row.expected_dw) <= 0.01 * absf(row.expected_dw), "free body: constant torque integrates actual segment time (%d)" % segments)
	PhysicsServer2D.free_rid(body)
	PhysicsServer2D.free_rid(space)
	return row


func _resting() -> Dictionary:
	var space: RID = _space()
	var floor_body: RID = _box(space, PhysicsServer2D.BODY_MODE_STATIC, Vector2(0, 10), Vector2(40, 2), 1.0)
	var body: RID = _box(space, PhysicsServer2D.BODY_MODE_RIGID, Vector2(0, 6.5), Vector2(4, 1.5), 24.0)
	_step(space, 4, 240)
	var row: Dictionary = {"natural_sleep":bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))}
	PhysicsServer2D.body_set_constant_force(body, Vector2(0, 600.0))
	row["sleep_after_set"] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	_step(space, 4, 240)
	row["sleep_under_force"] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	var before: Vector2 = (PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM) as Transform2D).origin
	PhysicsServer2D.body_set_constant_force(body, Vector2(0, 600.0))
	row["sleep_after_same_value"] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	_step(space, 4, 1)
	row["sleep_one_interval_after_same_value"] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	PhysicsServer2D.body_set_constant_force(body, Vector2(0, 900.0))
	row["sleep_after_new_value"] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	_step(space, 4, 240)
	var after: Vector2 = (PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM) as Transform2D).origin
	row["sleep_settled_again"] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	row["drift"] = (after - before).length()
	# Remove the floor: does the asleep body fall with gravity plus held force?
	PhysicsServer2D.free_rid(floor_body)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	_step(space, 4, 1)
	var v: Vector2 = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	row["fall_dv"] = v.y
	row["fall_expected_dv"] = (60.0 + 900.0 / 24.0) / 60.0
	check(row.natural_sleep, "resting body sleeps naturally")
	check(row.sleep_settled_again, "a resting body sleeps under a held constant force")
	check(row.drift < 0.05, "held force causes no resting drift")
	check(absf(row.fall_dv - row.fall_expected_dv) <= 0.02 * row.fall_expected_dv, "held force acts at once when support is lost")
	PhysicsServer2D.free_rid(body)
	PhysicsServer2D.free_rid(space)
	return row


func _lever(torque: float) -> Dictionary:
	var space: RID = _space()
	var pivot: RID = _box(space, PhysicsServer2D.BODY_MODE_STATIC, Vector2(0, 5), Vector2(1, 2), 1.0)
	var lever: RID = _box(space, PhysicsServer2D.BODY_MODE_RIGID, Vector2(0, 1.5), Vector2(32, 1.5), 192.0)
	_step(space, 4, 2)
	PhysicsServer2D.body_set_constant_torque(lever, torque)
	_step(space, 4, 30)
	var transform: Transform2D = PhysicsServer2D.body_get_state(lever, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var row: Dictionary = {"torque":torque,"rotation_after_half_second":transform.get_rotation(),
		"inertia":float(PhysicsServer2D.body_get_param(lever, PhysicsServer2D.BODY_PARAM_INERTIA))}
	PhysicsServer2D.free_rid(lever)
	PhysicsServer2D.free_rid(pivot)
	PhysicsServer2D.free_rid(space)
	return row


func run() -> void:
	rows["backend"] = PhysicsServer2D.get_class()
	rows["free"] = [_free_body(1), _free_body(4), _free_body(8)]
	rows["resting"] = _resting()
	rows["lever"] = [_lever(20000.0), _lever(-20000.0), _lever(0.0)]
	check(float(rows.lever[0].rotation_after_half_second) > 0.02 and float(rows.lever[1].rotation_after_half_second) < -0.02,
		"constant torque tips a pivoted lever in its own sign")
	print("RAPIER_CONSTANT_LOAD ", JSON.stringify({"checks":checks,"failures":failures,"ok":failures.is_empty(),"rows":rows}))
	quit(0 if failures.is_empty() else 1)
