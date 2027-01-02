extends SceneTree
# Actual public RID calls. No warmup/pulse workaround for explicit publication cases.
const SERVER := &"RapierPhysicsServer2D"
const DT := 1.0 / 60.0
var rows: Array = []
var failures: Array = []
func _init() -> void:
	call_deferred("_run")
func check(id: String, actual: float, expected: float, eps: float = 0.0001) -> void:
	var passed := is_finite(actual) and absf(actual-expected)<=eps
	rows.append({"id":id,"actual":actual,"expected":expected,"epsilon":eps,"ok":passed})
	if not passed:
		failures.append(id)
func step(space: RID) -> void:
	ClassDB.class_call_static(SERVER,&"space_step",space,DT)
	ClassDB.class_call_static(SERVER,&"space_flush_queries",space)
func configure(body: RID, mass: float, inertia: float, com: Vector2) -> void:
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_MASS,mass)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_INERTIA,inertia)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS,com)
func reset_velocity(body: RID) -> void:
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2.ZERO)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.0)
func velocity(body: RID) -> Vector2:
	return PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
func omega(body: RID) -> float:
	return PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
func inv_inertia(body: RID) -> float:
	return PhysicsServer2D.body_get_direct_state(body).inverse_inertia
func make_body(shape: RID) -> RID:
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body,PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_collision_layer(body,0)
	PhysicsServer2D.body_set_collision_mask(body,0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE,PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE,PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP,0.0)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	PhysicsServer2D.body_add_shape(body,shape)
	return body
func _run() -> void:
	if not ClassDB.class_exists(SERVER):
		quit(2)
		return
	var space := PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape,Vector2(4,6))
	var body := make_body(shape)
	configure(body,2.0,200.0,Vector2.ZERO)
	PhysicsServer2D.body_set_space(body,space)
	check("attach_inverse_inertia",inv_inertia(body),0.005)
	PhysicsServer2D.body_apply_impulse(body,Vector2(0,2),Vector2(3,0))
	check("first_impulse_linear",velocity(body).y,1.0)
	check("first_impulse_angular",omega(body),0.03)
	step(space)
	reset_velocity(body)
	configure(body,10.0,1000.0,Vector2(2,0))
	check("mutated_inverse_inertia",inv_inertia(body),0.001)
	PhysicsServer2D.body_apply_impulse(body,Vector2(0,2),Vector2(3,0))
	check("mutated_impulse_linear",velocity(body).y,0.2)
	check("mutated_impulse_angular",omega(body),0.002)
	reset_velocity(body)
	PhysicsServer2D.body_apply_central_impulse(body,Vector2(20,0))
	PhysicsServer2D.body_apply_torque_impulse(body,10.0)
	check("central_impulse",velocity(body).x,2.0)
	check("torque_impulse",omega(body),0.01)
	reset_velocity(body)
	# Repeated parameter changes must not replay or lose previously admitted impulses.
	configure(body,5.0,500.0,Vector2.ZERO)
	PhysicsServer2D.body_apply_central_impulse(body,Vector2(5,0))
	configure(body,10.0,1000.0,Vector2.ZERO)
	PhysicsServer2D.body_apply_central_impulse(body,Vector2(10,0))
	check("two_mass_generations",velocity(body).x,2.0)
	step(space)
	check("no_replayed_impulse",velocity(body).x,2.0)
	PhysicsServer2D.free_rid(body)
	var detached := make_body(shape)
	configure(detached,4.0,200.0,Vector2.ZERO)
	PhysicsServer2D.body_apply_central_impulse(detached,Vector2(8,0))
	PhysicsServer2D.body_apply_torque_impulse(detached,4.0)
	PhysicsServer2D.body_set_space(detached,space)
	check("detached_linear_once",velocity(detached).x,2.0)
	check("detached_angular_once",omega(detached),0.02)
	step(space)
	check("detached_linear_after_step",velocity(detached).x,2.0)
	check("detached_angular_after_step",omega(detached),0.02)
	PhysicsServer2D.free_rid(detached)
	# Automatic geometry-derived inertia stays on the existing queue. This case
	# checks queued detached input forces publication before consumption.
	var automatic := make_body(shape)
	PhysicsServer2D.body_set_param(automatic,PhysicsServer2D.BODY_PARAM_MASS,3.0)
	PhysicsServer2D.body_apply_central_impulse(automatic,Vector2(6,0))
	PhysicsServer2D.body_set_space(automatic,space)
	check("automatic_detached_linear",velocity(automatic).x,2.0)
	step(space)
	check("automatic_no_replay",velocity(automatic).x,2.0)
	PhysicsServer2D.free_rid(automatic)
	PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)
	print("MIGRATION_MASS_BOUNDARY ",JSON.stringify({"schema":1,"ok":failures.is_empty(),"checks":rows,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
