extends RefCounted

# Independent pitch is an explicit player actuator, not an upright servo.
const Profile = preload("res://scripts/pixelboat_profile.gd")
const STEERING_TORQUE: float = 3200.0
const BOOST_MULTIPLIER: float = 1.5
var throttle: float = 0.0
var trim: float = 0.0
var tuning: Dictionary = Profile.boat_defaults()


func configure(value: Dictionary) -> bool:
	if not Profile.validate_boat(value).is_empty(): return false
	tuning=value.duplicate(true)
	cancel()
	return true


func cancel() -> void:
	throttle=0.0
	trim=0.0


func advance(action: Dictionary, angle: float, mount: Vector2, wetness: float, delta: float) -> Dictionary:
	var move: Vector2 = action.get("move",Vector2.ZERO)
	var target: float = 1.0 if bool(action.get("primary",false)) else clampf(-move.y,-1.0,1.0)
	throttle=move_toward(throttle,target,float(tuning.throttle_slew)*delta)
	trim=move_toward(trim,clampf(float(action.get("trim",0.0)),-1.0,1.0),3.0*delta)
	var effort: float = clampf(float(action.get("effort",1.0)),0.15,1.5)
	var boost: float = BOOST_MULTIPLIER if bool(action.get("secondary",false)) else 1.0
	var amount: float = Profile.FORCE*float(tuning.thrust_multiplier)*throttle*effort*boost
	if amount<0.0: amount*=0.55
	# Wetness authorizes propulsion, never airborne thrust.
	amount*=clampf(wetness,0.0,1.0)
	var force: Vector2 = Vector2(amount,0).rotated(angle+trim*deg_to_rad(12.0))
	var offset: Vector2 = mount.rotated(angle)
	var propulsion_torque: float = offset.cross(force)
	var steering_torque: float = clampf(move.x,-1.0,1.0)*STEERING_TORQUE*minf(effort,1.0)
	return {"force":force,"torque":propulsion_torque+steering_torque,"throttle":throttle,
		"trim_degrees":trim*12.0,"wetness":wetness,"boost_multiplier":boost,
		"steering_torque":steering_torque,"propulsion_torque":propulsion_torque}
