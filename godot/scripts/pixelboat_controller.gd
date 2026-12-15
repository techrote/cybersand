extends RefCounted

# Only forces/torques and effective weight. Native Water gravity stays fixed.
const Profile = preload("res://scripts/pixelboat_profile.gd")
const STEERING_TORQUE: float = 3200.0
const BUTTON_KEYS: Array[String] = ["pump","unweight","brace","anchor","ballast","kick","drop","drogue","bilge","recover","tow"]
const EDGE_KEYS: Array[String] = ["anchor","ballast","kick","drop","drogue","bilge"]
var throttle: float=0.0
var trim: float=0.0
var gravity_multiplier: float=1.0
var tuning: Dictionary=Profile.boat_defaults()
var thrust_force: float=Profile.FORCE

static func normalized_buttons(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	var result: Dictionary={}
	for key: String in BUTTON_KEYS: result[key]=false
	for key: Variant in value:
		if str(key) not in BUTTON_KEYS or not value[key] is bool: return {}
		result[str(key)]=value[key]
	return result

func configure(value: Dictionary,force: float=Profile.FORCE) -> bool:
	var resolved:=Profile.resolved_tuning(value)
	if resolved.is_empty() or not is_finite(force) or force<0.0 or force>1200.0: return false
	tuning=resolved
	thrust_force=force
	cancel()
	return true

func cancel() -> void:
	throttle=0.0
	trim=0.0
	gravity_multiplier=float(tuning.base_gravity_multiplier)

func advance(action: Dictionary,angle: float,mount: Vector2,wetness: float,delta: float,
		angular_velocity: float=0.0,inertia: float=1.0,propulsor_speed: float=0.0,body_mass: float=1.0) -> Dictionary:
	var buttons:=normalized_buttons(action.get("boat",{}))
	var pitch_gain: float=float(tuning.get("thrust_pitch",1.0))
	if buttons.is_empty() or not is_finite(delta) or delta<=0.0 or delta>0.1 or not is_finite(propulsor_speed) \
			or not is_finite(body_mass) or body_mass<=0.0 or not is_finite(inertia) or inertia<=0.0 \
			or (pitch_gain!=1.0 and not is_finite(angular_velocity)):
		cancel()
		return {"force":Vector2.ZERO,"torque":0.0,"gravity_multiplier":gravity_multiplier,"valid":false}
	var move: Vector2=action.get("move",Vector2.ZERO)
	throttle=move_toward(throttle,clampf(-move.y,-1.0,1.0),float(tuning.throttle_slew)*delta)
	trim=clampf(float(action.get("trim",0.0)),-1.0,1.0)
	var effort: float=clampf(float(action.get("effort",1.0)),0.0,1.0)
	var amount: float=thrust_force*float(tuning.thrust_multiplier)*throttle*effort
	if amount<0.0: amount*=0.55
	amount*=clampf(wetness,0.0,1.0)
	var commanded_amount: float=amount
	# Optional finite shaft power. Legacy profiles omit the field and retain
	# their exact constant-force response. Bound the isolated finite propulsor
	# impulse's work, including its moment, in the sampled local Water frame.
	# Opposing motion remains ordinary dissipative braking.
	var shaft_power_limit: float=float(tuning.get("shaft_power",0.0))*float(tuning.thrust_multiplier)*absf(throttle)*effort*clampf(wetness,0.0,1.0)
	if amount<0.0: shaft_power_limit*=0.55
	# The gained moment is equivalent to a thrust lever -gain * mount.y.
	# propulsor_speed samples the ORIGINAL mount, so adjust its rotational
	# contribution too. Gain 1 retains the exact original arithmetic path.
	var effective_mount_y: float=mount.y
	var wrench_speed: float=propulsor_speed
	if pitch_gain!=1.0:
		effective_mount_y*=pitch_gain
		wrench_speed-=(pitch_gain-1.0)*angular_velocity*mount.y
	var inverse_point_mass: float=1.0/body_mass+effective_mount_y*effective_mount_y/inertia
	var finite_power: float=0.5*delta*inverse_point_mass
	if shaft_power_limit>0.0 and amount*wrench_speed+finite_power*amount*amount>shaft_power_limit:
		var speed: float=signf(amount)*wrench_speed
		var root: float=sqrt(speed*speed+4.0*finite_power*shaft_power_limit)
		# Stable positive quadratic root, including a command that could reverse
		# an opposing attachment velocity within this finite mechanical step.
		var allowed: float=2.0*shaft_power_limit/(speed+root) if speed>=0.0 else (root-speed)/(2.0*finite_power)
		amount=signf(amount)*minf(absf(amount),allowed)
	var force:=Vector2(amount,0).rotated(angle)
	# Optional bow-rise gain on the thrust line's moment about the COM. Absent
	# is the exact mounted moment; >1 behaves like a lower propeller line, so
	# hard acceleration lifts the bow for the player to manage with pitch input.
	var propulsion_torque: float=mount.rotated(angle).cross(force)*pitch_gain
	var steering_torque: float=clampf(move.x,-1.0,1.0)*float(tuning.steering_torque)*effort
	var brace_torque: float=0.0
	if bool(buttons.brace):
		brace_torque=clampf(-angular_velocity*inertia*float(tuning.brace_damping),-inertia*12.0,inertia*12.0)
	var target_gravity: float=float(tuning.base_gravity_multiplier)
	if bool(buttons.pump)!=bool(buttons.unweight):
		target_gravity=float(tuning.pump_multiplier) if bool(buttons.pump) else float(tuning.unweight_multiplier)
	if bool(buttons.pump) and bool(buttons.unweight): gravity_multiplier=float(tuning.base_gravity_multiplier)
	else: gravity_multiplier=move_toward(gravity_multiplier,target_gravity,float(tuning.gravity_ramp)*delta)
	return {"valid":true,"force":force,"torque":propulsion_torque+steering_torque+brace_torque,
		"throttle":throttle,"trim_command":trim,"wetness":wetness,
		"propulsor_speed":propulsor_speed,"propulsive_power":amount*wrench_speed,"shaft_power_limit":shaft_power_limit,
		"propulsive_step_work":(amount*wrench_speed+finite_power*amount*amount)*delta,"shaft_step_work_limit":shaft_power_limit*delta,
		"propulsion_power_scale":absf(amount/commanded_amount) if commanded_amount!=0.0 else 1.0,
		"steering_torque":steering_torque,"propulsion_torque":propulsion_torque,"brace_torque":brace_torque,
		"gravity_multiplier":gravity_multiplier,"pump":bool(buttons.pump),"unweight":bool(buttons.unweight),"brace":bool(buttons.brace)}
