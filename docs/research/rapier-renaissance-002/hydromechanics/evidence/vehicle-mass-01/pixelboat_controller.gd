extends RefCounted

const Profile = preload("res://scripts/pixelboat_profile.gd")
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
	var target: float = clampf(Vector2(action.get("move",Vector2.ZERO)).x,-1.0,1.0)
	if bool(action.get("secondary",false)): target*=0.35
	throttle=move_toward(throttle,target,float(tuning.throttle_slew)*delta)
	trim=move_toward(trim,clampf(float(action.get("trim",0.0)),-1.0,1.0),3.0*delta)
	var effort: float = clampf(float(action.get("effort",1.0)),0.15,1.5)
	var amount: float = Profile.FORCE*float(tuning.thrust_multiplier)*throttle*effort
	if amount<0.0: amount*=0.55
	# Wetness is a copied, accepted native response at the authored mounting
	# point. Dry air never becomes a reaction medium for the propulsor.
	amount*=clampf(wetness,0.0,1.0)
	var force: Vector2 = Vector2(amount,0).rotated(angle+trim*deg_to_rad(12.0))
	var offset: Vector2 = mount.rotated(angle)
	return {"force":force,"torque":offset.cross(force),"throttle":throttle,
		"trim_degrees":trim*12.0,"wetness":wetness,"gentle":bool(action.get("secondary",false))}
