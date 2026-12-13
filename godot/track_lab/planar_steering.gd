extends RefCounted
## Actual top-down Rapier body; authored flat normal loads, separate from suspension.
var body: RigidBody2D
var config: Dictionary
var rows: Array[Dictionary] = []
func configure(chassis: RigidBody2D, cfg: Dictionary) -> void:
	body=chassis
	config=cfg.duplicate(true)
func step(dt: float, command: Dictionary) -> Array[Dictionary]:
	rows.clear()
	var pose: Transform2D=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var gauge: float=float(config.get("half_gauge",7))
	var mass: float=float(config.mass_total)
	var load: float=mass*float(config.gravity)/8.0
	for side: int in range(2):
		var key: String="left" if side==0 else "right"
		var throttle: float=clampf(float(command.get(key,0)),-1,1)
		var brake: float=clampf(float(command.get("brake",0))+float(command.get(key+"_brake",0)),0,1)
		var target: float=throttle*float(config.max_speed)
		for station: int in range(4):
			var offset: Vector2=pose.basis_xform(Vector2(-15+station*10,-gauge if side==0 else gauge))
			var v: Vector2=velocity+Vector2(-offset.y,offset.x)*omega
			var forward: float=v.dot(pose.x)
			var request: float=(target-forward)*mass if absf(throttle)>0.00001 else 0.0
			if brake>0: request=-forward*mass*1.5*brake
			var limit: float=minf(float(config.max_force)/8,float(config.max_power)/8/maxf(1,maxf(absf(target),absf(forward))))
			var force:=Vector2(clampf(request,-limit,limit),-v.dot(pose.y)*mass*1.5)
			force=force.limit_length(float(config.terrain_mu)*load)
			rows.append({"position":pose.origin+offset,"normal_load":load,"normal_load_measured":false,"track_side":key,"tangent":pose.x,"footprint":Vector2(7.5,6),"traction_requested":request,"traction_applied":force.x,"lateral_force":force.y,"force_magnitude":force.length(),"friction_limit":float(config.terrain_mu)*load,"belt_speed":target,"relative_speed":forward,"slip":(target-forward)/maxf(1,maxf(absf(target),absf(forward))),"impulse":pose.basis_xform(force)*dt,"offset":offset})
	for row: Dictionary in rows: PhysicsServer2D.body_apply_impulse(body.get_rid(),row.impulse,row.offset)
	return rows.duplicate(true)
