extends SceneTree
# Candidate/control semantic reconstruction in isolated RID spaces. No opaque snapshots.
const SERVER := &"RapierPhysicsServer2D"
const DT := 1.0 / 60.0
var checks: Array = []
var traces: Array = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, id: String, actual: Variant = null) -> void:
	checks.append({"ok":ok,"id":id,"actual":actual})

func step(space: RID) -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)

func make_space() -> RID:
	var space := PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 0.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_ANGULAR_DAMP, 0.0)
	return space

func rect(space: RID, half: Vector2, mass: float, origin: Vector2, mode: int) -> Dictionary:
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape,half)
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body,mode)
	PhysicsServer2D.body_add_shape(body,shape)
	PhysicsServer2D.body_set_space(body,space)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_MASS,mass)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE,PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE,PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP,0.0)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.0,origin))
	return {"body":body,"shape":shape}

func pose(body: RID) -> Transform2D:
	return PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM)

func snapshot(entry: Dictionary) -> Dictionary:
	var body: RID = entry.body
	return {"pose":pose(body),"velocity":PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"omega":PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"sleep":PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_SLEEPING),
		"mass":PhysicsServer2D.body_get_param(body,PhysicsServer2D.BODY_PARAM_MASS),
		"half":PhysicsServer2D.shape_get_data(entry.shape)}

func apply_state(body: RID, state: Dictionary) -> void:
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM,state.pose)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,state.velocity)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,state.omega)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_SLEEPING,state.sleep)

func projection(state: Dictionary) -> Array:
	var t: Transform2D = state.pose
	var v: Vector2 = state.velocity
	var half: Vector2 = state.half
	return [t.origin.x,t.origin.y,t.x.x,t.x.y,t.y.x,t.y.y,v.x,v.y,state.omega,state.mass,half.x,half.y]

func error(a: Dictionary,b: Dictionary) -> float:
	var left := projection(a)
	var right := projection(b)
	var e := 0.0
	for i in left.size():
		if not is_finite(float(left[i])) or not is_finite(float(right[i])):
			return 1e30
		e = maxf(e,absf(float(left[i])-float(right[i])))
	return e

func free_entry(entry: Dictionary) -> void:
	PhysicsServer2D.free_rid(entry.body)
	PhysicsServer2D.free_rid(entry.shape)

func query_body(space: RID, p: Vector2) -> RID:
	var q := PhysicsRayQueryParameters2D.create(p-Vector2(0,20),p+Vector2(0,20))
	return PhysicsServer2D.space_get_direct_state(space).intersect_ray(q).get("rid",RID())

