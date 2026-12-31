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
		return {"board":Flyers.is_hoverboard(index),"jets":profile.fleet_side_thrusters,
			"accel":float(profile.fleet_accel),"turn":float(profile.fleet_turn_speed),
			"half":Flyers.bounds(index).size*0.5,"pxf":false}
	var spec: Dictionary = actor.pixelflyers.flight
	var hull: Rect2 = Aircraft.definition(actor.model,actor.pixelflyers).bounds
	return {"pxf":true,"half":hull.size*0.5,"thrust":float(spec.max_thrust),"torque":float(spec.torque)}


# Stop toward the near face of an obstacle. Climb only with actual headroom.
# This is deliberately local. It cannot promise a path around a closed wall.
static func steer(unit: Dictionary, view: Dictionary, target: Vector2) -> Dictionary:
	var profile: Dictionary = unit.profile
	var pos: Vector2 = view.position
	var velocity: Vector2 = view.velocity
	var delta := target-pos
	var settle: bool = unit.mode=="park"
	var radius: Vector2 = profile.half
	var ceiling := maxf(0.0, float(view.get("ceiling_distance",45.0))-radius.y)
	var height: float = view.get("ground_distance",45.0)
	var side := float(view.get("wall_right" if delta.x>0.0 else "wall_left",30.0))-radius.x
	unit.blocked = false
	if settle:
		# The goal moves down with the body. Brake from the actual range,
		# including a new rubble pile or a platform below the initial spot.
		delta.y = clampf(height+1.8,2.0,18.0)
	elif absf(delta.x)>6.0:
		if height<7.0: delta.y = minf(delta.y,-8.0)
		if side < minf(12.0,absf(delta.x)):
			delta.x = 0.0
			delta.y = -10.0 if ceiling>9.0 else 0.0
			unit.blocked = true
	if ceiling<4.0 and delta.y<0.0:
		delta.y = 0.0
		unit.blocked = true
	var wanted := Vector2(clampf(delta.x*1.3,-36.0,36.0),clampf(delta.y*1.65,-39.0,24.0))
	var thrust := (wanted-velocity)*Vector2(2.5,3.5)
	var gravity := maxf(1.0,float(view.gravity))
	var angle := wrapf(float(view.rotation),-PI,PI)
	var spin: float = view.angular_velocity
	var lift := clampf(gravity-thrust.y,0.0,gravity+128.0)
	if profile.pxf:
		var data: Dictionary = view.pixelflyers
		var pitch := clampf(atan2(thrust.x,maxf(10.0,lift)),-0.46,0.46)
		var desired := wrapf(pitch-angle,-PI,PI)*16.0-spin*6.0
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
