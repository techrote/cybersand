extends SceneTree
# Stationary dynamic target matrix. Relative crossing and actual momentum transfer
# are distinct from a perfect stop against a fixed or infinitely massive object.
const SERVER := &"RapierPhysicsServer2D"
const DT := 1.0/60.0
var rows: Array = []
func _init() -> void:
	call_deferred("_run")
func make_body(space: RID, shape: RID, origin: Vector2, mass: float, enabled: bool) -> RID:
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body,PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_MASS,mass)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE,PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE,PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_FRICTION,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_BOUNCE,0.0)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	PhysicsServer2D.body_add_shape(body,shape)
	PhysicsServer2D.body_set_space(body,space)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.0,origin))
	PhysicsServer2D.body_set_continuous_collision_detection_mode(body,PhysicsServer2D.CCD_MODE_CAST_SHAPE if enabled else PhysicsServer2D.CCD_MODE_DISABLED)
	PhysicsServer2D.body_set_max_contacts_reported(body,8)
	return body
func x(body: RID) -> float:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM)
	return pose.origin.x
func vx(body: RID) -> float:
	var v: Vector2 = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return v.x
func step(space: RID) -> void:
	ClassDB.class_call_static(SERVER,&"space_step",space,DT)
	ClassDB.class_call_static(SERVER,&"space_flush_queries",space)
func run_case(half: float, speed: float, ratio: float, target_ccd: bool, target_speed: float) -> void:
	var space := PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var circle := PhysicsServer2D.circle_shape_create()
	var wall := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(circle,0.125)
	PhysicsServer2D.shape_set_data(wall,Vector2(half,32))
	var a := make_body(space,circle,Vector2(16,32),2.0,true)
	var b := make_body(space,wall,Vector2(128,32),2.0*ratio,target_ccd)
	# This explicit completed setup is an independent CCD test, not the mass oracle.
	step(space)
	PhysicsServer2D.body_set_state(a,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(speed,0))
	PhysicsServer2D.body_set_state(b,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(target_speed,0))
	var crossed := false
	var finite := true
	var max_rel := -1e30
	var contacts := 0
	var target_delta := 0.0
	var momentum_error := 0.0
	var p0 := 2.0*speed+2.0*ratio*target_speed
	var observations: Array = []
	for i in 12:
		step(space)
		var rel := x(a)-x(b)
		var av := vx(a)
		var bv := vx(b)
		finite=finite and is_finite(rel) and is_finite(av) and is_finite(bv)
		crossed=crossed or rel>half+0.125
		max_rel=maxf(max_rel,rel)
		target_delta=maxf(target_delta,bv-target_speed)
		momentum_error=maxf(momentum_error,absf(2.0*av+2.0*ratio*bv-p0))
		contacts=maxi(contacts,PhysicsServer2D.body_get_direct_state(a).get_contact_count())
		observations.append([i+1,x(a),x(b),av,bv])
	var relative_ok := finite and not crossed and target_delta>0.0 and momentum_error<=maxf(0.05,absf(p0)*0.001)
	rows.append({"half":half,"speed":speed,"ratio":ratio,"target_ccd":target_ccd,"target_speed":target_speed,
		"crossed":crossed,"finite":finite,"max_relative_x":max_rel,"target_delta_v":target_delta,
		"max_momentum_error":momentum_error,"reported_contacts":contacts,"ok":relative_ok,
		"observations":observations})
	PhysicsServer2D.free_rid(a)
	PhysicsServer2D.free_rid(b)
	PhysicsServer2D.free_rid(circle)
	PhysicsServer2D.free_rid(wall)
	PhysicsServer2D.free_rid(space)
func _run() -> void:
	if not ClassDB.class_exists(SERVER):
		quit(2)
		return
	for half in [0.125,1.0,4.0]:
		for speed in [6000.0,12000.0]:
			for ratio in [1.0,100.0,500000.0]:
				for enabled in [false,true]:
					run_case(half,speed,ratio,enabled,0.0)
	# Moving-target observations are deliberately separate; no universal
	# fast-fast relative-motion claim is made by this narrow intervention.
	for target_speed in [-6000.0,3000.0]:
		run_case(0.125,12000.0,100.0,true,target_speed)
	print("MIGRATION_CCD_MATRIX ",JSON.stringify({"schema":1,"rows":rows}))
	quit(0)