func reconstruction() -> void:
	var original := make_space()
	var moving := rect(original,Vector2(4,6),2.5,Vector2(100,100),PhysicsServer2D.BODY_MODE_RIGID)
	var resting := rect(original,Vector2(3,5),4.0,Vector2(1000,100),PhysicsServer2D.BODY_MODE_RIGID)
	step(original)
	PhysicsServer2D.body_set_state(moving.body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	PhysicsServer2D.body_set_state(moving.body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(120,36))
	PhysicsServer2D.body_set_state(moving.body,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.2)
	PhysicsServer2D.body_set_state(resting.body,PhysicsServer2D.BODY_STATE_SLEEPING,true)
	for i in 60:
		step(original)
	var captured: Array = [snapshot(moving),snapshot(resting)]
	check(not captured[0].sleep and captured[1].sleep,"captured_mixed_sleep")
	var restored := make_space()
	var clones: Array = []
	for i in captured.size():
		var s: Dictionary = captured[i]
		clones.append(rect(restored,s.half,s.mass,s.pose.origin,PhysicsServer2D.BODY_MODE_RIGID))
	# Initialize solver-side mass/shape registration before applying captured values.
	# This is an explicit setup step, not a purported exact snapshot replay.
	step(restored)
	PhysicsServer2D.body_set_state(clones[0].body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	for i in clones.size():
		apply_state(clones[i].body,captured[i])
		var observed := snapshot(clones[i])
		check(error(captured[i],observed)<=0.0001,"restored_projection_%d"%i,error(captured[i],observed))
		check(captured[i].sleep==observed.sleep,"restored_sleep_%d"%i,observed.sleep)
	var e := 0.0
	var sleep_equal := true
	var still := true
	for t in 120:
		step(original)
		step(restored)
		for i in clones.size():
			var a := snapshot(moving if i==0 else resting)
			var b := snapshot(clones[i])
			e=maxf(e,error(a,b))
			sleep_equal=sleep_equal and a.sleep==b.sleep
			if i==1:
				still=still and b.sleep and b.pose.origin.distance_to(captured[i].pose.origin)<0.001
		if t%30==29:
			traces.append({"tick":t+1,"continuity_max_abs":e,"sleep_equal":sleep_equal})
	check(e<=0.02,"contact_free_continuation",e)
	check(sleep_equal and still,"sleep_continuation")
	check(pose(clones[0].body).origin.distance_to(captured[0].pose.origin)>100.0,"moving_progress")
	check(query_body(restored,pose(clones[0].body).origin)==clones[0].body,"rebuilt_geometry_query")
	# Independently wake the reconstructed sleeping body and witness actual motion.
	var prior := pose(clones[1].body).origin
	PhysicsServer2D.body_set_state(clones[1].body,PhysicsServer2D.BODY_STATE_SLEEPING,false)
	PhysicsServer2D.body_set_state(clones[1].body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(60,0))
	for t in 20:
		step(restored)
	check(not snapshot(clones[1]).sleep and pose(clones[1].body).origin.x>prior.x+10.0,"restored_wake")
	for entry in clones:
		free_entry(entry)
	free_entry(resting)
	free_entry(moving)
	PhysicsServer2D.free_rid(restored)
	PhysicsServer2D.free_rid(original)

func pin_probe() -> void:
	var space := make_space()
	var anchor := rect(space,Vector2(2,2),1.0,Vector2.ZERO,PhysicsServer2D.BODY_MODE_STATIC)
	var pendulum := rect(space,Vector2(5,4),4.0,Vector2(30,0),PhysicsServer2D.BODY_MODE_RIGID)
	step(space)
	var pin := PhysicsServer2D.joint_create()
	PhysicsServer2D.joint_make_pin(pin,Vector2.ZERO,anchor.body,pendulum.body)
	PhysicsServer2D.joint_disable_collisions_between_bodies(pin,true)
	PhysicsServer2D.body_set_state(pendulum.body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	PhysicsServer2D.body_set_state(pendulum.body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(0,90))
	var max_error := 0.0
	var max_motion := 0.0
	for t in 180:
		step(space)
		var tform := pose(pendulum.body)
		max_error=maxf(max_error,(tform*Vector2(-30,0)).length())
		max_motion=maxf(max_motion,tform.origin.distance_to(Vector2(30,0)))
	check(is_finite(max_error) and max_error<=4.0,"pin_anchor_hard_envelope",max_error)
	check(max_motion>10.0,"pin_trajectory_progress",max_motion)
	PhysicsServer2D.free_rid(pin)
	var before := pose(pendulum.body).origin
	PhysicsServer2D.body_set_state(pendulum.body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(180,0))
	for t in 30:
		step(space)
	check(pose(pendulum.body).origin.x>before.x+30.0,"released_joint_motion")
	free_entry(pendulum)
	free_entry(anchor)
	PhysicsServer2D.free_rid(space)

func _run() -> void:
	if not ClassDB.class_exists(SERVER):
		push_error("Rapier server unavailable")
		quit(2)
		return
	reconstruction()
	pin_probe()
	var ok := true
	for row in checks:
		ok=ok and row.ok
	print("MIGRATION_MECHANICAL_STATE ",JSON.stringify({"schema":1,"ok":ok,"checks":checks,"traces":traces}))
	quit(0 if ok else 1)
