extends RefCounted

## Copied actual propulsion observations -> finite transported proxy bursts.
## The ordinary completed-step owner supplies identity, cadence, application
## point, point velocity and the applied force. This adapter owns no clock,
## emitter, aircraft, native matter or future emission at a stale position.
const VERSION: int = 1
const MAX_RESIDUAL_SPEED: float = 320.0
const KEYS: Array[String] = ["id", "position", "point_velocity", "wind", "thrust",
	"reference_thrust", "propulsion_fraction", "interval_ticks"]

static func engine(observation: Dictionary) -> Dictionary:
	var problem: String = _validate(observation)
	if not problem.is_empty(): return _invalid(problem)
	var force: Vector2 = observation.thrust
	var power: float = clampf(force.length() / float(observation.reference_thrust), 0.0, 1.0)
	var available: float = float(observation.propulsion_fraction)
	if force.length() < 0.5 or available == 0.0:
		return {"version":VERSION,"valid":true,"sources":[],"no_op":true,
			"power_fraction":0.0,"velocity_limited":false,"reason":"","native_material_writes":0}
	# Plumes add ambient wind themselves. The supplied residual first inherits
	# the actual application-point world velocity, then the exhaust jet proxy.
	# Keep the donor's finite speed bound and expose any discarded velocity.
	var requested: Vector2 = Vector2(observation.point_velocity) - Vector2(observation.wind) \
		- force.normalized() * (12.0 + 24.0 * power)
	var residual: Vector2 = requested.limit_length(MAX_RESIDUAL_SPEED)
	var duration: float = float(observation.interval_ticks) / 30.0
	var sources: Array[Dictionary] = []
	sources.append(_burst(observation,"exhaust","exhaust",residual,
		maxi(1,ceili(24.0 * power * duration)),0.04+0.12*power,0.6*power,2.0+power))
	if available < 0.95:
		var damage: float = 1.0 - available
		sources.append(_burst(observation,"smoke","smoke",residual,
			maxi(1,ceili(18.0 * damage * power * duration)),0.15+0.35*damage*power,1.6*power,3.0+damage))
	return {"version":VERSION,"valid":true,"sources":sources,"no_op":false,
		"power_fraction":power,"velocity_limited":requested.distance_to(residual)>0.0001,
		"requested_residual_velocity":requested,"admitted_residual_velocity":residual,
		"reason":"","native_material_writes":0,
		"scope":"Powered-engine atmospheric proxy bursts; no fuel consumption, native heat or material transfer."}

static func submit_engine(weather: Variant, observation: Dictionary) -> Dictionary:
	var translated: Dictionary = engine(observation)
	if not translated.valid: return translated
	if not weather is Object or not is_instance_valid(weather) or not weather.has_method("emit"):
		return _invalid("engine proxy target must expose acknowledged emit(source)")
	var receipts: Array[Dictionary] = []
	var accepted: int = 0
	var refused: int = 0
	var unknown: int = 0
	for source: Dictionary in translated.sources:
		var raw: Variant = weather.call("emit",source)
		if raw is Dictionary and raw.get("accepted") is bool:
			if bool(raw.accepted): accepted += 1
			else: refused += 1
			receipts.append(raw.duplicate(true))
		else:
			unknown += 1
			receipts.append({"accepted":false,"reason":"source admission receipt unavailable","admission_known":false})
	translated.erase("sources")
	translated["accepted"] = refused == 0 and unknown == 0
	translated["accepted_count"] = accepted
	translated["refused_count"] = refused
	translated["unknown_count"] = unknown
	translated["partial"] = accepted > 0 and not translated.accepted
	translated["receipts"] = receipts
	translated["rolled_back"] = false
	if not translated.accepted: translated.reason = "Engine burst admission incomplete; acknowledged puffs retained, no rollback."
	return translated

static func _burst(value: Dictionary, kind: String, suffix: String, residual: Vector2,
		count: int, amount: float, heat: float, radius: float) -> Dictionary:
	return {"id":str(value.id)+"-"+suffix,"kind":kind,"position":value.position,
		"velocity":residual,"rate":0.0,"burst":count,"lifetime_ticks":1,
		"puff_lifetime_ticks":90,"radius":radius,"heat":heat,"amount":amount}

static func _validate(value: Dictionary) -> String:
	if value.size() != KEYS.size(): return "engine observation requires exactly eight copied fields"
	for key: Variant in value:
		if not (key is String or key is StringName) or str(key) not in KEYS: return "unknown engine observation field"
	for key: String in KEYS:
		if not value.has(key): return "missing engine observation field: "+key
	if not (value.id is String or value.id is StringName) or str(value.id).is_empty() or str(value.id).length()>48:
		return "engine observation id must be 1-48 ASCII identity characters"
	for character: String in str(value.id):
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.:": return "engine observation id contains unsupported character"
	for key: String in ["position","point_velocity","wind","thrust"]:
		if not value[key] is Vector2 or not value[key].is_finite(): return "engine observation requires finite Vector2: "+key
	if absf(value.position.x)>1000000.0 or absf(value.position.y)>1000000.0: return "engine position exceeds bounded world envelope"
	if value.point_velocity.length()>20000.0 or value.wind.length()>320.001 or value.thrust.length()>2000000.0:
		return "engine velocity, wind or applied force exceeds observation envelope"
	if not _number(value.reference_thrust) or float(value.reference_thrust)<=0.0 or float(value.reference_thrust)>1000000.0:
		return "engine reference thrust must be positive and bounded"
	if not _number(value.propulsion_fraction) or float(value.propulsion_fraction)<0.0 or float(value.propulsion_fraction)>1.0:
		return "engine propulsion availability must be 0-1"
	if not _number(value.interval_ticks) or float(value.interval_ticks)!=floorf(float(value.interval_ticks)) \
		or int(value.interval_ticks)<1 or int(value.interval_ticks)>15: return "engine observation interval must be 1-15 shared weather ticks"
	return ""

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _invalid(reason: String) -> Dictionary:
	return {"version":VERSION,"valid":false,"accepted":false,"sources":[],"no_op":true,
		"accepted_count":0,"refused_count":0,"unknown_count":0,"partial":false,
		"reason":reason,"native_material_writes":0,"rolled_back":false}
