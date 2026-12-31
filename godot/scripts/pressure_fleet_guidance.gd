extends RefCounted

# Guidance owns no body. The consumer still decides whether to accept, apply
# or expire this ordinary wire action. Distances and speeds are in cells.
const Flyers = preload("res://scripts/gcr_review_fleet.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")


static func supports(model: String) -> bool:
	# Surface-driven aircraft require a runway and cannot perform a pad hover.
	return Flyers.index_for_id(model) >= 0 or model in ["pxf_wisp","pxf_helix"]


static func profile(actor: Dictionary) -> Dictionary:
	var index := Flyers.index_for_id(actor.model)
	if index >= 0:
		var profile: Dictionary = Flyers.definition(index).profile
		var bounds := Flyers.bounds(index)
		return {"board":Flyers.is_hoverboard(index),"jets":profile.fleet_side_thrusters,
			"accel":float(profile.fleet_accel),"turn":float(profile.fleet_turn_speed),
			"half":bounds.size*0.5,"offset":bounds.get_center(),"pxf":false}
	var spec: Dictionary = actor.pixelflyers.flight
	var hull: Rect2 = Aircraft.definition(actor.model,actor.pixelflyers).bounds
	return {"pxf":true,"half":hull.size*0.5,"offset":hull.get_center(),
		"thrust":float(spec.max_thrust),"torque":float(spec.torque)}


static func reset(unit: Dictionary) -> void:
	unit.blocked = false
	unit.reason = ""
	unit.steering = "direct"
	unit.waypoint = unit.target
	unit.notified = false
	unit.still_at = 0


# A capped centre ray is not a wall. At the 30-cell sensor limit the
# 19-cell Helix half-span used to leave only 11 cells of apparent room,
# triggering a climb even in an empty corridor. Use swept hull gaps,
# reserving a little vertical space for banking or braking.
static func _aim(unit: Dictionary, view: Dictionary, target: Vector2, room: Dictionary) -> Vector2:
	var pos: Vector2 = view.position
	var velocity: Vector2 = view.velocity
	var half: Vector2 = unit.profile.half
	var delta := target-pos
	var height := minf(float(view.ground_distance),room.down)
	unit.reason = ""
	unit.steering = "direct"
	if unit.mode=="park":
		delta.y = clampf(height+1.8,2.0,18.0)
	else:
		var moving := absf(delta.x)>2.0 or absf(velocity.x)>4.0
		var margin := 2.0+minf(4.5,half.x*0.23) if moving else 2.0
		margin = minf(margin,maxf(0.0,(room.up+height)*0.5))
		var side: float = room.side
		if side<minf(13.0,absf(delta.x)+2.0) and absf(delta.x)>1.0:
			unit.reason = "Wall left" if delta.x<0.0 else "Wall right"
			delta.x = signf(delta.x)*(side-3.0)
			if room.bypass!=0.0:
				delta.y = room.bypass
				unit.steering = "bypass"
		if room.up < -delta.y+margin:
			unit.reason = "Low ceiling"
			delta.y = margin-room.up
		if height<delta.y+margin:
			if delta.y>height and unit.reason.is_empty(): unit.reason = "Blocked below"
			delta.y = minf(delta.y,height-margin)
		if not unit.reason.is_empty() and unit.steering=="direct":
			unit.steering = "recovering" if room.up<margin-0.5 or height<margin-0.5 else "braking"
		# Progress and obstruction are separate. A craft can still slide
		# toward a target while its vertical approach is clipped.
		var stalled := pos.distance_to(target)>2.0 and velocity.length()<1.6
		unit.still_at = unit.still_at+1 if stalled else 0
		if unit.still_at>=24:
			if unit.reason.is_empty(): unit.reason = "No progress"
			unit.steering = "waiting"
	unit.blocked = not unit.reason.is_empty()
	unit.waypoint = pos+delta
	return delta


static func steer(unit: Dictionary, view: Dictionary, target: Vector2, room: Dictionary) -> Dictionary:
	var profile: Dictionary = unit.profile
	var velocity: Vector2 = view.velocity
	var delta := _aim(unit,view,target,room)
	var wanted := Vector2(clampf(delta.x*1.3,-36.0,36.0),clampf(delta.y*1.65,-39.0,24.0))
	var thrust := (wanted-velocity)*Vector2(2.5,3.5)
	var gravity := maxf(1.0,float(view.gravity))
	var angle := wrapf(float(view.rotation),-PI,PI)
	var spin: float = view.angular_velocity
	var lift := clampf(gravity-thrust.y,0.0,gravity+128.0)
	if profile.pxf:
		var data: Dictionary = view.pixelflyers
		# The thrust-axis haulers need time to reverse bank. Brake sooner
		# than a side-jet craft and level on the last few cells of travel.
		var horizontal := (clampf(delta.x*0.95,-28.0,28.0)-velocity.x)*2.1
		# Bound the new bank request by available wing-tip travel. A nearer
		# order can pull away from a roof without first rolling into it.
		var bank := clampf((minf(room.up,room.down)-1.0)/maxf(1.0,profile.half.x),0.04,0.29)
		var pitch := clampf(atan2(horizontal,maxf(gravity*0.65,lift)),-bank,bank)
		var desired := wrapf(pitch-angle,-PI,PI)*32.0-spin*9.0
		return {"pixelflyers":{"thrust":clampf(lift*data.mass/maxf(1.0,profile.thrust*maxf(0.3,cos(angle))),0.0,1.0),
			"torque":clampf(desired*data.inertia/maxf(1.0,profile.torque),-1.0,1.0)}}
	var accel: float = profile.accel
	if profile.board:
		return {"move":Vector2(clampf(thrust.x/accel,-0.55,0.55),
			clampf((38.0-lift)/(accel*0.65),-0.8,0.8)),"effort":1.0,"auxiliary":true}
	var vertical := clampf(lift/(accel*maxf(0.4,cos(angle))),0.0,1.0)
	if profile.jets:
		return {"move":Vector2(0,-vertical),"effort":1.0,"auxiliary":true,
			"trim":clampf(thrust.x/(accel*0.65),-0.85,0.85)}
	# Midge must actually bank. Ask for a bounded angular velocity through
	# the retained turn actuator. Account for its lag before braking to hover.
	var horizontal := clampf((clampf(delta.x*0.82,-27.0,27.0)-velocity.x)*1.66,-24.0,24.0)
	var pitch := clampf(atan2(horizontal,maxf(gravity,lift)),-0.49,0.49)
	var steer_input: float = (wrapf(pitch-angle,-PI,PI)*6.5-spin*0.95)/profile.turn
	return {"move":Vector2(clampf(steer_input,-0.9,0.9),-vertical),"effort":1.0}
