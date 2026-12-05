extends RefCounted

# Only forces/torques and effective weight. Native Water gravity stays fixed.
const Profile = preload("res://scripts/pixelboat_profile.gd")
const STEERING_TORQUE: float = 3200.0
const BUTTON_KEYS: Array[String] = ["pump","unweight","brace","anchor","ballast","kick","drop","drogue","bilge","recover"]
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
		angular_velocity: float=0.0,inertia: float=1.0) -> Dictionary:
	var buttons:=normalized_buttons(action.get("boat",{}))
	if buttons.is_empty() or not is_finite(delta) or delta<=0.0 or delta>0.1:
		cancel()
		return {"force":Vector2.ZERO,"torque":0.0,"gravity_multiplier":gravity_multiplier,"valid":false}
	var move: Vector2=action.get("move",Vector2.ZERO)
	throttle=move_toward(throttle,clampf(-move.y,-1.0,1.0),float(tuning.throttle_slew)*delta)
	trim=clampf(float(action.get("trim",0.0)),-1.0,1.0)
	var effort: float=clampf(float(action.get("effort",1.0)),0.0,1.0)
	var amount: float=thrust_force*float(tuning.thrust_multiplier)*throttle*effort
	if amount<0.0: amount*=0.55
	amount*=clampf(wetness,0.0,1.0)
	var force:=Vector2(amount,0).rotated(angle)
	var propulsion_torque: float=mount.rotated(angle).cross(force)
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
		"steering_torque":steering_torque,"propulsion_torque":propulsion_torque,"brace_torque":brace_torque,
		"gravity_multiplier":gravity_multiplier,"pump":bool(buttons.pump),"unweight":bool(buttons.unweight),"brace":bool(buttons.brace)}
